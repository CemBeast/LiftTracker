//
//  MuscleLoadTests.swift
//  WorkoutTrackerTests
//
//  Created by Cem Beyenal on 11/6/26.
//

import Foundation
import Testing
@testable import WorkoutTracker

/// The calendar's muscle map is coloured entirely from these numbers, and a
/// band edge that's off by half a set is invisible until a real leg day lands
/// on the wrong colour — so the edges are pinned exactly.
struct MuscleLoadTests {

    private func entry(_ movement: Movement, sets: Int) -> ExerciseEntry {
        entry(movement.variant([:]), sets: sets)
    }

    private func entry(_ variant: Variant, sets: Int) -> ExerciseEntry {
        ExerciseEntry(exercise: variant,
                      sets: Array(repeating: WorkoutSet(kind: .weighted(weight: 100, reps: 8)),
                                  count: sets))
    }

    @Test func bandEdges() {
        #expect(MuscleLoad(sets: 0) == nil)
        #expect(MuscleLoad(sets: 0.5) == .light)
        #expect(MuscleLoad(sets: 2.5) == .light)
        #expect(MuscleLoad(sets: 3) == .moderate)
        #expect(MuscleLoad(sets: 5.5) == .moderate)
        #expect(MuscleLoad(sets: 6) == .heavy)
        #expect(MuscleLoad(sets: 14) == .heavy)
    }

    @Test func secondaryMusclesCountHalf() {
        let sets = [entry(MovementCatalog.benchPress, sets: 4)].setsByMuscle

        #expect(sets[.chest] == 4)
        #expect(sets[.triceps] == 2)
        #expect(sets[.frontDeltoids] == 2)
        #expect(sets[.quads] == nil)
    }

    @Test func aFullTargetCountsWhole() {
        let close = MovementCatalog.benchPress.variant([.width: "close"])
        let sets = [entry(close, sets: 4)].setsByMuscle

        #expect(sets[.chest] == 4)
        #expect(sets[.triceps] == 4)
        #expect(sets[.frontDeltoids] == 2)
    }

    @Test func exercisesHittingTheSameMuscleAddUp() {
        let sets = [entry(MovementCatalog.benchPress, sets: 3),
                    entry(MovementCatalog.dips, sets: 3)].setsByMuscle

        #expect(MuscleLoad(sets: sets[.chest] ?? 0) == .heavy)
    }

    @Test func anEntryWithNoSetsCountsForNothing() {
        #expect([entry(MovementCatalog.benchPress, sets: 0)].setsByMuscle.isEmpty)
    }

    @Test func halvesPrintAsAGlyph() {
        #expect(0.5.setCountText == "½")
        #expect(2.5.setCountText == "2½")
        #expect(6.0.setCountText == "6")
    }
}
