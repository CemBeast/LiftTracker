//
//  AvatarView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/6/26.
//

import SwiftUI

/// The avatar tab — the lifter's anatomy chart, lit by recovery.
///
/// Each muscle starts at the colour its sets earned that day (the calendar's
/// bands) and steps back toward grey over its recovery time. See
/// `Collection<Workout>.recovery(at:)` for the rule.
///
/// The clock for a session starts when it was started — sets carry no
/// timestamps — so a muscle hit at the end of a long session reads an hour or
/// two further along than it is. Against 24–84 hour recovery times that's
/// within the noise of the numbers themselves.
struct AvatarView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @State private var showingLegend = false

    var body: some View {
        NavigationStack {
            // Colours change on a whole-hour scale; a minute is plenty to keep
            // an open tab honest without redrawing for nothing.
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let recovery = vm.trainedSessions.recovery(at: context.date)

                // Header as a VStack sibling rather than a safeAreaInset, so the
                // chart gets exactly the space left under it and scales to fill —
                // the same reason WorkoutHistoryView does it.
                VStack(spacing: 0) {
                    BPHeader(title: "Avatar", subtitle: "Recovery") {
                        BPStamp(text: context.date.bpStamp)
                    }

                    VStack(spacing: BP.Space.md) {
                        MuscleMap(tint: recovery.mapValues(\.load.colour))
                        legendBox(recovery, now: context.date)
                    }
                    .padding(.horizontal, BP.Space.lg)
                    .padding(.vertical, BP.Space.md)
                }
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showingLegend) {
            RecoveryLegendSheet()
        }
    }

    /// The key, plus a one-line status. The whole box is the button — the
    /// corner marks are the app's "this card opens something" cue.
    private func legendBox(_ recovery: [MuscleGroup: MuscleRecovery], now: Date) -> some View {
        Button { showingLegend = true } label: {
            VStack(alignment: .leading, spacing: BP.Space.sm) {
                HStack {
                    Text("Legend").bpLabel()
                    Spacer(minLength: BP.Space.sm)
                    Text("Details ›").bpLabel(BP.Color.accent)
                }

                MuscleKey(items: MuscleLoad.allCases.reversed().map {
                    ($0.recoveryLabel, $0.colour)
                })

                Text(status(recovery, now: now))
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .bpPanel()
            .bpCornerMarks()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows sets per colour and time until each muscle recovers")
    }

    /// `4 recovering · longest 2d 22h`
    private func status(_ recovery: [MuscleGroup: MuscleRecovery], now: Date) -> String {
        guard let longest = recovery.values.map(\.recoveredAt).max() else {
            return "All muscles recovered"
        }
        return "\(recovery.count) recovering · longest \(longest.timeIntervalSince(now).daysHours)"
    }
}

/// The popup behind the legend box: what each colour means in sets, then every
/// muscle still recovering and how long until it's back to grey.
private struct RecoveryLegendSheet: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let recovery = vm.trainedSessions.recovery(at: context.date)

                ScrollView {
                    VStack(alignment: .leading, spacing: BP.Space.lg) {
                        bands
                        countdown(recovery, now: context.date)
                    }
                    .padding(.horizontal, BP.Space.lg)
                    .padding(.vertical, BP.Space.md)
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    BPHeader(title: "Legend",
                             subtitle: recovery.isEmpty ? "All recovered"
                                                        : "\(recovery.count) recovering") {
                        Button { dismiss() } label: {
                            Text("[X]")
                                .font(BP.Font.readout)
                                .foregroundStyle(BP.Color.textSecondary)
                                .padding(.leading, BP.Space.sm)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                    // Clears the drag indicator, which sits over the sheet's top edge.
                    .padding(.top, BP.Space.md)
                }
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(BP.Color.base)
    }

    // MARK: - Colour = sets

    private var bands: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Sets that day").bpLabel()

            VStack(spacing: 0) {
                ForEach(Array(MuscleLoad.allCases.reversed().enumerated()), id: \.element) { index, load in
                    if index > 0 { BPRule(faint: true) }
                    HStack(spacing: BP.Space.sm) {
                        MuscleKey(items: [(load.recoveryLabel, load.colour)])
                        Spacer(minLength: BP.Space.sm)
                        Text("\(load.range) sets")
                            .font(BP.Font.readout)
                            .foregroundStyle(BP.Color.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.vertical, BP.Space.sm)
                }
            }
            .bpPanel(padding: BP.Space.md)

            Text("A secondary muscle counts ½ set. Each colour steps down one band every third of that muscle's recovery time.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Time to full recovery

    @ViewBuilder
    private func countdown(_ recovery: [MuscleGroup: MuscleRecovery], now: Date) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack {
                Text("Full recovery in").bpLabel()
                Spacer(minLength: BP.Space.sm)
                Text("D · H").bpLabel(BP.Color.textTertiary)
            }

            if recovery.isEmpty {
                Text("Every muscle is back to baseline.")
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .bpPanel()
            } else {
                // Longest wait first — the muscle that's furthest from ready.
                let rows = recovery.sorted {
                    $0.value.recoveredAt != $1.value.recoveredAt
                        ? $0.value.recoveredAt > $1.value.recoveredAt
                        : $0.key.displayName < $1.key.displayName
                }

                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.key) { index, row in
                        if index > 0 { BPRule(faint: true) }
                        HStack(spacing: BP.Space.sm) {
                            Rectangle()
                                .fill(row.value.load.colour)
                                .frame(width: BP.Space.sm, height: BP.Space.sm)
                            Text(row.key.displayName)
                                .font(BP.Font.body)
                                .foregroundStyle(BP.Color.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Spacer(minLength: BP.Space.sm)
                            Text(row.value.recoveredAt.timeIntervalSince(now).daysHours)
                                .font(BP.Font.readout)
                                .foregroundStyle(BP.Color.textPrimary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, BP.Space.sm)
                        .accessibilityElement(children: .combine)
                    }
                }
                .bpPanel(padding: BP.Space.md)
            }
        }
    }
}

private extension MuscleLoad {

    /// The key's wording on the Avatar, where a colour means "how recently".
    var recoveryLabel: String {
        switch self {
        case .heavy:    "Just hit"
        case .moderate: "Recovering"
        case .light:    "Almost"
        }
    }
}

private extension TimeInterval {

    /// `2d 22h`, `0d 06h` — rounded up to the hour, so a muscle never reads
    /// "0d 00h" while it's still lit. Zero-padded hours keep the column aligned.
    var daysHours: String {
        let hours = Swift.max(0, Int((self / 3600).rounded(.up)))
        return String(format: "%dd %02dh", hours / 24, hours % 24)
    }
}

#Preview {
    AvatarView()
        .environment(WorkoutViewModel())
}
