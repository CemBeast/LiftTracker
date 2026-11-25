//
//  LiftProgressTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// The progress chart's numbers. What matters: the line moves only when your
/// best set got harder, the bars move only when you did more, and all three
/// set shapes reduce the same way.
struct LiftProgressTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.firstWeekday = 1   // Sunday
        return calendar
    }()

    /// Nov 2026: the 1st is a Sunday.
    private func day(_ n: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: n))!
    }

    private func session(_ n: Int, _ kinds: [SetKind]) -> LoggedSession {
        LoggedSession(id: UUID(), date: day(n), sets: kinds.map { WorkoutSet(kind: $0) })
    }

    // MARK: - Weighted

    @Test func aFourthSetMovesTheBarsNotTheLine() throws {
        let three = Array(repeating: SetKind.weighted(weight: 40, reps: 15), count: 3)
        let progress = try #require(LiftProgress(sessions: [
            session(2, three),
            session(9, three + [.weighted(weight: 40, reps: 15)]),
        ]))

        #expect(progress.metric == .estimatedMax)
        let (before, after) = (progress.sessions[0], progress.sessions[1])
        #expect(before.top == after.top)
        #expect(before.top == 60)                 // 40 × (1 + 15/30)
        #expect((before.sets, after.sets) == (3, 4))
        #expect((before.total, after.total) == (45, 60))
    }

    @Test func heavierForFewerRepsCanStillBeProgress() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.weighted(weight: 40, reps: 15)]),
            session(9, [.weighted(weight: 50, reps: 10)]),
        ]))
        #expect(progress.sessions[1].top > progress.sessions[0].top)
    }

    @Test func theLineFollowsTheBestSetNotTheAverage() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.weighted(weight: 100, reps: 5), .weighted(weight: 60, reps: 10)]),
        ]))
        #expect(progress.sessions[0].top == LiftProgress.estimatedMax(weight: 100, reps: 5))
    }

    @Test func aSingleIsItsOwnMax() {
        #expect(LiftProgress.estimatedMax(weight: 225, reps: 1) == 225)
    }

    // MARK: - Bodyweight

    @Test func bodyweightTracksReps() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.bodyweight(reps: 8), .bodyweight(reps: 6)]),
        ]))

        #expect(progress.metric == .reps)
        let point = progress.sessions[0]
        #expect((point.top, point.added, point.sets, point.total) == (8, 0, 2, 14))
    }

    @Test func aBeltedSetOutranksMoreRepsWithout() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.bodyweight(reps: 12), .bodyweight(reps: 5, added: 25)]),
        ]))
        let point = progress.sessions[0]
        #expect((point.top, point.added) == (5, 25))
    }

    @Test func lessAssistanceIsTheHarderSet() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.bodyweight(reps: 10, added: -60), .bodyweight(reps: 6, added: -40)]),
        ]))
        let point = progress.sessions[0]
        #expect((point.top, point.added) == (6, -40))
    }

    // MARK: - Timed

    @Test func timedTracksTheLongestHoldAndTotalTime() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.timed(seconds: 45), .timed(seconds: 60), .timed(seconds: 30)]),
        ]))

        #expect(progress.metric == .seconds)
        let point = progress.sessions[0]
        #expect((point.top, point.sets, point.total) == (60, 3, 135))
    }

    @Test func aWeightedHoldOutranksALongerPlainOne() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.timed(seconds: 90), .timed(seconds: 40, added: 25)]),
        ]))
        let point = progress.sessions[0]
        #expect((point.top, point.added) == (40, 25))
    }

    // MARK: - What doesn't count

    @Test func blankRowsAreNotSets() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.weighted(weight: 40, reps: 10), .weighted(weight: 0, reps: 0)]),
            session(9, [.weighted(weight: 0, reps: 0)]),
        ]))
        #expect(progress.sessions.count == 1)
        #expect(progress.sessions[0].sets == 1)
    }

    @Test func nothingPerformedMeansNoChart() {
        #expect(LiftProgress(sessions: [session(2, [.timed(seconds: 0)])]) == nil)
        #expect(LiftProgress(sessions: []) == nil)
    }

    @Test func strayShapesAreIgnored() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.bodyweight(reps: 8), .bodyweight(reps: 8), .timed(seconds: 300)]),
        ]))
        #expect(progress.metric == .reps)
        #expect(progress.sessions[0].sets == 2)
    }

    // MARK: - Ordering and weeks

    @Test func sessionsComeOutOldestFirst() throws {
        // LoggedVariant hands them over newest first.
        let progress = try #require(LiftProgress(sessions: [
            session(9, [.bodyweight(reps: 10)]),
            session(2, [.bodyweight(reps: 8)]),
        ]))
        #expect(progress.sessions.map(\.date) == [day(2), day(9)])
    }

    @Test func weeksTakeTheHardestSetAndSumTheWork() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.weighted(weight: 100, reps: 5), .weighted(weight: 100, reps: 5)]),
            session(5, [.weighted(weight: 110, reps: 5)]),
            session(10, [.weighted(weight: 105, reps: 5)]),
        ]))

        let weeks = progress.weekly(calendar: calendar)
        #expect(weeks.map(\.date) == [day(1), day(8)])
        #expect(weeks[0].top == LiftProgress.estimatedMax(weight: 110, reps: 5))
        #expect((weeks[0].sets, weeks[0].total) == (3, 15))
        #expect(weeks[1].sets == 1)
    }

    // MARK: - Load modes

    @Test func aMixedDayAppearsInBothModesWithItsOwnSets() throws {
        let modes = try #require(LiftProgress.Modes(sessions: [
            session(2, [.bodyweight(reps: 12), .bodyweight(reps: 10),
                        .bodyweight(reps: 5, added: 25), .bodyweight(reps: 4, added: 25),
                        .bodyweight(reps: 3, added: 25)]),
        ]))

        #expect(modes.available == [.bodyweight, .loaded])
        let bare = try #require(modes.byMode[.bodyweight]?.sessions.first)
        let belted = try #require(modes.byMode[.loaded]?.sessions.first)
        #expect((bare.top, bare.sets) == (12, 2))
        #expect((belted.top, belted.value, belted.sets) == (25, 5, 3))
    }

    @Test func loadModePlotsTheWeightAndKeepsTheRepsAside() throws {
        let progress = try #require(LiftProgress(sessions: [
            session(2, [.bodyweight(reps: 8, added: 25), .bodyweight(reps: 11, added: 25)]),
            session(9, [.bodyweight(reps: 5, added: 45), .bodyweight(reps: 11, added: 25)]),
        ], mode: .loaded))

        #expect((progress.metric, progress.unit) == (.load, .reps))
        // Best reps at the one weight; then the heavier set wins despite fewer reps.
        #expect(progress.sessions.map(\.top) == [25, 45])
        #expect(progress.sessions.map(\.value) == [11, 5])
        #expect(progress.sessions.map(\.sets) == [2, 2])
    }

    @Test func timedHoldsSplitTheSameWay() throws {
        let modes = try #require(LiftProgress.Modes(sessions: [
            session(2, [.timed(seconds: 60), .timed(seconds: 30, added: 20)]),
        ]))
        let loaded = try #require(modes.byMode[.loaded])
        #expect((loaded.metric, loaded.unit) == (.load, .seconds))
        #expect(loaded.sessions.first?.value == 30)
        #expect(modes.byMode[.bodyweight]?.sessions.first?.top == 60)
    }

    @Test func assistOnlyAppearsWhenLogged() throws {
        let without = try #require(LiftProgress.Modes(sessions: [
            session(2, [.bodyweight(reps: 10), .bodyweight(reps: 5, added: 25)]),
        ]))
        #expect(!without.available.contains(.assisted))

        let with = try #require(LiftProgress.Modes(sessions: [
            session(2, [.bodyweight(reps: 10), .bodyweight(reps: 8, added: -40)]),
        ]))
        #expect(with.available == [.bodyweight, .assisted])
        // Assisted keeps reps on the line.
        #expect(with.byMode[.assisted]?.metric == .reps)
    }

    @Test func opensOnTheNewestSessionsMode() throws {
        let modes = try #require(LiftProgress.Modes(sessions: [
            session(2, [.bodyweight(reps: 5, added: 25)]),
            session(9, [.bodyweight(reps: 12)]),
        ]))
        #expect(modes.latest == .bodyweight)
    }

    @Test func aMixedSessionOpensOnItsBestSetsMode() throws {
        let mixed = session(2, [.bodyweight(reps: 12), .bodyweight(reps: 5, added: 25)])
        let assisted = session(9, [.bodyweight(reps: 10), .bodyweight(reps: 8, added: -40)])
        let modes = try #require(LiftProgress.Modes(sessions: [mixed, assisted]))

        #expect(modes.mode(of: mixed.id) == .loaded)
        #expect(modes.mode(of: assisted.id) == .bodyweight)   // 0 outranks −40
    }

    @Test func aWeekPointOpensItsBestSession() throws {
        let easy = session(2, [.bodyweight(reps: 8)])
        let hard = session(4, [.bodyweight(reps: 15)])
        let progress = try #require(LiftProgress(sessions: [easy, hard]))

        #expect(progress.sessions.map(\.session) == [easy.id, hard.id])
        #expect(progress.weekly(calendar: calendar).first?.session == hard.id)
    }

    @Test func barbellLiftsHaveNoModes() throws {
        let modes = try #require(LiftProgress.Modes(sessions: [
            session(2, [.weighted(weight: 100, reps: 5)]),
        ]))
        #expect(modes.byMode.isEmpty)
        #expect(modes.latest == nil)
        #expect(modes.series(nil).metric == .estimatedMax)
    }
}

