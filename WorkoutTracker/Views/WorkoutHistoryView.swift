//
//  WorkoutHistoryView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/23/26.
//

import SwiftUI

struct WorkoutHistoryView: View {

    @Environment(WorkoutViewModel.self) private var vm

    /// Where a tile can take you. A single path with one destination handler
    /// beats stacking several `navigationDestination(isPresented:)` modifiers,
    /// and leaves room for the tiles that aren't wired up yet.
    private enum Route: Hashable {
        case recent
        case splitMix
    }

    @State private var path: [Route] = []

    var body: some View {
        NavigationStack(path: $path) {
            // The header is a VStack sibling rather than a `safeAreaInset` here
            // (as on other screens) so the GeometryReader below measures exactly
            // the space the grid gets — no guessing at the header's height.
            VStack(spacing: 0) {
                BPHeader(title: "History", subtitle: summary) {
                    BPStamp(text: Date.now.bpStamp)
                }

                GeometryReader { proxy in
                    ScrollView {
                        grid
                            .padding(.horizontal, BP.Space.lg)
                            .padding(.vertical, BP.Space.md)
                            // Fill the screen when there's room — a fixed tile
                            // height can't suit both an SE and a Pro Max, so the
                            // tiles stretch on tall phones and fall back to
                            // their minimum (and scroll) on short ones.
                            .frame(minHeight: proxy.size.height, alignment: .top)
                            // keep the tiles from stretching absurdly wide on iPad
                            .frame(maxWidth: 700)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .recent:   RecentWorkoutsView()
                case .splitMix: SplitMixView()
                }
            }
        }
    }

    private var summary: String {
        vm.workouts.isEmpty
            ? "No sessions logged"
            : "\(vm.workouts.count) sessions · \(totalSets) sets"
    }

    // MARK: - Stat grid
    //
    // Calendar and By Exercise are still placeholders; the other four read real
    // data. A ScrollView wraps the grid so the tiles can never clip on a small
    // phone at large Dynamic Type — they push down instead.

    private var grid: some View {
        Grid(horizontalSpacing: BP.Space.md, verticalSpacing: BP.Space.md) {

            GridRow {
                // Top left — how many workouts logged, all time.
                HistoryTile(title: "Workouts", index: 1) {
                    TileValue(value: "\(vm.workouts.count)",
                              unit: vm.workouts.count == 1 ? "session" : "sessions")
                }

                // Top right — TODO: calendar screen, days marked by split.
                HistoryTile(title: "Calendar", index: 2, action: {}) {
                    glyph("calendar")
                }
            }

            GridRow {
                // Middle left — the full list of finished workouts.
                HistoryTile(title: "Recent", index: 3, action: { path.append(.recent) }) {
                    glyph("list.bullet.rectangle.portrait")
                }

                // Middle right — share of sessions by split, top three here
                // and the full breakdown a tap away.
                HistoryTile(title: "Split Mix", index: 4, action: { path.append(.splitMix) }) {
                    splitMixChart
                }
            }

            GridRow {
                // Bottom left — weight × reps across all history.
                HistoryTile(title: "Total Volume", index: 5) {
                    TileValue(value: totalVolumeText, unit: "lb")
                }

                // Bottom right — TODO: pick an exercise, see every logged set
                // for it with date, weight and reps.
                HistoryTile(title: "By Exercise", index: 6, action: {}) {
                    glyph("chart.bar.xaxis")
                }
            }
        }
    }

    /// Icons scale with the tile instead of being pinned to a point size, so
    /// they stay proportional from an SE up to a 13" iPad.
    private func glyph(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: 56)
            .foregroundStyle(BP.Color.accent.opacity(0.85))
    }

    // MARK: - Derived stats

    private var totalSets: Int {
        vm.workouts.reduce(0) { $0 + $1.entries.setCount }
    }

    private var totalVolumeText: String {
        let volume = vm.workouts.reduce(0) { $0 + $1.entries.volume }
        guard volume > 0 else { return "—" }
        return volume.abbreviatedVolume
    }

    private var splitShares: [SplitShare] {
        vm.workouts.splitShares
    }

    /// Donut over the legend rather than beside it: side by side, the labels
    /// had roughly 90pt to work with and "40% Chest & Back" doesn't fit in that
    /// without shrinking to nothing.
    @ViewBuilder
    private var splitMixChart: some View {
        if splitShares.isEmpty {
            TileValue(value: "—")
        } else {
            VStack(spacing: BP.Space.sm) {
                SplitDonut(shares: splitShares, lineWidth: 8)
                    .frame(maxHeight: 52)

                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(splitShares.prefix(3).enumerated()), id: \.element.id) { index, share in
                        Text("\(share.percentText) \(share.split.displayName)")
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.accentShade(index, of: splitShares.count))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

#Preview {
    WorkoutHistoryView()
        .environment(WorkoutViewModel())
}
