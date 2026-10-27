//
//  VariantSwapTests.swift
//  WorkoutTrackerTests
//
//  Created by Cem Beyenal on 8/22/26.
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Swapping the variant on an entry that already has sets logged. The risk here
/// is silent data loss — a set that changes shape without anyone saying so.
///
/// Serialized because `WorkoutViewModel` reads and writes real files in the
/// documents directory; run in parallel these would clobber each other's
/// `active-workout.json` and fail at random.
@MainActor
@Suite(.serialized)
struct VariantSwapTests {

    /// A view model with one in-progress entry. `WorkoutViewModel` reads and
    /// writes real files, so each test starts from a clean documents directory.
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

    // MARK: - Same shape

    @Test func swappingWithinTheSameShapeKeepsEverySet() {
        let bench = MovementCatalog.benchPress
        let (vm, id) = session(logging: bench.defaultVariant,
                               sets: [.weighted(weight: 135, reps: 8),
                                      .weighted(weight: 145, reps: 6)])

        vm.editActive {
            $0.changeVariant(ofEntry: id,
                             to: bench.variant([.equipment: "dumbbell", .angle: "incline"]))
        }

        #expect(entry(vm).exercise.name == "Incline Dumbbell Bench Press")
        // The bar was taken; the work you already did is still the work you did.
        #expect(entry(vm).sets.map(\.summary) == ["135 lb × 8 reps", "145 lb × 6 reps"])
    }

    @Test func theEntryKeepsItsIdentityAcrossASwap() {
        let (vm, id) = session(logging: MovementCatalog.benchPress.defaultVariant,
                               sets: [.weighted(weight: 135, reps: 8)])
        let setID = entry(vm).sets[0].id

        vm.editActive { $0.changeVariant(ofEntry: id, to: MovementCatalog.benchPress.variant([.width: "close"])) }

        #expect(entry(vm).id == id)
        #expect(entry(vm).sets[0].id == setID)
    }

    // MARK: - Changed shape

    @Test func swappingToADifferentShapeKeepsRepsAndResetsLoad() {
        let dips = MovementCatalog.dips
        let (vm, id) = session(logging: dips.defaultVariant,
                               sets: [.bodyweight(reps: 8, added: 45),
                                      .bodyweight(reps: 6, added: 45)])

        // Parallel bars to the dip machine: a stack, not a belt.
        vm.editActive { $0.changeVariant(ofEntry: id, to: dips.variant([.equipment: "machine"])) }

        #expect(entry(vm).exercise.loading == .external)
        #expect(entry(vm).sets.count == 2, "rows must survive — losing your place is worse")
        #expect(entry(vm).sets.map(\.summary) == ["0 lb × 8 reps", "0 lb × 6 reps"])
    }

    @Test func swappingFromWeightedToBodyweightKeepsReps() {
        let lunge = MovementCatalog.lunge
        let (vm, id) = session(logging: lunge.variant([.equipment: "dumbbell"]),
                               sets: [.weighted(weight: 40, reps: 12)])

        vm.editActive { $0.changeVariant(ofEntry: id, to: lunge.defaultVariant) }

        #expect(entry(vm).exercise.loading == .bodyweight)
        #expect(entry(vm).sets[0].summary == "12 reps")
    }

    @Test func aSwapInvolvingAClockCarriesNothingButTheRow() {
        let squat = MovementCatalog.squat
        let (vm, id) = session(logging: squat.defaultVariant,
                               sets: [.weighted(weight: 225, reps: 5)])

        // Nothing in the catalog goes weighted → timed, so check the primitive
        // directly: reps and seconds have no honest conversion between them.
        #expect(SetKind.weighted(weight: 225, reps: 5).recast(to: .timed).summary == "0:00")
        #expect(SetKind.timed(seconds: 90).recast(to: .external).summary == "0 lb × 0 reps")

        // And the untouched session is still intact.
        #expect(entry(vm).sets[0].summary == "225 lb × 5 reps")
        #expect(id == entry(vm).id)
    }

    @Test func recastIsIdentityWhenTheShapeAlreadyMatches() {
        let loaded = SetKind.bodyweight(reps: 8, added: 45)
        #expect(loaded.recast(to: .bodyweight).added == 45)
        #expect(loaded.recast(to: .bodyweight).summary == loaded.summary)
    }

    // MARK: - Guards

    @Test func swappingToTheSameVariantChangesNothing() {
        let (vm, id) = session(logging: MovementCatalog.dips.defaultVariant,
                               sets: [.bodyweight(reps: 8, added: 45)])

        vm.editActive { $0.changeVariant(ofEntry: id, to: MovementCatalog.dips.defaultVariant) }

        #expect(entry(vm).sets[0].summary == "+45 lb × 8 reps")
    }

    @Test func anUnknownEntryIsIgnored() {
        let (vm, _) = session(logging: MovementCatalog.dips.defaultVariant,
                              sets: [.bodyweight(reps: 8)])

        vm.editActive { $0.changeVariant(ofEntry: UUID(), to: MovementCatalog.benchPress.defaultVariant) }

        #expect(vm.activeWorkout?.entries.count == 1)
        #expect(entry(vm).exercise.movementID == "dips")
    }

    // MARK: - Reopening the configurator

    /// The edit flow reopens the configurator on what's already being logged,
    /// which only works if a variant can hand its selections back.
    @Test func aVariantRoundTripsThroughItsOwnSelections() {
        for movement in MovementCatalog.all {
            for request in movement.everyCombination {
                let variant = movement.variant(request)
                #expect(movement.variant(variant.asRequest).id == variant.id,
                        "\(variant.id) doesn't survive being reopened")
            }
        }
    }
}

private extension SetKind {
    /// `WorkoutSet` owns the formatting; this just saves wrapping every
    /// expectation in one. `WorkoutSet.summary` is used directly elsewhere.
    var summary: String { WorkoutSet(kind: self).summary }
}
