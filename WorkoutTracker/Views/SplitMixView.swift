//
//  SplitMixView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/5/26.
//

import SwiftUI

/// Pushed from the "Split Mix" tile: what your training is made of, by split
/// by muscle, or by muscle within one split, over one shared time range.
///
/// The hero used to be a donut in shades of the accent. Both halves of that
/// were wrong — see `SplitScaleBar` for the chart, `BP.Color.traces` for the
/// colour — and it's a scale bar in trace hues now.
struct SplitMixView: View {

    private enum Tab: CaseIterable {
        case splits
        case muscles
        case bySplit

        var title: String {
            switch self {
            case .splits:  "Splits"
            case .muscles: "Muscles"
            case .bySplit: "By Split"
            }
        }
    }

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var tab: Tab = .splits
    /// Shared by every tab, so switching always compares the same stretch.
    /// Opens on all time to agree with the History tile.
    @State private var range: MixRange = .allTime
    /// The By Split tab's choice; nil until you pick, meaning the built-in
    /// you've trained most.
    @State private var pickedSplitID: Split.ID?

    var body: some View {
        // Folded once here and handed down rather than recomputed per row.
        let sessions = vm.workouts.within(range)

        return ScrollView {
            VStack(spacing: BP.Space.lg) {
                if vm.workouts.isEmpty {
                    BPEmptyState(title: "No Data Yet",
                                 message: "Finish a workout and its split shows up here.")
                } else {
                    BPSegmented(options: Tab.allCases.map { ($0, $0.title) }, selection: $tab)
                    BPWheelField(label: "Range",
                                 options: MixRange.options.map { ($0, $0.title) },
                                 selection: $range)

                    switch tab {
                    case .splits:  splits(sessions.splitShares, total: sessions.count)
                    case .muscles: muscles(sessions.muscleShares)
                    case .bySplit: bySplit(sessions)
                    }
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.lg)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Split Mix",
                     subtitle: "\(sessions.count) \(sessions.count == 1 ? "session" : "sessions") · \(range.title)",
                     onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Splits

    @ViewBuilder
    private func splits(_ shares: [SplitShare], total: Int) -> some View {
        if shares.isEmpty {
            nothingInRange("No sessions in this range.")
        } else {
            chart(shares, total: total)
            breakdown(shares)
        }
    }

    private func chart(_ shares: [SplitShare], total: Int) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack {
                Text("Sessions").bpLabel()
                Spacer(minLength: BP.Space.sm)
                Text("\(total) total")
                    .bpLabel(BP.Color.textTertiary)
            }

            SplitScaleBar(shares: shares, palette: palette, height: 34)
            SplitScaleRule()
        }
        .bpPanel()
    }

    private func breakdown(_ shares: [SplitShare]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(shares.enumerated()), id: \.element.id) { index, share in
                if index > 0 { BPRule(faint: true) }
                row(for: share)
            }
        }
        .bpPanel(padding: 0)
    }

    private func row(for share: SplitShare) -> some View {
        HStack(spacing: BP.Space.md) {
            // The swatch carries the token as well as the colour, so this row
            // is the legend for both the bar above and the calendar's cells.
            SplitSwatch(split: share.split, palette: palette)

            Text(share.split.name)
                .font(BP.Font.body)
                .textCase(.uppercase)
                .foregroundStyle(BP.Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer(minLength: BP.Space.sm)

            Text("\(share.count) \(share.count == 1 ? "session" : "sessions")")
                .bpLabel(BP.Color.textTertiary)
                .lineLimit(1)

            Text(share.percentText)
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.textPrimary)
                .frame(width: 48, alignment: .trailing)
        }
        .padding(.horizontal, BP.Space.md)
        .padding(.vertical, BP.Space.sm + 2)
    }

    // MARK: - Muscles

    @ViewBuilder
    private func muscles(_ shares: [MuscleShare]) -> some View {
        if shares.isEmpty {
            nothingInRange("No lifting in this range.")
        } else {
            muscleRows(shares).bpPanel(padding: 0)
        }
    }

    /// `firstPlace` lets a second list carry on the numbering of the first.
    private func muscleRows(_ shares: [MuscleShare], firstPlace: Int = 1) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(shares.enumerated()), id: \.element.id) { index, share in
                if index > 0 { BPRule(faint: true) }
                RankedBarRow(place: firstPlace + index,
                             name: share.muscle.displayName,
                             value: "\(share.sets.setCountText) \(share.sets == 1 || share.sets == 0.5 ? "set" : "sets")",
                             share: share.fraction,
                             barFraction: share.barFraction)
            }
        }
    }

    // MARK: - By split

    /// Built-ins only: they mean the same thing on every phone and can't be
    /// deleted. Each with your edited muscles, or as shipped if it's hidden.
    private var builtIns: [Split] {
        Split.builtIns.map { builtIn in vm.splits.first { $0 == builtIn } ?? builtIn }
    }

    @ViewBuilder
    private func bySplit(_ sessions: [Workout]) -> some View {
        // The default reads the whole history, so spinning the range never
        // switches split under you.
        let shownID = pickedSplitID ?? vm.workouts.mostTrainedBuiltIn.id

        BPFlow(spacing: BP.Space.sm) {
            ForEach(builtIns) { split in
                BPChip(label: split.name, isActive: split.id == shownID) {
                    pickedSplitID = split.id
                }
            }
        }

        if let split = builtIns.first(where: { $0.id == shownID }) {
            let mix = sessions.muscleMix(for: split)

            if mix.own.isEmpty && mix.alsoHit.isEmpty {
                nothingInRange("No \(split.name) lifting in this range.")
            } else {
                VStack(spacing: 0) {
                    sectionHeading(split.name,
                                   detail: "\(mix.sessions) \(mix.sessions == 1 ? "session" : "sessions")")
                    muscleRows(mix.own)

                    if !mix.alsoHit.isEmpty {
                        BPRule()
                        sectionHeading("Also hit")
                        muscleRows(mix.alsoHit, firstPlace: mix.own.count + 1)
                    }
                }
                .bpPanel(padding: 0)
            }
        }
    }

    private func sectionHeading(_ title: String, detail: String? = nil) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: BP.Space.sm) {
                Text(title).bpLabel()
                Spacer(minLength: BP.Space.sm)
                if let detail { Text(detail).bpLabel(BP.Color.textTertiary) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(BP.Space.md)

            BPRule(faint: true)
        }
    }

    // MARK: - Shared

    private func nothingInRange(_ message: String) -> some View {
        BPEmptyState(title: "Nothing Here", message: message)
    }

    /// From the whole history, never the range: a custom split's colour comes
    /// from its seniority, so a filtered palette would recolour it.
    private var palette: SplitPalette { SplitPalette(vm.workouts) }
}
