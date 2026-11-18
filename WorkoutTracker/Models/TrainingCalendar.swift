//
//  TrainingCalendar.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/26/26.
//

import Foundation

// The Calendar screen's data, folded here rather than in the view for the same
// reason as `splitShares`: the month grid, the tile preview and any future
// streak readout all have to agree about what counts as a trained day.

/// One square on a month grid.
struct TrainingDay: Identifiable {

    /// Midnight, local time — the same key the workouts were bucketed by.
    let date: Date
    /// Everything logged that day, earliest first. Usually zero or one.
    let workouts: [Workout]

    var id: Date { date }

    var isTrained: Bool { !workouts.isEmpty }

    /// What the cell is stamped with. The first session of the day wins when
    /// there were two — a cell is one square and can only carry one mark, and
    /// `workouts.count` is there for the view to flag the doubles.
    var split: Split? { workouts.first?.split }
}

/// One month, ready to lay out in a seven-column grid.
struct TrainingMonth: Identifiable {

    /// Midnight on the 1st.
    let start: Date
    /// Day 1 through the last of the month. Never empty.
    let days: [TrainingDay]
    /// Empty cells to draw before day 1 so it lands under its weekday column.
    /// Respects the locale's `firstWeekday`, so this is 0...6, not a fixed
    /// Monday assumption.
    let leadingBlanks: Int

    var id: Date { start }

    /// `AUG 2026`
    var title: String {
        start.formatted(.dateTime.month(.abbreviated).year()
            .locale(Locale(identifier: "en_US_POSIX"))).uppercased()
    }

    var trainedDayCount: Int { days.count(where: \.isTrained) }

    /// Sessions, not days — two workouts on one date count twice here and once
    /// above.
    var sessionCount: Int { days.reduce(0) { $0 + $1.workouts.count } }
}

extension Collection<Workout> {

    /// Every month from the first session through `end`, oldest first, with no
    /// holes: a month you didn't train still comes back, empty. Scrolling past
    /// a blank August is the point — it's what makes the streaks legible.
    ///
    /// `calendar` and `end` are injectable so the tests can pin a timezone and
    /// a "today" instead of running differently in December.
    func trainingMonths(through end: Date = .now,
                        calendar: Calendar = .current) -> [TrainingMonth] {

        let byDay = Dictionary(grouping: self) { calendar.startOfDay(for: $0.date) }
        let today = calendar.startOfDay(for: end)

        // A workout can be back-dated, and nothing stops it being dated ahead
        // either, so the range is bounded by the data as well as by today.
        // Qualified: inside a `Collection` extension, bare `min`/`max` bind to
        // the collection's own methods rather than the free functions.
        let first = Swift.min(byDay.keys.min() ?? today, today)
        let last  = Swift.max(byDay.keys.max() ?? today, today)

        guard var cursor = calendar.dateInterval(of: .month, for: first)?.start,
              let final  = calendar.dateInterval(of: .month, for: last)?.start
        else { return [] }

        var months: [TrainingMonth] = []
        while cursor <= final {
            months.append(Self.month(startingAt: cursor, byDay: byDay, calendar: calendar))
            guard let next = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
            cursor = next
        }
        return months
    }

    private static func month(startingAt start: Date,
                              byDay: [Date: [Workout]],
                              calendar: Calendar) -> TrainingMonth {

        let length = calendar.range(of: .day, in: .month, for: start)?.count ?? 30

        let days = (0..<length).compactMap { offset -> TrainingDay? in
            guard let raw = calendar.date(byAdding: .day, value: offset, to: start)
            else { return nil }
            // Re-normalised because adding days keeps the wall clock, and a DST
            // shift can land 00:00 + 1 day on 23:00 of the same day. The bucket
            // keys are all `startOfDay`, so the lookup has to be too.
            let date = calendar.startOfDay(for: raw)
            return TrainingDay(date: date,
                               workouts: byDay[date]?.sorted { $0.date < $1.date } ?? [])
        }

        let weekday = calendar.component(.weekday, from: start)
        let blanks = (weekday - calendar.firstWeekday + 7) % 7

        return TrainingMonth(start: start, days: days, leadingBlanks: blanks)
    }
}

// MARK: - Split identity
//
// Two lookups that together let any screen mark a split without a legend: which
// colour it takes, and what three letters go on it.

extension Collection<Workout> {

    /// Splits ranked by when you *first* trained them, oldest first — the index
    /// each one hands to `BP.Color.trace` and `BP.TraceFill.pattern`.
    ///
    /// First-logged rather than most-logged on purpose. Ranking by session
    /// count would re-colour your whole history every time the mix drifted:
    /// Push is cyan in August, amber by November, and the calendar's whole
    /// point — glancing at a month and reading its shape — is gone. Seniority
    /// is append-only, so training something new can add a colour but can never
    /// move one that already exists.
    var splitSeniority: [String: Int] {
        let debut = Dictionary(map { ($0.split.id, $0.date) },
                               uniquingKeysWith: Swift.min)

        // Id breaks ties so two splits first logged the same day don't swap
        // colours between launches on Dictionary ordering alone.
        let ranked = debut.sorted { ($0.value, $0.key) < ($1.value, $1.key) }

        return Dictionary(uniqueKeysWithValues:
            ranked.enumerated().map { ($0.element.key, $0.offset) })
    }

    /// A short uppercase stamp per split, keyed by split id — what a day cell
    /// is marked with when there's no room for "Arms & Shoulders".
    ///
    /// Prefixes grow until every split in *your* history is distinct, so Push
    /// and Pull come back as `PUS`/`PUL` rather than colliding on `P`. One
    /// length for all of them: the cells are a monospaced grid, and tokens of
    /// mixed width would read as noise.
    var splitTokens: [String: String] {
        let seeds = Dictionary(
            splitShares.map { ($0.split.id, Self.seed(for: $0.split.name)) },
            uniquingKeysWith: { first, _ in first }
        )

        // Two characters minimum — a lone `L` is unique but tells you nothing —
        // and three is the ceiling a cell can hold on an SE. Past that a
        // collision is left standing: the shade still separates the two, and it
        // takes two splits sharing three letters to get there.
        let width = (2...3).first { length in
            let stamps = seeds.values.map { $0.prefix(length) }
            return Set(stamps).count == seeds.count
        } ?? 3

        return seeds.mapValues { String($0.prefix(width)) }
    }

    /// Initials for a multi-word name, the whole word for a single one — so
    /// "Chest & Back" starts from `CB` and can't be shortened into `CHE`, which
    /// says nothing about the back half.
    private static func seed(for name: String) -> String {
        let words = name.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        guard !words.isEmpty else { return "?" }

        if words.count > 1 {
            return words.compactMap(\.first).map(String.init).joined().uppercased()
        }
        return words[0].uppercased()
    }
}
