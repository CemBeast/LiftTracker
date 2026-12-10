//
//  WorkoutLog.swift
//  WorkoutTracker
//

import SwiftUI

/// The editable body of a workout: one panel per exercise with its sets, then
/// `+ Add Exercise`. Shared by the active session and a past workout's edit
/// mode, so editing an old workout is literally the logging screen.
///
/// It never mutates anything itself. Every change goes out through `edit` as a
/// closure over the workout, and the owner decides where it lands:
/// `ActiveWorkoutView` sends it to the view model, which autosaves;
/// `WorkoutDetailView` applies it to a draft that only Save commits.
struct WorkoutLog: View {

    let workout: Workout
    let edit: ((inout Workout) -> Void) -> Void
    /// Whether holding an exercise's name jumps to that variant's history.
    /// On for the live session only: from a past workout's edit mode it
    /// would push away from an unsaved draft.
    var holdOpensHistory = false
    /// Whether a template session's empty rows show suggested targets as
    /// their prompts. Live session only: in a past workout's edit mode the
    /// "last time" they'd build on could be that very workout.
    var suggestsTargets = false

    @Environment(WorkoutViewModel.self) private var vm
    /// Re-tapping the Workout tab — see `EnvironmentValues.tabReselects`.
    @Environment(\.tabReselects) private var popToRoot

    @State private var showingPicker = false

    /// Entries the user has folded shut. Collapsed rather than expanded so a
    /// freshly added exercise is open by default without extra bookkeeping.
    @State private var collapsed: Set<UUID> = []

    /// Entries whose belt-weight column has been opened with `[+WT]`.
    ///
    /// Held here rather than in `SetRow` so the column is a property of the
    /// exercise: tap it once on dips and every set in that panel gets the
    /// field, which is what keeps the reps in a single column.
    @State private var showingWeight: Set<UUID> = []

    /// Entries whose belt-weight column you shut while their *target* still
    /// carried a load. A target with `+30` opens the column on its own (or
    /// the prompt would read "8 reps" for a +30 × 8 set); this is what lets
    /// `[−WT]` close it anyway.
    @State private var hidingTargetWeight: Set<UUID> = []

    /// The entry whose variant is being swapped, if any.
    @State private var changingVariant: ExerciseEntry?

    /// The variant whose history a long-press pushed, if any.
    @State private var history: HistoryTarget?

    private struct HistoryTarget: Hashable {
        let variantID: String
        let title: String
    }

    /// Only ever moved by re-tapping the tab; scrolling by hand doesn't need it.
    @State private var scroll = ScrollPosition(edge: .top)

