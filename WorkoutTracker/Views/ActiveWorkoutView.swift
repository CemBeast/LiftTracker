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

    var body: some View {
        NavigationStack {
            Group {
                if let workout = vm.activeWorkout {
                    log(for: workout)
                        .safeAreaInset(edge: .top, spacing: 0) { header(for: workout) }
                        .safeAreaInset(edge: .bottom, spacing: 0) { actions }
                        .sheet(isPresented: $showingPicker) {
                            ExercisePickerView(
                                split: workout.split,
                                alreadyAdded: Set(workout.entries.map(\.exercise.id))
                            ) { exercise in
                                vm.addExercise(exercise)
                            }
                        }
                }
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog(
                "Discard this workout?",
                isPresented: $confirmingCancel,
                titleVisibility: .visible
            ) {
                Button("Discard Workout", role: .destructive) { vm.cancelWorkout() }
                Button("Keep Logging", role: .cancel) { }
            } message: {
                Text("Everything you've logged in this session will be lost.")
            }
        }
    }

    // MARK: - Header

    private func header(for workout: Workout) -> some View {
        BPHeader(title: workout.split.displayName, subtitle: readout(for: workout)) {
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
            LazyVStack(spacing: BP.Space.md) {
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

            if isExpanded {
                BPRule(faint: true)

                ForEach(Array(entry.sets.enumerated()), id: \.element.id) { index, set in
                    SetRow(number: index + 1, set: set, entryID: entry.id)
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
            switch entry.exercise.category {
            case .weighted:   vm.addSet(.weighted(weight: 0, reps: 0), toEntry: entry.id)
            case .bodyweight: vm.addSet(.bodyweight(reps: 0), toEntry: entry.id)
            case .timed:      vm.addSet(.timed(seconds: 0), toEntry: entry.id)
            }
        }
    }

    /// "Last: 135 lb × 8 · 135 lb × 8" under the exercise name.
    private func lastPerformanceSummary(for exercise: Exercise) -> String? {
        guard let sets = vm.lastPerformance(of: exercise) else { return nil }
        return "Last: " + sets.map(\.summary).joined(separator: " · ")
    }

    private var hasLoggedSets: Bool {
        vm.activeWorkout?.entries.contains { !$0.sets.isEmpty } ?? false
    }
}
