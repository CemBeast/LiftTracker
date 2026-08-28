//
//  TrainingCalendarTests.swift
//  WorkoutTrackerTests
//
//  Created by Cem Beyenal on 8/26/26.
//

import Foundation
import Testing
@testable import WorkoutTracker

/// The calendar fold is all date arithmetic, which fails quietly and only in
/// certain months — an off-by-one in `leadingBlanks` shifts a whole grid a
/// column and still looks like a calendar. These pin a fixed timezone and a
/// fixed "today" so a run in December means the same thing as a run in August.
struct TrainingCalendarTests {

    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.firstWeekday = 1   // Sunday, as en_US
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func workout(_ date: Date, _ split: Split = .push) -> Workout {
        Workout(date: date, split: split)
    }

    // MARK: - Month range

    @Test func monthsRunUnbrokenFromTheFirstSessionToToday() {
        let months = [workout(date(2026, 5, 3))]
            .trainingMonths(through: date(2026, 8, 26), calendar: calendar)

        #expect(months.count == 4)                       // May, June, July, August
        #expect(months.first?.title == "MAY 2026")
        #expect(months.last?.title == "AUG 2026")
        #expect(months[1].trainedDayCount == 0)          // an untrained June still renders
    }

    @Test func anEmptyHistoryIsStillTheCurrentMonth() {
        let months = [Workout]().trainingMonths(through: date(2026, 8, 26), calendar: calendar)

        #expect(months.count == 1)
        #expect(months[0].title == "AUG 2026")
        #expect(months[0].days.count == 31)
    }

    @Test func aWorkoutDatedAheadOfTodayExtendsTheRange() {
        let months = [workout(date(2026, 10, 2))]
            .trainingMonths(through: date(2026, 8, 26), calendar: calendar)

        #expect(months.map(\.title) == ["AUG 2026", "SEP 2026", "OCT 2026"])
    }

    // MARK: - Grid shape

    @Test func everyMonthHasItsRealLength() {
        let months = [workout(date(2026, 1, 1))]
            .trainingMonths(through: date(2026, 3, 1), calendar: calendar)

        #expect(months.map(\.days.count) == [31, 28, 31])
    }

    @Test func leadingBlanksPutTheFirstUnderItsWeekday() {
        // 1 Aug 2026 is a Saturday: six blanks in a Sunday-first grid.
        let months = [workout(date(2026, 8, 1))]
            .trainingMonths(through: date(2026, 8, 26), calendar: calendar)

        #expect(months[0].leadingBlanks == 6)
    }

    @Test func aMondayFirstLocaleShiftsTheSameMonth() {
        var monday = calendar
        monday.firstWeekday = 2

        let months = [workout(date(2026, 8, 1))]
            .trainingMonths(through: date(2026, 8, 26), calendar: monday)

        #expect(months[0].leadingBlanks == 5)
    }

    // MARK: - Bucketing

    @Test func sessionsLandOnTheirOwnDay() {
        let months = [workout(date(2026, 8, 4)), workout(date(2026, 8, 20))]
            .trainingMonths(through: date(2026, 8, 26), calendar: calendar)

        let trained = months[0].days.filter(\.isTrained).map {
            calendar.component(.day, from: $0.date)
        }
        #expect(trained == [4, 20])
    }

    @Test func aLateNightSessionStaysOnItsOwnDate() {
        // 23:30 is the case a naive `date(byAdding:)` walk gets wrong when the
        // month crosses a DST boundary.
        let months = [workout(date(2026, 11, 2, hour: 23))]
            .trainingMonths(through: date(2026, 11, 30), calendar: calendar)

        let trained = months[0].days.filter(\.isTrained).map {
            calendar.component(.day, from: $0.date)
        }
        #expect(trained == [2])
    }

    @Test func twoSessionsInADayShareOneCellEarliestFirst() {
        let evening = workout(date(2026, 8, 4, hour: 18), .legs)
        let morning = workout(date(2026, 8, 4, hour: 7), .push)

        let months = [evening, morning]
            .trainingMonths(through: date(2026, 8, 26), calendar: calendar)
        let day = months[0].days.first { $0.isTrained }

        #expect(day?.workouts.count == 2)
        #expect(day?.split == Split.push)          // the cell takes the morning
        #expect(months[0].trainedDayCount == 1)    // one square...
        #expect(months[0].sessionCount == 2)       // ...two sessions
    }

