//
//  ActiveWorkoutView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// The logging screen — shown in the Workout tab while a session is in progress.
struct ActiveWorkoutView: View {

    @Environment(WorkoutViewModel.self) private var vm

    @State private var showingPicker = false
    @State private var confirmingCancel = false

    /// Entries the user has folded shut. Collapsed rather than expanded so a
    /// freshly added exercise is open by default without extra bookkeeping.
    @State private var collapsed: Set<UUID> = []

    /// Entries whose belt-weight column has been opened with `[+WT]`.
    ///
    /// Held here rather than in `SetRow` so the column is a property of the
    /// exercise: tap it once on dips and every set in that panel gets the
    /// field, which is what keeps the reps in a single column.
    @State private var showingWeight: Set<UUID> = []

    /// The entry whose variant is being swapped, if any.
    @State private var changingVariant: ExerciseEntry?

    /// While typing, Discard/Finish would ride up on top of the keyboard and
    /// eat the rows you're trying to see — and neither is something you want
    /// mid-number. Hidden until the keyboard goes away.
    @State private var keyboardVisible = false

    var body: some View {
        NavigationStack {
            Group {
                if let workout = vm.activeWorkout {
                    log(for: workout)
                        .safeAreaInset(edge: .top, spacing: 0) { header(for: workout) }
                        .safeAreaInset(edge: .bottom, spacing: 0) {
                            if !keyboardVisible { actions }
                        }
                        .trackingKeyboard($keyboardVisible)
                        .sheet(isPresented: $showingPicker) {
                            ExercisePickerView(
                                split: workout.split,
                                addedMovements: Set(workout.entries.map(\.exercise.movementID)),
                                addedVariants: Set(workout.entries.map(\.exercise.id))
                            ) { exercise in
                                vm.addExercise(exercise)
                            }
                        }
                        .sheet(item: $changingVariant) { entry in
                            variantSwap(for: entry, in: workout)
                        }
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

    // MARK: - Changing which variant an entry logs

    /// The configurator again, opened on what this entry is already logging.
    ///
    /// `alreadyAdded` deliberately excludes this entry's own variant, or the
    /// screen would open with its button greyed out saying you'd already added
    /// the thing you're looking at.
    @ViewBuilder
    private func variantSwap(for entry: ExerciseEntry, in workout: Workout) -> some View {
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
                    vm.changeVariant(ofEntry: entry.id, to: variant)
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

    // MARK: - Header

    private func header(for workout: Workout) -> some View {
        BPHeader(title: workout.split.name, subtitle: readout(for: workout)) {
            BPStamp(text: workout.date.bpStamp)
        }
    }

    /// "3 EXERCISES · 12 SETS · 8,430 LB" under the title — the running total,
    /// which is the number you actually care about mid-session.
    private func readout(for workout: Workout) -> String {
        let exercises = workout.entries.count
        let sets = workout.entries.reduce(0) { $0 + $1.sets.count }
        var parts = ["\(exercises) EX", "\(sets) SETS"]
        if workout.entries.volume > 0 {
            parts.append("\(workout.entries.volume.formatted(.number.precision(.fractionLength(0)))) LB")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Log

    private func log(for workout: Workout) -> some View {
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
    }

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
                toggle: { toggle(entry.id, isExpanded: isExpanded) }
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
                    if isExpanded, entry.exercise.loading != .external {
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
                        vm.removeEntry(entry.id)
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

                ForEach(Array(entry.sets.enumerated()), id: \.element.id) { index, set in
                    SetRow(number: index + 1, set: set, entryID: entry.id,
                           showsAdded: showsWeight)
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

    /// Per-exercise totals along the bottom of its panel.
    private func footer(for entry: ExerciseEntry) -> some View {
        HStack {
            Text("Sets \(String(format: "%02d", entry.sets.count))").bpLabel(BP.Color.textTertiary)
            Spacer()
            if [entry].volume > 0 {
                Text("Vol \([entry].volume.formatted(.number.precision(.fractionLength(0)))) lb")
                    .bpLabel(BP.Color.textTertiary)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    // MARK: - Actions

    private var actions: some View {
        HStack(spacing: BP.Space.md) {
            Button("Discard") { confirmingCancel = true }
                .buttonStyle(.bpDestructive)

            Button("Finish") { vm.finishWorkout() }
                .buttonStyle(.bpFilled)
                .disabled(!hasLoggedSets)
                .opacity(hasLoggedSets ? 1 : 0.35)
        }
        .padding(.horizontal, BP.Space.lg)
        .padding(.vertical, BP.Space.md)
        .background(alignment: .top) { BPRule() }
        .background(BP.Color.base.opacity(0.97))
    }

    /// Open once you've asked for it, and open on its own the moment any set
    /// carries a load — so an entry prefilled from last time's +45 comes back
    /// already showing the field rather than hiding the number it just copied.
    private func showsWeightColumn(for entry: ExerciseEntry) -> Bool {
        showingWeight.contains(entry.id) || entry.sets.contains { $0.kind.added != 0 }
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
                vm.clearAddedWeight(inEntry: entry.id)
            } else {
                showingWeight.insert(entry.id)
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
    ///  1. the previous set in this session — never overwrite what you just typed
    ///  2. the opening set from the last time you trained this exercise
    ///  3. zeros
    private func addSet(to entry: ExerciseEntry) {
        if let previousInSession = entry.sets.last {
            vm.addSet(previousInSession.kind, toEntry: entry.id)
        } else if let openingSet = vm.lastPerformance(of: entry.exercise)?.first {
            vm.addSet(openingSet.kind, toEntry: entry.id)
        } else {
            switch entry.exercise.loading {
            case .external:   vm.addSet(.weighted(weight: 0, reps: 0), toEntry: entry.id)
            case .bodyweight: vm.addSet(.bodyweight(reps: 0), toEntry: entry.id)
            case .timed:      vm.addSet(.timed(seconds: 0), toEntry: entry.id)
            }
        }
    }

    /// "Last: 135 lb × 8 · 135 lb × 8" under the exercise name.
    private func lastPerformanceSummary(for exercise: Variant) -> String? {
        guard let sets = vm.lastPerformance(of: exercise) else { return nil }
        return "Last: " + sets.map(\.summary).joined(separator: " · ")
    }

    private var hasLoggedSets: Bool {
        vm.activeWorkout?.entries.contains { !$0.sets.isEmpty } ?? false
    }
}
