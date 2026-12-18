//
//  CardioTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Cardio is stored like a lift but must never be *counted* like one. These
/// pin both halves: the set survives disk, and it stays out of every lifting
/// aggregate.
@MainActor
struct CardioTests {

    private func roundTrip(_ kind: SetKind) throws -> SetKind {
        try JSONDecoder().decode(SetKind.self, from: JSONEncoder().encode(kind))
    }

    private func entry(_ movement: Movement, _ kinds: [SetKind]) -> ExerciseEntry {
        ExerciseEntry(exercise: movement.defaultVariant, sets: kinds.map { WorkoutSet(kind: $0) })
    }

    private let walk = SetKind.cardio(seconds: 1200, meters: 1609.344 * 1.5)

    // MARK: - Persistence

    @Test func cardioSurvivesARoundTrip() throws {
        #expect(try roundTrip(walk) == walk)
        #expect(try roundTrip(.cardio(seconds: 600)) == .cardio(seconds: 600))
    }

    /// A future import (or a hand-written file) may leave distance off.
    @Test func missingDistanceDecodesAsZero() throws {
        let kind = try JSONDecoder().decode(SetKind.self, from: Data(#"{"cardio":{"seconds":900}}"#.utf8))
        #expect(kind == .cardio(seconds: 900, meters: 0))
    }

    // MARK: - Summary

    @Test func summaryReadsTimeThenDistance() {
        #expect(WorkoutSet(kind: walk).summary == "20:00 · 1.5 mi")
        #expect(WorkoutSet(kind: .cardio(seconds: 900)).summary == "15:00")
        #expect(WorkoutSet(kind: .cardio(seconds: 3900)).summary == "1:05:00")
    }

    // MARK: - Shape

    @Test func cardioTakesNoLoad() {
        #expect(walk.takesAddedWeight == false)
        #expect(walk.added == 0)
        #expect(walk.settingAdded(45) == walk)
        #expect(walk.loadStyle == .cardio)
        #expect(SetKind.weighted(weight: 135, reps: 8).recast(to: .cardio) == .cardio(seconds: 0))
    }

    // MARK: - Kept out of lifting stats

    @Test func cardioAddsNoVolume() {
        #expect([entry(CardioCatalog.treadmill, [walk])].volume == 0)
    }

    @Test func cardioCreditsNoMuscle() {
        let sets = [entry(CardioCatalog.treadmill, [walk, walk]),
                    entry(CardioCatalog.stairStepper, [walk])].setsByMuscle
        #expect(sets.isEmpty)
    }

    @Test func cardioStaysOutOfTotalVolume() {
        let workout = Workout(date: .now,
                              entries: [entry(CardioCatalog.bike, [walk, walk, walk]),
                                        entry(MovementCatalog.benchPress, [.weighted(weight: 135, reps: 8)])],
                              split: Split(name: "Push", muscleGroups: [.chest]))

        for metric in VolumeMetric.allCases {
            #expect([workout].volumeRanking(by: metric).allSatisfy { $0.exercise.name != "Bike" })
        }
    }

    @Test func footerTotalsTimeAndDistance() {
        let sets = [WorkoutSet(kind: walk), WorkoutSet(kind: .cardio(seconds: 900))]
        #expect(sets.cardioTotal == "Total 35:00 · 1.5 mi")
        #expect([WorkoutSet(kind: .cardio(seconds: 600))].cardioTotal == "Total 10:00")
    }

    // MARK: - Picker

    private var library: [Movement] { MovementCatalog.all + CardioCatalog.all }

    /// A push day's picker still offers cardio, because a warm-up doesn't
    /// belong to a muscle group, and no machine is filed under one.
    @Test func cardioGetsItsOwnSectionLast() {
        let sections = CatalogSearch.sections(of: library, in: [.chest, .triceps], matching: "")

        #expect(sections.last?.id == "cardio")
        #expect(sections.last?.matches.count == CardioCatalog.all.count)
        for section in sections.dropLast() {
            #expect(section.matches.allSatisfy { $0.movement.loading != .cardio })
        }
    }

    @Test func searchFindsAMachineAndDropsEmptySections() {
        let sections = CatalogSearch.sections(of: library, in: MuscleGroup.allCases, matching: "tread")
        #expect(sections.map(\.id) == ["cardio"])

        let none = CatalogSearch.sections(of: library, in: MuscleGroup.allCases, matching: "bench")
        #expect(none.allSatisfy { $0.id != "cardio" })
    }

    // MARK: - Incline

    /// Flat keeps the bare key, so treadmill history from before the axis
    /// existed is still the same exercise; incline gets its own.
    @Test func inclineIsATreadmillVariant() {
        let flat = CardioCatalog.treadmill.defaultVariant
        let incline = CardioCatalog.treadmill.variant([.angle: "incline"])

        #expect(flat.id == "treadmill")
        #expect(flat.name == "Treadmill")
        #expect(incline.id == "treadmill|angle=incline")
        #expect(incline.name == "Incline Treadmill")
        #expect(incline.loading == .cardio)
        #expect(incline.movementID == flat.movementID)
    }

    // MARK: - Session readout

    @Test func sessionsReadTheirCardioTime() {
        let cardio = [entry(CardioCatalog.bike, [walk]), entry(CardioCatalog.jumpRope, [.cardio(seconds: 600)])]
        #expect(cardio.cardioTime == "30:00 cardio")

        // A lift day keeps its cardio time beside its sets instead of hiding it.
        let bench = entry(MovementCatalog.benchPress, [.weighted(weight: 135, reps: 8)])
        #expect((cardio + [bench]).cardioTime == "30:00 cardio")
        #expect([bench].cardioTime == nil)
        #expect([ExerciseEntry]().cardioTime == nil)
    }

    /// Cardio is reported as time, so the readout's "sets" are lifts only —
    /// while `setCount` still sees the walk, so a cardio-only live session
    /// counts as started.
    @Test func readoutSetsAreLiftsOnly() {
        let bike = entry(CardioCatalog.bike, [walk])
        let bench = entry(MovementCatalog.benchPress, [.weighted(weight: 135, reps: 8),
                                                       .weighted(weight: 135, reps: 8)])
        #expect([bike, bench].liftSetCount == 2)
        #expect([bike, bench].setCount == 3)
        #expect([bike].liftSetCount == 0)
        #expect([bike].setCount == 1)
    }

    /// A cardio-only session drops "0 sets" for its time; a lifting session
    /// that hasn't logged anything yet keeps it.
    @Test func cardioOnlyReadoutsHideTheSetCount() {
        let bike = entry(CardioCatalog.bike, [walk])
        let bench = entry(MovementCatalog.benchPress, [.weighted(weight: 135, reps: 8)])
        #expect([bike].liftSetsText == nil)
        #expect([bike, bench].liftSetsText == "1 sets")
        #expect([entry(MovementCatalog.benchPress, [])].liftSetsText == "0 sets")
        #expect([ExerciseEntry]().liftSetsText == "0 sets")
    }

    // MARK: - Cardio split

    /// Kept out of the seeds, so it never lands in the user's editable list
    /// where it could be renamed or deleted.
    @Test func cardioSplitIsFixedAndOutsideTheEditableList() {
        #expect(Split.cardio.id == "cardio")
        #expect(Split.cardio.muscleGroups.isEmpty)
        #expect(!Split.builtIns.contains(Split.cardio))
    }

    /// No muscle groups means the picker's split scope is the machines alone.
    @Test func cardioSplitPickerShowsOnlyMachines() {
        let sections = CatalogSearch.sections(of: library, in: Split.cardio.muscleGroups, matching: "")
        #expect(sections.map(\.id) == ["cardio"])
    }

    /// Morning cardio, weights at night: two sessions, two splits, two
    /// colours, and the cardio one ranks by when it was first logged.
    @Test func cardioSplitTakesAColourBySeniority() {
        let morning = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: .now)!
        let night = Calendar.current.date(bySettingHour: 19, minute: 0, second: 0, of: .now)!
        let day = [
            Workout(date: morning, entries: [entry(CardioCatalog.treadmill, [walk])], split: .cardio),
            Workout(date: night, entries: [entry(MovementCatalog.benchPress, [.weighted(weight: 135, reps: 8)])],
                    split: .push),
        ]

        #expect(day.splitSeniority == ["cardio": 0, "push": 1])
        #expect(day.splitTokens["cardio"] != day.splitTokens["push"])
    }

    // MARK: - Machine dials

    @Test func dialsSurviveARoundTrip() throws {
        let incline = SetKind.cardio(seconds: 1800, meters: 2000,
                                     dials: CardioDials(speed: 3.5, incline: 12, level: 0))
        #expect(try roundTrip(incline) == incline)
    }

    /// Sets logged before dials existed load with none set.
    @Test func phaseOneSetsLoadWithNoDials() throws {
        let kind = try JSONDecoder().decode(SetKind.self,
                                            from: Data(#"{"cardio":{"seconds":900,"meters":0}}"#.utf8))
        #expect(kind == .cardio(seconds: 900, meters: 0, dials: .none))
    }

    /// Unset dials stay off disk, so a jump-rope set is just time and distance.
    @Test func unsetDialsAreNotWritten() throws {
        let json = String(decoding: try JSONEncoder().encode(SetKind.cardio(seconds: 600)), as: UTF8.self)
        #expect(!json.contains("speed") && !json.contains("incline") && !json.contains("level"))
    }

    @Test func summaryAppendsOnlyTheDialsThatWereSet() {
        let walk = SetKind.cardio(seconds: 1800, meters: 0, dials: CardioDials(speed: 3.5, incline: 12))
        #expect(WorkoutSet(kind: walk).summary == "30:00 · 3.5 mph · 12%")
        let ride = SetKind.cardio(seconds: 1200, meters: 1609.344 * 5, dials: CardioDials(level: 8))
        #expect(WorkoutSet(kind: ride).summary == "20:00 · 5 mi · L8")
    }

    /// Flat treadmill asks speed only; the incline variant adds grade.
    @Test func eachMachineAsksForItsOwnDials() {
        #expect(CardioCatalog.dials(for: CardioCatalog.treadmill.defaultVariant) == [.speed])
        #expect(CardioCatalog.dials(for: CardioCatalog.treadmill.variant([.angle: "incline"])) == [.speed, .incline])
        #expect(CardioCatalog.dials(for: CardioCatalog.bike.defaultVariant) == [.level])
        #expect(CardioCatalog.dials(for: CardioCatalog.stairStepper.defaultVariant) == [.level])
        #expect(CardioCatalog.dials(for: CardioCatalog.outdoorRun.defaultVariant).isEmpty)
        #expect(CardioCatalog.dials(for: CardioCatalog.jumpRope.defaultVariant).isEmpty)
    }

    // MARK: - Weekly minutes

    /// Counts cardio wherever it was logged, skips lifts and other weeks.
    @Test func weeklyMinutesCountOnlyCardioInsideTheWeek() {
        let calendar = TrainingWeek.calendar()
        let week = TrainingWeek.interval(containing: .now, calendar: calendar)
        let inWeek = week.start.addingTimeInterval(3600)
        let lastWeek = week.start.addingTimeInterval(-3600)

        let sessions = [
            Workout(date: inWeek, entries: [entry(CardioCatalog.bike, [.cardio(seconds: 1800)])], split: .cardio),
            // A warm-up inside a lift day still counts; the bench press doesn't.
            Workout(date: inWeek, entries: [entry(CardioCatalog.treadmill, [.cardio(seconds: 600)]),
                                            entry(MovementCatalog.benchPress, [.weighted(weight: 135, reps: 8)])],
                    split: .push),
            Workout(date: lastWeek, entries: [entry(CardioCatalog.jumpRope, [.cardio(seconds: 900)])], split: .cardio),
        ]

        #expect(sessions.cardioMinutes(in: week) == 40)
        #expect(sessions.cardioMinutes(in: TrainingWeek.previous(week, calendar: calendar)) == 15)
    }

    @Test func cardioTileIsAHistoryTile() {
        #expect(HistoryTileKind.allCases.last == .cardio)
        #expect(HistoryTileKind.cardio.title == "Cardio")
    }

    // MARK: - Catalog

    @Test func catalogIsAllCardioWithUniqueIDs() {
        #expect(CardioCatalog.all.allSatisfy { $0.loading == .cardio })
        #expect(Set(CardioCatalog.all.map(\.id)).count == CardioCatalog.all.count)
        // Must not collide with a lift's id, or the two would share history.
        #expect(Set(CardioCatalog.all.map(\.id)).isDisjoint(with: MovementCatalog.all.map(\.id)))
        #expect(CardioCatalog.all.allSatisfy { MovementCatalog.movement(id: $0.id) == $0 })
        #expect(CardioCatalog.tracksDistance.isSubset(of: Set(CardioCatalog.all.map(\.id))))
    }
}
