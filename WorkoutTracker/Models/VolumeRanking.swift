//
//  VolumeRanking.swift
//  WorkoutTracker
//

import Foundation

// The Total Volume screen: every movement you've logged, ranked by one of
// four measures.
//
// Ranked on `loggedExercises` rather than a fresh tally so this screen and By
// Exercise share one idea of "a movement". Bench Press here is exactly the
// Bench Press row there, and tapping it opens the same drill-down. A second
// fold would eventually disagree with the first (88 sets here, 86 there).

/// What the Total Volume screen ranks by.
enum VolumeMetric: String, CaseIterable, Identifiable {
    case sets
    case reps
    case lb
    case time

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sets: "SETS"
        case .reps: "REPS"
        case .lb:   "LB"
        case .time: "TIME"
        }
    }

    /// The measure for one movement's sets. Each one ignores what it can't
    /// count: holds have no reps, plain bodyweight and assisted sets have no lb
    /// (see `volume`), and TIME counts how long you held, not what you held.
    func value(of sets: [WorkoutSet]) -> Double {
        switch self {
        case .sets: Double(sets.count)
        case .reps: Double(sets.reps)
        case .lb:   sets.volume
        case .time: sets.seconds
        }
    }

    /// One row's number.
    func format(_ value: Double) -> String {
        switch self {
        case .sets, .reps: Int(value).formatted(.number)
        case .lb:          value.abbreviatedVolume
        case .time:        value.holdTimeText
        }
    }

    /// The header's total: `1,180 sets` · `9,420 reps` · `1,123,456 lb` · `1h 42m`.
    /// Pounds are spelled out in full here, unlike the rows' `212k`: the header
    /// has the width, and the all-time total is the one number worth reading
    /// exactly. `BPHeader` scales the line down if it ever runs out of room.
    func totalText(_ total: Double) -> String {
        switch self {
        case .sets: "\(format(total)) sets"
        case .reps: "\(format(total)) reps"
        case .lb:   "\(total.formatted(.number.precision(.fractionLength(0)))) lb"
        case .time: format(total)
        }
    }
}

/// One row of the ranking.
struct VolumeRank: Identifiable {
    let exercise: LoggedExercise
    let value: Double
    /// Of the tab's total, 0…1.
    let share: Double
    /// Of the #1 row, 0…1. Bars scale to the leader, not to the total: with
    /// 1,000+ sets every share is small, and bars drawn at full scale would all
    /// look the same.
    let barFraction: Double
    /// Some set carried belt weight, which is the only reason a bodyweight
    /// movement has lb at all. The row says `+WT` so nobody reads it as body
    /// weight lifted.
    let hasBeltWeight: Bool

    var id: String { exercise.id }
}

extension Collection<Workout> {

    /// Movements with something to count in `metric`, biggest first. A tab
    /// never lists zero rows: planks aren't in REPS, plain pull-ups aren't in LB.
    func volumeRanking(by metric: VolumeMetric) -> [VolumeRank] {
        Self.rank(loggedExercises.map { ($0, $0.liftingSets) }, by: metric)
    }

    /// Every tab from one fold of history. `loggedExercises` walks every set
    /// you've logged, so the screen calls this once per render instead of
    /// ranking tab by tab (which re-folded history dozens of times a render).
    var volumeRankings: [VolumeMetric: [VolumeRank]] {
        let exercises = loggedExercises.map { ($0, $0.liftingSets) }
        return Dictionary(uniqueKeysWithValues: VolumeMetric.allCases.map {
            ($0, Self.rank(exercises, by: $0))
        })
    }

    private static func rank(_ exercises: [(LoggedExercise, [WorkoutSet])],
                             by metric: VolumeMetric) -> [VolumeRank] {
        let scored = exercises
            .map { exercise, sets in (exercise, metric.value(of: sets), sets) }
            .filter { $0.1 > 0 }
            // Name breaks ties so equal rows don't reshuffle between launches.
            .sorted { ($0.1, $1.0.name) > ($1.1, $0.0.name) }

        let total = scored.reduce(0) { $0 + $1.1 }
        guard let top = scored.first?.1 else { return [] }

        return scored.map { exercise, value, sets in
            VolumeRank(exercise: exercise,
                       value: value,
                       share: value / total,
                       barFraction: value / top,
                       hasBeltWeight: sets.contains {
                           if case .bodyweight(_, let added) = $0.kind { added > 0 } else { false }
                       })
        }
    }

    /// The tabs worth showing. Most people never log a hold, so TIME stays
    /// hidden until they do.
    var availableVolumeMetrics: [VolumeMetric] {
        VolumeMetric.allCases.filter { !volumeRanking(by: $0).isEmpty }
    }
}

extension LoggedExercise {

    /// Every set of this movement, across all its variants and sessions.
    var allSets: [WorkoutSet] {
        variants.flatMap { $0.sessions.flatMap(\.sets) }
    }

    /// `allSets` minus cardio — what Total Volume ranks. Without this a
    /// treadmill would top the SETS tab with every bout counted as a set.
    var liftingSets: [WorkoutSet] {
        allSets.filter { $0.kind.loadStyle != .cardio }
    }
}

extension Collection<WorkoutSet> {

    /// Weighted and bodyweight reps, assisted included: you still did them.
    /// Holds and cardio have none.
    var reps: Int {
        reduce(0) { total, set in
            switch set.kind {
            case .weighted(_, let reps), .bodyweight(let reps, _): total + reps
            case .timed, .cardio:                                   total
            }
        }
    }

    /// Seconds held, whatever was on you while holding. Cardio minutes are
    /// not holds and stay out.
    var seconds: TimeInterval {
        reduce(0) { total, set in
            if case .timed(let seconds, _) = set.kind { total + seconds } else { total }
        }
    }
}

extension Double {

    /// Total hold time: `4:30` under an hour, `1h 12m` above it.
    var holdTimeText: String {
        let whole = Int(self)
        guard whole >= 3600 else {
            return Duration.seconds(whole).formatted(.time(pattern: .minuteSecond))
        }
        return "\(whole / 3600)h \(whole % 3600 / 60)m"
    }
}