/// Paging the chart. Windows must land on the 1st of a month and never page
/// past your history or into the future.
struct ProgressRangeTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func date(_ month: Int, _ day: Int, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    @Test func aDragComesToRestOnTheNearestFirst() {
        #expect(ProgressRange.month.nearestStart(to: date(11, 10), calendar: calendar) == date(11, 1))
        #expect(ProgressRange.month.nearestStart(to: date(11, 20), calendar: calendar) == date(12, 1))
    }

    @Test func theNewestWindowEndsWithThisMonth() {
        let now = date(11, 7)
        #expect(ProgressRange.month.latestStart(now: now, calendar: calendar) == date(11, 1))
        #expect(ProgressRange.halfYear.latestStart(now: now, calendar: calendar) == date(6, 1))
        #expect(ProgressRange.halfYear.interval(from: date(6, 1), calendar: calendar).end == date(12, 1))
    }

    @Test func theOldestWindowHoldsTheFirstSession() {
        let now = date(11, 7)
        #expect(ProgressRange.month.earliestStart(first: date(3, 14), now: now, calendar: calendar)
                == date(3, 1))
        // Three weeks of history still gets a whole six-month window, not one
        // that starts in the future of it.
        #expect(ProgressRange.halfYear.earliestStart(first: date(10, 20), now: now, calendar: calendar)
                == date(6, 1))
        #expect(ProgressRange.month.earliestStart(first: nil, now: now, calendar: calendar)
                == date(11, 1))
    }

    @Test func monthlyAndWeeklyPoints() throws {
        let progress = try #require(LiftProgress(sessions: [
            LoggedSession(id: UUID(), date: date(11, 2), sets: [WorkoutSet(kind: .bodyweight(reps: 8))]),
            LoggedSession(id: UUID(), date: date(11, 4), sets: [WorkoutSet(kind: .bodyweight(reps: 9))]),
        ]))
        #expect(progress.points(for: .month, calendar: calendar).count == 2)
        #expect(progress.points(for: .halfYear, calendar: calendar).count == 1)
    }
}
