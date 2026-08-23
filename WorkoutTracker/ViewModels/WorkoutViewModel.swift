//
//  WorkoutViewModel.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/23/26.
//

import SwiftUI
import Foundation
import Observation


// use @Observable instead of inheriting from ObservableObject as it saves everything as @Published
@Observable final class WorkoutViewModel {

    private static let historyFilename = "workouts.json"
    private static let activeFilename  = "active-workout.json"
    private static let splitsFilename  = "splits.json"

    /// Finished workouts.
    private(set) var workouts: [Workout] = []

    /// Every split offered on the Start screen, in the order they're shown.
    /// Built-ins and custom ones live in the same array — nothing distinguishes
    /// them, which is what makes editing and reordering all of them uniform.
    private(set) var splits: [Split] = []

    /// The workout being logged right now. `nil` means no session in progress —
    /// this single optional drives which screen the Workout tab shows.
    private(set) var activeWorkout: Workout?

    init() {
        // nil means no file yet (first launch) — that's just an empty history
        workouts = JSONStore.load([Workout].self, from: Self.historyFilename) ?? []
        // a session left over from a crash or a force-quit
        activeWorkout = JSONStore.load(Workout.self, from: Self.activeFilename)
        // no file yet means the user has never touched the list — seed it
        splits = JSONStore.load([Split].self, from: Self.splitsFilename) ?? Split.builtIns
    }

    // MARK: - Persistence

    private func saveHistory() {
        JSONStore.save(workouts, to: Self.historyFilename)
    }

    /// Called after every mutation of `activeWorkout` so an interrupted
    /// session survives the app being killed.
    private func saveActive() {
        if let activeWorkout {
            JSONStore.save(activeWorkout, to: Self.activeFilename)
        } else {
            JSONStore.remove(Self.activeFilename)
        }
    }

    private func saveSplits() {
        JSONStore.save(splits, to: Self.splitsFilename)
    }

    // MARK: - Splits

    /// Appends a new split to the end of the list. Groups are stored in
    /// `MuscleGroup.allCases` order so the exercise picker's sections come out
    /// in the same anatomical order for every split, custom or built-in.
    func addSplit(name: String, muscleGroups: Set<MuscleGroup>) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !muscleGroups.isEmpty else { return }

        splits.append(Split(name: trimmed,
                            muscleGroups: MuscleGroup.allCases.filter(muscleGroups.contains)))
        saveSplits()
    }

    // MARK: - Session lifecycle

    func startWorkout(split: Split) {
        guard activeWorkout == nil else { return }   // never clobber a session in progress
        activeWorkout = Workout(date: .now, split: split)
        saveActive()
    }

    /// Commits the active workout to history. Exercises that were added but
    /// never logged are dropped, and a workout with nothing in it is discarded.
    func finishWorkout() {
        guard var workout = activeWorkout else { return }

        workout.entries.removeAll { $0.sets.isEmpty }
        if !workout.entries.isEmpty {
            workouts.append(workout)
            saveHistory()
        }

        activeWorkout = nil
        saveActive()
    }

    func cancelWorkout() {
        activeWorkout = nil
        saveActive()
    }

    // MARK: - Editing the active workout

    func addExercise(_ exercise: Variant) {
        guard activeWorkout != nil else { return }
        activeWorkout?.entries.append(ExerciseEntry(exercise: exercise))
        saveActive()
    }

    /// Swap which variant an entry is logging — the barbell was taken, so the
    /// bench press you started becomes a dumbbell bench press.
    ///
    /// The sets stay put unless the *shape* of a set changes with the swap
    /// (parallel-bar dips to the dip machine, bodyweight lunges to dumbbell
    /// ones). Then each row is recast, keeping its reps and zeroing the load.
    /// Rows are never dropped: losing your place mid-session over a change of
    /// implement would be worse than a couple of numbers to retype.
    func changeVariant(ofEntry entryID: UUID, to variant: Variant) {
        guard let i = entryIndex(entryID),
              let previous = activeWorkout?.entries[i].exercise,
              previous.id != variant.id
        else { return }

        activeWorkout?.entries[i].exercise = variant

        // Read into a local first: assigning the mapped result straight back
        // would read and write `entries[i].sets` in one expression, which traps
        // on exclusive access.
        if previous.loading != variant.loading, let sets = activeWorkout?.entries[i].sets {
            activeWorkout?.entries[i].sets = sets.map {
                WorkoutSet(id: $0.id, kind: $0.kind.recast(to: variant.loading))
            }
        }

        saveActive()
    }

    func removeEntry(_ entryID: UUID) {
        activeWorkout?.entries.removeAll { $0.id == entryID }
        saveActive()
    }

    func addSet(_ kind: SetKind, toEntry entryID: UUID) {
        guard let i = entryIndex(entryID) else { return }
        activeWorkout?.entries[i].sets.append(WorkoutSet(kind: kind))
        saveActive()
    }

    func updateSet(_ setID: UUID, inEntry entryID: UUID, to kind: SetKind) {
        guard let i = entryIndex(entryID),
              let j = activeWorkout?.entries[i].sets.firstIndex(where: { $0.id == setID })
        else { return }
        activeWorkout?.entries[i].sets[j].kind = kind
        saveActive()
    }

    func deleteSet(_ setID: UUID, fromEntry entryID: UUID) {
        guard let i = entryIndex(entryID) else { return }
        activeWorkout?.entries[i].sets.removeAll { $0.id == setID }
        saveActive()
    }

    private func entryIndex(_ entryID: UUID) -> Int? {
        activeWorkout?.entries.firstIndex { $0.id == entryID }
    }

    // MARK: - History

    func delete(_ workoutID: UUID) {
        workouts.removeAll { $0.id == workoutID }
        saveHistory()
    }

    // computed property for sorting recent workous
    var recentWorkouts: [Workout] {
        workouts.sorted { $0.date > $1.date }
    }

    /// The sets from the last time this *exact variant* was trained, for
    /// prefilling a new set. Looks at finished workouts only.
    ///
    /// Keyed on the variant rather than the movement on purpose: incline
    /// dumbbell should never prefill you with what you flat-barbell pressed.
    func lastPerformance(of exercise: Variant) -> [WorkoutSet]? {
        for workout in recentWorkouts {
            if let entry = workout.entries.first(where: { $0.exercise.id == exercise.id }),
               !entry.sets.isEmpty {
                return entry.sets
            }
        }
        return nil
    }
}
