//
//  WeeklySetsTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Weekly Sets lives or dies on two edges: which week a session lands in, and
/// which colour a count lands on. Both are invisible until a real Sunday or a
/// real 4½-of-5 lands wrong, so the edges are pinned exactly.
struct WeeklySetsTests {

    // MARK: - Fixtures

    private static let zone = TimeZone(identifier: "America/New_York")!

    /// A Monday-first base calendar — the case where "Sunday starts the week"
    /// has to be forced rather than inherited.
    private static let mondayFirst: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_GB")
        cal.timeZone = zone
        cal.firstWeekday = 2
        return cal
    }()

    private let cal = TrainingWeek.calendar(base: WeeklySetsTests.mondayFirst)

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        DateComponents(calendar: Self.mondayFirst, timeZone: Self.zone,
                       year: y, month: m, day: d, hour: h, minute: min).date!
    }

    private func bench(on day: Date, sets: Int) -> Workout {
        let entry = ExerciseEntry(
            exercise: MovementCatalog.benchPress.variant([:]),
            sets: Array(repeating: WorkoutSet(kind: .weighted(weight: 100, reps: 8)), count: sets))
        return Workout(date: day, entries: [entry], split: .push)
    }

    // MARK: - Goal bands

    @Test func bandEdges() {
        #expect(GoalProgress(current: 0, goal: 5) == .low)
        #expect(GoalProgress(current: 1.5, goal: 5) == .low)      // 0.30
        #expect(GoalProgress(current: 2, goal: 6) == .mid)        // exactly ⅓
        #expect(GoalProgress(current: 4, goal: 6) == .near)       // exactly ⅔
        #expect(GoalProgress(current: 4.5, goal: 5) == .near)     // 0.9
        #expect(GoalProgress(current: 5, goal: 5) == .met)
        #expect(GoalProgress(current: 9, goal: 5) == .met)
        #expect(GoalProgress(current: 3, goal: 0) == nil)
    }

    @Test func goalIsFiveForEveryMuscle() {
        #expect(MuscleGroup.allCases.allSatisfy { WeeklySetGoal.goal(for: $0) == 5 })
    }

    // MARK: - Weeks

    @Test func sundayStartsTheWeekEvenInAMondayFirstLocale() {
        let week = TrainingWeek.interval(containing: date(2026, 11, 25), calendar: cal)

        #expect(week.start == date(2026, 11, 22, 0))
        #expect(week.end == date(2026, 11, 29, 0))
    }

    @Test func saturdayNightAndSundayMorningLandInDifferentWeeks() {
        let sessions = [bench(on: date(2026, 11, 21, 23, 59), sets: 4),
                        bench(on: date(2026, 11, 22, 0, 0), sets: 3)]
        let this = TrainingWeek.interval(containing: date(2026, 11, 25), calendar: cal)
        let last = TrainingWeek.previous(this, calendar: cal)

        #expect(sessions.setsByMuscle(in: this)[.chest] == 3)
        #expect(sessions.setsByMuscle(in: last)[.chest] == 4)
    }

    @Test func halfCreditCarriesThrough() {
        let this = TrainingWeek.interval(containing: date(2026, 11, 25), calendar: cal)
        let sets = [bench(on: date(2026, 11, 24), sets: 3)].setsByMuscle(in: this)

        #expect(sets[.chest] == 3)
        #expect(sets[.triceps] == 1.5)
    }

    @Test func weekStraddlingNewYearIsOneWeek() {
        let a = TrainingWeek.interval(containing: date(2026, 12, 31), calendar: cal)
        let b = TrainingWeek.interval(containing: date(2027, 1, 2), calendar: cal)

        #expect(a == b)
        #expect(a.start == date(2026, 12, 27, 0))
    }

    @Test func previousWeekAcrossDSTStartsAtSundayMidnight() {
        let this = TrainingWeek.interval(containing: date(2026, 11, 4), calendar: cal)
        let last = TrainingWeek.previous(this, calendar: cal)

        #expect(last.start == date(2026, 10, 25, 0))
        #expect(last.end == date(2026, 11, 1, 0))
    }

    // MARK: - Row order

    @Test func orderReconciliation() {
        #expect(MuscleGroup.reconciledOrder(nil) == MuscleGroup.headToToe)
        #expect(MuscleGroup.headToToe.count == MuscleGroup.allCases.count)
        #expect(Set(MuscleGroup.headToToe) == Set(MuscleGroup.allCases))

        let order = MuscleGroup.reconciledOrder([.calves, .chest, .calves])
        #expect(Array(order.prefix(2)) == [.calves, .chest])
        #expect(order.count == 17 && Set(order).count == 17)
        #expect(Array(order.dropFirst(2))
                == MuscleGroup.headToToe.filter { ![.calves, .chest].contains($0) })
    }
}
