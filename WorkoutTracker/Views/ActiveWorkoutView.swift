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

    var body: some View {
        NavigationStack {
            Group {
                if let workout = vm.activeWorkout {
                    list(for: workout)
                        .navigationTitle(workout.split.displayName)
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
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .destructive) { confirmingCancel = true }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Finish") { vm.finishWorkout() }
                        .disabled(!hasLoggedSets)
                }
            }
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

    private func list(for workout: Workout) -> some View {
        List {
            ForEach(workout.entries) { entry in
                Section {
                    ForEach(Array(entry.sets.enumerated()), id: \.element.id) { index, set in
                        SetRow(number: index + 1, set: set, entryID: entry.id)
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    vm.deleteSet(set.id, fromEntry: entry.id)
                                }
                            }
                    }

                    Button("Add Set", systemImage: "plus") {
                        addSet(to: entry)
                    }
                    .font(.subheadline)

                } header: {
                    header(for: entry)
                }
            }

            Section {
                Button("Add Exercise", systemImage: "plus.circle.fill") {
                    showingPicker = true
                }
            }
        }
    }

    private func header(for entry: ExerciseEntry) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.exercise.name)
                    .font(.subheadline.weight(.semibold))
                if let summary = lastPerformanceSummary(for: entry.exercise) {
                    Text(summary)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .textCase(nil)              // section headers uppercase by default
            Spacer()
            Button("Remove \(entry.exercise.name)", systemImage: "trash", role: .destructive) {
                vm.removeEntry(entry.id)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)   // stop the tap from hitting the whole row
        }
        .foregroundStyle(.primary)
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
