//
//  LegacyExercises.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/22/26.
//

import Foundation

/// Where every exercise id the old flat library could have written into
/// `workouts.json` lands in the movement catalog.
///
/// Workouts store a *copy* of the exercise rather than an id reference, so no
/// file on disk has to be rewritten — this is read by the decoder when it meets
/// an entry with no `movementID`, and used nowhere else. An id that isn't in
/// here keeps whatever name it was saved with and simply has no variant.
///
/// `LegacyExerciseTests` checks two things that are easy to get wrong by hand:
/// that every id the old library shipped is covered, and that each mapping's
/// selections actually survive resolution rather than being quietly cascaded
/// away — a wrong gate would otherwise turn into a silently wrong migration.
enum LegacyExercises {

    struct Mapping {
        let movementID: String
        var selections: [AxisKind: String] = [:]
    }

    static func variant(for legacyID: String) -> Variant? {
        guard let mapping = byID[legacyID],
              let movement = MovementCatalog.movement(id: mapping.movementID)
        else { return nil }
        return movement.variant(mapping.selections)
    }

    static let byID: [String: Mapping] = [

        // Chest
        "bench-press":       Mapping(movementID: "bench-press"),
        "incline-db-press":  Mapping(movementID: "bench-press",
                                     selections: [.equipment: "dumbbell", .angle: "incline"]),
        "push-up":           Mapping(movementID: "push-up"),
        "dips":              Mapping(movementID: "dips"),

        // Back
        "pull-up":            Mapping(movementID: "pull-up"),
        "lat-pulldown-wide":  Mapping(movementID: "lat-pulldown", selections: [.width: "wide"]),
        "lat-pulldown-close": Mapping(movementID: "lat-pulldown", selections: [.width: "close"]),
        // The close-grip cable row *is* the V-bar row the plain name means.
        "cable-row-close":    Mapping(movementID: "seated-cable-row"),
        "cable-row-wide":     Mapping(movementID: "seated-cable-row",
                                      selections: [.grip: "pronated", .width: "wide"]),
        "barbell-row":        Mapping(movementID: "bent-over-row"),
        "single-arm-db-row":  Mapping(movementID: "bent-over-row",
                                      selections: [.equipment: "dumbbell", .laterality: "single"]),

        // Biceps
        "db-curl":       Mapping(movementID: "biceps-curl", selections: [.equipment: "dumbbell"]),
        "barbell-curl":  Mapping(movementID: "biceps-curl"),
        "preacher-curl": Mapping(movementID: "biceps-curl", selections: [.angle: "preacher"]),
        "hammer-curl":   Mapping(movementID: "biceps-curl",
                                 selections: [.equipment: "dumbbell", .grip: "neutral"]),

        // Triceps
        "tricep-pushdown":     Mapping(movementID: "tricep-pushdown"),
        "overhead-tricep-ext": Mapping(movementID: "overhead-tricep-extension"),

        // Forearms
        "db-wrist-curl":     Mapping(movementID: "wrist-curl"),
        "ez-bar-wrist-curl": Mapping(movementID: "wrist-curl", selections: [.equipment: "ez-bar"]),
        "dead-hang":         Mapping(movementID: "dead-hang"),
        "one-arm-dead-hang": Mapping(movementID: "dead-hang", selections: [.laterality: "single"]),

        // Shoulders
        "overhead-press-barbell": Mapping(movementID: "overhead-press"),
        "db-shoulder-press":      Mapping(movementID: "overhead-press",
                                          selections: [.equipment: "dumbbell"]),
        "db-lateral-raise":       Mapping(movementID: "lateral-raise"),
        "cable-face-pull":        Mapping(movementID: "face-pull"),
        "rear-delt-fly":          Mapping(movementID: "rear-delt-fly"),

        // Traps
        "db-shrug":       Mapping(movementID: "shrug", selections: [.equipment: "dumbbell"]),
        "barbell-shrug":  Mapping(movementID: "shrug"),
        "trap-bar-shrug": Mapping(movementID: "shrug", selections: [.equipment: "trap-bar"]),

        // Core
        "plank":             Mapping(movementID: "plank"),
        "hanging-leg-raise": Mapping(movementID: "hanging-leg-raise"),

        // Legs
        "back-squat":            Mapping(movementID: "squat"),
        "leg-press":             Mapping(movementID: "leg-press"),
        "leg-extension":         Mapping(movementID: "leg-extension"),
        "conventional-deadlift": Mapping(movementID: "deadlift"),
        "romanian-deadlift":     Mapping(movementID: "romanian-deadlift"),
        "seated-leg-curl":       Mapping(movementID: "leg-curl"),
        "hip-thrust":            Mapping(movementID: "hip-thrust"),
        "standing-calf-raise":   Mapping(movementID: "calf-raise"),
    ]
}
