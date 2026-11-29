//
//  CardioRecords.swift
//  WorkoutTracker
//

import Foundation

// MARK: - Cardio records
//
// Bests per cardio *variant*, so Treadmill and Incline Treadmill each get a
// page of their own: a flat jog and a 12% walk are trained differently, and
// one pace record across both would only ever be the flat one.
//
// A set stores one time and one distance — no mile splits — so "≥ 5K pace" is
// the best *average* pace over a bout of at least 5 km, not a true 5k split.
// The labels say so rather than claiming a split we never measured.

/// One cardio set, with the date of the session it was logged in.
struct CardioBout: Equatable {
    let date: Date
    let seconds: TimeInterval
    let meters: Double
    let dials: CardioDials

    /// Average pace, seconds per mile. Nil without both a time and a distance.
    var secondsPerMile: Double? {
        guard seconds > 0, meters > 0 else { return nil }
        return seconds / (meters / WorkoutSet.metersPerMile)
    }

    /// Average speed. A treadmill's belt speed when it was noted — that's the
    /// number you set and will set again — otherwise worked out from distance.
    var mph: Double? {
        if dials.speed > 0 { return dials.speed }
        guard let secondsPerMile else { return nil }
        return 3600 / secondsPerMile
    }
}

/// How a machine's speed reads: pace for anything on foot, mph on the bike,
/// where "minutes per mile" means nothing to anyone.
enum CardioSpeed {
    case pace, mph
}

extension CardioCatalog {

    /// Which speed record a variant headlines, if any. Incline treadmill has
    /// none here: its speed is per grade, in the setting rows.
    static func speed(for exercise: Variant) -> CardioSpeed? {
        switch exercise.movementID {
        case treadmill.id:  exercise.choice(on: .angle) == "incline" ? nil : .pace
        case outdoorRun.id: .pace
        case bike.id:       .mph
        default:            nil
        }
    }

    /// The dial a variant's history is grouped by — progress means doing
    /// better *at the same setting*. Nil for machines with no setting worth
    /// comparing across (flat treadmill's speed *is* the result).
    static func groupingDial(for exercise: Variant) -> CardioDial? {
        switch exercise.movementID {
        case treadmill.id:
            exercise.choice(on: .angle) == "incline" ? .incline : nil
        case bike.id, stairStepper.id:
            .level
        default:
            nil
        }
    }
}

/// Bests at one setting: `L8` or `12%`.
struct CardioSettingRow: Identifiable, Equatable {
    let value: Double
    let bouts: Int
    let longest: TimeInterval
    /// Nil when no bout at this setting had a speed to read.
    let bestMPH: Double?

    var id: Double { value }
}

struct CardioRecords {

    let exercise: Variant
    /// Newest first.
    let bouts: [CardioBout]

    init(exercise: Variant, workouts: some Collection<Workout>) {
        self.exercise = exercise
        bouts = workouts.sorted { $0.date > $1.date }.flatMap { workout in
            workout.entries
                .filter { $0.exercise.id == exercise.id }
                .flatMap(\.sets)
                .compactMap { set -> CardioBout? in
                    guard case .cardio(let seconds, let meters, let dials) = set.kind,
                          seconds > 0 else { return nil }
                    return CardioBout(date: workout.date, seconds: seconds, meters: meters, dials: dials)
                }
        }
    }

    var totalSeconds: TimeInterval { bouts.reduce(0) { $0 + $1.seconds } }

    /// Ties go to the earlier bout: matching a record isn't setting one.
    var longest: CardioBout? { best(of: bouts, by: \.seconds) }

    var farthest: CardioBout? { best(of: bouts.filter { $0.meters > 0 }, by: \.meters) }

    /// Best average pace (lowest seconds per mile) over bouts of at least
    /// `meters`. Pass 0 for any distance.
    func fastestPace(atLeast meters: Double = 0) -> CardioBout? {
        let eligible = bouts.filter { $0.meters > 0 && $0.meters >= meters }
        return best(of: eligible) { -($0.secondsPerMile ?? .infinity) }
    }

    var fastestMPH: CardioBout? {
        best(of: bouts.filter { $0.mph != nil }) { $0.mph ?? 0 }
    }

    /// One row per setting you've used, lowest first. Bouts with the dial
    /// left blank aren't in any row (they still count toward `longest`).
    var settingRows: [CardioSettingRow] {
        guard let dial = CardioCatalog.groupingDial(for: exercise) else { return [] }

        let grouped = Dictionary(grouping: bouts.compactMap { bout -> (Double, CardioBout)? in
            let value = bout.dials.value(of: dial)
            return value > 0 ? (value, bout) : nil
        }, by: \.0)

        return grouped.keys.sorted().map { value in
            let atSetting = grouped[value, default: []].map(\.1)
            return CardioSettingRow(value: value,
                                    bouts: atSetting.count,
                                    longest: atSetting.map(\.seconds).max() ?? 0,
                                    bestMPH: atSetting.compactMap(\.mph).max())
        }
    }

    /// `bouts` is newest first, so walking it backwards and keeping only a
    /// strictly better value leaves the *first* time a record was reached.
    private func best(of candidates: [CardioBout], by score: (CardioBout) -> Double) -> CardioBout? {
        var winner: CardioBout?
        for bout in candidates.reversed() where winner.map({ score(bout) > score($0) }) ?? true {
            winner = bout
        }
        return winner
    }
}

extension CardioDials {
    func value(of dial: CardioDial) -> Double {
        switch dial {
        case .speed:   speed
        case .incline: incline
        case .level:   Double(level)
        }
    }
}

extension Collection<Workout> {

    /// Every cardio variant you've logged a timed bout on, most recent first.
    var cardioExercises: [Variant] {
        var seen: Set<String> = []
        return sorted { $0.date > $1.date }
            .flatMap(\.entries)
            .filter { entry in
                entry.exercise.loading == .cardio
                    && entry.sets.contains { if case .cardio(let s, _, _) = $0.kind { s > 0 } else { false } }
            }
            .map(\.exercise)
            .filter { seen.insert($0.id).inserted }
    }

    /// This week's minutes per cardio variant, biggest first — each machine's
    /// share of the one weekly goal.
    func cardioMinutesByExercise(in week: DateInterval) -> [(exercise: Variant, minutes: Double)] {
        var minutes: [String: (Variant, Double)] = [:]
        for workout in self where workout.date >= week.start && workout.date < week.end {
            for entry in workout.entries {
                for set in entry.sets {
                    guard case .cardio(let seconds, _, _) = set.kind, seconds > 0 else { continue }
                    minutes[entry.exercise.id, default: (entry.exercise, 0)].1 += seconds / 60
                }
            }
        }
        return minutes.values
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.name < $1.0.name }
            .map { (exercise: $0.0, minutes: $0.1) }
    }
}
