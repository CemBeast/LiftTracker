//
//  Models.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/15/26.
//

import Foundation


enum Split: String, CaseIterable, Codable {
    case upper
    case lower
    case push
    case pull
    case legs
    case chestAndBack
    case armAndShoulders
    case fullBody
}

enum MuscleGroup: String, CaseIterable, Codable {
    case chest
    case biceps
    case triceps
    case forearms
    case lats
    case frontDeltoids
    case sideDeltoids
    case rearDeltoids
    case traps
    case core
    case quads
    case hamstrings
    case glutes
    case calves
}

enum ExerciseCategory: String, CaseIterable, Codable {
    case weighted
    case timed
    case bodyweight
}

struct Exercise: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var muscleGroup: MuscleGroup
    var category: ExerciseCategory
}

enum SetKind: Codable {
    case weighted(weight: Double, reps: Int)
    case timed(seconds: TimeInterval)
    case bodyweight(reps: Int)
}

struct WorkoutSet: Identifiable, Codable {
    var id = UUID()
    var kind:  SetKind
    
    var summary: String {
        switch kind {
        case .bodyweight(let reps):
            return Self.repsText(reps)
        case .weighted(let weight, let reps):
            // 0...1 fraction digits: 135 stays "135", 137.5 stays "137.5"
            let weightText = weight.formatted(.number.precision(.fractionLength(0...1)))
            return "\(weightText) lb × \(Self.repsText(reps))"
        case .timed(let seconds):
            return Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
        }
    }

    private static func repsText(_ reps: Int) -> String {
        "\(reps) \(reps == 1 ? "rep" : "reps")"
    }
}

struct ExerciseEntry: Identifiable, Codable {
    var id = UUID()
    var exercise: Exercise
    var sets: [WorkoutSet] = []
}

struct Workout: Identifiable, Codable {
    var id = UUID()
    var date: Date // can modify if added for the wrong date
    var entries: [ExerciseEntry] = []
    var split: Split
}

// MARK: - Display

// Raw values are persistence identity and must never change. These are what the
// UI shows, so they're free to be edited at any time.

extension MuscleGroup {
    var displayName: String {
        switch self {
        case .chest:         "Chest"
        case .biceps:        "Biceps"
        case .triceps:       "Triceps"
        case .forearms:      "Forearms"
        case .lats:          "Back"
        case .frontDeltoids: "Front Delts"
        case .sideDeltoids:  "Side Delts"
        case .rearDeltoids:  "Rear Delts"
        case .traps:         "Traps"
        case .core:          "Core"
        case .quads:         "Quads"
        case .hamstrings:    "Hamstrings"
        case .glutes:        "Glutes"
        case .calves:        "Calves"
        }
    }
}

extension Split {
    var displayName: String {
        switch self {
        case .upper:            "Upper"
        case .lower:            "Lower"
        case .push:             "Push"
        case .pull:             "Pull"
        case .legs:             "Legs"
        case .chestAndBack:     "Chest & Back"
        case .armAndShoulders:  "Arms & Shoulders"
        case .fullBody:         "Full Body"
        }
    }
}

extension ExerciseCategory {
    var displayName: String {
        switch self {
        case .weighted:   "Weighted"
        case .timed:      "Timed"
        case .bodyweight: "Bodyweight"
        }
    }

    /// Short tag for dense rows where the full name won't fit.
    var code: String {
        switch self {
        case .weighted:   "WT"
        case .timed:      "TIME"
        case .bodyweight: "BW"
        }
    }
}

// MARK: - Totals

extension Collection<ExerciseEntry> {

    /// Weight × reps, summed. Bodyweight and timed sets contribute nothing —
    /// there's no honest number to add for them.
    var volume: Double {
        reduce(0) { total, entry in
            total + entry.sets.reduce(0) { subtotal, set in
                if case .weighted(let weight, let reps) = set.kind {
                    return subtotal + weight * Double(reps)
                }
                return subtotal
            }
        }
    }

    var setCount: Int {
        reduce(0) { $0 + $1.sets.count }
    }
}

/// One split's share of your training, with the arc it occupies on the donut.
struct SplitShare: Identifiable {
    let split: Split
    let count: Int
    let fraction: Double
    /// Position around the circle, 0...1.
    let start: CGFloat
    let end: CGFloat

    var id: Split { split }

    var percentText: String {
        "\(Int((fraction * 100).rounded()))%"
    }
}

extension Collection<Workout> {

    /// Share of sessions per split, largest first, with running arc positions.
    ///
    /// Computed once and shared by the History tile and the Split Mix screen so
    /// the two can't disagree about ordering — which would also mean disagreeing
    /// about colour, since the shade comes from position in this list.
    var splitShares: [SplitShare] {
        guard !isEmpty else { return [] }

        let total = Double(count)
        let ranked = Dictionary(grouping: self, by: \.split)
            .map { (split: $0.key, count: $0.value.count) }
            // Count first, then name, so equal shares don't reshuffle between
            // launches the way Dictionary ordering otherwise would.
            .sorted { ($0.count, $1.split.displayName) > ($1.count, $0.split.displayName) }

        var cursor: CGFloat = 0
        return ranked.map { entry in
            let fraction = Double(entry.count) / total
            let end = cursor + CGFloat(fraction)
            defer { cursor = end }
            return SplitShare(split: entry.split, count: entry.count,
                              fraction: fraction, start: cursor, end: end)
        }
    }
}

extension Double {

    /// Volume shortened to fit a stat tile.
    ///
    /// `9,450` · `18.5k` · `200k` · `1.5M` · `2.4B`
    ///
    /// Exact below 10k, where the precision still means something. Above that
    /// it steps through units, keeping one decimal only while the number is
    /// small enough to need it — so it reads `200k`, not `200.0k`.
    var abbreviatedVolume: String {
        guard self >= 10_000 else {
            return formatted(.number.precision(.fractionLength(0)))
        }

        let units = ["", "k", "M", "B", "T"]
        var value = self
        var unit = 0

        // 999.5 rather than 1000: without it, 999,999 would round up and print
        // as "1,000k" instead of stepping to "1M".
        while value >= 999.5, unit < units.count - 1 {
            value /= 1000
            unit += 1
        }

        let digits = value < 100 ? 1 : 0
        return value.formatted(.number.precision(.fractionLength(0...digits))) + units[unit]
    }
}

// MARK: - Split composition

extension Split {
    /// Muscle groups the exercise picker suggests first for this split.
    /// A suggestion, not a rule — the picker can always show everything.
    var muscleGroups: [MuscleGroup] {
        switch self {
        case .upper:
            [.chest, .lats, .frontDeltoids, .sideDeltoids, .rearDeltoids,
             .traps, .biceps, .triceps, .forearms, .core]
        case .lower, .legs:
            [.quads, .hamstrings, .glutes, .calves]
        case .push:
            [.chest, .frontDeltoids, .sideDeltoids, .triceps]
        case .pull:
            [.lats, .rearDeltoids, .traps, .biceps, .forearms]
        case .chestAndBack:
            [.chest, .lats]
        case .armAndShoulders:
            [.frontDeltoids, .sideDeltoids, .rearDeltoids, .traps,
             .biceps, .triceps, .forearms]
        case .fullBody:
            MuscleGroup.allCases
        }
    }
}
