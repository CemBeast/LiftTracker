//
//  WeeklySets.swift
//  WorkoutTracker
//

import Foundation

/// Fixed Sunday–Saturday training weeks.
///
/// Always Sunday-first, whatever the locale says — the weekly-sets target is
/// "this calendar week", and a Monday-first phone would otherwise split a
/// Sunday session into the wrong week. (The Calendar screen *does* follow the
/// locale; it's a month grid, not a target.)
enum TrainingWeek {

    /// `base` with weeks forced to start on Sunday. Everything else — time
    /// zone, DST — stays the base calendar's.
    static func calendar(base: Calendar = .current) -> Calendar {
        var cal = base
        cal.firstWeekday = 1
        return cal
    }

    /// Sunday 00:00 to the next Sunday 00:00. The end is the *next* week's
    /// start, so treat it as exclusive.
    static func interval(containing date: Date, calendar: Calendar) -> DateInterval {
        // `.weekOfYear` rather than arithmetic on days: it is DST-safe and
        // doesn't care that a week straddles New Year.
        calendar.dateInterval(of: .weekOfYear, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 7 * 86_400)
    }

    /// The week before `week`. Stepping one day back from its Sunday lands in
    /// last Saturday, whose week is the one we want — again without assuming
    /// a week is 7 × 24 hours.
    static func previous(_ week: DateInterval, calendar: Calendar) -> DateInterval {
        let saturday = calendar.date(byAdding: .day, value: -1, to: week.start) ?? week.start
        return interval(containing: saturday, calendar: calendar)
    }
}

extension Collection<Workout> {

    /// `setsByMuscle` over the sessions dated inside `week`, end-exclusive: a
    /// session at exactly Sunday 00:00 belongs to the week that starts then.
    func setsByMuscle(in week: DateInterval) -> [MuscleGroup: Double] {
        filter { $0.date >= week.start && $0.date < week.end }
            .flatMap(\.entries)
            .setsByMuscle
    }
}

extension Collection<Workout> {

    /// Minutes of cardio in the sessions dated inside `week`, end-exclusive
    /// like `setsByMuscle(in:)`. Counts cardio logged anywhere — a warm-up
    /// inside a push day as much as a Cardio-split session — because the
    /// goal is about time on the machine, not which card started it.
    func cardioMinutes(in week: DateInterval) -> Double {
        filter { $0.date >= week.start && $0.date < week.end }
            .flatMap(\.entries)
            .flatMap(\.sets)
            .reduce(0) { total, set in
                if case .cardio(let seconds, _, _) = set.kind { total + seconds / 60 } else { total }
            }
    }
}

/// The weekly cardio target, in minutes.
///
/// 150 is the standard guideline for moderate aerobic activity a week. A
/// stand-in like `WeeklySetGoal`: the Goals feature will let you set it, and
/// everything reads it through here so that swap happens in one place.
enum WeeklyCardioGoal {
    static let minutes: Double = 150
}

/// The weekly set target for each muscle.
///
/// A stand-in: every muscle is 5 so the progress colours can be tried out.
/// The Goals feature replaces this — user-set or default goals first, then an
/// algorithm keyed to what the user is training for. Everything reads the
/// goal through here, so that swap happens in one place.
enum WeeklySetGoal {
    static func goal(for muscle: MuscleGroup) -> Double { 5 }
}

/// How far a weekly count has got toward its goal, in four bands.
/// Lower bounds are inclusive: exactly ⅓ is `mid`, exactly the goal is `met`.
enum GoalProgress: CaseIterable {
    /// Under ⅓.
    case low
    /// ⅓ to under ⅔.
    case mid
    /// ⅔ to under the goal.
    case near
    /// At or past the goal.
    case met

    /// Nil when there's no goal to measure against — 0 of 0 isn't progress.
    init?(current: Double, goal: Double) {
        guard goal > 0 else { return nil }
        // Compare by cross-multiplying rather than dividing, so the exact-⅓
        // and exact-⅔ edges don't wobble on floating-point rounding.
        switch current * 3 {
        case ..<goal:          self = .low
        case ..<(goal * 2):    self = .mid
        case ..<(goal * 3):    self = .near
        default:               self = .met
        }
    }
}

extension MuscleGroup {

    /// The Weekly Sets screen's default row order, top of the body down.
    /// `allCases` is declaration order, which is persistence history rather
    /// than anatomy, so this is spelled out.
    static let headToToe: [MuscleGroup] = [
        .traps, .frontDeltoids, .sideDeltoids, .rearDeltoids,
        .chest, .lats, .biceps, .triceps, .forearms,
        .core, .lowerBack, .glutes, .abductors, .adductors,
        .quads, .hamstrings, .calves,
    ]

    /// The user's saved order made whole: duplicates dropped, and any muscle
    /// the file doesn't mention (one added in a later version) appended in
    /// head-to-toe order rather than going missing. No file → the default.
    static func reconciledOrder(_ saved: [MuscleGroup]?) -> [MuscleGroup] {
        guard let saved else { return headToToe }

        var seen: Set<MuscleGroup> = []
        let order = saved.filter { seen.insert($0).inserted }
        return order + headToToe.filter { !seen.contains($0) }
    }
}
