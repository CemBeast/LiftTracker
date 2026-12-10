//
//  TemplateComparison.swift
//  WorkoutTracker
//

import Foundation

// MARK: - Template comparison
//
// Legs A today against Legs A on any earlier day, lift by lift. Only sessions
// that *followed* the template are comparable — same lifts, so every row has
// a partner. (That's the whole reason templates are locked; see
// `Templates.swift`.)
//
// Per lift it carries both sessions' sets for the side-by-side rows, plus two
// summary changes: the best set (e1RM, reps or seconds, by how the lift is
// loaded) and volume. A lift deloaded in either session gets no changes —
// "−40 e1RM" against a light week is the deload working, not a regression.

extension Collection<Workout> {

    /// The sessions that followed a template, newest first — what the
    /// comparison picks its two from.
    func sessions(following templateID: UUID) -> [Workout] {
        filter { $0.template?.id == templateID && $0.followsTemplate }
            .sorted { $0.date > $1.date }
    }
}

struct TemplateComparison {

    /// The earlier session — left column.
    let then: Workout
    /// The later session — right column.
    let now: Workout
    /// In the template's order.
    let lifts: [Lift]

    /// Takes the two in either order; the earlier one is always `then`.
    init(_ first: Workout, _ second: Workout) {
        let (then, now) = first.date <= second.date ? (first, second) : (second, first)
        self.then = then
        self.now = now

        // The stamp's order is the template's. Both sessions followed it, so
        // the same lifts are in both; anything outside it (impossible for an
        // on-template session, but cheap to cover) is left off.
        let order = now.template?.exerciseIDs ?? now.entries.map(\.exercise.id)
        lifts = order.compactMap { id in
            Lift(id: id, then: then.entries.filter { $0.exercise.id == id },
                 now: now.entries.filter { $0.exercise.id == id })
        }
    }

    struct Lift: Identifiable {
        let variant: Variant
        let then: [WorkoutSet]
        let now: [WorkoutSet]
        /// Deloaded in either session.
        let isDeload: Bool
        /// Best set, then → now. Nil on a deload, and for cardio.
        let best: Change?
        /// Volume in lb, then → now. Nil on a deload, or when neither
        /// session moved a measurable load (plain bodyweight, holds, cardio).
        let volume: Change?

        var id: String { variant.id }

        /// Rows in the side-by-side: the longer of the two.
        var rowCount: Int { Swift.max(then.count, now.count) }

        /// Entries of one variant from each session — normally one each, but
        /// a lift logged twice in a session is pooled rather than dropped.
        fileprivate init?(id: String, then: [ExerciseEntry], now: [ExerciseEntry]) {
            guard let variant = (now.first ?? then.first)?.exercise else { return nil }
            self.variant = variant
            self.then = then.flatMap(\.sets)
            self.now = now.flatMap(\.sets)
            isDeload = (then + now).contains(where: \.isDeload)

            guard !isDeload else { best = nil; volume = nil; return }

            best = Change.best(of: variant.loading, then: self.then, now: self.now)
            let before = self.then.volume, after = self.now.volume
            volume = before > 0 || after > 0
                ? Change(then: before, now: after, measure: .pounds) : nil
        }
    }

    /// A summary figure in both sessions.
    struct Change: Equatable {
        let then: Double
        let now: Double
        let measure: Measure

        var delta: Double { now - then }

        enum Measure: Equatable {
            /// Best e1RM, lb — weighted lifts.
            case estimatedMax
            /// Most reps in a set — bodyweight lifts.
            case reps
            /// Longest set, seconds — timed lifts.
            case seconds
            /// Volume.
            case pounds
        }

        /// The best set of each session, measured the way the progress chart
        /// measures this kind of lift. Nil for cardio or a side with nothing
        /// performed.
        static func best(of loading: LoadStyle, then: [WorkoutSet], now: [WorkoutSet]) -> Change? {
            let measure: Measure
            switch loading {
            case .external:   measure = .estimatedMax
            case .bodyweight: measure = .reps
            case .timed:      measure = .seconds
            case .cardio:     return nil
            }
            guard let before = top(then, measure), let after = top(now, measure) else { return nil }
            return Change(then: before, now: after, measure: measure)
        }

        private static func top(_ sets: [WorkoutSet], _ measure: Measure) -> Double? {
            sets.map(\.kind).filter(\.wasPerformed).compactMap { kind -> Double? in
                switch (measure, kind) {
                case (.estimatedMax, .weighted(let weight, let reps)):
                    LiftProgress.estimatedMax(weight: weight, reps: reps)
                case (.reps, .bodyweight(let reps, _)):
                    Double(reps)
                case (.seconds, .timed(let seconds, _)):
                    seconds
                default:
                    nil
                }
            }.max()
        }
    }
}

// MARK: - Templates in history

/// One template as history knows it: every session that followed it.
///
/// Built from the sessions, not from `WorkoutViewModel.templates`, so a
/// template you've since deleted still lists — its sessions kept the stamp,
/// and they're still comparable with each other.
struct TemplateHistory: Identifiable {
    let id: UUID
    /// From the newest session's stamp — renames rewrite every stamp, so
    /// they all agree.
    let name: String
    /// The split the newest session was logged on, for the swatch.
    let split: Split
    /// Newest first.
    let sessions: [Workout]

    /// Comparing needs two.
    var isComparable: Bool { sessions.count >= 2 }
}

extension Collection<Workout> {

    /// Every template with at least one on-template session, most recently
    /// trained first.
    var templateHistories: [TemplateHistory] {
        let grouped = Dictionary(grouping: filter(\.followsTemplate)) { $0.template!.id }
        return grouped.compactMap { id, sessions in
            let newestFirst = sessions.sorted { $0.date > $1.date }
            guard let newest = newestFirst.first, let stamp = newest.template else { return nil }
            return TemplateHistory(id: id, name: stamp.name, split: newest.split, sessions: newestFirst)
        }
        .sorted { $0.sessions[0].date > $1.sessions[0].date }
    }
}
