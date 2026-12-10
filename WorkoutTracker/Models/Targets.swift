//
//  Targets.swift
//  WorkoutTracker
//

import Foundation

// MARK: - Suggested targets
//
// What to aim for on each set of a template lift, shown as the faint prompt in
// an empty row. A suggestion, never a rule: nothing checks you hit it.
//
// The scheme is double progression inside the template's range. Take 3×6–8:
//
//   225×8, 225×8, 225×8  → every set at the top: add weight, back to the
//                           bottom of the range  → 230×6, 230×6, 230×6
//   225×8, 225×7, 225×6  → not there yet: one more rep on each set below
//                           the top, same weight  → 225×8, 225×8, 225×7
//
// Timed lifts work the same with seconds in place of reps.

extension TemplateExercise {

    /// How much a lift goes up once you've topped the range.
    static let weightStep = 5.0
    /// The "one more rep" of a timed lift.
    static let secondsStep: TimeInterval = 5

    /// One target per set row of this lift, or nil when there's nothing to
    /// base one on (no range, cardio, or no usable history).
    ///
    /// The baseline is the last real (non-deload) time you did this exact
    /// variant — on any template or none, since a squat is a squat. But if
    /// those reps sit outside this template's range (you did 3×12 on a 6–8
    /// template), progressing from them would aim at the wrong thing, so it
    /// falls back to the last time on *this* template, whatever its reps.
    func suggestedSets(templateID: UUID,
                       history: some Collection<Workout>) -> [SetKind]? {
        guard let target, exercise.loading != .cardio else { return nil }

        let anywhere = history.lastPerformance(of: exercise)
        let onTemplate = history.lastPerformance(of: exercise,
                                                 where: { $0.template?.id == templateID })

        let baseline: [WorkoutSet]
        if let anywhere, anywhere.allSatisfy({ target.contains($0.kind) }) {
            baseline = anywhere
        } else if let onTemplate {
            baseline = onTemplate
        } else {
            return nil
        }

        let topped = baseline.allSatisfy { ($0.kind.count ?? 0) >= target.high }
        // Row 2 aims from last time's set 2; rows past what you did then
        // repeat its last set.
        return (0..<sets).map { index in
            let last = baseline[min(index, baseline.count - 1)].kind
            return topped ? last.progressingLoad(back: target.low)
                          : last.progressingCount(upTo: target.high)
        }
    }
}

extension TargetRange {
    /// Whether a set's reps (or seconds) land inside the range.
    func contains(_ kind: SetKind) -> Bool {
        guard let count = kind.count else { return false }
        return (low...high).contains(count)
    }
}

extension SetKind {

    /// What a target range measures on this set: reps, or whole seconds.
    var count: Int? {
        switch self {
        case .weighted(_, let reps), .bodyweight(let reps, _): reps
        case .timed(let seconds, _):                           Int(seconds)
        case .cardio:                                          nil
        }
    }

    /// The "+1 rep" step: one more rep (or 5 more seconds), never past `high`.
    func progressingCount(upTo high: Int) -> SetKind {
        switch self {
        case .weighted(let weight, let reps):
            .weighted(weight: weight, reps: min(reps + 1, high))
        case .bodyweight(let reps, let added):
            .bodyweight(reps: min(reps + 1, high), added: added)
        case .timed(let seconds, let added):
            .timed(seconds: min(seconds + TemplateExercise.secondsStep, TimeInterval(high)),
                   added: added)
        case .cardio:
            self
        }
    }

    /// The "+weight" step: more load, count back to the bottom of the range.
    ///
    /// Only where there's a load to raise. Plain bodyweight work (no `added`)
    /// and a weighted set logged at 0 hold at the top instead — suggesting
    /// you strap on a plate you've never used isn't the app's call. For an
    /// assisted lift (`added` below zero) "more load" means less assistance,
    /// which the same `+ weightStep` gives.
    func progressingLoad(back low: Int) -> SetKind {
        let step = TemplateExercise.weightStep
        switch self {
        case .weighted(let weight, _) where weight > 0:
            return .weighted(weight: weight + step, reps: low)
        case .bodyweight(_, let added) where added != 0:
            return .bodyweight(reps: low, added: added + step)
        case .timed(_, let added) where added != 0:
            return .timed(seconds: TimeInterval(low), added: added + step)
        default:
            return self
        }
    }
}

extension Collection<Workout> {

    /// `lastPerformance`, limited to sessions that pass `where` — e.g. the
    /// ones started from a given template.
    func lastPerformance(of exercise: Variant,
                         where include: (Workout) -> Bool) -> [WorkoutSet]? {
        filter(include).lastPerformance(of: exercise)
    }
}
