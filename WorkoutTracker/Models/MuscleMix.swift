//
//  MuscleMix.swift
//  WorkoutTracker
//

import Foundation

/// How far back Split Mix looks.
///
/// Rolling weeks, not the Sunday–Saturday ones Weekly Sets uses: this screen
/// describes recent training rather than grading a week, and a calendar week
/// would be nearly empty every Sunday.
enum MixRange: Hashable {
    case allTime
    case weeks(Int)

    /// The wheel's options, in order.
    static let options: [MixRange] = [.allTime] + (1...12).map(MixRange.weeks)

    var title: String {
        switch self {
        case .allTime:      "All time"
        case .weeks(1):     "Last 1 week"
        case .weeks(let n): "Last \(n) weeks"
        }
    }

    /// Midnight opening the range, or nil for all time. Today is one of the
    /// days: 1 week is today and the six before it. Stepped by calendar day so
    /// a clock change can't shift the edge by an hour.
    func start(now: Date, calendar: Calendar) -> Date? {
        guard case .weeks(let count) = self else { return nil }
        return calendar.date(byAdding: .day, value: -(count * 7 - 1),
                             to: calendar.startOfDay(for: now))
    }
}

/// One muscle's share of the sets in a stretch of training.
struct MuscleShare: Identifiable, Equatable {
    let muscle: MuscleGroup
    /// Counted sets, on halves — see `setsByMuscle`.
    let sets: Double
    /// Of all counted sets, 0…1.
    let fraction: Double
    /// Of the top muscle, 0…1. Scaled to the leader because, split 17 ways,
    /// bars drawn against the total would all be stubs.
    let barFraction: Double

    var id: MuscleGroup { muscle }
}

extension Collection<Workout> {

    func within(_ range: MixRange, now: Date = .now, calendar: Calendar = .current) -> [Workout] {
        guard let start = range.start(now: now, calendar: calendar) else { return Array(self) }
        return filter { $0.date >= start }
    }

    /// Every muscle, most-trained first. Untrained ones stay in at zero: a gap
    /// is the most useful thing this list can show. Empty when no lifting was
    /// logged at all, so the caller shows its empty state rather than 17 zeros.
    ///
    /// The total is of *counted* sets, not logged ones. A bench set counts
    /// toward three muscles, so dividing by logged sets would pass 100%.
    var muscleShares: [MuscleShare] {
        let sets = flatMap(\.entries).setsByMuscle
        let total = sets.values.reduce(0, +)
        guard total > 0, let top = sets.values.max() else { return [] }

        // Ties fall back to head-to-toe order so rows can't swap between renders.
        return MuscleGroup.headToToe.enumerated()
            .map { (place: $0.offset, muscle: $0.element, sets: sets[$0.element] ?? 0) }
            .sorted { ($1.sets, $0.place) < ($0.sets, $1.place) }
            .map { MuscleShare(muscle: $0.muscle, sets: $0.sets,
                               fraction: $0.sets / total, barFraction: $0.sets / top) }
    }
}

/// What one split's days actually trained.
struct SplitMuscleMix {
    let sessions: Int
    /// The split's own muscles, zeros included — a skipped one is the point.
    let own: [MuscleShare]
    /// Anything else those days reached. Never zero.
    let alsoHit: [MuscleShare]
}

extension Collection<Workout> {

    /// Shares are of everything trained on those days, so `own` and `alsoHit`
    /// add up to 100% together.
    ///
    /// `split.muscleGroups` decides what's its own, for every session alike:
    /// the split as it stands today, not the copy each workout was logged with,
    /// so editing Legs moves a muscle between the lists for old days too.
    func muscleMix(for split: Split) -> SplitMuscleMix {
        let days = filter { $0.split == split }
        let shares = days.muscleShares
        return SplitMuscleMix(
            sessions: days.count,
            own: shares.filter { split.muscleGroups.contains($0.muscle) },
            alsoHit: shares.filter { !split.muscleGroups.contains($0.muscle) && $0.sets > 0 })
    }

    /// The built-in trained most — where By Split opens. Ties and an empty
    /// history go to the earliest in shipping order.
    var mostTrainedBuiltIn: Split {
        let counts = Dictionary(grouping: self, by: \.split.id).mapValues(\.count)
        let ranked = Split.builtIns.enumerated().max {
            (counts[$0.element.id] ?? 0, -$0.offset) < (counts[$1.element.id] ?? 0, -$1.offset)
        }
        return ranked?.element ?? .push
    }
}
