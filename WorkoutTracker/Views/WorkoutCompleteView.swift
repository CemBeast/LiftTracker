//
//  WorkoutCompleteView.swift
//  WorkoutTracker
//

import SwiftUI

/// The pop-up after Finish: what the session came to, over a blurred Start
/// screen. The workout is already saved, so closing it loses nothing.
///
/// Only Close dismisses it. A stray tap on the way out of the last set
/// shouldn't throw it away before it's been read.
struct WorkoutCompleteView: View {

    let summary: WorkoutSummary

    @Environment(\.dismiss) private var dismiss

    /// The cover arrives with animations off; this drives the entrance, same
    /// as `bpConfirm`.
    @State private var presented = false
    /// The PR whose history is open on top of the pop-up.
    @State private var openRecord: Variant?

    var body: some View {
        ZStack {
            // Only the dimming: `Main` blurs the screen itself.
            BP.Color.base.opacity(BP.Backdrop.scrim)
                .ignoresSafeArea()

            panel
                .scaleEffect(presented ? 1 : 0.94)
                .padding(.horizontal, BP.Space.lg)
                .padding(.vertical, BP.Space.md)
        }
        .opacity(presented ? 1 : 0)
        .foregroundStyle(BP.Color.textPrimary)
        .tint(BP.Color.accent)
        .onAppear {
            withAnimation(.snappy(duration: 0.18)) { presented = true }
        }
        // Full screen, as the history is everywhere else; its `[<]` lands back
        // here with the next PR a tap away. A `.sheet` crowds the header
        // against its rounded top edge.
        .fullScreenCover(item: $openRecord) { lift in
            NavigationStack {
                ExerciseHistoryDestination(variantID: lift.id, title: lift.name,
                                           focus: summary.workout.id)
            }
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: BP.Space.md) {
            heading
            BPRule()

            // As tall as its content where that fits; where it doesn't (an SE,
            // large type) the middle scrolls and Close stays in reach.
            ViewThatFits(in: .vertical) {
                content
                ScrollView { content }
            }

            Button("Close") { dismiss() }
                .buttonStyle(.bpFilled)
        }
        .frame(maxWidth: 420)
        .bpPanel(padding: BP.Space.lg)
        // The panel fill is translucent; base underneath makes it solid.
        .background(BP.Color.base)
        .bpCornerMarks()
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: BP.Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                Text("Workout complete")
                    .bpLabel(BP.Color.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Spacer(minLength: 0)
                BPStamp(text: summary.workout.date.bpStamp)
            }

            Text(summary.title)
                .font(BP.Font.display)
                .textCase(.uppercase)
                .tracking(0.5)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
        }
    }

    private var content: some View {
        VStack(spacing: BP.Space.md) {
            if summary.hasLifts {
                HStack(alignment: .top, spacing: BP.Space.md) {
                    stat("Sets", summary.sets.formatted())
                    stat("Reps", summary.reps.formatted())
                    stat("Volume", summary.volume.abbreviatedVolume, unit: "lb")
                }
            }

            if let seconds = summary.cardioSeconds {
                stat("Cardio", WorkoutSet.cardioTime(seconds))
            }

            if summary.hasLifts {
                BPRule(faint: true)
                // Shorter than the calendar's, so an SE shows PRs unscrolled.
                HardSetsMap(sets: summary.setsByMuscle, mapHeight: 190)
            }

            if !summary.records.isEmpty {
                BPRule(faint: true)
                records
            }
        }
    }

    private func stat(_ label: String, _ value: String, unit: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.xs) {
            Text(label)
                .bpLabel()
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            HStack(alignment: .firstTextBaseline, spacing: BP.Space.xs) {
                Text(value)
                    .font(BP.Font.title)
                    .foregroundStyle(BP.Color.accent)
                if let unit {
                    Text(unit).bpLabel(BP.Color.textTertiary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: - PRs

    private var records: some View {
        VStack(alignment: .leading, spacing: BP.Space.xs) {
            HStack {
                Text("New PRs").bpLabel()
                Spacer(minLength: BP.Space.sm)
                Text("\(summary.records.count)").bpLabel(BP.Color.accent)
            }

            ForEach(summary.records) { lift in
                Button { openRecord = lift } label: {
                    HStack(spacing: BP.Space.sm) {
                        Text(lift.name)
                            .font(BP.Font.heading)
                            .textCase(.uppercase)
                            .foregroundStyle(BP.Color.textPrimary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                        Text("[↗]")
                            .font(BP.Font.readout)
                            .foregroundStyle(BP.Color.accent)
                    }
                    .padding(.vertical, BP.Space.sm)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(lift.name) history")
            }
        }
    }
}
