//
//  PhotoCalendarTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// The photo calendar and the compare screen's default pair. Fixed timezone
/// and "today", like `TrainingCalendarTests`.
struct PhotoCalendarTests {

    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.firstWeekday = 1
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func entry(_ date: Date, _ poses: [PhotoPose], weight: Double? = nil) -> MeasurementEntry {
        var e = MeasurementEntry(date: date, values: weight.map { [.weight: $0] } ?? [:])
        for pose in poses { e.setPhoto("\(UUID().uuidString).jpg", for: pose) }
        return e
    }

    @Test func photoDaysGroupByLocalDayAndSkipNumberOnlyEntries() {
        let morning = entry(date(2026, 3, 2, hour: 7), [.front])
        let evening = entry(date(2026, 3, 2, hour: 20), [.side, .back])
        let numbers = entry(date(2026, 3, 4), [], weight: 180)

        let days = [morning, evening, numbers].photoDays(calendar: calendar)

        #expect(days.count == 1)
        #expect(days[0].date == calendar.startOfDay(for: date(2026, 3, 2)))
        #expect(days[0].entries.map(\.id) == [evening.id, morning.id])
        #expect(days[0].poseCount == 3)
    }

    @Test func photoMonthsAreContiguous() {
        let entries = [entry(date(2026, 1, 10), [.front]), entry(date(2026, 4, 3), [.back])]

        let months = entries.photoMonths(through: date(2026, 4, 20), calendar: calendar)

        #expect(months.map(\.title) == ["JAN 2026", "FEB 2026", "MAR 2026", "APR 2026"])
        #expect(months[1].days.allSatisfy { $0.entries.isEmpty })
        #expect(months[0].days.count == 31)
        // 1 Jan 2026 is a Thursday: four blanks before it in a Sunday-first week.
        #expect(months[0].leadingBlanks == 4)
        #expect(months[3].days[2].poseCount == 1)
    }

    @Test func noPhotosMeansNoMonths() {
        #expect([entry(date(2026, 1, 1), [], weight: 180)]
            .photoMonths(through: date(2026, 2, 1), calendar: calendar).isEmpty)
    }

    @Test func defaultPairNeedsTwoDays() throws {
        let only = entry(date(2026, 1, 1), [.front])
        #expect([only].defaultComparePair(.front) == nil)

        let middle = entry(date(2026, 2, 1), [.front, .side])
        let newest = entry(date(2026, 3, 1), [.front])
        let sideOnly = entry(date(2026, 4, 1), [.side])
        let all = [middle, newest, only, sideOnly]

        let pair = try #require(all.defaultComparePair(.front))
        #expect(pair.0.id == only.id)
        #expect(pair.1.id == newest.id)

        let side = try #require(all.defaultComparePair(.side))
        #expect(side.0.id == middle.id)
        #expect(side.1.id == sideOnly.id)
        #expect(all.defaultComparePair(.back) == nil)
    }
}
