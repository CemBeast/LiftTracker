//
//  PhotoCalendar.swift
//  WorkoutTracker
//

import Foundation

// The Photos screen's data: its own month grid (photo days never mark the
// training calendar) and the compare screen's default pair. Same shape as
// `TrainingCalendar.swift` so the two calendars lay out alike.

/// One square on the photo calendar.
struct PhotoDay: Identifiable {
    /// Midnight, local time.
    let date: Date
    /// That day's entries with photos, newest first. Usually zero or one.
    let entries: [MeasurementEntry]

    var id: Date { date }

    /// How many of front/side/back the day has, across its entries — the
    /// number stamped on the cell.
    var poseCount: Int {
        PhotoPose.allCases.count { pose in entries.contains { $0.photo(for: pose) != nil } }
    }
}

struct PhotoMonth: Identifiable {
    /// Midnight on the 1st.
    let start: Date
    /// Day 1 through the last of the month.
    let days: [PhotoDay]
    /// Blank cells before day 1, from the locale's `firstWeekday`.
    let leadingBlanks: Int

    var id: Date { start }

    /// `AUG 2026`
    var title: String {
        start.formatted(.dateTime.month(.abbreviated).year()
            .locale(Locale(identifier: "en_US_POSIX"))).uppercased()
    }
}

extension Collection<MeasurementEntry> {

    /// Days with at least one photo, oldest first.
    func photoDays(calendar: Calendar = .current) -> [PhotoDay] {
        Dictionary(grouping: filter(\.hasPhotos)) { calendar.startOfDay(for: $0.date) }
            .map { PhotoDay(date: $0.key, entries: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.date < $1.date }
    }

    /// Every month from the first photo through `end`, no holes. Empty when
    /// there are no photos — unlike the training calendar, there's nothing to
    /// show an empty month for.
    func photoMonths(through end: Date = .now, calendar: Calendar = .current) -> [PhotoMonth] {
        let byDay = Dictionary(uniqueKeysWithValues: photoDays(calendar: calendar).map { ($0.date, $0) })
        guard let firstDay = byDay.keys.min() else { return [] }
        let last = Swift.max(byDay.keys.max() ?? firstDay, calendar.startOfDay(for: end))

        guard var cursor = calendar.dateInterval(of: .month, for: firstDay)?.start,
              let final = calendar.dateInterval(of: .month, for: last)?.start
        else { return [] }

        var months: [PhotoMonth] = []
        while cursor <= final {
            let length = calendar.range(of: .day, in: .month, for: cursor)?.count ?? 30
            let days = (0..<length).compactMap { offset -> PhotoDay? in
                guard let raw = calendar.date(byAdding: .day, value: offset, to: cursor) else { return nil }
                // Re-normalised for DST, as in `trainingMonths`.
                let date = calendar.startOfDay(for: raw)
                return byDay[date] ?? PhotoDay(date: date, entries: [])
            }
            let weekday = calendar.component(.weekday, from: cursor)
            months.append(PhotoMonth(start: cursor, days: days,
                                     leadingBlanks: (weekday - calendar.firstWeekday + 7) % 7))
            guard let next = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
            cursor = next
        }
        return months
    }

    /// Entries holding a photo of `pose`, newest first — the compare
    /// screen's date picker.
    func entries(with pose: PhotoPose) -> [MeasurementEntry] {
        filter { $0.photo(for: pose) != nil }.sorted { $0.date > $1.date }
    }

    /// Where compare opens: the first and latest photos of a pose — the
    /// longest stretch you have. `nil` with fewer than two.
    func defaultComparePair(_ pose: PhotoPose) -> (MeasurementEntry, MeasurementEntry)? {
        let all = entries(with: pose)
        guard all.count >= 2, let newest = all.first, let oldest = all.last else { return nil }
        return (oldest, newest)
    }
}

// MARK: - Diet presets

/// A one-tap pair for Compare, read off the diet timeline: `first` is the
/// earlier photo, `second` the later.
struct ComparePreset: Identifiable, Equatable {
    let title: String
    let first: UUID
    let second: UUID

    var id: String { title }
}

extension Collection<MeasurementEntry> {

    /// Pairs that make sense against your diets, for one pose, newest first:
    ///
    /// 1. THIS CUT — the current diet's first photo → its latest.
    /// 2. LAST BULK — the diet before it, first → last.
    /// 3. BULK END → CUT — the last photo of that diet → the latest now.
    /// 4. LAST X — for every other diet (the current one's earlier stretch
    ///    included), its most recent finished stretch, first → last.
    ///
    /// A stretch's photos are the ones taken inside it — a photo from the
    /// week before a cut isn't the cut's start. A pair without two distinct
    /// photos is left out.
    func comparePresets(_ pose: PhotoPose, timeline: DietTimeline,
                        calendar: Calendar = .current) -> [ComparePreset] {
        let periods = timeline.periods(calendar: calendar)
        guard let current = periods.last else { return [] }
        let photos = entries(with: pose).reversed() as [MeasurementEntry]   // oldest first
        func inside(_ period: DietPeriod) -> [MeasurementEntry] {
            photos.filter { period.contains($0.date, calendar: calendar) }
        }

        var presets: [ComparePreset] = []
        func add(_ title: String, _ a: MeasurementEntry?, _ b: MeasurementEntry?) {
            guard let a, let b, a.id != b.id else { return }
            presets.append(ComparePreset(title: title, first: a.id, second: b.id))
        }

        let now = inside(current)
        add("THIS \(current.diet.stamp)", now.first, now.last)

        let previous = periods.count >= 2 ? periods[periods.count - 2] : nil
        if let previous {
            let then = inside(previous)
            add("LAST \(previous.diet.stamp)", then.first, then.last)
            add("\(previous.diet.stamp) END → \(current.diet.stamp)", then.last, now.last)
        }

        for diet in Diet.allCases where diet != previous?.diet {
            guard let stretch = periods.dropLast().last(where: { $0.diet == diet }) else { continue }
            let shots = inside(stretch)
            add("LAST \(diet.stamp)", shots.first, shots.last)
        }
        return presets
    }
}
