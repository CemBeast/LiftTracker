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
}
