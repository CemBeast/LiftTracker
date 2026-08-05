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