    var body: some View {
        ScrollView {
            // Eager, not lazy: when the keyboard opens the viewport shrinks,
            // and a LazyVStack would release the row holding the focused
            // field mid-scroll — dropping focus and the keyboard with it.
            // A session is a dozen panels at most, so laziness buys nothing.
            VStack(spacing: BP.Space.md) {
                ForEach(workout.entries) { entry in
                    panel(for: entry)
                }

                Button("+ Add Exercise") { showingPicker = true }
                    .buttonStyle(.bp)
                    .padding(.top, BP.Space.xs)
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
        .scrollPosition($scroll)
        .sheet(isPresented: $showingPicker) {
            ExercisePickerView(
                split: workout.split,
                addedMovements: Set(workout.entries.map(\.exercise.movementID)),
                addedVariants: Set(workout.entries.map(\.exercise.id))
            ) { exercise in
                edit { $0.addExercise(exercise) }
            }
        }
        .sheet(item: $changingVariant) { entry in
            variantSwap(for: entry)
        }
        .navigationDestination(item: $history) { target in
            ExerciseHistoryDestination(variantID: target.variantID, title: target.title)
        }
        // Re-tapping the tab: first tap backs out of the lift's history
        // (anything opened from it goes too, being pushed on top of it), the
        // next one scrolls back to the first exercise.
        .onChange(of: popToRoot) {
            if history != nil {
                history = nil
            } else {
                withAnimation(.snappy) { scroll.scrollTo(edge: .top) }
            }
        }
    }

    /// A hold on a lift you've never logged before does nothing: there'd be
    /// an empty screen on the other side, and no tick either, so the lack of
    /// history is itself the answer.
    private func openHistory(for entry: ExerciseEntry) {
        guard vm.workouts.loggedVariant(id: entry.exercise.id) != nil else { return }
        // Fired directly, in the gesture's own callback. A
        // `.sensoryFeedback(trigger: history)` here never fired on device —
        // likely because its trigger flips in the same update that pushes
        // this screen away.
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        history = HistoryTarget(variantID: entry.exercise.id, title: entry.exercise.name)
    }

    // MARK: - Changing which variant an entry logs

    /// The configurator again, opened on what this entry is already logging.
    ///
    /// `alreadyAdded` deliberately excludes this entry's own variant, or the
    /// screen would open with its button greyed out saying you'd already added
    /// the thing you're looking at.
    @ViewBuilder
    private func variantSwap(for entry: ExerciseEntry) -> some View {
        if let movement = MovementCatalog.movement(id: entry.exercise.movementID) {
            NavigationStack {
                VariantConfiguratorView(
                    movement: movement,
                    alreadyAdded: Set(workout.entries
                        .filter { $0.id != entry.id }
                        .map(\.exercise.id)),
                    initial: entry.exercise.asRequest,
                    actionTitle: "Change Exercise",
                    // Only warn when there's something to lose.
                    currentLoading: entry.sets.isEmpty ? nil : entry.exercise.loading
                ) { variant in
                    edit { $0.changeVariant(ofEntry: entry.id, to: variant) }
                    changingVariant = nil
                }
            }
            .presentationBackground(BP.Color.base)
        }
    }

    /// Only offered when there's a decision behind it — a movement we still
    /// recognise, with more than one variant. A legacy entry whose id predates
    /// the catalog has no movement to configure.
    private func swappableMovement(for entry: ExerciseEntry) -> Movement? {
        guard let movement = MovementCatalog.movement(id: entry.exercise.movementID),
              movement.variantCount > 1
        else { return nil }
        return movement
    }

    // MARK: - Panel

    /// One exercise: header, then its sets when expanded.
    private func panel(for entry: ExerciseEntry) -> some View {
        let isExpanded = !collapsed.contains(entry.id)

        return VStack(alignment: .leading, spacing: BP.Space.sm) {

            ExerciseHeader(
                name: entry.exercise.name,
                // Collapsed shows the name alone; the "last time" hint is only
                // useful when you're about to log against it.
                detail: isExpanded ? lastPerformanceSummary(for: entry.exercise) : nil,
                isExpanded: isExpanded,
                toggle: { toggle(entry.id, isExpanded: isExpanded) },
                onLongPress: holdOpensHistory ? { openHistory(for: entry) } : nil,
                isDeload: entry.isDeload
            ) {
                HStack(spacing: 0) {
                    // Added weight is a property of the exercise, not of one
                    // set, so its switch lives here with the other per-exercise
                    // controls rather than on every row — which also keeps the
                    // rows narrow enough for "REPS" to fit on an SE.
                    // Only while the panel is open: collapsed, the column it
                    // switches isn't on screen, and clearing a belt weight you
                    // can't see is exactly the silent edit this is meant to
                    // replace.
                    if isExpanded, entry.exercise.loading.takesAddedWeight {
                        let isOpen = showsWeightColumn(for: entry)
                        Button {
                            toggleWeightColumn(for: entry, isOpen: isOpen)
                        } label: {
                            Text(isOpen ? "[\u{2212}WT]" : "[+WT]")
                                .bpLabel(isOpen ? BP.Color.accent.opacity(0.8)
                                                : BP.Color.textTertiary)
                                .lineLimit(1)
                                .fixedSize()
                                .frame(height: 28)
                                .padding(.horizontal, BP.Space.xs)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }

                    // Swap which version you're logging without losing the sets
                    // — the bar was taken, so this becomes a dumbbell press.
                    if swappableMovement(for: entry) != nil {
                        Button {
                            changingVariant = entry
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 12))
                                .foregroundStyle(BP.Color.accent.opacity(0.8))
                                .frame(width: 28, height: 28)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        edit { $0.removeEntry(entry.id) }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .foregroundStyle(BP.Color.danger.opacity(0.8))
                            .frame(width: 28, height: 28)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }

            if isExpanded {
                BPRule(faint: true)

                let showsWeight = showsWeightColumn(for: entry)
                let targets = targets(for: entry)

                ForEach(Array(entry.sets.enumerated()), id: \.element.id) { index, set in
                    SetRow(number: index + 1, set: set, showsAdded: showsWeight,
                           showsDistance: CardioCatalog.tracksDistance.contains(entry.exercise.movementID),
                           dials: CardioCatalog.dials(for: entry.exercise),
                           // Rows past the template's count aim like its last.
                           target: targets.map { $0[min(index, $0.count - 1)] },
                           update: { kind in
                               edit { $0.updateSet(set.id, inEntry: entry.id, to: kind) }
                           },
                           delete: {
                               edit { $0.deleteSet(set.id, fromEntry: entry.id) }
                           })
                }

                Button("+ Set") { addSet(to: entry) }
                    .buttonStyle(.bp)

                if !entry.sets.isEmpty {
                    footer(for: entry)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
        .bpCornerMarks(isExpanded ? BP.Color.accent : BP.Color.accent.opacity(0.4))
    }

    /// Per-exercise totals along the bottom of its panel, with the deload
    /// switch on the right.
    ///
    /// The totals moved left to make room: the header row is already full on
    /// an SE (collapse, name, `[+WT]`, swap, delete), and the footer is the one
    /// line with space to spare.
    private func footer(for entry: ExerciseEntry) -> some View {
        HStack(spacing: BP.Space.md) {
            Text("Sets \(String(format: "%02d", entry.sets.count))").bpLabel(BP.Color.textTertiary)
            if entry.exercise.loading == .cardio {
                Text(entry.sets.cardioTotal)
                    .bpLabel(BP.Color.textTertiary)
            } else if [entry].volume > 0 {
                Text("Vol \([entry].volume.formatted(.number.precision(.fractionLength(0)))) lb")
                    .bpLabel(BP.Color.textTertiary)
            }
            Spacer(minLength: 0)
            // Cardio has no records or progress line for a deload to protect.
            if entry.exercise.loading != .cardio {
                deloadToggle(for: entry)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    /// `[ ] DELOAD` / `[×] DELOAD` — bracketed like `[+WT]`, accent while on.
    private func deloadToggle(for entry: ExerciseEntry) -> some View {
        Button {
            edit { $0.setDeload(!entry.isDeload, forEntry: entry.id) }
        } label: {
            Text(entry.isDeload ? "[×] Deload" : "[ ] Deload")
                .bpLabel(entry.isDeload ? BP.Color.accent : BP.Color.textTertiary)
                .fixedSize()
                .frame(height: 28)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Deload")
        .accessibilityValue(entry.isDeload ? "On" : "Off")
    }

    /// Open once you've asked for it, and open on its own the moment any set
    /// carries a load — so an entry prefilled from last time's +45 comes back
    /// already showing the field rather than hiding the number it just copied.
    private func showsWeightColumn(for entry: ExerciseEntry) -> Bool {
        showingWeight.contains(entry.id)
            || entry.sets.contains { $0.kind.added != 0 }
            || (!hidingTargetWeight.contains(entry.id)
                && (targets(for: entry) ?? []).contains { $0.added != 0 })
    }

    /// `[+WT]` / `[−WT]`. Closing clears the belt weight off every set in the
    /// entry, which is also what makes closing *stick*: the column reopens
    /// itself for any set still carrying a load, so hiding alone would snap
    /// straight back open — and that prefilled `+45` is exactly the case you're
    /// trying to get rid of when you tap it.
    ///
    /// `isOpen` is passed in rather than recomputed because the button's label
    /// is drawn from the same value; deriving it twice could disagree.
    private func toggleWeightColumn(for entry: ExerciseEntry, isOpen: Bool) {
        withAnimation(.snappy(duration: 0.2)) {
            if isOpen {
                showingWeight.remove(entry.id)
                hidingTargetWeight.insert(entry.id)
                edit { $0.clearAddedWeight(inEntry: entry.id) }
            } else {
                showingWeight.insert(entry.id)
                hidingTargetWeight.remove(entry.id)
            }
        }
    }

    private func toggle(_ id: UUID, isExpanded: Bool) {
        withAnimation(.snappy(duration: 0.2)) {
            if isExpanded {
                collapsed.insert(id)
            } else {
                collapsed.remove(id)
            }
        }
    }

    /// Prefill, in order of preference:
    ///  1. the previous set in this workout — never overwrite what you just typed
    ///  2. the opening set from the last time you trained this exercise
    ///  3. zeros
    private func addSet(to entry: ExerciseEntry) {
        let kind: SetKind
        if let previousInSession = entry.sets.last {
            kind = previousInSession.kind
        } else if let openingSet = vm.lastPerformance(of: entry.exercise,
                                                      before: workout.date)?.first {
            kind = openingSet.kind
        } else {
            kind = .blank(entry.exercise.loading)
        }
        edit { $0.addSet(kind, toEntry: entry.id) }
    }

    /// What each row of a template lift should aim for — see `Targets.swift`.
    ///
    /// Looked up on the template itself (the stamp only carries ids, not
    /// ranges), so a deleted template simply stops suggesting. None on a
    /// deload: the point of the day is to come in under your numbers, and
    /// prompting last week's weight plus 5 says the opposite.
    private func targets(for entry: ExerciseEntry) -> [SetKind]? {
        guard suggestsTargets, !entry.isDeload,
              let stamp = workout.template,
              let line = vm.templates.first(where: { $0.id == stamp.id })?
                  .exercises.first(where: { $0.exercise.id == entry.exercise.id })
        else { return nil }
        return line.suggestedSets(templateID: stamp.id, history: vm.workouts)
    }

    /// "Last: 135 lb × 8 · 135 lb × 8" under the exercise name — measured
    /// from this workout's date, so an old session shows the one before it.
    private func lastPerformanceSummary(for exercise: Variant) -> String? {
        guard let sets = vm.lastPerformance(of: exercise, before: workout.date) else { return nil }
        return "Last: " + sets.map(\.summary).joined(separator: " · ")
    }
}

/// The pinned bar along the bottom of a workout being edited — Discard/Finish
/// while logging, Cancel/Save when editing a past one. Shared so the two read
/// as the same control in two moods.
struct WorkoutActionBar<Content: View>: View {

    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: BP.Space.md) {
            content
        }
        .padding(.horizontal, BP.Space.lg)
        .padding(.vertical, BP.Space.md)
        .background(alignment: .top) { BPRule() }
        .background(BP.Color.base.opacity(0.97))
    }
}
