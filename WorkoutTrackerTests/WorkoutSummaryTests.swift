//
//  WorkoutSummaryTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// The Workout Complete pop-up's numbers, and what counts as a new PR.
@MainActor
struct WorkoutSummaryTests {

    private let bench = Self.lift("bench", .chest, secondary: [.triceps], .external)
    private let dip = Self.lift("dip", .chest, .bodyweight)
    private let hang = Self.lift("hang", .forearms, .timed)
    private let treadmill = CardioCatalog.treadmill.defaultVariant

    private static func lift(_ id: String, _ primary: MuscleGroup,
                             secondary: [MuscleGroup] = [], _ loading: LoadStyle) -> Variant {
        Variant(id: id, movementID: id, name: id, primary: primary, coPrimary: [],
                secondary: secondary, loading: loading, selections: [])
    }

    private func entry(_ exercise: Variant, _ kinds: [SetKind], deload: Bool = false) -> ExerciseEntry {
        ExerciseEntry(exercise: exercise, sets: kinds.map { WorkoutSet(kind: $0) }, isDeload: deload)
    }

    private func workout(_ day: Double, _ entries: ExerciseEntry...) -> Workout {
        Workout(date: Date(timeIntervalSinceReferenceDate: 800_000_000 + day * 86_400),
                entries: entries, split: .cardio)
    }

    private func lb(_ weight: Double, _ reps: Int) -> SetKind { .weighted(weight: weight, reps: reps) }

    /// Whether `today` is a bench PR after one earlier session of `past`.
    private func isPR(_ today: SetKind, after past: SetKind...) -> Bool {
        let history = [workout(1, entry(bench, past))]
        return !workout(5, entry(bench, [today])).newRecords(against: history).isEmpty
    }

    // MARK: - PR rule

    @Test func heavierThanEverIsARecord() {
        #expect(isPR(lb(190, 1), after: lb(185, 8)))
    }

    @Test func moreRepsAtAUsedWeightIsARecord() {
        #expect(isPR(lb(185, 8), after: lb(185, 7)))
        #expect(isPR(lb(135, 12), after: lb(185, 7), lb(135, 10)))
    }

    @Test func tyingOrFallingShortIsNot() {
        #expect(!isPR(lb(185, 8), after: lb(185, 8)))
        #expect(!isPR(lb(185, 7), after: lb(185, 8)))
    }

    @Test func repsAlreadyDoneHeavierAreNot() {
        #expect(!isPR(lb(185, 8), after: lb(205, 8), lb(185, 6)))
    }

    @Test func aNewInBetweenWeightIsNot() {
        #expect(!isPR(lb(180, 12), after: lb(185, 8)))
    }

    @Test func comparesWithAllTimeNotLastTime() {
        let history = [workout(1, entry(bench, [lb(185, 8)])),
                       workout(3, entry(bench, [lb(185, 6)]))]
        #expect(workout(5, entry(bench, [lb(185, 7)])).newRecords(against: history).isEmpty)
    }

    @Test func firstTimeIsNot() {
        let today = workout(5, entry(bench, [lb(185, 8)]))
        // Finish saves first, so the history it's given includes today.
        #expect(today.newRecords(against: [today]).isEmpty)
    }

    @Test func deloadsCountOnNeitherSide() {
        let normal = workout(1, entry(bench, [lb(185, 8)]))
        #expect(workout(5, entry(bench, [lb(225, 1)], deload: true))
            .newRecords(against: [normal]).isEmpty)

        let onlyDeload = workout(1, entry(bench, [lb(95, 8)], deload: true))
        #expect(workout(5, entry(bench, [lb(185, 8)]))
            .newRecords(against: [onlyDeload]).isEmpty)
    }

    @Test func lessAssistanceAndLongerHoldsAreRecords() {
        let history = [workout(1, entry(dip, [.bodyweight(reps: 8, added: -60)]),
                               entry(hang, [.timed(seconds: 45, added: 0)]))]
        let today = workout(5, entry(dip, [.bodyweight(reps: 3, added: -40)]),
                            entry(hang, [.timed(seconds: 50, added: 0)]))
        #expect(today.newRecords(against: history).map(\.id) == ["dip", "hang"])
    }

    @Test func eachLiftIsListedOnce() {
        let history = [workout(1, entry(bench, [lb(185, 8)]))]
        let today = workout(5, entry(bench, [lb(190, 5), lb(185, 9)]), entry(bench, [lb(195, 3)]))
        #expect(today.newRecords(against: history).map(\.id) == ["bench"])
    }

    // MARK: - Stats

    @Test func totalsKeepCardioApartFromLifts() {
        let summary = WorkoutSummary(
            workout: workout(5, entry(bench, [lb(100, 10), lb(100, 8)]),
                             entry(hang, [.timed(seconds: 45, added: 0)]),
                             entry(treadmill, [.cardio(seconds: 1200)])),
            history: [])

        #expect(summary.hasLifts)
        #expect(summary.sets == 3)
        #expect(summary.reps == 18)
        #expect(summary.volume == 1800)
        #expect(summary.cardioSeconds == 1200)
        #expect(summary.setsByMuscle == [.chest: 2, .triceps: 1, .forearms: 1])
    }

    @Test func cardioOnlyHasNoLifts() {
        let run = entry(treadmill, [.cardio(seconds: 1200)])
        let summary = WorkoutSummary(workout: workout(5, run),
                                     history: [workout(1, entry(treadmill, [.cardio(seconds: 600)]))])
        #expect(!summary.hasLifts)
        #expect(summary.records.isEmpty)
        #expect(summary.setsByMuscle.isEmpty)
    }

    @Test func noCardioIsNil() {
        #expect(WorkoutSummary(workout: workout(5, entry(bench, [lb(100, 10)])), history: [])
            .cardioSeconds == nil)
    }
}
