//
//  TargetTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Suggested targets. What matters: double progression inside the range,
/// the right baseline (last real session anywhere, else this template's),
/// and no suggestion where there's nothing honest to suggest.
struct TargetTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func day(_ n: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: n))!
    }

    private var squat: Variant { MovementCatalog.movement(id: "squat")!.defaultVariant }
    private var plank: Variant { MovementCatalog.movement(id: "plank")!.defaultVariant }
    private let templateID = UUID()

    private func line(_ variant: Variant, sets: Int = 3, _ low: Int, _ high: Int) -> TemplateExercise {
        TemplateExercise(exercise: variant, sets: sets, target: TargetRange(low: low, high: high))
    }

    private func session(_ n: Int, _ variant: Variant, _ kinds: [SetKind],
                         onTemplate: Bool = false, deload: Bool = false) -> Workout {
        var entry = ExerciseEntry(exercise: variant, sets: kinds.map { WorkoutSet(kind: $0) })
        entry.isDeload = deload
        let stamp = onTemplate ? TemplateStamp(id: templateID, name: "Legs A", exerciseIDs: [variant.id]) : nil
        return Workout(date: day(n), entries: [entry], split: .legs, template: stamp)
    }

    private func lifts(_ pairs: [(Double, Int)]) -> [SetKind] {
        pairs.map { .weighted(weight: $0.0, reps: $0.1) }
    }

    // MARK: - Progression

    @Test func belowTheTopAddsARepPerSet() {
        let history = [session(1, squat, lifts([(225, 8), (225, 7), (225, 6)]))]
        #expect(line(squat, 6, 8).suggestedSets(templateID: templateID, history: history)
                == lifts([(225, 8), (225, 8), (225, 7)]))
    }

    @Test func toppingEverySetAddsWeightAndDropsToTheBottom() {
        let history = [session(1, squat, lifts([(225, 8), (225, 8), (225, 8)]))]
        #expect(line(squat, 6, 8).suggestedSets(templateID: templateID, history: history)
                == lifts([(230, 6), (230, 6), (230, 6)]))
    }

    @Test func extraRowsRepeatTheLastSet() {
        let history = [session(1, squat, lifts([(225, 7), (205, 6)]))]
        #expect(line(squat, sets: 3, 6, 8).suggestedSets(templateID: templateID, history: history)
                == lifts([(225, 8), (205, 7), (205, 7)]))
    }

    @Test func timedLiftsClimbInSeconds() {
        let history = [session(1, plank, [.timed(seconds: 40), .timed(seconds: 45)])]
        #expect(line(plank, sets: 2, 30, 45).suggestedSets(templateID: templateID, history: history)
                == [.timed(seconds: 45), .timed(seconds: 45)])
    }

    @Test func plainBodyweightHoldsAtTheTop() {
        let pullUp = MovementCatalog.movement(id: "pull-up")!.defaultVariant
        let history = [session(1, pullUp, [.bodyweight(reps: 10), .bodyweight(reps: 10)])]
        #expect(line(pullUp, sets: 2, 8, 10).suggestedSets(templateID: templateID, history: history)
                == [.bodyweight(reps: 10), .bodyweight(reps: 10)])
    }

    @Test func addedWeightGoesUpOnceTopped() {
        let pullUp = MovementCatalog.movement(id: "pull-up")!.defaultVariant
        let history = [session(1, pullUp, [.bodyweight(reps: 10, added: 25)])]
        #expect(line(pullUp, sets: 1, 8, 10).suggestedSets(templateID: templateID, history: history)
                == [.bodyweight(reps: 8, added: 30)])
    }

    // MARK: - Baseline

    @Test func outOfRangeBaselineFallsBackToThisTemplate() {
        let history = [
            session(1, squat, lifts([(225, 7), (225, 7), (225, 7)]), onTemplate: true),
            session(2, squat, lifts([(185, 12), (185, 12), (185, 12)])),   // a 12s day elsewhere
        ]
        #expect(line(squat, 6, 8).suggestedSets(templateID: templateID, history: history)
                == lifts([(225, 8), (225, 8), (225, 8)]))
    }

    @Test func outOfRangeWithNoTemplateHistoryGivesNothing() {
        let history = [session(1, squat, lifts([(185, 12)]))]
        #expect(line(squat, 6, 8).suggestedSets(templateID: templateID, history: history) == nil)
    }

    @Test func deloadsAreSkipped() {
        let history = [
            session(1, squat, lifts([(225, 7)])),
            session(2, squat, lifts([(135, 8)]), deload: true),
        ]
        #expect(line(squat, sets: 1, 6, 8).suggestedSets(templateID: templateID, history: history)
                == lifts([(225, 8)]))
    }

    @Test func noRangeOrNoHistoryGivesNothing() {
        let history = [session(1, squat, lifts([(225, 7)]))]
        let noRange = TemplateExercise(exercise: squat, sets: 3, target: nil)
        #expect(noRange.suggestedSets(templateID: templateID, history: history) == nil)
        #expect(line(squat, 6, 8).suggestedSets(templateID: templateID, history: [Workout]()) == nil)
    }
}
