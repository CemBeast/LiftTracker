//
//  TemplateTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Templates. What matters: a session follows its template exactly when it
/// did the template's lifts (order and set counts free), starting one fills
/// rows from the last real session, and old files load.
struct TemplateTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func day(_ n: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: n))!
    }

    private func lift(_ id: String, _ request: [AxisKind: String] = [:]) -> Variant {
        MovementCatalog.movement(id: id)!.variant(request)
    }

    private var squat: Variant { lift("squat") }
    private var extensionMachine: Variant { lift("leg-extension") }
    private var calves: Variant { lift("calf-raise") }

    private func template(_ variants: [Variant], sets: Int = 3) -> WorkoutTemplate {
        WorkoutTemplate(name: "Legs A", split: .legs,
                        exercises: variants.map { TemplateExercise(exercise: $0, sets: sets, target: nil) })
    }

    private func entry(_ variant: Variant, sets: Int = 1, deload: Bool = false,
                       kind: SetKind = .weighted(weight: 100, reps: 8)) -> ExerciseEntry {
        var entry = ExerciseEntry(exercise: variant,
                                  sets: (0..<sets).map { _ in WorkoutSet(kind: kind) })
        entry.isDeload = deload
        return entry
    }

    private func session(of template: WorkoutTemplate, _ entries: [ExerciseEntry]) -> Workout {
        Workout(date: day(1), entries: entries, split: .legs, template: template.stamp)
    }

    // MARK: - Target range

    @Test func targetRangeTidiesWhatWasTyped() {
        #expect(TargetRange(low: 0, high: 0) == nil)
        #expect(TargetRange(low: 8, high: 0)?.text == "8")
        #expect(TargetRange(low: 0, high: 5)?.text == "5")
        #expect(TargetRange(low: 12, high: 8)?.text == "8–12")
    }

    @Test func prescriptionsReadLikeAProgram() {
        #expect(TemplateExercise(exercise: squat, sets: 4, target: TargetRange(low: 6, high: 8)).prescription == "4×6–8")
        #expect(TemplateExercise(exercise: lift("plank"), sets: 3, target: TargetRange(low: 30, high: 45)).prescription == "3×30–45s")
        #expect(TemplateExercise(exercise: squat, sets: 4, target: nil).prescription == "4 sets")
        #expect(TemplateExercise(exercise: squat, sets: 1, target: nil).prescription == "1 set")
    }

    @Test func setCountsAreClampedAndCardioTakesNoTarget() {
        #expect(TemplateExercise(exercise: squat, sets: 0, target: nil).sets == 1)
        #expect(TemplateExercise(exercise: squat, sets: 99, target: nil).sets == 20)
        let treadmill = MovementCatalog.movement(id: "treadmill")!.defaultVariant
        #expect(TemplateExercise(exercise: treadmill, sets: 1, target: TargetRange(low: 20, high: 30)).target == nil)
    }

    // MARK: - Following a template

    @Test func orderAndSetCountsDontMatter() {
        let legs = template([squat, extensionMachine, calves])
        let done = session(of: legs, [entry(calves, sets: 5), entry(squat, sets: 1), entry(extensionMachine, sets: 2)])
        #expect(done.followsTemplate)
    }

    @Test func addingALiftMakesItAnOrdinaryDay() {
        let legs = template([squat, calves])
        let extra = session(of: legs, [entry(squat), entry(calves), entry(extensionMachine)])
        #expect(extra.followsTemplate == false)
    }

    @Test func anAddedLiftWithNoSetsDoesntCount() {
        // Finish drops it, so it can't be what knocks the session off.
        let legs = template([squat, calves])
        let added = session(of: legs, [entry(squat), entry(calves), entry(extensionMachine, sets: 0)])
        #expect(added.followsTemplate)
    }

    @Test func skippingALiftMakesItAnOrdinaryDay() {
        let legs = template([squat, calves])
        #expect(session(of: legs, [entry(squat)]).followsTemplate == false)
        #expect(session(of: legs, [entry(squat), entry(calves, sets: 0)]).followsTemplate == false,
                "a lift cleared of every set counts as skipped")
    }

    @Test func swappingAVariantMakesItAnOrdinaryDay() {
        let legs = template([squat, calves])
        let paused = lift("squat", [.tempo: "paused"])
        #expect(session(of: legs, [entry(paused), entry(calves)]).followsTemplate == false)
    }

    @Test func aDeloadedLiftStillFollowsTheTemplate() {
        let legs = template([squat, calves])
        #expect(session(of: legs, [entry(squat, deload: true), entry(calves)]).followsTemplate)
    }

    @Test func aSessionWithNoTemplateFollowsNone() {
        #expect(Workout(date: day(1), entries: [entry(squat)], split: .legs).followsTemplate == false)
    }

    // MARK: - Storage

    @Test func workoutsSavedBeforeTemplatesLoadWithoutOne() throws {
        let workout = Workout(date: day(1), entries: [], split: .legs)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(workout)) as! [String: Any]
        #expect(json["template"] == nil, "no template, no key written")
        json["template"] = nil
        let decoded = try JSONDecoder().decode(Workout.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.template == nil)
    }

    @Test func templatesAndStampsRoundTrip() throws {
        let legs = template([squat, calves], sets: 4)
        let back = try JSONDecoder().decode(WorkoutTemplate.self, from: JSONEncoder().encode(legs))
        #expect(back == legs)

        let workout = session(of: legs, [entry(squat), entry(calves)])
        let workoutBack = try JSONDecoder().decode(Workout.self, from: JSONEncoder().encode(workout))
        #expect(workoutBack.template == legs.stamp)
        #expect(workoutBack.followsTemplate)
    }

    // MARK: - Starting a session

    @Test func startingLaysOutEveryLiftWithItsSetCount() {
        let legs = WorkoutTemplate(name: "Legs A", split: .legs, exercises: [
            TemplateExercise(exercise: squat, sets: 4, target: nil),
            TemplateExercise(exercise: calves, sets: 2, target: nil),
        ])
        let started = legs.startingWorkout(history: [Workout](), split: .legs, now: day(9))

        #expect(started.entries.map(\.exercise.id) == [squat.id, calves.id])
        #expect(started.entries.map(\.sets.count) == [4, 2])
        #expect(started.template == legs.stamp)
        #expect(started.date == day(9))
        #expect(started.followsTemplate, "a fresh session follows its template")
    }

    @Test func rowsCopyLastTimeSetBySetAndRepeatItsLast() {
        let last = Workout(date: day(1), entries: [ExerciseEntry(exercise: squat, sets: [
            WorkoutSet(kind: .weighted(weight: 225, reps: 5)),
            WorkoutSet(kind: .weighted(weight: 205, reps: 8)),
        ])], split: .legs)

        let rows = WorkoutTemplate.openingSets(for: squat, count: 3, history: [last]).map(\.kind)
        #expect(rows == [.weighted(weight: 225, reps: 5),
                         .weighted(weight: 205, reps: 8),
                         .weighted(weight: 205, reps: 8)])
    }

    @Test func rowsSkipADeloadForTheRealSessionBefore() {
        let real = Workout(date: day(1), entries: [entry(squat, kind: .weighted(weight: 225, reps: 5))], split: .legs)
        let light = Workout(date: day(8), entries: [entry(squat, deload: true, kind: .weighted(weight: 135, reps: 5))],
                            split: .legs)
        let rows = WorkoutTemplate.openingSets(for: squat, count: 1, history: [real, light])
        #expect(rows.first?.kind == .weighted(weight: 225, reps: 5))
    }

    @Test func aLiftNeverDoneStartsBlank() {
        let rows = WorkoutTemplate.openingSets(for: lift("plank"), count: 2, history: [Workout]())
        #expect(rows.map(\.kind) == [.timed(seconds: 0), .timed(seconds: 0)])
    }

    // MARK: - Save as template

    @Test func draftingTakesSetCountAndTheRangeActuallyDone() {
        let logged = ExerciseEntry(exercise: squat, sets: [
            WorkoutSet(kind: .weighted(weight: 225, reps: 8)),
            WorkoutSet(kind: .weighted(weight: 225, reps: 8)),
            WorkoutSet(kind: .weighted(weight: 225, reps: 6)),
        ])
        let drafted = TemplateExercise(drafting: logged)
        #expect(drafted.sets == 3)
        #expect(drafted.target == TargetRange(low: 6, high: 8))
        #expect(drafted.prescription == "3×6–8")
    }

    @Test func draftingAHoldUsesSeconds() {
        let held = ExerciseEntry(exercise: lift("plank"), sets: [WorkoutSet(kind: .timed(seconds: 45))])
        #expect(TemplateExercise(drafting: held).prescription == "1×45s")
    }
}

