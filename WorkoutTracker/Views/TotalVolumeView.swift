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

    private func row(_ rank: VolumeRank, place: Int, metric shown: VolumeMetric) -> some View {
        RankedBarRow(place: place,
                     name: rank.exercise.name,
                     // Belt weight is the only lb a bodyweight lift has; the tag
                     // keeps it from reading as body weight lifted.
                     tag: shown == .lb && rank.hasBeltWeight ? "+WT" : nil,
                     value: shown.format(rank.value),
                     share: rank.share,
                     barFraction: rank.barFraction)
    }

    private var emptyState: some View {
        BPEmptyState(title: "No Data Yet",
                     message: "Finish a workout and its lifts show up here.")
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
