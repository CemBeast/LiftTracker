//
//  WorkoutSummary.swift
//  WorkoutTracker
//

import Foundation

/// What the Workout Complete pop-up shows about the session you just finished.
struct WorkoutSummary: Identifiable, Equatable {

    let workout: Workout
    /// Lifts that set a record in this session, in the order you did them.
    let records: [Variant]

    /// `history` may already contain `workout`: only sessions before it are
    /// compared against, so it can't be measured against itself.
    init(workout: Workout, history: [Workout]) {
        self.workout = workout
        records = workout.newRecords(against: history)
    }

    var id: UUID { workout.id }

    var title: String { workout.template?.name ?? workout.split.name }

    /// False on a cardio-only day, where sets, reps, volume and the body map
    /// would all be empty.
    var hasLifts: Bool { workout.entries.liftSetCount > 0 }

    var sets: Int { workout.entries.liftSetCount }
    var reps: Int { workout.entries.flatMap(\.sets).reps }
    var volume: Double { workout.entries.volume }
    var setsByMuscle: [MuscleGroup: Double] { workout.entries.setsByMuscle }

    /// `nil` when there was no cardio.
    var cardioSeconds: TimeInterval? {
        let seconds = workout.entries.flatMap(\.sets).reduce(0.0) { total, set in
            if case .cardio(let seconds, _, _) = set.kind { total + seconds } else { total }
        }
        return seconds > 0 ? seconds : nil
    }
}

extension Workout {

    /// The lifts that set an all-time record in this workout, each listed once.
    ///
    /// Compared with every earlier session, not just the last one: beating a
    /// bad day isn't a record. Deloads are ignored on both sides, as they are
    /// in `RepRecords`.
    func newRecords(against history: [Workout]) -> [Variant] {
        let earlier = history
            .filter { $0.id != id && $0.date < date }
            .flatMap(\.entries)

        var found: [Variant] = []
        for entry in entries where !entry.isDeload && entry.exercise.loading != .cardio {
            guard !found.contains(where: { $0.id == entry.exercise.id }) else { continue }
            let past = earlier
                .filter { $0.exercise.id == entry.exercise.id && !$0.isDeload }
                .flatMap(\.sets).map(\.kind)
            if entry.sets.contains(where: { $0.kind.isRecord(against: past) }) {
                found.append(entry.exercise)
            }
        }
        return found
    }
}

extension SetKind {

    /// Heavier than anything in `past`, or more reps (seconds for a hold) than
    /// ever at a load used before.
    ///
    /// A load you've never used that isn't your heaviest is not a record, or
    /// every odd in-between weight would count as one. With no `past`, nothing
    /// counts: a first session has nothing to beat.
    func isRecord(against past: [SetKind]) -> Bool {
        guard wasPerformed, loadStyle != .cardio else { return false }
        // Reps and seconds can't be compared, so only sets of the same shape.
        let past = past.filter { $0.wasPerformed && $0.loadStyle == loadStyle }
        guard let heaviest = past.map(\.recordLoad).max() else { return false }

        if recordLoad > heaviest { return true }

        // "Or heavier": 8 reps at 185 isn't a record if you've done 8 at 205.
        return past.contains { $0.recordLoad == recordLoad }
            && past.allSatisfy { $0.recordLoad < recordLoad || $0.recordValue < recordValue }
    }
}
