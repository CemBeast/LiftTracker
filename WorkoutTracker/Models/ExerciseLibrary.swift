//
//  ExerciseLibrary.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/15/26.
//


import Foundation

enum ExerciseLibrary {
    // NOTE: ids are permanent. Renaming an exercise is fine, changing its id
    // orphans every workout that already references it.
    static let all: [Exercise] = [
        // Chest
        Exercise(id: "bench-press",              name: "Bench Press",                    muscleGroup: .chest,         category: .weighted),
        Exercise(id: "incline-db-press",         name: "Incline Dumbbell Press",         muscleGroup: .chest,         category: .weighted),
        Exercise(id: "push-up",                  name: "Push-Up",                        muscleGroup: .chest,         category: .bodyweight),
        Exercise(id: "dips",                     name: "Dips",                           muscleGroup: .chest,         category: .bodyweight),

        // Back / Lats
        Exercise(id: "pull-up",                  name: "Pull Up",                        muscleGroup: .lats,          category: .bodyweight),
        Exercise(id: "lat-pulldown-wide",        name: "Lat Pulldown (Wide Grip)",       muscleGroup: .lats,          category: .weighted),
        Exercise(id: "lat-pulldown-close",       name: "Lat Pulldown (Close Grip)",      muscleGroup: .lats,          category: .weighted),
        Exercise(id: "cable-row-wide",           name: "Seated Cable Row (Wide Grip)",   muscleGroup: .lats,          category: .weighted),
        Exercise(id: "cable-row-close",          name: "Seated Cable Row (Close Grip)",  muscleGroup: .lats,          category: .weighted),
        Exercise(id: "barbell-row",              name: "Bent-Over Barbell Row",          muscleGroup: .lats,          category: .weighted),
        Exercise(id: "single-arm-db-row",        name: "Single-Arm Dumbbell Row",        muscleGroup: .lats,          category: .weighted),

        // Biceps
        Exercise(id: "db-curl",                  name: "Dumbbell Bicep Curl",            muscleGroup: .biceps,        category: .weighted),
        Exercise(id: "barbell-curl",             name: "Barbell Bicep Curl",             muscleGroup: .biceps,        category: .weighted),
        Exercise(id: "preacher-curl",            name: "Preacher Curl",                  muscleGroup: .biceps,        category: .weighted),
        Exercise(id: "hammer-curl",              name: "Hammer Curl",                    muscleGroup: .biceps,        category: .weighted),

        // Triceps
        Exercise(id: "tricep-pushdown",          name: "Tricep Pushdown",                muscleGroup: .triceps,       category: .weighted),
        Exercise(id: "overhead-tricep-ext",      name: "Overhead Tricep Extension",      muscleGroup: .triceps,       category: .weighted),

        // Forearms
        Exercise(id: "db-wrist-curl",            name: "Dumbbell Wrist Curl",            muscleGroup: .forearms,      category: .weighted),
        Exercise(id: "ez-bar-wrist-curl",        name: "EZ-Bar Wrist Curl",              muscleGroup: .forearms,      category: .weighted),
        Exercise(id: "dead-hang",                name: "Dead Hang",                      muscleGroup: .forearms,      category: .timed),
        Exercise(id: "one-arm-dead-hang",        name: "One-Arm Dead Hang",              muscleGroup: .forearms,      category: .timed),

        // Shoulders
        Exercise(id: "overhead-press-barbell",   name: "Overhead Press (Barbell)",       muscleGroup: .frontDeltoids, category: .weighted),
        Exercise(id: "db-shoulder-press",        name: "Dumbbell Shoulder Press",        muscleGroup: .frontDeltoids, category: .weighted),
        Exercise(id: "db-lateral-raise",         name: "Dumbbell Lateral Raise",         muscleGroup: .sideDeltoids,  category: .weighted),
        Exercise(id: "cable-face-pull",          name: "Cable Face Pull",                muscleGroup: .rearDeltoids,  category: .weighted),
        Exercise(id: "rear-delt-fly",            name: "Bent-Over Rear Delt Fly",        muscleGroup: .rearDeltoids,  category: .weighted),

        // Traps
        Exercise(id: "db-shrug",                 name: "Dumbbell Shrug",                 muscleGroup: .traps,         category: .weighted),
        Exercise(id: "barbell-shrug",            name: "Barbell Shrug",                  muscleGroup: .traps,         category: .weighted),
        Exercise(id: "trap-bar-shrug",           name: "Trap Bar Shrug",                 muscleGroup: .traps,         category: .weighted),

        // Core
        Exercise(id: "plank",                    name: "Plank",                          muscleGroup: .core,          category: .timed),
        Exercise(id: "hanging-leg-raise",        name: "Hanging Leg Raise",              muscleGroup: .core,          category: .bodyweight),

        // Quads
        Exercise(id: "back-squat",               name: "Barbell Back Squat",             muscleGroup: .quads,         category: .weighted),
        Exercise(id: "leg-press",                name: "Leg Press",                      muscleGroup: .quads,         category: .weighted),
        Exercise(id: "leg-extension",            name: "Leg Extension",                  muscleGroup: .quads,         category: .weighted),

        // Hamstrings
        Exercise(id: "conventional-deadlift",    name: "Conventional Deadlift",          muscleGroup: .hamstrings,    category: .weighted),
        Exercise(id: "romanian-deadlift",        name: "Romanian Deadlift",              muscleGroup: .hamstrings,    category: .weighted),
        Exercise(id: "seated-leg-curl",          name: "Seated Leg Curl",                muscleGroup: .hamstrings,    category: .weighted),

        // Glutes
        Exercise(id: "hip-thrust",               name: "Hip Thrust",                     muscleGroup: .glutes,        category: .weighted),

        // Calves
        Exercise(id: "standing-calf-raise",      name: "Standing Calf Raise",            muscleGroup: .calves,        category: .weighted),
    ]
}
