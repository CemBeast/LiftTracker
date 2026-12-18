//
//  WorkoutHistoryView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/23/26.
//

import SwiftUI

struct WorkoutHistoryView: View {

    @Environment(WorkoutViewModel.self) private var vm

    /// Re-tapping the History tab — see `EnvironmentValues.tabReselects`.
    @Environment(\.tabReselects) private var popToRoot

    /// Where a tile can take you. A single path with one destination handler
    /// beats stacking several `navigationDestination(isPresented:)` modifiers,
    /// and leaves room for the tiles that aren't wired up yet.
    private enum Route: Hashable {
        case calendar
        case recent
        case templates
        case splitMix
        case totalVolume
        case byExercise
        case advancedMetrics
        case cardio
        case goals
    }

    @State private var path: [Route] = []
    @State private var isEditing = false
    @State private var reorder = BPReorder()

    private let columns = [GridItem(.flexible(), spacing: BP.Space.md),
                           GridItem(.flexible(), spacing: BP.Space.md)]

    var body: some View {
        NavigationStack(path: $path) {
            // The header is a VStack sibling rather than a `safeAreaInset` here
            // (as on other screens) so the GeometryReader below measures exactly
            // the space the grid gets — no guessing at the header's height.
            VStack(spacing: 0) {
                BPHeader(title: "History", subtitle: subtitle) {
                    HStack(spacing: BP.Space.md) {
                        BPStamp(text: Date.now.bpStamp)
                        BPEditToggle(isEditing: $isEditing)
                    }
                }

                GeometryReader { proxy in
                    ScrollView {
                        grid(tileHeight: tileHeight(fitting: proxy.size.height))
                            .padding(.horizontal, BP.Space.lg)
                            .padding(.vertical, BP.Space.md)
                            // keep the tiles from stretching absurdly wide on iPad
                            .frame(maxWidth: 700)
                            .frame(maxWidth: .infinity)
                    }
                    // Locks hand scrolling while a card is held, and scrolls for you
                    // when it's held near the top or bottom edge.
                    .bpReorderScroll(reorder)
                }
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .calendar: CalendarView()
                case .recent:   RecentWorkoutsView()
                case .templates: TemplateHistoryView()
                case .splitMix: SplitMixView()
                case .totalVolume: TotalVolumeView()
                case .byExercise: ExerciseIndexView()
                case .advancedMetrics: AdvancedMetricsView()
                case .cardio: CardioView()
                case .goals: GoalsView()
                }
            }
        }
        // Clearing the path also drops the screens pushed on top of a route by
        // plain `NavigationLink`s (By Exercise → variants → sessions), since
        // they belong to the route entry that's being removed.
        .onChange(of: popToRoot) {
            if path.isEmpty {
                reorder.scrollToTop()
            } else {
                path.removeAll()
            }
        }
    }

    /// The subtitle is the only place the drag is explained — a jiggling tile
    /// says "something can be done to this", not "you can move this".
    private var subtitle: String {
        if isEditing { return "Hold a tile to reorder" }
        return vm.workouts.isEmpty
            ? "No sessions logged"
            : "\(vm.workouts.count) sessions · \(totalSets) sets"
    }

    // MARK: - Stat grid
    //
    // A ScrollView wraps the grid so the tiles can never clip on a small
    // phone at large Dynamic Type — they push down instead.

    private func grid(tileHeight: CGFloat) -> some View {
        let order = vm.historyTiles.map(\.rawValue)

        return LazyVGrid(columns: columns, spacing: BP.Space.md) {
            ForEach(Array(vm.historyTiles.enumerated()), id: \.element.id) { index, kind in
                BPReorderCell(id: kind.rawValue,
                              order: order,
                              isEditing: isEditing,
                              seed: Double(index % 3) / 3,
                              reorder: reorder,
                              onMove: { vm.moveHistoryTile(from: $0, to: $1) }) {
                    tile(for: kind, index: index + 1, minHeight: tileHeight)
                }
            }
        }
        .bpReorderSpace(reorder)
    }

    /// A `Grid` used to stretch its rows to fill a tall phone on its own. A
    /// `LazyVGrid` — which the reorder needs, because it animates a card moving
    /// between rows instead of tearing down and rebuilding a `GridRow` — sizes
    /// its rows to their content instead, so the stretch has to be worked out
    /// here and handed to the tiles as a floor.
    private func tileHeight(fitting available: CGFloat) -> CGFloat {
        let rows = CGFloat((vm.historyTiles.count + 1) / 2)
        guard rows > 0 else { return 182 }

        let gaps = BP.Space.md * (rows - 1)
        let insets = BP.Space.md * 2
        return max(182, (available - gaps - insets) / rows)
    }

    @ViewBuilder
    private func tile(for kind: HistoryTileKind, index: Int, minHeight: CGFloat) -> some View {
        switch kind {

        // How many workouts logged, all time — and the way into comparing
        // sessions of a template.
        case .workouts:
            HistoryTile(title: kind.title, index: index, minHeight: minHeight,
                        action: tap({ path.append(.templates) })) {
                TileValue(value: "\(vm.workouts.count)",
                          unit: vm.workouts.count == 1 ? "session" : "sessions")
            }

        // Every trained day of a month, filled with its split's colour.
        case .calendar:
            HistoryTile(title: kind.title, index: index, minHeight: minHeight,
                        action: tap({ path.append(.calendar) })) {
                glyph("calendar")
            }

        // The full list of finished workouts.
        case .recent:
            HistoryTile(title: kind.title, index: index, minHeight: minHeight,
                        action: tap({ path.append(.recent) })) {
                glyph("list.bullet.rectangle.portrait")
            }

        // Share of sessions by split, top three here and the full breakdown a
        // tap away.
        case .splitMix:
            HistoryTile(title: kind.title, index: index, minHeight: minHeight,
                        action: tap({ path.append(.splitMix) })) {
                splitMixChart
            }

        // Weight × reps across all history. Tapping it ranks every lift by
        // sets, reps, lb or hold time.
        case .totalVolume:
            HistoryTile(title: kind.title, index: index, minHeight: minHeight,
                        action: tap({ path.append(.totalVolume) })) {
                TileValue(value: totalVolumeText, unit: "lb")
            }

        // Every movement you've logged, grouped by muscle. Tapping one will
        // open its full set-by-set history.
        case .byExercise:
            HistoryTile(title: kind.title, index: index, minHeight: minHeight,
                        action: tap({ path.append(.byExercise) })) {
                glyph("chart.bar.xaxis")
            }

        // Opens the hub. Icon only — the hub lists its own entries, and the
        // tile stays the same as more are added.
        case .advancedMetrics:
            HistoryTile(title: kind.title, index: index, minHeight: minHeight,
                        action: tap({ path.append(.advancedMetrics) })) {
                glyph("plus.forwardslash.minus")
            }

        // Opens the Goals hub. Shows body weight against its goal (body fat
        // if only that's set); the target icon until a body goal and a
        // measurement both exist.
        case .goals:
            HistoryTile(title: kind.title, index: index, minHeight: minHeight,
                        action: tap({ path.append(.goals) })) {
                if let face = bodyGoalFace {
                    face
                } else {
                    glyph("target")
                }
            }

        // This Sunday–Saturday week's cardio minutes against the weekly goal,
        // tinted by progress. Opens the week by machine and each machine's records.
        case .cardio:
            HistoryTile(title: kind.title, index: index, minHeight: minHeight,
                        action: tap({ path.append(.cardio) })) {
                cardioWeek
            }
        }
    }

    /// `180 / 175 lb`, tinted by how far from the start the goal has come —
    /// the goal printed beside the number, as on the Cardio tile.
    private var bodyGoalFace: TileValue? {
        for site in [MeasurementSite.weight, .bodyFat] {
            if let progress = vm.bodyGoalProgress(for: site) {
                return TileValue(value: (progress.now.isEstimate ? "~" : "") + site.format(progress.now.value),
                                 unit: "/ \(site.format(progress.target)) \(site.unit.label)",
                                 color: progress.band?.color ?? BP.Color.textPrimary)
            }
        }
        return nil
    }

    /// Live like Weekly Sets: includes the session being logged. The goal is
    /// printed beside the number, so the tint is never the only signal.
    private var cardioWeek: some View {
        let calendar = TrainingWeek.calendar()
        let thisWeek = TrainingWeek.interval(containing: .now, calendar: calendar)
        let current = vm.trainedSessions.cardioMinutes(in: thisWeek)
        let goal = vm.goals.weeklyCardioMinutes

        return TileValue(value: Int(current).formatted(),
                         unit: "/ \(Int(goal)) min",
                         color: GoalProgress(current: current, goal: goal)?.color ?? BP.Color.textPrimary)
    }

    /// Nil while editing, which makes the tile a plain card rather than a
    /// Button. A Button inside the cell would compete with the reorder gesture,
    /// and opening a screen mid-rearrange isn't wanted anyway. It also drops the
    /// tile's corner marks, which is right: the marks mean "this opens
    /// something", and in edit mode nothing does.
    private func tap(_ action: @escaping () -> Void) -> (() -> Void)? {
        isEditing ? nil : action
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
        vm.workouts.reduce(0) { $0 + $1.entries.liftSetCount }
    }

    private var totalVolumeText: String {
        let volume = vm.workouts.reduce(0) { $0 + $1.entries.volume }
        guard volume > 0 else { return "—" }
        return volume.abbreviatedVolume
    }

    private var splitShares: [SplitShare] {
        vm.workouts.splitShares
    }

    /// The scale bar over its top three, same chart as the Split Mix screen at
    /// tile size. Tokens are off in the bar — at this width most segments can't
    /// hold one — so the rows underneath carry the names, tinted to match.
    @ViewBuilder
    private var splitMixChart: some View {
        if splitShares.isEmpty {
            TileValue(value: "—")
        } else {
            VStack(spacing: BP.Space.sm) {
                SplitScaleBar(shares: splitShares, palette: palette,
                              height: 18, showsTokens: false)

                VStack(alignment: .leading, spacing: 1) {
                    ForEach(splitShares.prefix(3)) { share in
                        Text("\(share.percentText) \(share.split.name)")
                            .font(BP.Font.micro)
                            .foregroundStyle(palette.color(for: share.split))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var palette: SplitPalette { SplitPalette(vm.workouts) }
}

#Preview {
    WorkoutHistoryView()
        .environment(WorkoutViewModel())
}
