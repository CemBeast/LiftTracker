//
//  CustomMovementTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Lifts the user makes. The properties that matter: they survive a relaunch,
/// they're one fixed exercise (no configurator), and they can't shadow a lift
/// that already exists.
///
/// Serialized for the same reason as `VariantSwapTests`: the view model reads
/// and writes real files in the documents directory.
@MainActor
@Suite(.serialized)
struct CustomMovementTests {

    private func freshViewModel() -> WorkoutViewModel {
        for file in ["workouts.json", "active-workout.json", "splits.json", "exercises.json"] {
            JSONStore.remove(file)
        }
        return WorkoutViewModel()
    }

    @Test func survivesARelaunch() throws {
        let vm = freshViewModel()
        let made = try #require(vm.addCustomMovement(
            name: "  Band Pull-Apart ", primary: .rearDeltoids,
            secondary: [.traps], loading: .bodyweight))

        let relaunched = WorkoutViewModel()

        #expect(relaunched.customMovements == [made])
        #expect(made.name == "Band Pull-Apart")
        #expect(made.isCustom)
    }

    /// No axes means one variant, which is what makes the picker add it
    /// straight away instead of opening the configurator.
    @Test func isOneFixedExercise() throws {
        let vm = freshViewModel()
        let made = try #require(vm.addCustomMovement(
            name: "Copenhagen Plank", primary: .adductors,
            secondary: [], loading: .timed))

        #expect(made.axes.isEmpty)
        #expect(made.variantCount == 1)
        #expect(made.defaultVariant.id == made.id)
        #expect(made.defaultVariant.loading == .timed)
    }

    @Test func filesUnderItsMainMuscleAfterTheBuiltIns() throws {
        let vm = freshViewModel()
        let made = try #require(vm.addCustomMovement(
            name: "Banded Clamshell", primary: .abductors,
            secondary: [], loading: .external))

        let abductors = vm.library.filter { $0.primary == .abductors }
        #expect(abductors.last == made)
        #expect(abductors.count > 1)
    }

    /// Picking the main muscle as a secondary too would double-count it.
    @Test func primaryIsNeverAlsoSecondary() throws {
        let vm = freshViewModel()
        let made = try #require(vm.addCustomMovement(
            name: "Tibialis Raise", primary: .calves,
            secondary: [.calves, .quads], loading: .external))

        #expect(made.secondary == [.quads])
    }

    @Test func refusesANameThatsTaken() {
        let vm = freshViewModel()

        #expect(vm.addCustomMovement(name: "bench press", primary: .chest,
                                     secondary: [], loading: .external) == nil)
        #expect(vm.addCustomMovement(name: "Scap Shrug", primary: .traps,
                                     secondary: [], loading: .external) != nil)
        #expect(vm.addCustomMovement(name: "SCAP SHRUG", primary: .traps,
                                     secondary: [], loading: .external) == nil)
        #expect(vm.customMovements.count == 1)
    }
}
