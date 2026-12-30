//
//  MuscleMixTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Split Mix's time range and its share of sets per muscle.
@MainActor
struct MuscleMixTests {

    private static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        return cal
    }()

    private func date(_ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        Self.calendar.date(from: DateComponents(year: 2026, month: month, day: day,
                                                hour: hour, minute: minute))!
    }

    private func entry(_ primary: MuscleGroup, secondary: [MuscleGroup] = [], sets: Int) -> ExerciseEntry {
        let lift = Variant(id: primary.rawValue, movementID: primary.rawValue, name: "Lift",
                           primary: primary, coPrimary: [], secondary: secondary,
                           loading: .external, selections: [])
        return ExerciseEntry(exercise: lift, sets: (0..<sets).map { _ in
            WorkoutSet(kind: .weighted(weight: 100, reps: 8))
        })
    }

    private func workout(_ date: Date, _ entries: ExerciseEntry...) -> Workout {
        Workout(date: date, entries: entries, split: .push)
    }

    // MARK: - Range

    @Test func wheelOffersAllTimeThenTwelveWeeks() {
        #expect(MixRange.options.count == 13)
        #expect(MixRange.options.first == .allTime)
        #expect(MixRange.options.last == .weeks(12))
        #expect(MixRange.weeks(1).title == "Last 1 week")
        #expect(MixRange.weeks(12).title == "Last 12 weeks")
    }

    @Test func oneWeekIsTodayAndTheSixDaysBefore() {
        let inside = workout(date(12, 23, 0), entry(.chest, sets: 1))
        let outside = workout(date(12, 22, 23, 59), entry(.chest, sets: 1))
        let kept = [inside, outside].within(.weeks(1), now: date(12, 29, 18), calendar: Self.calendar)
        #expect(kept.map(\.id) == [inside.id])
    }

    @Test func theEdgeIsMidnightAcrossAClockChange() {
        // Clocks went back on Nov 1, 2026.
        #expect(MixRange.weeks(1).start(now: date(11, 4), calendar: Self.calendar) == date(10, 29, 0))
    }

    @Test func allTimeKeepsEverything() {
        let history = [workout(date(1, 1), entry(.chest, sets: 1)), workout(date(12, 29), entry(.chest, sets: 1))]
        #expect(history.within(.allTime, now: date(12, 29), calendar: Self.calendar).count == 2)
    }

    // MARK: - Shares

    @Test func sharesAreOfCountedSetsAndAddUpToOne() {
        // 4 chest + 2 triceps from bench, 2 quads.
        let shares = [workout(date(12, 1), entry(.chest, secondary: [.triceps], sets: 4)),
                      workout(date(12, 2), entry(.quads, sets: 2))].muscleShares
        #expect(shares[0] == MuscleShare(muscle: .chest, sets: 4, fraction: 0.5, barFraction: 1))
        #expect(abs(shares.reduce(0) { $0 + $1.fraction } - 1) < 0.0001)
        // A tie goes head to toe.
        #expect(shares[1].muscle == .triceps)
        #expect(shares[2].muscle == .quads)
        #expect(shares[2].barFraction == 0.5)
    }

    @Test func untrainedMusclesStayListedAtZero() {
        let shares = [workout(date(12, 1), entry(.chest, sets: 4))].muscleShares
        #expect(Set(shares.map(\.muscle)) == Set(MuscleGroup.allCases))
        #expect(shares.count == MuscleGroup.allCases.count)
        #expect(shares.last?.fraction == 0)
    }

    @Test func cardioAloneIsNoShares() {
        let run = ExerciseEntry(exercise: CardioCatalog.treadmill.defaultVariant,
                                sets: [WorkoutSet(kind: .cardio(seconds: 600))])
        #expect([workout(date(12, 1), run)].muscleShares.isEmpty)
        #expect([Workout]().muscleShares.isEmpty)
    }

    // MARK: - By split

    private func day(_ split: Split, _ entries: ExerciseEntry...) -> Workout {
        Workout(date: date(12, 1), entries: entries, split: split)
    }

    @Test func aSplitShowsItsSkippedMusclesAndWhatElseItHit() {
        let mix = [day(.legs, entry(.quads, secondary: [.lowerBack], sets: 6), entry(.calves, sets: 1)),
                   day(.push, entry(.chest, sets: 10))].muscleMix(for: .legs)
        #expect(mix.sessions == 1)
        #expect(Set(mix.own.map(\.muscle)) == Set(Split.legs.muscleGroups))
        #expect(mix.own.first?.fraction == 0.6)                                  // 6 of 10
        #expect(mix.own.first { $0.muscle == .calves }?.fraction == 0.1)
        #expect(mix.own.first { $0.muscle == .hamstrings }?.sets == 0)
        #expect(mix.alsoHit.map(\.muscle) == [.lowerBack])                       // no push day chest
        #expect(abs((mix.own + mix.alsoHit).reduce(0) { $0 + $1.fraction } - 1) < 0.0001)
    }

    @Test func editedMusclesDecideWhatIsItsOwn() {
        let edited = Split(id: Split.legs.id, name: "Legs", muscleGroups: [.quads, .lowerBack])
        let mix = [day(.legs, entry(.quads, secondary: [.lowerBack], sets: 6))].muscleMix(for: edited)
        #expect(mix.own.map(\.muscle) == [.quads, .lowerBack])
        #expect(mix.alsoHit.isEmpty)
    }

    @Test func opensOnTheBuiltInTrainedMost() {
        let own = Split(id: "mine", name: "Mine", muscleGroups: [.core])
        #expect([day(.push), day(.legs), day(.legs), day(own), day(own), day(own)].mostTrainedBuiltIn == .legs)
        #expect([day(.legs), day(.push)].mostTrainedBuiltIn == .push)
        #expect([Workout]().mostTrainedBuiltIn == .upper)
    }
}
