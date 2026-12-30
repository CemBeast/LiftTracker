import Foundation
import Testing
@testable import WorkoutTracker
@MainActor struct TmpSeedTests {
    @Test func seed() {
        func l(_ p: MuscleGroup, _ s: [MuscleGroup], _ n: Int) -> ExerciseEntry {
            let v = Variant(id: p.rawValue, movementID: p.rawValue, name: p.rawValue, primary: p, coPrimary: [], secondary: s, loading: .external, selections: [])
            return ExerciseEntry(exercise: v, sets: (0..<n).map { _ in WorkoutSet(kind: .weighted(weight: 100, reps: 8)) })
        }
        let own = Split(id: "own-1", name: "My Split", muscleGroups: [.core])
        var all: [Workout] = []
        for i in 0..<40 {
            let d = Calendar.current.date(byAdding: .day, value: -(i * 3 + 10), to: .now)!
            switch i % 4 {
            case 0: all.append(Workout(date: d, entries: [l(.chest, [.triceps, .frontDeltoids], 6), l(.sideDeltoids, [], 4)], split: .push))
            case 1: all.append(Workout(date: d, entries: [l(.lats, [.biceps, .forearms], 7), l(.rearDeltoids, [.traps], 3)], split: .pull))
            case 2: all.append(Workout(date: d, entries: [l(.quads, [.glutes], 6), l(.hamstrings, [.lowerBack], 4)] + (i == 2 ? [l(.calves, [], 1)] : []), split: .legs))
            default: all.append(Workout(date: d, entries: [l(.core, [], 3)], split: own))
            }
        }
        JSONStore.save(all, to: "workouts.json")
    }
}
