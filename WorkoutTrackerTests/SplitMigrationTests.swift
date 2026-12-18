//
//  SplitMigrationTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// `.adductors` and `.abductors` arrived after people already had a
/// `splits.json`. Hip abduction/adduction moved out of Glutes with them, so an
/// old Legs split has to pick up both groups or those machines vanish from it.
///
/// Serialized for the same reason as `VariantSwapTests`: the view model reads
/// and writes real files in the documents directory.
@MainActor
@Suite(.serialized)
struct SplitMigrationTests {

    private func load(_ saved: [Split]) -> WorkoutViewModel {
        for file in ["workouts.json", "active-workout.json", "splits.json"] {
            JSONStore.remove(file)
        }
        JSONStore.save(saved, to: "splits.json")
        return WorkoutViewModel()
    }

    @Test func oldGluteSplitsGainBothNewGroups() {
        let oldLegs = Split(id: "legs", name: "Legs",
                            muscleGroups: [.quads, .hamstrings, .glutes, .calves])
        let push = Split(id: "push", name: "Push", muscleGroups: [.chest, .triceps])

        let vm = load([oldLegs, push])

        #expect(vm.splits[0].muscleGroups ==
                [.quads, .hamstrings, .glutes, .adductors, .abductors, .calves])
        #expect(vm.splits[1].muscleGroups == [.chest, .triceps])
    }

    /// Once any split mentions a new group the file is post-migration, so a
    /// split the user deliberately left without them stays that way.
    @Test func aFileThatAlreadyKnowsTheGroupsIsLeftAlone() {
        let legs = Split(id: "legs", name: "Legs",
                         muscleGroups: [.quads, .glutes, .adductors])
        let glutesOnly = Split(id: "g", name: "Glutes", muscleGroups: [.glutes])

        let vm = load([legs, glutesOnly])

        #expect(vm.splits[0].muscleGroups == [.quads, .glutes, .adductors])
        #expect(vm.splits[1].muscleGroups == [.glutes])
    }

    // MARK: - Hidden built-ins

    /// A built-in hides rather than deletes: it moves to Add Split's list and
    /// comes back at the end of the grid, as it shipped — and its old sessions
    /// take the shipping name, so Split Mix shows one slice, not two.
    @Test func hiddenBuiltInsComeBackAsShipped() {
        let renamedPush = Split(id: "push", name: "Chest Day", muscleGroups: [.chest])
        let vm = load([renamedPush, .pull])
        vm.startWorkout(split: renamedPush)
        vm.deleteSplit("push")

        #expect(vm.splits.map(\.id) == ["pull"])
        #expect(vm.hiddenBuiltIns.contains { $0.id == "push" })

        vm.restoreSplit("push")
        #expect(vm.splits.map(\.id) == ["pull", "push"])
        #expect(vm.splits.last == .push)
        #expect(!vm.hiddenBuiltIns.contains { $0.id == "push" })
        #expect(vm.activeWorkout?.split.name == "Push")
        vm.cancelWorkout()
    }

    /// A built-in renamed before the lock reads under its shipping name on
    /// load, and editing it can change its groups but never its name.
    @Test func builtInNamesStayLocked() {
        let renamedPush = Split(id: "push", name: "Chest Day", muscleGroups: [.chest])
        let custom = Split(id: "c1", name: "Arms", muscleGroups: [.biceps])
        let vm = load([renamedPush, custom])
        #expect(vm.splits.map(\.name) == ["Push", "Arms"])
        #expect(vm.splits[0].muscleGroups == [.chest], "groups survive the reset")

        vm.updateSplit("push", name: "Shoulders", muscleGroups: [.chest, .triceps])
        #expect(vm.splits[0].name == "Push")
        #expect(vm.splits[0].muscleGroups == [.chest, .triceps])

        vm.updateSplit("c1", name: "Guns", muscleGroups: [.biceps])
        #expect(vm.splits[1].name == "Guns", "custom splits rename as before")
    }
}
