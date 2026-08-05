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

struct Exercise: Identifiable, Codable {
    var id = UUID()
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
            return "\(reps) reps"
        case .weighted(let weight, let reps):
            return "\(weight)lbs x \(reps) reps"
        case .timed(let seconds):
            return "\(seconds) seconds"
        }
    }
}

struct ExerciseEntry: Identifiable, Codable {
    var id = UUID()
    var exercise: Exercise
    var sets: [WorkoutSet]
}

struct Workout: Identifiable, Codable {
    var id = UUID()
    var date: Date // can modify if added for the wrong date
    var entries: [ExerciseEntry]
    var split: Split
}
