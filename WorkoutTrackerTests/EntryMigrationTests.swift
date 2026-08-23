//
//  EntryMigrationTests.swift
//  WorkoutTrackerTests
//
//  Created by Cem Beyenal on 8/22/26.
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Entries now hold a `Variant` where they used to hold a flat `Exercise`.
/// Every `workouts.json` on disk still has the old shape, so this is the seam
/// where a mistake would quietly eat someone's training history.
struct EntryMigrationTests {

    private func decodeEntry(_ json: String) throws -> ExerciseEntry {
        try JSONDecoder().decode(ExerciseEntry.self, from: Data(json.utf8))
    }

    private func legacyEntry(exercise: String, sets: String = "[]") -> String {
        """
        {"id":"5C4C4F1E-0000-4000-8000-000000000001",
         "exercise":\(exercise), "sets":\(sets)}
        """
    }

    // MARK: - Legacy entries

    @Test func aLegacyEntryResolvesToTheMovementItMeant() throws {
        let entry = try decodeEntry(legacyEntry(exercise: """
            {"id":"lat-pulldown-wide","name":"Lat Pulldown (Wide Grip)",
             "muscleGroup":"lats","category":"weighted"}
            """))

        #expect(entry.exercise.movementID == "lat-pulldown")
        #expect(entry.exercise.id == "lat-pulldown|width=wide")
        #expect(entry.exercise.choice(on: .width) == "wide")
        #expect(entry.exercise.loading == .external)
    }

    @Test func everyLegacyExerciseDecodesInsideAnEntry() throws {
        for exercise in ExerciseLibrary.all {
            let json = try String(data: JSONEncoder().encode(exercise), encoding: .utf8)!
            let entry = try decodeEntry(legacyEntry(exercise: json))

            #expect(entry.exercise.movementID.isEmpty == false,
                    "\(exercise.id) decoded with no movement behind it")
            #expect(entry.exercise.primary == exercise.muscleGroup)
            #expect(entry.exercise.loading == exercise.category.loadStyle)
        }
    }

    /// A file from a build we don't know about. Losing the whole history over
    /// one unrecognised row would be far worse than showing it with no movement.
    @Test func anUnknownLegacyIDIsKeptRatherThanDropped() throws {
        let entry = try decodeEntry(legacyEntry(exercise: """
            {"id":"jefferson-curl","name":"Jefferson Curl",
             "muscleGroup":"hamstrings","category":"weighted"}
            """))

        #expect(entry.exercise.name == "Jefferson Curl")
        #expect(entry.exercise.primary == .hamstrings)
        #expect(entry.exercise.loading == .external)
        #expect(entry.exercise.movementID.isEmpty)
    }

    @Test func legacySetsComeAcrossWithTheExercise() throws {
        let entry = try decodeEntry(legacyEntry(
            exercise: """
                {"id":"dips","name":"Dips","muscleGroup":"chest","category":"bodyweight"}
                """,
            sets: """
                [{"id":"5C4C4F1E-0000-4000-8000-000000000002","kind":{"bodyweight":{"reps":8}}}]
                """))

        #expect(entry.exercise.movementID == "dips")
        #expect(entry.sets.count == 1)
        #expect(entry.sets[0].summary == "8 reps")
    }

    // MARK: - Current entries

    @Test func aVariantEntryRoundTrips() throws {
        let variant = MovementCatalog.benchPress.variant([.equipment: "dumbbell", .angle: "incline"])
        let original = ExerciseEntry(exercise: variant,
                                     sets: [WorkoutSet(kind: .weighted(weight: 70, reps: 8))])

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ExerciseEntry.self, from: data)

        #expect(decoded.exercise == variant)
        #expect(decoded.exercise.name == "Incline Dumbbell Bench Press")
        #expect(decoded.sets.count == 1)
    }

    /// A whole workout, mixing an old entry and a new one in the same file —
    /// which is exactly what the first session logged after this update makes.
    @Test func aWorkoutCanHoldBothShapesAtOnce() throws {
        let json = """
        {"id":"5C4C4F1E-0000-4000-8000-000000000010","date":809100000,"split":"push",
         "entries":[
           \(legacyEntry(exercise: """
             {"id":"bench-press","name":"Bench Press","muscleGroup":"chest","category":"weighted"}
             """)),
           {"id":"5C4C4F1E-0000-4000-8000-000000000011",
            "exercise":\(String(data: try JSONEncoder().encode(MovementCatalog.dips.defaultVariant),
                                encoding: .utf8)!),
            "sets":[]}
         ]}
        """

        let workout = try JSONDecoder().decode(Workout.self, from: Data(json.utf8))

        #expect(workout.entries.count == 2)
        #expect(workout.entries[0].exercise.movementID == "bench-press")
        #expect(workout.entries[1].exercise.movementID == "dips")
        #expect(workout.split.id == "push")
    }
}

/// The picker browses 63 movements, but people search for the 588 — "chin-up"
/// and "hack squat" are words that appear nowhere in the list you'd scroll.
struct PickerSearchTests {

    private func search(_ query: String) -> [(movement: String, via: String?)] {
        let picker = ExercisePickerView(split: .fullBody) { _ in }
        return picker.matches(for: query).map { ($0.movement.id, $0.matchedVariantName) }
    }

    @Test func aVariantOnlyNameFindsItsMovement() {
        let chin = search("chin")
        #expect(chin.contains { $0.movement == "pull-up" && $0.via == "Chin-Up" })
    }

    @Test func renamedVariantsAreAllFindable() {
        // Every one of these is a name lifters use that isn't a movement name.
        let cases = [("hack squat", "squat"), ("pec deck", "chest-fly"),
                     ("rack pull", "deadlift"), ("goblet", "squat"),
                     ("zottman", "biceps-curl"), ("t-bar", "bent-over-row"),
                     ("hammer curl", "biceps-curl"), ("belt squat", "squat"),
                     ("donkey", "calf-raise"), ("suitcase", "farmers-carry")]

        for (query, expected) in cases {
            #expect(search(query).contains { $0.movement == expected },
                    "searching '\(query)' doesn't surface \(expected)")
        }
    }

    @Test func aMovementsOwnNameMatchesWithoutAVariantLabel() {
        let results = search("bench press")
        #expect(results.contains { $0.movement == "bench-press" && $0.via == nil })
    }

    @Test func anEmptyQueryReturnsEverything() {
        #expect(search("").count == MovementCatalog.all.count)
    }

    @Test func nonsenseMatchesNothing() {
        #expect(search("zzzzzz").isEmpty)
    }
}

private extension ExercisePickerView {

    /// Runs the picker's own matcher over the whole catalog, independent of
    /// which muscle groups the split happens to show.
    func matches(for query: String) -> [Match] {
        MovementCatalog.all.compactMap { movement in
            match(movement, query: query)
        }
    }
}
