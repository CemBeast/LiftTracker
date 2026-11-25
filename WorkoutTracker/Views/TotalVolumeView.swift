//
//  TotalVolumeView.swift
//  WorkoutTracker
//

import SwiftUI

/// Pushed from the "Total Volume" tile: every movement you've logged, ranked by
/// sets, reps, lb or hold time. The question it answers is "what am I actually
/// training the most?"
///
/// Opens on SETS every time. lb is the tile's number, but sets is the measure
/// that compares across lifts, so it's where a look back should start.
struct TotalVolumeView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var metric: VolumeMetric = .sets

    var body: some View {
        // Folded once here and handed down: ranking a tab walks every set ever
        // logged, so computed properties read per row would redo it constantly.
        let board = Board(rankings: vm.workouts.volumeRankings, chosen: metric)

        return ScrollView {
            VStack(spacing: BP.Space.lg) {
                if board.ranks.isEmpty {
                    emptyState
                } else {
                    if board.available.count > 1 {
                        // Bound to `shown`, not `metric`: after a fallback the
                        // highlight has to sit on the tab actually drawn.
                        BPSegmented(options: board.available.map { ($0, $0.title) },
                                    selection: Binding(get: { board.shown },
                                                       set: { metric = $0 }))
                    }
                    ranking(board)
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.lg)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Total Volume", subtitle: subtitle(board), onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func subtitle(_ board: Board) -> String {
        guard !board.ranks.isEmpty else { return "Nothing logged yet" }
        let total = board.ranks.reduce(0) { $0 + $1.value }
        return "\(vm.workouts.count) sessions · \(board.shown.totalText(total))"
    }

    // MARK: - Ranking

    private func ranking(_ board: Board) -> some View {
        ExerciseIndexPanel(items: Array(board.ranks.enumerated()).map(RankedRow.init)) { row in
            NavigationLink {
                LoggedExerciseDestination(exercise: row.rank.exercise)
            } label: {
                self.row(row.rank, place: row.place, metric: board.shown)
            }
            .buttonStyle(.plain)
        }
    }

    /// Two lines so both numbers right-align in their own column without a
    /// fixed-width frame: the value sits at the end of the name line, the
    /// share at the end of the bar line.
    private func row(_ rank: VolumeRank, place: Int, metric shown: VolumeMetric) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                Text(String(format: "%02d", place))
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textTertiary)

                Text(rank.exercise.name)
                    .font(BP.Font.body)
                    .textCase(.uppercase)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)

                // Belt weight is the only lb a bodyweight lift has; the tag
                // keeps it from reading as body weight lifted.
                if shown == .lb && rank.hasBeltWeight {
                    Text("+WT").bpLabel(BP.Color.textTertiary)
                }

                Spacer(minLength: BP.Space.sm)

                Text(shown.format(rank.value))
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(1)
                    .layoutPriority(1)
            }

            HStack(spacing: BP.Space.sm) {
                bar(rank.barFraction)

                Text(rank.share.formatted(.percent.precision(.fractionLength(0))))
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, BP.Space.md)
        .padding(.vertical, BP.Space.sm + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }

    /// Accent, not a trace hue: these are exercises, not splits, and the trace
    /// colours mean "which split" everywhere else.
    private func bar(_ fraction: Double) -> some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(BP.Color.accent.opacity(0.7))
                .frame(width: proxy.size.width * fraction)
        }
        .frame(height: BP.Space.xs)
    }

    private var emptyState: some View {
        VStack(spacing: BP.Space.md) {
            Text("No Data Yet")
                .font(BP.Font.title)
                .textCase(.uppercase)
                .foregroundStyle(BP.Color.textSecondary)

            Text("Finish a workout and its lifts show up here.")
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(BP.Space.xl)
    }

    // MARK: - Data

    /// One render's worth of data, worked out once from a single fold.
    private struct Board {
        /// Tabs with something in them; TIME stays hidden until a hold exists.
        let available: [VolumeMetric]
        /// The tab actually drawn. If the chosen one has emptied out (its only
        /// workout was deleted), fall back to SETS rather than a blank list.
        let shown: VolumeMetric
        let ranks: [VolumeRank]

        init(rankings: [VolumeMetric: [VolumeRank]], chosen: VolumeMetric) {
            available = VolumeMetric.allCases.filter { !(rankings[$0] ?? []).isEmpty }
            shown = available.contains(chosen) ? chosen : .sets
            ranks = rankings[shown] ?? []
        }
    }

    /// `ExerciseIndexPanel` wants `Identifiable` items; this carries the
    /// 1-based place along with the rank.
    private struct RankedRow: Identifiable {
        let place: Int
        let rank: VolumeRank
        var id: String { rank.id }

        init(_ pair: (offset: Int, element: VolumeRank)) {
            place = pair.offset + 1
            rank = pair.element
        }
    }
}

#Preview {
    NavigationStack {
        TotalVolumeView()
            .environment(WorkoutViewModel())
    }
}
