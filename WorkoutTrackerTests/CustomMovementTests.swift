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

    // MARK: - Edit and delete

    /// Logs one finished session with a set of `movement`, so there's history
    /// for edits to reach.
    private func logSession(of movement: Movement, in vm: WorkoutViewModel) {
        vm.startWorkout(split: .push)
        vm.editActive { workout in
            workout.addExercise(movement.defaultVariant)
            workout.addSet(.bodyweight(reps: 10, added: 0), toEntry: workout.entries[0].id)
        }
        vm.finishWorkout()
    }

    @Test func editsReachHistory() throws {
        let vm = freshViewModel()
        let made = try #require(vm.addCustomMovement(
            name: "Scap Pulls", primary: .lats, secondary: [], loading: .bodyweight))
        logSession(of: made, in: vm)

        vm.updateCustomMovement(made.id, name: "Scap Depressions",
                                primary: .traps, secondary: [.lats])

        let logged = try #require(vm.workouts.first?.entries.first?.exercise)
        #expect(logged.name == "Scap Depressions")
        #expect(logged.primary == .traps)
        #expect(logged.secondary == [.lats])
        // Same key, so it's still one progression.
        #expect(logged.id == made.id)
        #expect(vm.workouts.loggedExercises.first?.name == "Scap Depressions")
        // And the sets themselves are untouched.
        #expect(vm.workouts[0].entries[0].sets.map(\.summary) == ["10 reps"])
    }

    @Test func aLiftCanKeepItsOwnName() throws {
        let vm = freshViewModel()
        let made = try #require(vm.addCustomMovement(
            name: "Wall Sit", primary: .quads, secondary: [], loading: .timed))

        vm.updateCustomMovement(made.id, name: "wall sit", primary: .quads, secondary: [.glutes])

        #expect(vm.customMovements[0].name == "wall sit")
        #expect(vm.customMovements[0].secondary == [.glutes])
    }

    @Test func deleteLeavesThePastAlone() throws {
        let vm = freshViewModel()
        let made = try #require(vm.addCustomMovement(
            name: "Scap Pulls", primary: .lats, secondary: [], loading: .bodyweight))
        logSession(of: made, in: vm)

        vm.deleteCustomMovement(made.id)

        #expect(vm.customMovements.isEmpty)
        #expect(!vm.library.contains { $0.id == made.id })
        #expect(vm.workouts[0].entries[0].exercise.name == "Scap Pulls")
        #expect(WorkoutViewModel().workouts[0].entries[0].sets.count == 1)
    }

    @Test func setTypeLocksOnceSetsAreLogged() throws {
        let vm = freshViewModel()
        let made = try #require(vm.addCustomMovement(
            name: "Scap Pulls", primary: .lats, secondary: [], loading: .bodyweight))
        #expect(!vm.hasLoggedSets(made.id))

        logSession(of: made, in: vm)

        #expect(vm.hasLoggedSets(made.id))
    }
}
