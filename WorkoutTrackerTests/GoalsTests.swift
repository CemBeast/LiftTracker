//
//  GoalsTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// `Goals` is the one file every goal kind will share, so these pin the
/// defaults and, above all, that an older or newer `goals.json` still loads.
@MainActor
struct GoalsTests {

    private func decode(_ json: String) throws -> Goals {
        try JSONDecoder().decode(Goals.self, from: Data(json.utf8))
    }

    @Test func defaultsAreTenAndOneFifty() {
        let goals = Goals()
        #expect(MuscleGroup.allCases.allSatisfy { goals.weeklySetGoal(for: $0) == 10 })
        #expect(goals.weeklyCardioMinutes == 150)
    }

    @Test func setGoalRoundTrips() throws {
        var goals = Goals()
        goals.setWeeklySetGoal(14, for: .chest)
        let back = try JSONDecoder().decode(Goals.self, from: JSONEncoder().encode(goals))

        #expect(back.weeklySetGoal(for: .chest) == 14)
        #expect(back.weeklySetGoal(for: .biceps) == 10)
    }

    /// Clearing the field means "no goal", not "back to the default".
    @Test func zeroIsKeptNotDefaulted() {
        var goals = Goals()
        goals.setWeeklySetGoal(0, for: .chest)
        #expect(goals.weeklySetGoal(for: .chest) == 0)
    }

    @Test func valuesAreClamped() {
        var goals = Goals()
        goals.setWeeklySetGoal(-3, for: .chest)
        #expect(goals.weeklySetGoal(for: .chest) == 0)
        goals.setWeeklySetGoal(500, for: .chest)
        #expect(goals.weeklySetGoal(for: .chest) == 99)

        goals.setWeeklyCardioMinutes(-1)
        #expect(goals.weeklyCardioMinutes == 0)
        goals.setWeeklyCardioMinutes(50_000)
        #expect(goals.weeklyCardioMinutes == 10_000)
    }

    @Test func decodesPartialFile() throws {
        #expect(try decode("{}") == Goals())

        let cardioOnly = try decode(#"{"weeklyCardioMinutes":90}"#)
        #expect(cardioOnly.weeklyCardioMinutes == 90)
        #expect(cardioOnly.weeklySetGoal(for: .chest) == 10)
    }

    /// A hand-edited or corrupt file must not hand the UI a value `Int(_:)`
    /// traps on, or a negative goal.
    @Test func decodedValuesAreClamped() throws {
        let goals = try decode(#"{"weeklySets":{"chest":1e20,"biceps":-5},"weeklyCardioMinutes":-3}"#)
        #expect(goals.weeklySetGoal(for: .chest) == 99)
        #expect(goals.weeklySetGoal(for: .biceps) == 0)
        #expect(goals.weeklyCardioMinutes == 0)
    }

    /// The goal field keeps digits only and can't exceed its range, so what's
    /// on screen is always what's saved.
    @Test func goalFieldTextKeepsDigitsUpToTheLimit() {
        #expect(GoalFieldText.sanitized("1a5", maxDigits: 2) == "15")
        #expect(GoalFieldText.sanitized("150", maxDigits: 2) == "15")
        #expect(GoalFieldText.sanitized("", maxDigits: 2) == "")
        #expect(GoalFieldText.sanitized("12345", maxDigits: 4) == "1234")
    }

    @Test func unknownMuscleKeyIsIgnored() throws {
        let goals = try decode(#"{"weeklySets":{"tail":4,"chest":12}}"#)
        #expect(goals.weeklySetGoal(for: .chest) == 12)
    }

    // MARK: Body goals

    private func point(_ day: Double, _ value: Double) -> MeasurementPoint {
        MeasurementPoint(entry: UUID(), date: Date(timeIntervalSince1970: day * 86_400), value: value)
    }

    @Test func bodyGoalsStartUnsetAndRoundTrip() throws {
        var goals = Goals()
        #expect(goals.bodyWeight == nil && goals.bodyFat == nil)
        goals.setBodyGoal(175, for: .weight, now: Date(timeIntervalSince1970: 0))
        let back = try JSONDecoder().decode(Goals.self, from: JSONEncoder().encode(goals))
        #expect(back.bodyWeight == BodyTarget(target: 175, setOn: Date(timeIntervalSince1970: 0)))
        #expect(back.weeklyCardioMinutes == 150)
    }

    @Test func adjustingKeepsSetOnClearingDropsIt() {
        var goals = Goals()
        goals.setBodyGoal(175, for: .weight, now: Date(timeIntervalSince1970: 0))
        goals.setBodyGoal(172, for: .weight, now: Date(timeIntervalSince1970: 999))
        #expect(goals.bodyWeight?.setOn == Date(timeIntervalSince1970: 0))
        #expect(goals.bodyWeight?.target == 172)

        goals.setBodyGoal(nil, for: .weight)
        #expect(goals.bodyWeight == nil)
        goals.setBodyGoal(5, for: .weight)   // out of range
        #expect(goals.bodyWeight == nil)
        goals.setBodyGoal(12, for: .waist)   // not a body-goal site
        #expect(goals.bodyGoal(for: .waist) == nil)
    }

    @Test func badBodyGoalCostsOnlyItself() throws {
        let goals = try decode(#"{"weeklyCardioMinutes":90,"bodyWeight":{"target":5000,"setOn":0},"bodyFat":"junk"}"#)
        #expect(goals.weeklyCardioMinutes == 90)
        #expect(goals.bodyWeight == nil && goals.bodyFat == nil)
    }

    @Test func cutProgressFromStartAtSetOn() throws {
        let goal = BodyTarget(target: 175, setOn: Date(timeIntervalSince1970: 10 * 86_400))
        let points = [point(0, 190), point(9, 185), point(20, 180)]
        let p = try #require(BodyGoalProgress(goal: goal, points: points))
        #expect(p.start == 185)
        #expect(p.toGo == -5)
        #expect(p.covered == 0.5)
        #expect(p.band == .mid)
    }

    @Test func gainProgressAndOvershootIsMet() throws {
        let goal = BodyTarget(target: 160, setOn: Date(timeIntervalSince1970: 0))
        // No reading on or before setOn: the first one after is the start.
        let p = try #require(BodyGoalProgress(goal: goal,
                                              points: [point(1, 150), point(30, 162)]))
        #expect(p.start == 150)
        #expect(p.band == .met)
    }

    @Test func movingAwayIsZeroNotNegative() throws {
        let goal = BodyTarget(target: 175, setOn: Date(timeIntervalSince1970: 0))
        let p = try #require(BodyGoalProgress(goal: goal, points: [point(0, 180), point(5, 183)]))
        #expect(p.covered == 0)
        #expect(p.band == .low)
    }

    @Test func noReadingsNoProgress() {
        let goal = BodyTarget(target: 175, setOn: .now)
        #expect(BodyGoalProgress(goal: goal, points: []) == nil)
        #expect(BodyGoalProgress(goal: nil, points: [point(0, 180)]) == nil)
    }
}
