//
//  DietPhase.swift
//  WorkoutTracker
//

import Foundation

// MARK: - Diet phase
//
// What you're eating for — cut, bulk, maintain, or no diet — as a timeline of
// switches. You only ever pick your *current* diet (Goals → Body); the app
// stamps the date, and there's no editing dates afterwards. That's the point:
// the history can't be rewritten, so a cut's numbers are a cut's numbers.
//
// A workout's or photo's diet is read off its date, never stored on it.
// Everything before the first switch has no diet and shows under ALL only.

enum Diet: String, Codable, CaseIterable, Identifiable {
    case cut, bulk, maintain
    /// "No diet" — a choice like the others, with its own streak and filter.
    /// Not `none`: that would read as `Optional.none` wherever a filter is a
    /// `Diet?`.
    case noDiet = "none"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cut:      "Cut"
        case .bulk:     "Bulk"
        case .maintain: "Maint"
        case .noDiet:   "None"
        }
    }

    /// Chart band and preset stamps.
    var stamp: String {
        switch self {
        case .cut:      "CUT"
        case .bulk:     "BULK"
        case .maintain: "MAINT"
        case .noDiet:   "NONE"
        }
    }

    /// How it reads in a sentence: "your cut ends today".
    var noun: String {
        switch self {
        case .cut:      "cut"
        case .bulk:     "bulk"
        case .maintain: "maintenance"
        case .noDiet:   "no-diet stretch"
        }
    }
}

/// The moment you changed diet. `date` is when you tapped, never typed.
struct DietSwitch: Codable, Equatable {
    var diet: Diet
    var date: Date
}

/// One stretch on one diet: from its switch's day up to (not including) the
/// next switch's day. `end == nil` is the diet you're on now.
struct DietPeriod: Equatable, Identifiable {
    let diet: Diet
    let start: Date
    let end: Date?

    var id: Date { start }

    func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: date)
        return day >= start && end.map { day < $0 } ?? true
    }
}

/// What tapping a diet would do — the confirmation's wording comes from this.
enum DietChange: Equatable {
    /// Already on it.
    case unchanged
    /// No diet set yet; this starts the timeline.
    case start
    /// Ends the current diet after `days` (DAY count, so ≥ 1).
    case switchFrom(Diet, days: Int)
    /// Today already has a switch; this changes it instead of adding one.
    case replaceToday
}

/// The switches, oldest first, and everything read off them.
struct DietTimeline: Equatable {
    let switches: [DietSwitch]

    init(_ switches: [DietSwitch]) {
        self.switches = switches.sorted { $0.date < $1.date }
    }

    var isEmpty: Bool { switches.isEmpty }
    var current: DietSwitch? { switches.last }

    /// The diet on that calendar day. A switch counts from the start of the
    /// day it was made, so the morning's workout belongs to an evening switch.
    func diet(on date: Date, calendar: Calendar = .current) -> Diet? {
        let day = calendar.startOfDay(for: date)
        return switches.last { calendar.startOfDay(for: $0.date) <= day }?.diet
    }

    func periods(calendar: Calendar = .current) -> [DietPeriod] {
        switches.indices.map { i in
            DietPeriod(diet: switches[i].diet,
                       start: calendar.startOfDay(for: switches[i].date),
                       end: i + 1 < switches.count
                            ? calendar.startOfDay(for: switches[i + 1].date) : nil)
        }
    }

    /// DAY N of the current diet: the switch day is DAY 1.
    func dayCount(now: Date = .now, calendar: Calendar = .current) -> Int? {
        guard let current else { return nil }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: current.date),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        return max(days, 0) + 1
    }

    /// `nil` filter (ALL) matches everything; a diet never matches a date
    /// before the first switch.
    func matches(_ date: Date, _ filter: Diet?, calendar: Calendar = .current) -> Bool {
        guard let filter else { return true }
        return diet(on: date, calendar: calendar) == filter
    }
}

// MARK: - Filtering

/// Anything with a date a diet can be read off.
protocol DietDated {
    var date: Date { get }
}

extension LoggedSession: DietDated {}
extension Workout: DietDated {}
extension MeasurementEntry: DietDated {}

extension DietTimeline {
    /// The items on that diet, in their order. `nil` (ALL) keeps everything.
    func filter<Item: DietDated>(_ items: [Item], _ diet: Diet?,
                                 calendar: Calendar = .current) -> [Item] {
        guard diet != nil else { return items }
        return items.filter { matches($0.date, diet, calendar: calendar) }
    }
}
