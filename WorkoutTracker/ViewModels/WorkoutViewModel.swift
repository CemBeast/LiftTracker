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
    private static let tilesFilename   = "history-tiles.json"

    /// Finished workouts.
    private(set) var workouts: [Workout] = []

    /// Every split offered on the Start screen, in the order they're shown.
    /// Built-ins and custom ones live in the same array — nothing distinguishes
    /// them, which is what makes editing and reordering all of them uniform.
    private(set) var splits: [Split] = []

    /// The History grid's tiles, in the order they're shown. The set is fixed —
    /// only the order is the user's, so this is never appended to from the UI.
    private(set) var historyTiles: [HistoryTileKind] = []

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
        historyTiles = Self.reconciledTiles(
            JSONStore.load([HistoryTileKind].self, from: Self.tilesFilename))
    }

    /// Makes a saved tile order survive the app changing underneath it: tiles
    /// this build no longer has are dropped, and tiles added since are appended
    /// rather than silently missing from the grid. A file that fails to decode
    /// at all — a tile removed in a later version — comes back as `nil` and the
    /// order simply resets to the shipping one, which is a reset, not data loss.
    private static func reconciledTiles(_ saved: [HistoryTileKind]?) -> [HistoryTileKind] {
        guard let saved else { return HistoryTileKind.allCases }

        var seen: Set<HistoryTileKind> = []
        var order = saved.filter { seen.insert($0).inserted }
        order += HistoryTileKind.allCases.filter { !seen.contains($0) }
        return order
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

    // MARK: - History tiles

    /// Same live-during-the-drag contract as `moveSplit`.
    func moveHistoryTile(from: Int, to: Int) {
        guard from != to,
              historyTiles.indices.contains(from),
              historyTiles.indices.contains(to)
        else { return }

        historyTiles.insert(historyTiles.remove(at: from), at: to)
        JSONStore.save(historyTiles, to: Self.tilesFilename)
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

    /// Renames a split and/or changes which groups it covers.
    ///
    /// The new **name** is pushed into every finished workout that used this
    /// split, because a workout's copy is what History and the Split Mix donut
    /// label their rows with — leave it alone and renaming "Push" gives you two
    /// differently-named slices that are actually the same split. The stored
    /// **groups** are deliberately left as they were: those are a record of what
    /// that session was for, and rewriting them would retroactively lie about
    /// old training.
    func updateSplit(_ id: String, name: String, muscleGroups: Set<MuscleGroup>) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !muscleGroups.isEmpty,
              let i = splits.firstIndex(where: { $0.id == id })
        else { return }

        splits[i].name = trimmed
        splits[i].muscleGroups = MuscleGroup.allCases.filter(muscleGroups.contains)
        saveSplits()

        let renamed = workouts.indices.filter { workouts[$0].split.id == id }
        if !renamed.isEmpty {
            for j in renamed { workouts[j].split.name = trimmed }
            saveHistory()
        }

        // The live session takes the groups too, not just the name: the exercise
        // picker filters by them, so a session in progress should immediately
        // offer whatever the split now covers.
        if activeWorkout?.split.id == id {
            activeWorkout?.split = splits[i]
            saveActive()
        }
    }

    /// Removes a split from the Start screen. Finished workouts are untouched —
    /// each carries its own copy, so history keeps the split's last-known name
    /// forever instead of losing the session or showing a blank.
    func deleteSplit(_ id: String) {
        splits.removeAll { $0.id == id }
        saveSplits()
    }

    /// Moves a split to a new position in the Start grid.
    ///
    /// Called repeatedly *during* a drag, not once on drop, because the card's
    /// `01`/`02` index is derived from this array — reordering live is what
    /// makes the numbers renumber under your finger. That means a `splits.json`
    /// write per swap; the file is a handful of names, so the alternative
    /// (a separate commit step) would only add an API the view could forget to
    /// call.
    func moveSplit(from: Int, to: Int) {
        guard from != to,
              splits.indices.contains(from),
              splits.indices.contains(to)
        else { return }

        splits.insert(splits.remove(at: from), at: to)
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

    /// Drop the belt weight from every set in an entry — what `[−WT]`
    /// does when you close an exercise's weight column.
    ///
    /// The column closing has to *clear* the load, not just hide it: a hidden
    /// `+45` would keep counting toward volume with nothing on screen saying
    /// so. The cost is that reopening the column means retyping the number,
    /// which is the right way round — a visible zero beats a silent one.
    func clearAddedWeight(inEntry entryID: UUID) {
        guard let i = entryIndex(entryID), let sets = activeWorkout?.entries[i].sets
        else { return }

        // Read into a local first, as in `changeVariant`: mapping
        // `entries[i].sets` straight back onto itself traps on exclusive access.
        activeWorkout?.entries[i].sets = sets.map {
            WorkoutSet(id: $0.id, kind: $0.kind.settingAdded(0))
        }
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
