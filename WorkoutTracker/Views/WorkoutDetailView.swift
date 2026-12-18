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

    /// Bumped each time a locked `[EDIT]` is tapped; non-nil shows the notice.
    /// A fresh id per tap restarts the auto-hide timer in `.task(id:)`, so
    /// tapping again keeps the notice up instead of racing an old timer.
    @State private var lockNoticeTap: UUID?

    /// "Save as Template" — opens the template editor drafted from this day.
    @State private var savingTemplate = false

    /// No editing history while a session is being logged. Two workouts open
    /// for editing at once is the kind of thing that ends with a set typed
    /// into the wrong one.
    private var isLocked: Bool { vm.activeWorkout != nil }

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
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                header
                // Also shown for the whole edit when a session starts while a
                // draft is already open (from the Workout tab): the draft
                // can still be cancelled, but not saved, until it ends.
                if lockNoticeTap != nil || (draft != nil && isLocked) {
                    lockNotice
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
        .task(id: lockNoticeTap) {
            guard lockNoticeTap != nil else { return }
            try? await Task.sleep(for: .seconds(3))
            // A cancelled sleep (another tap, or leaving) mustn't hide the
            // notice the newer tap just put up.
            guard !Task.isCancelled else { return }
            withAnimation(.snappy(duration: 0.2)) { lockNoticeTap = nil }
        }
        .trackingKeyboard($keyboardVisible)
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
        .bpSwipeBackGuard(isActive: hasUnsavedChanges) { confirmingLeave = true }
        .sheet(isPresented: $savingTemplate) {
            TemplateEditorView(draft: .init(workout: saved))
        }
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

        return BPHeader(title: shown.template?.name ?? shown.split.name,
                        subtitle: subtitle(for: shown),
                        onBack: leave) {
            HStack(spacing: BP.Space.md) {
                if draft == nil {
                    // Greyed but still tappable while locked — `.disabled`
                    // would swallow the tap, and the tap is what explains why.
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            if isLocked {
                                lockNoticeTap = UUID()
                            } else {
                                draft = saved
                            }
                        }
                    } label: {
                        Text("[EDIT]")
                            .font(BP.Font.readout)
                            .foregroundStyle(isLocked ? BP.Color.textTertiary
                                                      : BP.Color.textSecondary)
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
        var parts = ["\(workout.entries.count) ex", workout.entries.liftSetsText].compactMap { $0 }
        if workout.entries.volume > 0 {
            parts.append("\(workout.entries.volume.formatted(.number.precision(.fractionLength(0)))) lb")
        }
        if let time = workout.entries.cardioTime {
            parts.append(time)
        }
        // Same words as the live header: whether this day still counts as a
        // session of its template, from what it logged.
        if workout.template != nil {
            parts.insert(workout.followsTemplate ? "On template" : "Off template", at: 0)
        }
        if draft != nil { parts.insert("Editing", at: 0) }
        return parts.joined(separator: " · ")
    }

    /// "Cannot edit while in an active session", pinned under the header.
    private var lockNotice: some View {
        HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
            Image(systemName: "lock")
                .font(BP.Font.label)
                .foregroundStyle(BP.Color.accent)

            VStack(alignment: .leading, spacing: BP.Space.xs) {
                Text("Cannot edit while in an active session")
                    .bpLabel(BP.Color.textPrimary)
                Text("Finish or discard your current workout first.")
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textTertiary)
            }
            .lineLimit(2)
            .minimumScaleFactor(0.8)

            Spacer(minLength: 0)
        }
        .bpPanel()
        .bpCornerMarks()
        .padding(.horizontal, BP.Space.lg)
        .padding(.vertical, BP.Space.sm)
        .background(BP.Color.base.opacity(0.97))
    }

    // MARK: - Editing

    /// Where `WorkoutLog` sends each change: into the draft, never to disk.
    private func editDraft(_ change: (inout Workout) -> Void) {
        guard var edited = draft else { return }
        change(&edited)
        draft = edited
    }

    private func canSave(_ draft: Workout) -> Bool {
        draft.hasLoggedSets && !isLocked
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
            // Locked too if a session was started mid-edit.
            .disabled(!canSave(draft))
            .opacity(canSave(draft) ? 1 : 0.35)
        }
    }

    // MARK: - Reading back

    private var readBack: some View {
        ScrollView {
            LazyVStack(spacing: BP.Space.md) {
                ForEach(saved.entries) { entry in
                    panel(for: entry)
                }

                // Last, under the exercises it would copy: the day's lifts,
                // set counts and rep ranges become a template to repeat.
                Button("Save as Template") { savingTemplate = true }
                    .buttonStyle(.bp)
                    .padding(.top, BP.Space.xs)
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
                },
                isDeload: entry.isDeload
            ) {
                // Read-back only: this panel isn't used while editing, so the
                // link never points at a draft that hasn't been saved yet.
                if !entry.sets.isEmpty {
                    ExerciseHistoryLink(variantID: entry.exercise.id,
                                        title: entry.exercise.name,
                                        workoutID: saved.id)
                }
            }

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
