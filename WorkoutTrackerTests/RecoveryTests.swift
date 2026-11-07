//
//  RecoveryTests.swift
//  WorkoutTrackerTests
//
//  Created by Cem Beyenal on 11/6/26.
//

import Foundation
import Testing
@testable import WorkoutTracker

/// The Avatar is coloured entirely from `recovery(at:)`, and a fade that's an
/// hour off only shows up as a muscle sitting on the wrong colour — so the
/// step edges are pinned exactly.
struct RecoveryTests {

    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private let hour: TimeInterval = 3600
    /// Pinned so "the same day" doesn't depend on the machine's time zone.
    private let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private func workout(_ movement: Movement, sets: Int, at date: Date) -> Workout {
        Workout(date: date,
                entries: [ExerciseEntry(exercise: movement.defaultVariant,
                                        sets: Array(repeating: WorkoutSet(kind: .weighted(weight: 100, reps: 8)),
                                                    count: sets))],
                split: Split.builtIns[0])
    }

    private func load(_ muscle: MuscleGroup, _ workouts: [Workout], after hours: Double) -> MuscleLoad? {
        workouts.recovery(at: start.addingTimeInterval(hours * hour), calendar: utc)[muscle]?.load
    }

    @Test func aHeavyDayStepsDownEveryThirdOfTheRecoveryTime() {
        let legDay = [workout(MovementCatalog.legExtension, sets: 8, at: start)]   // quads, 72h

        #expect(load(.quads, legDay, after: 0) == .heavy)
        #expect(load(.quads, legDay, after: 23.9) == .heavy)
        #expect(load(.quads, legDay, after: 24) == .moderate)
        #expect(load(.quads, legDay, after: 48) == .light)
        #expect(load(.quads, legDay, after: 71.9) == .light)
        #expect(load(.quads, legDay, after: 72) == nil)
    }

    @Test func aLightDayStartsYellowAndClearsSooner() {
        let touched = [workout(MovementCatalog.legExtension, sets: 2, at: start)]

        #expect(load(.quads, touched, after: 0) == .light)
        #expect(load(.quads, touched, after: 24) == nil)
    }

    /// Cem's rule: six sets of wrist curls is still recovered by the next day.
    @Test func forearmsAreBackByTomorrowEvenAfterSixSets() {
        let grip = [workout(MovementCatalog.wristCurl, sets: 6, at: start)]

        #expect(load(.forearms, grip, after: 0) == .heavy)
        #expect(load(.forearms, grip, after: 8) == .moderate)
        #expect(load(.forearms, grip, after: 24) == nil)
    }

    @Test func recoveredAtIsWhenTheMuscleGoesGrey() {
        let legDay = [workout(MovementCatalog.legExtension, sets: 4, at: start)]   // orange
        let quads = legDay.recovery(at: start, calendar: utc)[.quads]

        #expect(quads?.recoveredAt == start.addingTimeInterval(48 * hour))
    }

    @Test func sameDaySessionsPoolTheirSets() {
        let morning = workout(MovementCatalog.legExtension, sets: 3, at: start)
        let evening = workout(MovementCatalog.legExtension, sets: 3, at: start.addingTimeInterval(4 * hour))

        // 3 + 3 = 6 — red, like the calendar shows the day — clocked from the evening.
        #expect(load(.quads, [morning, evening], after: 4) == .heavy)
        #expect(load(.quads, [morning, evening], after: 27.9) == .heavy)
    }

    @Test func theHotterOfTwoDaysShows() {
        let heavy = workout(MovementCatalog.legExtension, sets: 8, at: start)
        let light = workout(MovementCatalog.legExtension, sets: 1, at: start.addingTimeInterval(30 * hour))

        // Day one has faded to orange; day two's yellow doesn't cool it down.
        #expect(load(.quads, [heavy, light], after: 30) == .moderate)
    }

    @Test func aWorkoutDatedInTheFutureDoesntLightAnything() {
        let tomorrow = [workout(MovementCatalog.legExtension, sets: 8, at: start.addingTimeInterval(24 * hour))]
        #expect(tomorrow.recovery(at: start, calendar: utc).isEmpty)
    }
}
