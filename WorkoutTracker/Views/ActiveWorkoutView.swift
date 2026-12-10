//
//  ActiveWorkoutView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// The logging screen — shown in the Workout tab while a session is in progress.
///
/// The exercise panels themselves are `WorkoutLog`, shared with a past
/// workout's edit mode. What's left here is what only a live session has: its
/// running header and the Discard/Finish bar.
struct ActiveWorkoutView: View {

    @Environment(WorkoutViewModel.self) private var vm

    @State private var confirmingCancel = false

    /// While typing, Discard/Finish would ride up on top of the keyboard and
    /// eat the rows you're trying to see — and neither is something you want
    /// mid-number. Hidden until the keyboard goes away.
    @State private var keyboardVisible = false

    var body: some View {
        NavigationStack {
            Group {
                if let workout = vm.activeWorkout {
                    WorkoutLog(workout: workout, edit: { vm.editActive($0) },
                               holdOpensHistory: true, suggestsTargets: true)
                        .safeAreaInset(edge: .top, spacing: 0) { header(for: workout) }
                        .safeAreaInset(edge: .bottom, spacing: 0) {
                            if !keyboardVisible { actions(for: workout) }
                        }
                        .trackingKeyboard($keyboardVisible)
                }
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
            .bpConfirm(
                "Discard this workout?",
                message: "Everything you've logged in this session will be lost.",
                confirm: "Discard",
                cancel: "Keep Logging",
                isPresented: $confirmingCancel
            ) {
                vm.cancelWorkout()
            }
        }
    }

    // MARK: - Header

    /// A template session is titled with the template ("Push A"); the split
    /// it logs as is on the Start card you tapped and in History.
    private func header(for workout: Workout) -> some View {
        BPHeader(title: workout.template?.name ?? workout.split.name,
                 subtitle: readout(for: workout)) {
            BPStamp(text: workout.date.bpStamp)
        }
    }

    /// "3 EXERCISES · 12 SETS · 8,430 LB" under the title — the running total,
    /// which is the number you actually care about mid-session.
    private func readout(for workout: Workout) -> String {
        let exercises = workout.entries.count
        let sets = workout.entries.reduce(0) { $0 + $1.sets.count }
        var parts = ["\(exercises) EX", "\(sets) SETS"]
        // Live, from what's logged: add a lift and it reads OFF TEMPLATE the
        // moment it has a set; remove it again and it's back ON. Words rather
        // than a colour, so the state is never carried by hue alone.
        if workout.template != nil {
            parts.insert(workout.followsTemplate ? "ON TEMPLATE" : "OFF TEMPLATE", at: 0)
        }
        if workout.entries.volume > 0 {
            parts.append("\(workout.entries.volume.formatted(.number.precision(.fractionLength(0)))) LB")
        } else if let time = workout.entries.cardioOnlyTime {
            parts.append(time)
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Actions

    private func actions(for workout: Workout) -> some View {
        WorkoutActionBar {
            Button("Discard") { confirmingCancel = true }
                .buttonStyle(.bpDestructive)

            Button("Finish") { vm.finishWorkout() }
                .buttonStyle(.bpFilled)
                .disabled(!workout.hasLoggedSets)
                .opacity(workout.hasLoggedSets ? 1 : 0.35)
        }
    }
}