// MARK: - View model

/// The parts that go through `WorkoutViewModel` and its files. Serialized
/// for the same reason as `CustomMovementTests`.
@MainActor
@Suite(.serialized)
struct TemplateStoreTests {

    private func freshViewModel() -> WorkoutViewModel {
        for file in ["workouts.json", "active-workout.json", "splits.json", "templates.json"] {
            JSONStore.remove(file)
        }
        return WorkoutViewModel()
    }

    private var squat: Variant { MovementCatalog.movement(id: "squat")!.defaultVariant }

    private func make(_ vm: WorkoutViewModel, _ name: String = "Legs A") -> WorkoutTemplate? {
        vm.addTemplate(name: name, split: .legs,
                       exercises: [TemplateExercise(exercise: squat, sets: 3, target: TargetRange(low: 5, high: 8))])
    }

    @Test func survivesARelaunch() throws {
        let vm = freshViewModel()
        let made = try #require(make(vm))
        #expect(WorkoutViewModel().templates == [made])
    }

    @Test func refusesABlankDuplicateOrEmptyTemplate() {
        let vm = freshViewModel()
        #expect(make(vm) != nil)
        #expect(make(vm, " legs a ") == nil, "names are unique, ignoring case and spaces")
        #expect(make(vm, "   ") == nil)
        #expect(vm.addTemplate(name: "Empty", split: .legs, exercises: []) == nil)
        #expect(vm.templates.count == 1)
    }

