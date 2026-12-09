//
//  DeloadTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// A deload is real work but not a real performance. What matters: old files
/// still load, "last time" skips deloads, records ignore them, and the
/// progress chart marks them instead of plotting them on the line.
struct DeloadTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func day(_ n: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: n))!
    }

    private let bench = MovementCatalog.movement(id: "bench-press")!.defaultVariant

    private func workout(_ n: Int, _ weight: Double, deload: Bool = false) -> Workout {
        var entry = ExerciseEntry(exercise: bench,
                                  sets: [WorkoutSet(kind: .weighted(weight: weight, reps: 5))])
        entry.isDeload = deload
        return Workout(date: day(n), entries: [entry], split: .push)
    }

    private func session(_ n: Int, _ weight: Double, deload: Bool = false) -> LoggedSession {
        LoggedSession(id: UUID(), date: day(n),
                      sets: [WorkoutSet(kind: .weighted(weight: weight, reps: 5))],
                      isDeload: deload)
    }

    // MARK: - Storage

    @Test func entriesSavedBeforeDeloadsLoadAsNormal() throws {
        let entry = ExerciseEntry(exercise: bench, sets: [])
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(entry)) as! [String: Any]
        json["isDeload"] = nil
        let old = try JSONSerialization.data(withJSONObject: json)

        #expect(try JSONDecoder().decode(ExerciseEntry.self, from: old).isDeload == false)
    }

    @Test func deloadSurvivesARoundTrip() throws {
        var entry = ExerciseEntry(exercise: bench, sets: [])
        entry.isDeload = true
        let back = try JSONDecoder().decode(ExerciseEntry.self, from: JSONEncoder().encode(entry))
        #expect(back.isDeload)
    }

    // MARK: - Last time

    @Test func prefillSkipsADeloadForTheRealSessionBeforeIt() {
        let history = [workout(1, 225), workout(8, 135, deload: true)]
        let last = history.lastPerformance(of: bench)
        #expect(last?.first?.kind == .weighted(weight: 225, reps: 5))
    }

    @Test func nothingButDeloadsMeansNoLastTime() {
        #expect([workout(1, 135, deload: true)].lastPerformance(of: bench) == nil)
    }

    // MARK: - Sessions

    @Test func aSessionIsADeloadOnlyIfEveryEntryWas() {
        var mixed = workout(1, 225)
        var light = ExerciseEntry(exercise: bench, sets: [WorkoutSet(kind: .weighted(weight: 135, reps: 5))])
        light.isDeload = true
        mixed.entries.append(light)

        let sessions = [mixed, workout(8, 135, deload: true)].loggedExercises[0].variants[0].sessions
        #expect(sessions.map(\.isDeload) == [true, false], "newest first: the deload, then the mixed day")
    }

    // MARK: - Records

    @Test func aDeloadCannotSetOrLowerARecord() throws {
        let records = try #require(RepRecords(sessions: [session(8, 245, deload: true), session(1, 225)]))
        #expect(records.rows.map(\.load) == [225], "the deload's 245 isn't a record")
        #expect(records.rows[0].lastDate == day(1))
    }

    @Test func onlyDeloadsMeansNoRecordsTable() {
        #expect(RepRecords(sessions: [session(1, 135, deload: true)]) == nil)
    }

    // MARK: - Progress chart

    @Test func chartPointsCarryTheDeloadMark() throws {
        let progress = try #require(LiftProgress(sessions: [session(8, 135, deload: true), session(1, 225)]))
        #expect(progress.sessions.map(\.isDeload) == [false, true])
    }

    @Test func aWeeksBestComesFromItsRealSessions() throws {
        // Same week: a heavy real day and a deload. The week is a real point
        // at the real day's number — even though the deload is logged later.
        let progress = try #require(LiftProgress(sessions: [session(4, 135, deload: true),
                                                            session(3, 225)]))
        let week = try #require(progress.weekly(calendar: calendar).first)
        #expect(week.isDeload == false)
        #expect(week.top == LiftProgress.estimatedMax(weight: 225, reps: 5))
        #expect(week.sets == 2, "the deload's sets still count in the bars")
    }

    @Test func aWeekOfOnlyDeloadsIsADeloadPoint() throws {
        let progress = try #require(LiftProgress(sessions: [session(4, 135, deload: true)]))
        #expect(progress.weekly(calendar: calendar).first?.isDeload == true)
    }
}
