//
//  RecordAgeTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// The AGE column: always one unit, rounded to the nearest, so it stays a
/// short number — never "1W 3D".
struct RecordAgeTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 24, hour: 15))!
    }

    private func ago(_ days: Int) -> Date {
        calendar.date(byAdding: .day, value: -days, to: now)!
    }

    @Test(arguments: [
        (0, "TODAY"), (1, "1D"), (6, "6D"),
        (7, "1W"), (10, "1W"), (11, "2W"), (29, "4W"),
        (30, "1MO"), (45, "1MO"), (46, "2MO"), (334, "11MO"),
        (350, "11MO"), (351, "1Y"), (365, "1Y"), (730, "2Y"),
    ])
    func roundsToOneUnit(daysAgo: Int, expected: String) {
        #expect(ago(daysAgo).bpAge(now: now, calendar: calendar) == expected)
    }
}