    @Test func startingAndFinishingKeepsTheStamp() throws {
        let vm = freshViewModel()
        let legs = try #require(make(vm))

        vm.startWorkout(template: legs)
        let active = try #require(vm.activeWorkout)
        #expect(active.entries.first?.sets.count == 3)
        #expect(active.followsTemplate)

        vm.finishWorkout()
        #expect(vm.workouts.first?.template == legs.stamp)
    }

    @Test func renamingReachesHistory() throws {
        let vm = freshViewModel()
        let legs = try #require(make(vm))
        vm.startWorkout(template: legs)
        // Blank rows would make an empty finish; give the set something.
        vm.editActive { workout in
            let entry = workout.entries[0]
            workout.updateSet(entry.sets[0].id, inEntry: entry.id, to: .weighted(weight: 225, reps: 5))
        }
        vm.finishWorkout()

        vm.renameTemplate(legs.id, to: "Legs Heavy")
        #expect(vm.templates.first?.name == "Legs Heavy")
        #expect(vm.workouts.first?.template?.name == "Legs Heavy")
        #expect(vm.templates.first?.exercises == legs.exercises, "renaming never touches the lifts")
    }

    @Test func aSplitRenameReachesItsTemplates() throws {
        let vm = freshViewModel()
        let legs = try #require(make(vm))
        vm.updateSplit(Split.legs.id, name: "Lower", muscleGroups: Set(Split.legs.muscleGroups))
        #expect(vm.templates.first { $0.id == legs.id }?.split.name == "Lower")
    }

    @Test func deletingKeepsHistory() throws {
        let vm = freshViewModel()
        let legs = try #require(make(vm))
        vm.startWorkout(template: legs)
        vm.finishWorkout()
        vm.deleteTemplate(legs.id)
        #expect(vm.templates.isEmpty)
        #expect(vm.workouts.first?.template == legs.stamp)
    }
}