    // MARK: - Split tokens

    @Test func collidingSplitsGrowUntilTheyAreDistinct() {
        let tokens = [workout(date(2026, 8, 3), .push),
                      workout(date(2026, 8, 5), .pull),
                      workout(date(2026, 8, 7), .legs)].splitTokens

        #expect(tokens[Split.push.id] == "PUS")
        #expect(tokens[Split.pull.id] == "PUL")
        #expect(tokens[Split.legs.id] == "LEG")
    }

    @Test func aLoneSplitStillGetsTwoLetters() {
        let tokens = [workout(date(2026, 8, 3), .legs)].splitTokens
        #expect(tokens == [Split.legs.id: "LE"])
    }

    @Test func multiWordSplitsUseTheirInitials() {
        let tokens = [workout(date(2026, 8, 3), .chestAndBack),
                      workout(date(2026, 8, 5), .armAndShoulders),
                      workout(date(2026, 8, 7), .push)].splitTokens

        #expect(tokens[Split.chestAndBack.id] == "CB")
        #expect(tokens[Split.armAndShoulders.id] == "AS")
        #expect(tokens[Split.push.id] == "PU")
    }

    @Test func everyBuiltInSplitGetsItsOwnToken() {
        let workouts = Split.builtIns.enumerated().map {
            workout(date(2026, 8, $0.offset + 1), $0.element)
        }
        let tokens = workouts.splitTokens

        #expect(tokens.count == Split.builtIns.count)
        #expect(Set(tokens.values).count == Split.builtIns.count)
    }
}

/// Colour assignment is append-only by contract: training something new may add
/// a colour but must never move one that already exists, or every calendar you
/// have already looked at silently re-colours itself.
struct SplitSeniorityTests {

    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 9))!
    }

    private func workout(_ date: Date, _ split: Split) -> Workout {
        Workout(date: date, split: split)
    }

    @Test func rankIsTheOrderYouFirstTrainedEachSplit() {
        let history = [workout(date(2026, 3, 1), .push),
                       workout(date(2026, 3, 3), .legs),
                       workout(date(2026, 3, 5), .pull)]

        #expect(history.splitSeniority == [Split.push.id: 0,
                                           Split.legs.id: 1,
                                           Split.pull.id: 2])
    }

    @Test func rankIgnoresHowOftenASplitIsTrained() {
        // Legs is logged five times to Push's one, and still ranks second.
        var history = [workout(date(2026, 3, 1), .push)]
        history += (2...6).map { workout(date(2026, 3, $0), .legs) }

        #expect(history.splitSeniority[Split.push.id] == 0)
        #expect(history.splitSeniority[Split.legs.id] == 1)
    }

    @Test func historyOrderDoesNotChangeTheRanking() {
        let workouts = [workout(date(2026, 3, 1), .push),
                        workout(date(2026, 3, 3), .legs),
                        workout(date(2026, 3, 5), .pull)]

        #expect(workouts.reversed().splitSeniority == workouts.splitSeniority)
    }

    @Test func aNewSplitAppendsWithoutMovingTheOthers() {
        let history = [workout(date(2026, 3, 1), .push),
                       workout(date(2026, 3, 3), .legs)]
        let later = history + [workout(date(2026, 4, 2), .pull)]

        for (id, rank) in history.splitSeniority {
            #expect(later.splitSeniority[id] == rank)
        }
        #expect(later.splitSeniority[Split.pull.id] == 2)
    }

    @Test func backDatingASessionIsTheOneThingThatCanReorder() {
        // Logging a session *earlier* than a split's debut is the documented
        // exception — it changes when you first trained it, so the rank follows.
        let history = [workout(date(2026, 3, 1), .push),
                       workout(date(2026, 3, 3), .legs)]
        let corrected = history + [workout(date(2026, 1, 9), .legs)]

        #expect(corrected.splitSeniority[Split.legs.id] == 0)
        #expect(corrected.splitSeniority[Split.push.id] == 1)
    }

    @Test func pastTheFifthSplitEverythingSharesTheOverflowColour() {
        #expect(BP.Color.trace(0) == BP.Color.traces[0])
        #expect(BP.Color.trace(4) == BP.Color.traces[4])
        #expect(BP.Color.trace(5) == BP.Color.traceOther)
        #expect(BP.Color.trace(9) == BP.Color.traceOther)
    }
}
