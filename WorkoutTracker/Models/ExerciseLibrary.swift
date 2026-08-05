//
//  ExerciseLibrary.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/15/26.
//


import Foundation

enum ExerciseLibrary {
    static let all: [Exercise] = [
        // Chest
        Exercise(name: "Bench Press",              muscleGroup: .chest,        category: .weighted),
        Exercise(name: "Incline Dumbbell Press",   muscleGroup: .chest,        category: .weighted),
        Exercise(name: "Push-Up",                  muscleGroup: .chest,        category: .bodyweight),
        Exercise(name: "Dips",                     muscleGroup: .chest,        category: .bodyweight),

        // Back / Lats
        Exercise(name: "Pull Up",                  muscleGroup: .lats,         category: .bodyweight),
        Exercise(name: "Lat Pulldown (Wide Grip)", muscleGroup: .lats,         category: .weighted),
        Exercise(name: "Lat Pulldown (Close Grip)",muscleGroup: .lats,         category: .weighted),
        Exercise(name: "Seated Cable Row (Wide Grip)",  muscleGroup: .lats,    category: .weighted),
        Exercise(name: "Seated Cable Row (Close Grip)", muscleGroup: .lats,    category: .weighted),
        Exercise(name: "Bent-Over Barbell Row",    muscleGroup: .lats,         category: .weighted),
        Exercise(name: "Single-Arm Dumbbell Row",  muscleGroup: .lats,         category: .weighted),

        // Biceps
        Exercise(name: "Dumbbell Bicep Curl",      muscleGroup: .biceps,       category: .weighted),
        Exercise(name: "Barbell Bicep Curl",       muscleGroup: .biceps,       category: .weighted),
        Exercise(name: "Preacher Curl",            muscleGroup: .biceps,       category: .weighted),
        Exercise(name: "Hammer Curl",              muscleGroup: .biceps,       category: .weighted),

        // Triceps
        Exercise(name: "Tricep Pushdown",          muscleGroup: .triceps,      category: .weighted),
        Exercise(name: "Overhead Tricep Extension",muscleGroup: .triceps,      category: .weighted),

        // Forearms
        Exercise(name: "Dumbbell Wrist Curl",      muscleGroup: .forearms,     category: .weighted),
        Exercise(name: "EZ-Bar Wrist Curl",        muscleGroup: .forearms,     category: .weighted),
        Exercise(name: "Dead Hang",                muscleGroup: .forearms,     category: .timed),
        Exercise(name: "One-Arm Dead Hang",        muscleGroup: .forearms,     category: .timed),

        // Shoulders
        Exercise(name: "Overhead Press (Barbell)", muscleGroup: .frontDeltoids,category: .weighted),
        Exercise(name: "Dumbbell Shoulder Press",  muscleGroup: .frontDeltoids,category: .weighted),
        Exercise(name: "Dumbbell Lateral Raise",   muscleGroup: .sideDeltoids, category: .weighted),
        Exercise(name: "Cable Face Pull",          muscleGroup: .rearDeltoids, category: .weighted),
        Exercise(name: "Bent-Over Rear Delt Fly",  muscleGroup: .rearDeltoids, category: .weighted),

        // Traps
        Exercise(name: "Dumbbell Shrug",           muscleGroup: .traps,        category: .weighted),
        Exercise(name: "Barbell Shrug",            muscleGroup: .traps,        category: .weighted),
        Exercise(name: "Trap Bar Shrug",           muscleGroup: .traps,        category: .weighted),

        // Core
        Exercise(name: "Plank",                    muscleGroup: .core,         category: .timed),
        Exercise(name: "Hanging Leg Raise",        muscleGroup: .core,         category: .bodyweight),

        // Quads
        Exercise(name: "Barbell Back Squat",       muscleGroup: .quads,        category: .weighted),
        Exercise(name: "Leg Press",                muscleGroup: .quads,        category: .weighted),
        Exercise(name: "Leg Extension",            muscleGroup: .quads,        category: .weighted),

        // Hamstrings
        Exercise(name: "Conventional Deadlift",    muscleGroup: .hamstrings,   category: .weighted),
        Exercise(name: "Romanian Deadlift",        muscleGroup: .hamstrings,   category: .weighted),
        Exercise(name: "Seated Leg Curl",          muscleGroup: .hamstrings,   category: .weighted),

        // Glutes
        Exercise(name: "Hip Thrust",               muscleGroup: .glutes,       category: .weighted),

        // Calves
        Exercise(name: "Standing Calf Raise",      muscleGroup: .calves,       category: .weighted),
    ]
}
