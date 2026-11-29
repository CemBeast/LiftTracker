//
//  MuscleLoad.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 11/6/26.
//

import Foundation

/// How hard one muscle was worked in a day, banded by hard sets.
///
/// Sets rather than volume (weight × reps) because volume doesn't compare
/// across muscles: four sets of squats out-weigh four sets of lateral raises
/// five times over while being the same session for each muscle, and
/// bodyweight and timed sets would barely register at all.
enum MuscleLoad: Int, Comparable, CaseIterable {
    /// ½ – 2½ sets: touched — a set or two, or secondary work only.
    case light
    /// 3 – 5½ sets: a working dose.
    case moderate
    /// 6+ sets: a real session for that muscle.
    case heavy

    /// Nil below half a set — nothing to show.
    init?(sets: Double) {
        switch sets {
        case 6...:     self = .heavy
        case 3..<6:    self = .moderate
        case 0.5..<3:  self = .light
        default:       return nil
        }
    }

    /// The legend's wording for the band.
    var range: String {
        switch self {
        case .light:    "½–2½"
        case .moderate: "3–5½"
        case .heavy:    "6+"
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

extension Collection<ExerciseEntry> {

    /// Hard sets per muscle group: a set counts 1 toward each full-credit
    /// muscle (the primary, plus any an option promotes) and ½ toward each
    /// secondary, so four sets of bench is 4 chest and 2 each of triceps and
    /// front delts — and four of close-grip bench is 4 chest and 4 triceps.
    ///
    /// Every logged set counts — there's no warm-up flag yet, so logging
    /// warm-ups inflates these. Cardio counts nowhere: a treadmill's `primary`
    /// is only a filing slot (see `CardioCatalog`), and this is the one place
    /// recovery and weekly sets both read from, so skipping it here keeps
    /// cardio off the muscle map and out of Weekly Sets.
    var setsByMuscle: [MuscleGroup: Double] {
        var sets: [MuscleGroup: Double] = [:]
        for entry in self where entry.exercise.loading != .cardio {
            let count = Double(entry.sets.count)
            guard count > 0 else { continue }
            let full = entry.exercise.fullCredit
            for muscle in Set(full) {
                sets[muscle, default: 0] += count
            }
            for muscle in Set(entry.exercise.secondary) where !full.contains(muscle) {
                sets[muscle, default: 0] += count / 2
            }
        }
        return sets
    }
}

extension Double {

    /// `2½`, `6`, `0½` → `½`: set counts only ever land on halves, and the
    /// glyph keeps the column narrow.
    var setCountText: String {
        let whole = Int(self)
        let half = self - Double(whole) >= 0.5
        switch (whole, half) {
        case (0, true):  return "½"
        case (_, true):  return "\(whole)½"
        default:         return "\(whole)"
        }
    }
}
