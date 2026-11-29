//
//  CardioRecordsTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

@MainActor
struct CardioRecordsTests {

    private let mile = WorkoutSet.metersPerMile
    private let flat = CardioCatalog.treadmill.defaultVariant
    private let incline = CardioCatalog.treadmill.variant([.angle: "incline"])
    private let bike = CardioCatalog.bike.defaultVariant

    private func day(_ n: Double) -> Date { Date(timeIntervalSinceReferenceDate: 800_000_000 + n * 86_400) }

    private func session(_ n: Double, _ exercise: Variant, _ kinds: [SetKind]) -> Workout {
        Workout(date: day(n),
                entries: [ExerciseEntry(exercise: exercise, sets: kinds.map { WorkoutSet(kind: $0) })],
                split: .cardio)
    }

    @Test func treadmillAndInclineKeepSeparateRecords() {
        let history = [session(1, flat, [.cardio(seconds: 1800, meters: 3 * mile)]),
                       session(2, incline, [.cardio(seconds: 3600, meters: 2 * mile)])]

        #expect(CardioRecords(exercise: flat, workouts: history).longest?.seconds == 1800)
        #expect(CardioRecords(exercise: incline, workouts: history).longest?.seconds == 3600)
        #expect(history.cardioExercises.map(\.id) == [incline.id, flat.id])
    }

    @Test func paceRecordsRespectTheDistanceFloor() {
        let history = [
            // A fast half mile: best pace overall, but too short for the 1 mi record.
            session(1, flat, [.cardio(seconds: 210, meters: 0.5 * mile)]),
            session(2, flat, [.cardio(seconds: 480, meters: 1 * mile)]),
            session(3, flat, [.cardio(seconds: 1800, meters: 5100)]),
        ]
        let records = CardioRecords(exercise: flat, workouts: history)

        #expect(records.fastestPace()?.secondsPerMile == 420)
        #expect(records.fastestPace(atLeast: mile)?.secondsPerMile == 480)
        #expect(records.fastestPace(atLeast: 5000)?.meters == 5100)
        #expect(records.farthest?.meters == 5100)
    }

    /// Matching a record isn't setting one: the date shown is the first time.
    @Test func tiesKeepTheEarlierBout() {
        let history = [session(1, flat, [.cardio(seconds: 1200)]),
                       session(5, flat, [.cardio(seconds: 1200)])]
        #expect(CardioRecords(exercise: flat, workouts: history).longest?.date == day(1))
    }

    @Test func bikeGroupsByLevelWithSpeedFromDistance() {
        let history = [
            session(1, bike, [.cardio(seconds: 1800, meters: 7.5 * mile, dials: CardioDials(level: 8))]),
            session(2, bike, [.cardio(seconds: 2700, meters: 10 * mile, dials: CardioDials(level: 8)),
                              .cardio(seconds: 600, meters: 2 * mile, dials: CardioDials(level: 10))]),
            // No level noted: counts toward longest overall, not toward any row.
            session(3, bike, [.cardio(seconds: 3600)]),
        ]
        let records = CardioRecords(exercise: bike, workouts: history)

        #expect(records.longest?.seconds == 3600)
        #expect(records.settingRows.map(\.value) == [8, 10])
        #expect(records.settingRows[0] == CardioSettingRow(value: 8, bouts: 2, longest: 2700, bestMPH: 15))
        #expect(records.settingRows[1].bestMPH == 12)
    }

    @Test func inclineGroupsByGradeUsingBeltSpeed() {
        let history = [session(1, incline, [.cardio(seconds: 1800, dials: CardioDials(speed: 3.5, incline: 12)),
                                            .cardio(seconds: 900, dials: CardioDials(speed: 3.0, incline: 15))])]
        let rows = CardioRecords(exercise: incline, workouts: history).settingRows

        #expect(rows.map(\.value) == [12, 15])
        #expect(rows.map(\.bestMPH) == [3.5, 3.0])
    }

    @Test func eachMachineHeadlinesTheRightSpeed() {
        #expect(CardioCatalog.speed(for: flat) == .pace)
        #expect(CardioCatalog.speed(for: CardioCatalog.outdoorRun.defaultVariant) == .pace)
        #expect(CardioCatalog.speed(for: bike) == .mph)
        #expect(CardioCatalog.speed(for: incline) == nil)
        #expect(CardioCatalog.groupingDial(for: flat) == nil)
        #expect(CardioCatalog.groupingDial(for: incline) == .incline)
        #expect(CardioCatalog.groupingDial(for: CardioCatalog.stairStepper.defaultVariant) == .level)
    }

    @Test func weekSplitsByMachineBiggestFirst() {
        let week = DateInterval(start: day(0), duration: 7 * 86_400)
        let history = [session(1, bike, [.cardio(seconds: 600)]),
                       session(2, flat, [.cardio(seconds: 1800)]),
                       session(9, bike, [.cardio(seconds: 6000)])]  // next week

        let split = history.cardioMinutesByExercise(in: week)
        #expect(split.map(\.exercise.id) == [flat.id, bike.id])
        #expect(split.map(\.minutes) == [30, 10])
    }
}
