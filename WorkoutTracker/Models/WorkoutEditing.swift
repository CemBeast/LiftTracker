//
//  WorkoutEditing.swift
//  WorkoutTracker
//

import Foundation

/// Every edit you can make to a workout's exercises and sets, as plain
/// mutations on the value.
///
/// They live on the model rather than the view model so *where* the workout
/// lives is the caller's business: the session being logged goes through
/// `WorkoutViewModel.editActive`, which autosaves, while a past workout's edit
/// mode runs the very same methods on a private draft that touches disk only
/// when you hit Save.
extension Workout {

    mutating func addExercise(_ exercise: Variant) {
        entries.append(ExerciseEntry(exercise: exercise))
    }

    /// Swap which variant an entry is logging — the barbell was taken, so the
    /// bench press you started becomes a dumbbell bench press.
    ///
    /// The sets stay put unless the *shape* of a set changes with the swap
    /// (parallel-bar dips to the dip machine, bodyweight lunges to dumbbell
    /// ones). Then each row is recast, keeping its reps and zeroing the load.
    /// Rows are never dropped: losing your place mid-session over a change of
    /// implement would be worse than a couple of numbers to retype.
    mutating func changeVariant(ofEntry entryID: UUID, to variant: Variant) {
        guard let i = entryIndex(entryID) else { return }
        let previous = entries[i].exercise
        guard previous.id != variant.id else { return }

        entries[i].exercise = variant

        if previous.loading != variant.loading {
            entries[i].sets = entries[i].sets.map {
                WorkoutSet(id: $0.id, kind: $0.kind.recast(to: variant.loading))
            }
        }
    }

    /// The `[ ] DELOAD` toggle in an exercise's footer.
    mutating func setDeload(_ isDeload: Bool, forEntry entryID: UUID) {
        guard let i = entryIndex(entryID) else { return }
        entries[i].isDeload = isDeload
    }

    mutating func removeEntry(_ entryID: UUID) {
        entries.removeAll { $0.id == entryID }
    }

    mutating func addSet(_ kind: SetKind, toEntry entryID: UUID) {
        guard let i = entryIndex(entryID) else { return }
        entries[i].sets.append(WorkoutSet(kind: kind))
    }

    mutating func updateSet(_ setID: UUID, inEntry entryID: UUID, to kind: SetKind) {
        guard let i = entryIndex(entryID),
              let j = entries[i].sets.firstIndex(where: { $0.id == setID })
        else { return }
        entries[i].sets[j].kind = kind
    }

    /// Drop the belt weight from every set in an entry — what `[−WT]`
    /// does when you close an exercise's weight column.
    ///
    /// The column closing has to *clear* the load, not just hide it: a hidden
    /// `+45` would keep counting toward volume with nothing on screen saying
    /// so. The cost is that reopening the column means retyping the number,
    /// which is the right way round — a visible zero beats a silent one.
    mutating func clearAddedWeight(inEntry entryID: UUID) {
        guard let i = entryIndex(entryID) else { return }
        entries[i].sets = entries[i].sets.map {
            WorkoutSet(id: $0.id, kind: $0.kind.settingAdded(0))
        }
    }

    mutating func deleteSet(_ setID: UUID, fromEntry entryID: UUID) {
        guard let i = entryIndex(entryID) else { return }
        entries[i].sets.removeAll { $0.id == setID }
    }

    /// Clears out what was never logged: blank rows (every number still zero),
    /// then exercises left with no rows. Run whenever a workout is committed
    /// to history — finishing a session or saving an edit.
    ///
    /// Blank rows go first so a template lift you never filled in ends up
    /// with no rows and is dropped too — it was skipped, not done at 0×0.
    mutating func dropUnlogged() {
        for i in entries.indices {
            entries[i].sets.removeAll { $0.kind.isBlank }
        }
        entries.removeAll { $0.sets.isEmpty }
    }

    /// Whether there's anything worth committing — gates Finish and Save.
    /// Blank rows don't count, or a fresh template session could be
    /// "finished" into nothing.
    var hasLoggedSets: Bool {
        entries.contains(where: \.hasLoggedSets)
    }

    private func entryIndex(_ entryID: UUID) -> Int? {
        entries.firstIndex { $0.id == entryID }
    }
}
