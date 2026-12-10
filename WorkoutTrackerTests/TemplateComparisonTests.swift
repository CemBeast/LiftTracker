//
//  TemplateComparisonTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Template comparison. What matters: only on-template sessions are offered,
/// the earlier one is always on the left, lifts come in template order, and
/// a deload gets no changes.
struct TemplateComparisonTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func day(_ n: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: n))!
    }

    private func lift(_ id: String) -> Variant { MovementCatalog.movement(id: id)!.defaultVariant }
    private var squat: Variant { lift("squat") }
    private var pullUp: Variant { lift("pull-up") }
    private var plank: Variant { lift("plank") }

    private var legs: WorkoutTemplate {
        WorkoutTemplate(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
                        name: "Legs A", split: .legs,
                        exercises: [squat, pullUp, plank].map {
                            TemplateExercise(exercise: $0, sets: 2, target: nil)
                        })
    }

    private func entry(_ variant: Variant, _ kinds: [SetKind], deload: Bool = false) -> ExerciseEntry {
        var entry = ExerciseEntry(exercise: variant, sets: kinds.map { WorkoutSet(kind: $0) })
        entry.isDeload = deload
        return entry
    }

    private func session(_ n: Int, squat squatSets: [SetKind], deload: Bool = false,
                         pullUps: [SetKind] = [.bodyweight(reps: 8)],
                         holds: [SetKind] = [.timed(seconds: 30)]) -> Workout {
        // Logged in a different order from the template on purpose.
        Workout(date: day(n), entries: [entry(plank, holds), entry(pullUp, pullUps),
                                        entry(squat, squatSets, deload: deload)],
                split: .legs, template: legs.stamp)
    }

    // MARK: - Which sessions

    @Test func onlyOnTemplateSessionsNewestFirst() {
        let old = session(1, squat: [.weighted(weight: 225, reps: 5)])
        let new = session(8, squat: [.weighted(weight: 230, reps: 5)])
        var offTemplate = session(15, squat: [.weighted(weight: 235, reps: 5)])
        offTemplate.entries.removeFirst()   // skipped the plank
        let plainDay = Workout(date: day(20), entries: [entry(squat, [.weighted(weight: 240, reps: 5)])],
                               split: .legs)

        let offered = [old, offTemplate, new, plainDay].sessions(following: legs.id)
        #expect(offered.map(\.id) == [new.id, old.id])
    }

    // MARK: - Lifts

    @Test func earlierSessionIsThenWhicheverOrderItsGiven() {
        let old = session(1, squat: [.weighted(weight: 225, reps: 5)])
        let new = session(8, squat: [.weighted(weight: 230, reps: 5)])
        #expect(TemplateComparison(new, old).then.id == old.id)
        #expect(TemplateComparison(old, new).now.id == new.id)
    }

    @Test func liftsFollowTheTemplateOrder() {
        let comparison = TemplateComparison(session(1, squat: [.weighted(weight: 225, reps: 5)]),
                                            session(8, squat: [.weighted(weight: 230, reps: 5)]))
        #expect(comparison.lifts.map(\.id) == [squat.id, pullUp.id, plank.id])
    }

    @Test func bestIsMeasuredByHowTheLiftIsLoaded() throws {
        let comparison = TemplateComparison(
            session(1, squat: [.weighted(weight: 225, reps: 8), .weighted(weight: 225, reps: 6)],
                    pullUps: [.bodyweight(reps: 8), .bodyweight(reps: 6)],
                    holds: [.timed(seconds: 30)]),
            session(8, squat: [.weighted(weight: 230, reps: 6), .weighted(weight: 230, reps: 6)],
                    pullUps: [.bodyweight(reps: 10)],
                    holds: [.timed(seconds: 45)]))
        let lifts = comparison.lifts

        let squatBest = try #require(lifts[0].best)
        let thenMax: Double = 225 * (1 + 8.0 / 30)   // 285
        let nowMax: Double = 230 * (1 + 6.0 / 30)    // 276
        let volume = TemplateComparison.Change(then: 3150, now: 2760, measure: .pounds)
        #expect(squatBest.measure == .estimatedMax)
        #expect(squatBest.then == thenMax)
        #expect(squatBest.now == nowMax)
        #expect(lifts[0].volume == volume)
        #expect(lifts[0].rowCount == 2)

        #expect(lifts[1].best == .init(then: 8, now: 10, measure: .reps))
        #expect(lifts[1].volume == nil, "plain bodyweight moves no measurable load")
        #expect(lifts[1].rowCount == 2, "the longer side sets the rows")

        #expect(lifts[2].best == .init(then: 30, now: 45, measure: .seconds))
        #expect(lifts[2].best?.delta == 15)
    }

    @Test func aDeloadOnEitherSideGetsNoChanges() {
        let comparison = TemplateComparison(session(1, squat: [.weighted(weight: 225, reps: 5)]),
                                            session(8, squat: [.weighted(weight: 135, reps: 5)], deload: true))
        let squatLift = comparison.lifts[0]
        #expect(squatLift.isDeload)
        #expect(squatLift.best == nil)
        #expect(squatLift.volume == nil)
        #expect(squatLift.now.count == 1, "the sets still show")
        #expect(comparison.lifts[1].best != nil, "other lifts are unaffected")
    }
}

extension TemplateComparisonTests {

    @Test func historyListsEachTemplatesOnTemplateSessions() {
        let old = session(1, squat: [.weighted(weight: 225, reps: 5)])
        let new = session(8, squat: [.weighted(weight: 230, reps: 5)])
        var offTemplate = session(15, squat: [.weighted(weight: 235, reps: 5)])
        offTemplate.entries.removeFirst()

        let other = WorkoutTemplate(name: "Push A", split: .push,
                                    exercises: [TemplateExercise(exercise: squat, sets: 1, target: nil)])
        let push = Workout(date: day(3), entries: [entry(squat, [.weighted(weight: 135, reps: 5)])],
                           split: .push, template: other.stamp)

        let histories = [old, push, offTemplate, new].templateHistories
        #expect(histories.map(\.name) == ["Legs A", "Push A"], "most recently trained first")
        #expect(histories[0].sessions.map(\.id) == [new.id, old.id])
        #expect(histories[0].isComparable)
        #expect(histories[1].isComparable == false, "one session, nothing to compare it with")
    }
}
