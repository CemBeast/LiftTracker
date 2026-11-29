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

    @Test func unknownMuscleKeyIsIgnored() throws {
        let goals = try decode(#"{"weeklySets":{"tail":4,"chest":12}}"#)
        #expect(goals.weeklySetGoal(for: .chest) == 12)
    }
}
