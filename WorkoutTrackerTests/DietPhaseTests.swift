//
//  DietPhaseTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// The diet timeline: append-only switches stamped by the app, a same-day
/// mistake fixable that day, and a diet for every date on or after the first.
@MainActor
struct DietPhaseTests {

    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }()

    private func date(_ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func goals(_ steps: [(Diet, Date)]) -> Goals {
        var goals = Goals()
        for (diet, date) in steps { goals.switchDiet(to: diet, now: date, calendar: calendar) }
        return goals
    }

    // MARK: - Switching

    @Test func switchAppends() {
        let g = goals([(.cut, date(3, 1)), (.bulk, date(6, 1))])
        #expect(g.dietSwitches == [DietSwitch(diet: .cut, date: date(3, 1)),
                                   DietSwitch(diet: .bulk, date: date(6, 1))])
    }

    @Test func sameDietIsNoOp() {
        let g = goals([(.cut, date(3, 1)), (.cut, date(3, 9))])
        #expect(g.dietSwitches == [DietSwitch(diet: .cut, date: date(3, 1))])
    }

    @Test func sameDayReplaces() {
        let g = goals([(.cut, date(3, 1)), (.bulk, date(6, 1, hour: 8)), (.maintain, date(6, 1, hour: 20))])
        #expect(g.dietSwitches.map(\.diet) == [.cut, .maintain])
        #expect(g.dietSwitches.last?.date == date(6, 1, hour: 8))
    }

    /// Replacing today's switch with the diet you were already on undoes it,
    /// so the old streak carries on.
    @Test func sameDayReplaceBackMerges() {
        let g = goals([(.cut, date(3, 1)), (.bulk, date(6, 1, hour: 8)), (.cut, date(6, 1, hour: 9))])
        #expect(g.dietSwitches == [DietSwitch(diet: .cut, date: date(3, 1))])
    }

    /// The very first switch replaced the same day stays a switch.
    @Test func firstSwitchReplacedSameDay() {
        let g = goals([(.cut, date(3, 1, hour: 8)), (.bulk, date(3, 1, hour: 9))])
        #expect(g.dietSwitches == [DietSwitch(diet: .bulk, date: date(3, 1, hour: 8))])
    }

    /// NONE is a diet like any other.
    @Test func firstSwitchCanBeNone() {
        let g = goals([(.noDiet, date(3, 1))])
        #expect(g.dietTimeline.current?.diet == Diet.noDiet)
        #expect(g.dietTimeline.dayCount(now: date(3, 3), calendar: calendar) == 3)
    }

    @Test func dietChangeCases() {
        let empty = Goals()
        #expect(empty.dietChange(to: .cut, now: date(3, 1), calendar: calendar) == .start)

        let g = goals([(.cut, date(3, 1))])
        #expect(g.dietChange(to: .cut, now: date(3, 5), calendar: calendar) == .unchanged)
        #expect(g.dietChange(to: .bulk, now: date(3, 23), calendar: calendar) == .switchFrom(.cut, days: 23))
        #expect(g.dietChange(to: .bulk, now: date(3, 1, hour: 22), calendar: calendar) == .replaceToday)
    }

    // MARK: - Timeline

    /// Calendar days, not instants: a switch at 8pm owns that morning's workout.
    @Test func dietOnDateUsesCalendarDays() {
        let t = goals([(.cut, date(3, 1)), (.bulk, date(6, 1, hour: 20))]).dietTimeline
        #expect(t.diet(on: date(6, 1, hour: 7), calendar: calendar) == .bulk)
        #expect(t.diet(on: date(5, 31, hour: 23), calendar: calendar) == .cut)
    }

    @Test func beforeFirstSwitchIsNil() {
        let t = goals([(.cut, date(3, 1))]).dietTimeline
        #expect(t.diet(on: date(2, 28), calendar: calendar) == nil)
    }

    @Test func periodsChainEnds() {
        let t = goals([(.cut, date(3, 1)), (.bulk, date(6, 1)), (.noDiet, date(9, 1))]).dietTimeline
        let periods = t.periods(calendar: calendar)
        #expect(periods.map(\.diet) == [.cut, .bulk, .noDiet])
        #expect(periods[0].start == calendar.startOfDay(for: date(3, 1)))
        #expect(periods[0].end == calendar.startOfDay(for: date(6, 1)))
        #expect(periods[2].end == nil)
        #expect(periods[0].contains(date(5, 31, hour: 23), calendar: calendar))
        #expect(!periods[0].contains(date(6, 1, hour: 1), calendar: calendar))
    }

    @Test func dayCountStartsAtOne() {
        let t = goals([(.cut, date(3, 1, hour: 20))]).dietTimeline
        #expect(t.dayCount(now: date(3, 1, hour: 21), calendar: calendar) == 1)
        #expect(t.dayCount(now: date(3, 23), calendar: calendar) == 23)
        #expect(DietTimeline([]).dayCount(now: date(3, 1), calendar: calendar) == nil)
    }

    @Test func matchesAllAndFilters() {
        let t = goals([(.cut, date(3, 1))]).dietTimeline
        #expect(t.matches(date(2, 1), nil, calendar: calendar))
        #expect(!t.matches(date(2, 1), .cut, calendar: calendar))
        #expect(t.matches(date(3, 2), .cut, calendar: calendar))
        #expect(!t.matches(date(3, 2), .bulk, calendar: calendar))
    }

    // MARK: - Filtering

    @Test func filtersSessionsByDiet() {
        let t = goals([(.cut, date(3, 1)), (.bulk, date(6, 1))]).dietTimeline
        let sessions = [date(2, 1), date(3, 5), date(6, 2)].map {
            LoggedSession(id: UUID(), date: $0, sets: [])
        }
        #expect(t.filter(sessions, nil, calendar: calendar).count == 3)
        #expect(t.filter(sessions, .cut, calendar: calendar).map(\.date) == [date(3, 5)])
        #expect(t.filter(sessions, .maintain, calendar: calendar).isEmpty)
    }

    // MARK: - Photo compare presets

    private func photo(_ date: Date, _ poses: [PhotoPose] = [.front]) -> MeasurementEntry {
        var e = MeasurementEntry(date: date, values: [:])
        for pose in poses { e.setPhoto("\(UUID().uuidString).jpg", for: pose) }
        return e
    }

    private func presets(_ entries: [MeasurementEntry], _ steps: [(Diet, Date)],
                         pose: PhotoPose = .front) -> [ComparePreset] {
        entries.comparePresets(pose, timeline: goals(steps).dietTimeline, calendar: calendar)
    }

    @Test func presetsForCutThenBulk() {
        let e = [photo(date(3, 2)), photo(date(4, 1)), photo(date(5, 30)),
                 photo(date(6, 2)), photo(date(7, 1))]
        let p = presets(e, [(.cut, date(3, 1)), (.bulk, date(6, 1))])
        #expect(p.map(\.title) == ["THIS BULK", "LAST CUT", "CUT END → BULK"])
        #expect(p[0].first == e[3].id && p[0].second == e[4].id)
        #expect(p[1].first == e[0].id && p[1].second == e[2].id)
        #expect(p[2].first == e[2].id && p[2].second == e[4].id)
    }

    @Test func presetSkipsPeriodWithOnePhoto() {
        let e = [photo(date(3, 2)), photo(date(5, 30)), photo(date(6, 2))]
        let p = presets(e, [(.cut, date(3, 1)), (.bulk, date(6, 1))])
        #expect(p.map(\.title) == ["LAST CUT", "CUT END → BULK"])
    }

    /// A photo before the cut began isn't the cut's start.
    @Test func presetIgnoresPhotosOutsidePeriod() {
        let e = [photo(date(2, 1)), photo(date(3, 2)), photo(date(5, 30))]
        let p = presets(e, [(.cut, date(3, 1))])
        #expect(p.map(\.title) == ["THIS CUT"])
        #expect(p[0].first == e[1].id)
    }

    @Test func presetsNeedThePose() {
        let e = [photo(date(3, 2)), photo(date(5, 30))]
        #expect(presets(e, [(.cut, date(3, 1))], pose: .side).isEmpty)
    }

    /// Cut, bulk, cut again: this cut can be set against the last one.
    @Test func presetsOfferTheOlderSameDiet() {
        let e = [photo(date(1, 2)), photo(date(2, 20)), photo(date(3, 2)), photo(date(5, 30)),
                 photo(date(6, 2)), photo(date(7, 1))]
        let p = presets(e, [(.cut, date(1, 1)), (.bulk, date(3, 1)), (.cut, date(6, 1))])
        #expect(p.map(\.title) == ["THIS CUT", "LAST BULK", "BULK END → CUT", "LAST CUT"])
        #expect(p[3].first == e[0].id && p[3].second == e[1].id)
    }

    @Test func noTimelineNoPresets() {
        #expect(presets([photo(date(3, 2)), photo(date(5, 30))], []).isEmpty)
    }

    // MARK: - Decoding

    @Test func decodesOldGoalsWithoutDiet() throws {
        let g = try JSONDecoder().decode(Goals.self, from: Data(#"{"weeklyCardioMinutes": 90}"#.utf8))
        #expect(g.dietSwitches.isEmpty)
        #expect(g.weeklyCardioMinutes == 90)
    }

    @Test func roundTripsAndDropsUnknownDiet() throws {
        let g = goals([(.cut, date(3, 1)), (.bulk, date(6, 1))])
        let data = try JSONEncoder().encode(g)
        #expect(try JSONDecoder().decode(Goals.self, from: data).dietSwitches == g.dietSwitches)

        var json = String(decoding: data, as: UTF8.self)
        json = json.replacingOccurrences(of: #""bulk""#, with: #""keto""#)
        let back = try JSONDecoder().decode(Goals.self, from: Data(json.utf8))
        #expect(back.dietSwitches.map(\.diet) == [.cut])
    }
}
