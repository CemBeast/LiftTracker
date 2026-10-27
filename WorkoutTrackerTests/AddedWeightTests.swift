//
//  AddedWeightTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Closing an exercise's `[−WT]` column. The thing worth pinning down is that
/// the belt weight is really gone — hiding the field while the load still
/// counted toward volume would be a silent lie.
///
/// Serialized for the same reason as `VariantSwapTests`: the view model writes
/// real files in the documents directory.
@MainActor
@Suite(.serialized)
struct AddedWeightTests {

    private func session(logging variant: Variant, sets: [SetKind]) -> (WorkoutViewModel, UUID) {
        for file in ["workouts.json", "active-workout.json", "splits.json"] {
            JSONStore.remove(file)
        }

        let vm = WorkoutViewModel()
        vm.startWorkout(split: .push)
        vm.editActive { $0.addExercise(variant) }

        let entryID = vm.activeWorkout!.entries[0].id
        for kind in sets { vm.editActive { $0.addSet(kind, toEntry: entryID) } }
        return (vm, entryID)
    }

    private func entry(_ vm: WorkoutViewModel) -> ExerciseEntry {
        vm.activeWorkout!.entries[0]
    }

    @Test func clearingTheBeltKeepsEveryRepAndDropsEveryLoad() {
        let (vm, id) = session(logging: MovementCatalog.dips.defaultVariant,
                               sets: [.bodyweight(reps: 8, added: 45),
                                      .bodyweight(reps: 6, added: 45)])
        let setIDs = entry(vm).sets.map(\.id)

        vm.editActive { $0.clearAddedWeight(inEntry: id) }

        #expect(entry(vm).sets.map(\.summary) == ["8 reps", "6 reps"])
        #expect([entry(vm)].volume == 0)
        // Same rows, not replacements — the fields keep focus and order.
        #expect(entry(vm).sets.map(\.id) == setIDs)
    }

    /// Assistance is the same field pointing the other way, so it clears too.
    @Test func clearingAlsoDropsMachineAssistance() {
        let (vm, id) = session(logging: MovementCatalog.pullUp.defaultVariant,
                               sets: [.bodyweight(reps: 8, added: -60)])

        vm.editActive { $0.clearAddedWeight(inEntry: id) }

        #expect(entry(vm).sets[0].kind.added == 0)
    }

    /// A weighted lift has no belt to clear — the stack *is* the load, and
    /// zeroing it would wipe the set. `[−WT]` never appears on those rows.
    @Test func clearingLeavesWeightedSetsAlone() {
        let (vm, id) = session(logging: MovementCatalog.benchPress.defaultVariant,
                               sets: [.weighted(weight: 135, reps: 8)])

        vm.editActive { $0.clearAddedWeight(inEntry: id) }

        #expect(entry(vm).sets[0].summary == "135 lb × 8 reps")
    }
}
