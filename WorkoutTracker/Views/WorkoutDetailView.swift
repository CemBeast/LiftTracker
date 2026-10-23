//
//  WorkoutDetailView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/5/26.
//

import SwiftUI

/// A finished workout, read back exercise by exercise — and, behind `[EDIT]`,
/// editable exactly as if you were logging it.
///
/// Uses the same `ExerciseHeader` as the active workout on purpose: an exercise
/// and its sets look and behave the same whether you're logging it or reviewing
/// it, so tapping the name folds it open or shut in both places.
struct WorkoutDetailView: View {

    /// The copy the Recent list handed over. Only the id is trusted after a
    /// Save — see `saved`.
    let workout: Workout

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    /// Starts fully collapsed — the point of this screen is to scan the day's
    /// exercises first, then open the one you care about. The active workout
    /// tracks the inverse (collapsed ids) because there a new exercise should
    /// arrive open.
    @State private var expanded: Set<UUID> = []

    /// The edit in progress: a private copy of the workout, or `nil` while
    /// just reading.
    ///
    /// Held in this view's state rather than the view model so leaving without
    /// saving is just the screen going away — the draft dies with it, and
    /// nothing reached disk. Switching tabs doesn't count as leaving: the
    /// TabView keeps this screen alive, draft included.
    @State private var draft: Workout?

    /// Hides Cancel/Save while typing, same as Discard/Finish on the log.
    @State private var keyboardVisible = false

    /// Set when `[<]` or a swipe-back is tried with unsaved changes.
    @State private var confirmingLeave = false

    /// The stored version, looked up live. The list handed us a snapshot, and
    /// after a Save that snapshot would show the pre-edit workout.
    private var saved: Workout {
        vm.workouts.first { $0.id == workout.id } ?? workout
    }

    /// Only a draft that actually differs asks before leaving — tapping
    /// `[EDIT]` and backing straight out shouldn't nag.
    private var hasUnsavedChanges: Bool {
        draft.map { $0 != saved } ?? false
    }

    /// `[<]` and the edge swipe both come through here.
    private func leave() {
        if hasUnsavedChanges {
            confirmingLeave = true
        } else {
            dismiss()
        }
    }

    var body: some View {
        Group {
            if let draft {
                WorkoutLog(workout: draft, edit: editDraft)
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        if !keyboardVisible { editActions(for: draft) }
                    }
            } else {
                readBack
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .trackingKeyboard($keyboardVisible)
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
        .bpSwipeBackGuard(isActive: hasUnsavedChanges) { confirmingLeave = true }
        .bpConfirm(
            "Discard your changes?",
            message: "Your edits to this workout haven't been saved.",
            confirm: "Discard",
            cancel: "Keep Editing",
            isPresented: $confirmingLeave
        ) {
            dismiss()
        }
    }

    // MARK: - Header

    private var header: some View {
        let shown = draft ?? saved

        return BPHeader(title: shown.split.name,
                        subtitle: subtitle(for: shown),
                        onBack: leave) {
            HStack(spacing: BP.Space.md) {
                if draft == nil {
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { draft = saved }
                    } label: {
                        Text("[EDIT]")
                            .font(BP.Font.readout)
                            .foregroundStyle(BP.Color.textSecondary)
                            .lineLimit(1)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }

                BPStamp(text: shown.date.bpStamp)
            }
        }
    }

    /// Prefixed with "editing" while a draft is open, so the mode is named on
    /// screen and not only implied by the bar at the bottom.
    private func subtitle(for workout: Workout) -> String {
        var parts = ["\(workout.entries.count) ex", "\(workout.entries.setCount) sets"]
        if workout.entries.volume > 0 {
            parts.append("\(workout.entries.volume.formatted(.number.precision(.fractionLength(0)))) lb")
        }
        if draft != nil { parts.insert("Editing", at: 0) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Editing

    /// Where `WorkoutLog` sends each change: into the draft, never to disk.
    private func editDraft(_ change: (inout Workout) -> Void) {
        guard var edited = draft else { return }
        change(&edited)
        draft = edited
    }

    private func editActions(for draft: Workout) -> some View {
        WorkoutActionBar {
            Button("Cancel") {
                withAnimation(.snappy(duration: 0.2)) { self.draft = nil }
            }
            .buttonStyle(.bp)

            Button("Save") {
                vm.saveEdits(to: draft)
                withAnimation(.snappy(duration: 0.2)) { self.draft = nil }
            }
            .buttonStyle(.bpFilled)
            // Same rule as Finish: an empty workout isn't something to save.
            // To get rid of a session, delete it from the Recent list.
            .disabled(!draft.hasLoggedSets)
            .opacity(draft.hasLoggedSets ? 1 : 0.35)
        }
    }

    // MARK: - Reading back

    private var readBack: some View {
        ScrollView {
            LazyVStack(spacing: BP.Space.md) {
                ForEach(saved.entries) { entry in
                    panel(for: entry)
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
    }

    private func panel(for entry: ExerciseEntry) -> some View {
        let isExpanded = expanded.contains(entry.id)

        return VStack(alignment: .leading, spacing: BP.Space.sm) {
            ExerciseHeader(
                name: entry.exercise.name,
                // Unlike the logging screen, the summary stays visible while
                // collapsed — here it's the whole point of the row.
                detail: entry.sets.summaryLine,
                isExpanded: isExpanded,
                toggle: {
                    withAnimation(.snappy(duration: 0.2)) {
                        if isExpanded {
                            expanded.remove(entry.id)
                        } else {
                            expanded.insert(entry.id)
                        }
                    }
                }
            )

            if isExpanded {
                BPRule(faint: true)

                ForEach(Array(entry.sets.enumerated()), id: \.element.id) { index, set in
                    SetReadout(number: index + 1, set: set)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
        .bpCornerMarks(isExpanded ? BP.Color.accent : BP.Color.accent.opacity(0.4))
    }
}
