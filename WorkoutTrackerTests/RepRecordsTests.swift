//
//  RepRecordsTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// The Rep Records table. What matters: one row per load, the record is your
/// best and the date you *first* hit it, LAST is what you did the most recent
/// time you used that load, and a row a heavier load out-did is flagged.
struct RepRecordsTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func day(_ n: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: n))!
    }

    private func session(_ n: Int, _ kinds: [SetKind]) -> LoggedSession {
        LoggedSession(id: UUID(), date: day(n), sets: kinds.map { WorkoutSet(kind: $0) })
    }

    /// Newest first, the order `LoggedVariant` hands them over in.
    private func records(_ sessions: LoggedSession...) throws -> RepRecords {
        try #require(RepRecords(sessions: sessions.sorted { $0.date > $1.date }))
    }

    private func row(_ records: RepRecords, _ load: Double) throws -> RepRecords.Row {
        try #require(records.rows.first { $0.load == load })
    }

    // MARK: - Best and last

    @Test func bestAndLastPerWeight() throws {
        let records = try records(
            session(2, [.weighted(weight: 185, reps: 7), .weighted(weight: 135, reps: 10)]),
            session(9, [.weighted(weight: 185, reps: 8)]),
            session(16, [.weighted(weight: 185, reps: 6)])
        )

        #expect(records.style == .external)
        #expect(records.title == "Rep records")
        #expect(records.rows.map(\.load) == [185, 135])

        let top = try row(records, 185)
        #expect(top.best == 8)
        #expect(top.bestDate == day(9))
        #expect(top.last == 6)
        #expect(top.lastDate == day(16))

        let light = try row(records, 135)
        #expect(light.best == 10)
        #expect(light.last == 10)
    }

    @Test func tieKeepsTheEarliestDate() throws {
        let records = try records(
            session(2, [.weighted(weight: 185, reps: 8)]),
            session(9, [.weighted(weight: 185, reps: 8)])
        )
        let top = try row(records, 185)
        #expect(top.bestDate == day(2))
        #expect(top.lastDate == day(9))
    }

    @Test func lastIsTheSessionsBestAtThatLoad() throws {
        let records = try records(
            session(9, [.weighted(weight: 185, reps: 8), .weighted(weight: 185, reps: 5)])
        )
        #expect(try row(records, 185).last == 8)
    }

    // MARK: - Average

    @Test func averageIsTheMeanOfSessionBests() throws {
        let records = try records(
            session(2, [.weighted(weight: 185, reps: 8), .weighted(weight: 185, reps: 4)]),
            session(9, [.weighted(weight: 185, reps: 7)]),
            session(16, [.weighted(weight: 185, reps: 10)])
        )
        // 8 (not 6 — the back-off set doesn't count), 7, 10.
        let top = try row(records, 185)
        #expect(abs(top.average - 25.0 / 3) < 1e-9)
        #expect(records.averageText(top.average) == "8.3")
        #expect(records.averageText(8) == "8")
    }

    @Test func singleSessionAverageEqualsBestAndLast() throws {
        let records = try records(session(2, [.weighted(weight: 135, reps: 10)]))
        let light = try row(records, 135)
        #expect(light.average == 10)
        #expect(light.best == light.average && light.last == light.average)
    }

    @Test func holdAverageRoundsToTheSecond() throws {
        let records = try records(
            session(2, [.timed(seconds: 60, added: 0)]),
            session(9, [.timed(seconds: 75, added: 0)])
        )
        let bw = try row(records, 0)
        #expect(bw.average == 67.5)
        #expect(records.averageText(bw.average) == "1:08")
    }

    // MARK: - Beaten rows

    @Test func heavierWithMoreRepsBeatsARow() throws {
        let records = try records(session(2, [
            .weighted(weight: 185, reps: 8),
            .weighted(weight: 175, reps: 7),
            .weighted(weight: 135, reps: 12),
        ]))
        #expect(records.rows.map(\.isBeaten) == [false, true, false])
    }

    @Test func equalRepsAtHeavierAlsoBeats() throws {
        let records = try records(session(2, [
            .weighted(weight: 185, reps: 7),
            .weighted(weight: 175, reps: 7),
        ]))
        #expect(try row(records, 175).isBeaten)
        #expect(try !row(records, 185).isBeaten)
    }

    // MARK: - Bodyweight and timed

    @Test func bodyweightRowsIncludeBW() throws {
        let records = try records(session(2, [
            .bodyweight(reps: 12, added: 0),
            .bodyweight(reps: 5, added: 25),
        ]))
        #expect(records.style == .bodyweight)
        #expect(records.rows.map(\.load) == [25, 0])
        #expect(records.loadText(0) == "BW")
        #expect(records.loadText(25) == "+25 lb")
        #expect(try !row(records, 0).isBeaten)
    }

    @Test func assistanceRanksLikeTheChart() throws {
        let records = try records(session(2, [
            .bodyweight(reps: 6, added: -60),
            .bodyweight(reps: 8, added: -40),
        ]))
        #expect(records.rows.map(\.load) == [-40, -60])
        #expect(try row(records, -60).isBeaten)
        #expect(records.loadText(-40) == "−40 lb")
    }

    @Test func timedHoldsByLoad() throws {
        let records = try records(session(2, [
            .timed(seconds: 90, added: 0),
            .timed(seconds: 45, added: 25),
            .timed(seconds: 60, added: 0),
        ]))
        #expect(records.style == .timed)
        #expect(records.title == "Hold records")
        #expect(records.rows.map(\.load) == [25, 0])
        #expect(try row(records, 0).best == 90)
        #expect(records.valueText(90) == "1:30")
    }

    // MARK: - Odd input

    @Test func strayStyleIsIgnored() throws {
        let records = try records(session(2, [
            .weighted(weight: 185, reps: 5),
            .weighted(weight: 185, reps: 5),
            .weighted(weight: 185, reps: 5),
            .timed(seconds: 60, added: 0),
        ]))
        #expect(records.style == .external)
        #expect(records.rows.count == 1)
    }

    @Test func nothingPerformedIsNil() {
        let blank = session(2, [.weighted(weight: 185, reps: 0), .bodyweight(reps: 0, added: 0)])
        #expect(RepRecords(sessions: [blank]) == nil)
    }

    @Test func fractionalLoadsStaySeparate() throws {
        let records = try records(session(2, [
            .weighted(weight: 135, reps: 10),
            .weighted(weight: 137.5, reps: 9),
        ]))
        #expect(records.rows.count == 2)
        #expect(records.loadText(137.5) == "137.5 lb")
        #expect(records.loadText(135) == "135 lb")
    }
}
