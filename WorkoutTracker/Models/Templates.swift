//
//  Templates.swift
//  WorkoutTracker
//

import Foundation

// MARK: - Template
//
// A template is a split day with its lifts written down: "Legs A" is 4 sets of
// squats, 3 of leg extensions, 4 of calf raises. Starting one opens a session
// with those exercises and set rows already in place, filled from last time.
//
// The point of templates is comparison — Legs A this week against Legs A three
// weeks ago — so two rules hold everything up:
//
//  1. A template is locked once created. Only its name can change. If the
//     list could be edited, "Legs A" in March and "Legs A" in May would be two
//     different workouts under one name, and the comparison would be measuring
//     the edit. A changed version is a new template ("Duplicate as New").
//  2. A session only counts as that template if it did exactly its exercises.
//     Set counts and order are free; adding, skipping or swapping a lift makes
//     it an ordinary day of the split. That's computed from what was logged
//     (`Workout.followsTemplate`), never stored, so deleting a stray exercise
//     puts the session back on the template.

/// A rep target on a template exercise — or seconds, for a timed lift.
/// `low == high` is a fixed target ("5"); otherwise a range ("6–8").
struct TargetRange: Codable, Equatable, Hashable {
    let low: Int
    let high: Int

    /// Tidies what was typed: blanks/zeros on both ends mean no target, one
    /// blank end means a fixed target, and a backwards range is flipped.
    init?(low: Int, high: Int) {
        let ends = [low, high].filter { $0 > 0 }
        guard let lowest = ends.min(), let highest = ends.max() else { return nil }
        self.low = lowest
        self.high = highest
    }

    var text: String { low == high ? "\(low)" : "\(low)–\(high)" }
}

/// One lift in a template: what, how many sets, and what to aim for.
struct TemplateExercise: Identifiable, Codable, Equatable {
    var id = UUID()
    let exercise: Variant
    let sets: Int
    /// Reps, or seconds for a timed lift. Cardio has none — a treadmill bout
    /// isn't counted in reps.
    let target: TargetRange?

    /// What the set stepper allows.
    static let setRange = 1...20

    init(exercise: Variant, sets: Int, target: TargetRange?) {
        self.exercise = exercise
        self.sets = min(max(sets, Self.setRange.lowerBound), Self.setRange.upperBound)
        self.target = exercise.loading == .cardio ? nil : target
    }

    /// `4×6–8` · `3×30–45s` · `4 sets` when there's no target.
    var prescription: String {
        guard let target else { return sets == 1 ? "1 set" : "\(sets) sets" }
        let unit = exercise.loading == .timed ? "s" : ""
        return "\(sets)×\(target.text)\(unit)"
    }

    /// What the target is counted in, for the editor's column label.
    var targetUnit: String? { Self.unit(for: exercise.loading) }

    static func unit(for loading: LoadStyle) -> String? {
        switch loading {
        case .external, .bodyweight: "reps"
        case .timed:                 "sec"
        case .cardio:                nil
        }
    }
}

struct WorkoutTemplate: Identifiable, Codable, Equatable {
    var id = UUID()
    /// The one thing that can change after creation.
    var name: String
    /// The split it's a day of — copied in like `Workout.split`, and kept in
    /// step with renames by `WorkoutViewModel.updateSplit`.
    var split: Split
    /// Locked: `let`, and nothing in the app rewrites it. See the file header.
    let exercises: [TemplateExercise]

    /// What a session started from this template carries.
    var stamp: TemplateStamp {
        TemplateStamp(id: id, name: name, exerciseIDs: exercises.map(\.exercise.id))
    }
}

/// The template a session was started from, copied into the `Workout`.
///
/// Carries the exercise list itself, not just the id, so a session can still
/// say whether it followed its template after the template is deleted.
struct TemplateStamp: Codable, Equatable, Hashable {
    let id: UUID
    /// Rewritten when the template is renamed, like a split's name.
    var name: String
    let exerciseIDs: [String]
}

// MARK: - Following a template

extension Workout {

    /// Whether this session did exactly its template's exercises — the test
    /// for being comparable with the template's other sessions.
    ///
    /// An exercise counts as done if it has any set rows, which is the same
    /// line Finish draws (`dropEmptyEntries`): an exercise you added and never
    /// logged is dropped, so it can't knock a session off its template, and a
    /// template exercise you cleared out counts as skipped. Set counts and
    /// order don't matter.
    var followsTemplate: Bool {
        guard let template else { return false }
        let done = entries.filter { !$0.sets.isEmpty }.map(\.exercise.id)
        return done.sorted() == template.exerciseIDs.sorted()
    }
}

// MARK: - Starting a session

extension WorkoutTemplate {

    /// A fresh session of this template: every exercise in order, each with
    /// its set count of rows already filled in from last time.
    ///
    /// `split` is passed in rather than read off the template so the session
    /// gets the split as it is *now* — what the picker filters by.
    func startingWorkout(history: some Collection<Workout>, split: Split,
                         now: Date = .now) -> Workout {
        Workout(date: now,
                entries: exercises.map { item in
                    ExerciseEntry(exercise: item.exercise,
                                  sets: Self.openingSets(for: item.exercise, count: item.sets,
                                                         history: history))
                },
                split: split,
                template: stamp)
    }

    /// `count` rows, set by set from the last real (non-deload) session of
    /// the lift: row 2 copies last time's set 2, and rows past what you did
    /// then repeat its last set. A lift you've never done gets blank rows.
    static func openingSets(for variant: Variant, count: Int,
                            history: some Collection<Workout>) -> [WorkoutSet] {
        let last = history.lastPerformance(of: variant) ?? []
        return (0..<count).map { index in
            WorkoutSet(kind: last.isEmpty
                       ? .blank(variant.loading)
                       : last[min(index, last.count - 1)].kind)
        }
    }
}

extension TemplateExercise {

    /// A template line drafted from a logged exercise, for "Save as
    /// Template": its set count, and the range of reps (or seconds) it
    /// actually did — 8, 8, 6 drafts `3×6–8`.
    init(drafting entry: ExerciseEntry) {
        let counts: [Int] = entry.sets.compactMap { set in
            switch set.kind {
            case .weighted(_, let reps), .bodyweight(let reps, _): reps > 0 ? reps : nil
            case .timed(let seconds, _): seconds > 0 ? Int(seconds) : nil
            case .cardio: nil
            }
        }
        self.init(exercise: entry.exercise,
                  sets: max(entry.sets.count, 1),
                  target: TargetRange(low: counts.min() ?? 0, high: counts.max() ?? 0))
    }
}

extension SetKind {

    /// An empty row of the shape `loading` logs — what a new set starts as
    /// when there's no history to copy.
    static func blank(_ loading: LoadStyle) -> SetKind {
        switch loading {
        case .external:   .weighted(weight: 0, reps: 0)
        case .bodyweight: .bodyweight(reps: 0)
        case .timed:      .timed(seconds: 0)
        case .cardio:     .cardio(seconds: 0)
        }
    }
}
