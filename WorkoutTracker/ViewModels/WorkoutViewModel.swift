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

    /// Finished workouts.
    private(set) var workouts: [Workout] = []

    /// The workout being logged right now. `nil` means no session in progress —
    /// this single optional drives which screen the Workout tab shows.
    private(set) var activeWorkout: Workout?

    init() {
        // nil means no file yet (first launch) — that's just an empty history
        workouts = JSONStore.load([Workout].self, from: Self.historyFilename) ?? []
        // a session left over from a crash or a force-quit
        activeWorkout = JSONStore.load(Workout.self, from: Self.activeFilename)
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

    func addExercise(_ exercise: Exercise) {
        guard activeWorkout != nil else { return }
        activeWorkout?.entries.append(ExerciseEntry(exercise: exercise))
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

    /// The sets from the last time this exercise was trained, for prefilling a
    /// new set. Looks at finished workouts only.
    func lastPerformance(of exercise: Exercise) -> [WorkoutSet]? {
        for workout in recentWorkouts {
            if let entry = workout.entries.first(where: { $0.exercise.id == exercise.id }),
               !entry.sets.isEmpty {
                return entry.sets
            }
        }
        return nil
    }
}
