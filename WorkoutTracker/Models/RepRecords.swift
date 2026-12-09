//
//  RepRecords.swift
//  WorkoutTracker
//

import Foundation

// The Rep Records table's data. For every load you've put on one lift: the
// most you've done with it (and when you first managed that), what you did
// the last time you used it, and whether a heavier load has already out-done
// it. A best rather than an average, because a best is something to beat —
// but the average sits beside it as the yardstick for LAST: was last time
// above or below what you usually do here?

struct RepRecords: Equatable {

    /// One load's line in the table.
    struct Row: Identifiable, Equatable {
        /// The weight for a weighted lift; the signed belt load for bodyweight
        /// and timed ones — 0 is bare bodyweight, negative is assistance.
        let load: Double
        /// Most reps (or seconds, for holds) ever done at this load.
        let best: Double
        /// The earliest session that reached `best` — when the record was set.
        let bestDate: Date
        /// The mean of each session's best set at this load — the same
        /// per-session number BEST and LAST are made of, so the three compare
        /// like for like. Back-off and warm-up sets don't drag it down.
        let average: Double
        /// The best set at this load in the newest session that used it.
        let last: Double
        let lastDate: Date
        /// A heavier load has matched or beaten `best`. You did more with
        /// more, so this row is history rather than a real limit.
        let isBeaten: Bool

        var id: Double { load }
    }

    let style: LoadStyle
    /// Heaviest load first. Signed, so assistance ranks the way it does on the
    /// progress chart: −40 sits above −60.
    let rows: [Row]

    /// `nil` when nothing in `sessions` was performed — no table to draw —
    /// and for cardio, which has no load to key a row on.
    ///
    /// Like `LiftProgress`, a variant with mixed set shapes (hand-edited or
    /// legacy history) keeps the most common one; reps and seconds can't
    /// share a column.
    init?(sessions all: [LoggedSession]) {
        // A deload is light on purpose — it can't set a record, and its LAST
        // would read as a step backwards. Nothing but deloads, no table.
        let sessions = all.filter { !$0.isDeload }
        let performed = sessions.flatMap(\.sets).map(\.kind).filter(\.wasPerformed)
        guard let style = performed.dominantLoadStyle, style != .cardio else { return nil }
        self.style = style

        struct Tally {
            var best: Double; var bestDate: Date
            var last: Double; var lastDate: Date
            var total: Double; var sessions: Int
        }
        var tallies: [Double: Tally] = [:]

        // Oldest first, so a strictly better set moves the record's date
        // forward but a tie leaves it on the day it was first hit, and the
        // newest session touching a load is the one left in `last`.
        for session in sessions.sorted(by: { $0.date < $1.date }) {
            var sessionBest: [Double: Double] = [:]
            for kind in session.sets.map(\.kind)
            where kind.wasPerformed && kind.loadStyle == style {
                sessionBest[kind.recordLoad] = max(sessionBest[kind.recordLoad] ?? 0, kind.recordValue)
            }

            for (load, value) in sessionBest {
                if var tally = tallies[load] {
                    if value > tally.best { tally.best = value; tally.bestDate = session.date }
                    tally.last = value
                    tally.lastDate = session.date
                    tally.total += value
                    tally.sessions += 1
                    tallies[load] = tally
                } else {
                    tallies[load] = Tally(best: value, bestDate: session.date,
                                          last: value, lastDate: session.date,
                                          total: value, sessions: 1)
                }
            }
        }

        // Heaviest first, carrying the best seen so far: anything lighter that
        // didn't top it has been out-done.
        var heavierBest = -Double.infinity
        rows = tallies.keys.sorted(by: >).map { load in
            let tally = tallies[load]!
            defer { heavierBest = max(heavierBest, tally.best) }
            return Row(load: load, best: tally.best, bestDate: tally.bestDate,
                       average: tally.total / Double(tally.sessions),
                       last: tally.last, lastDate: tally.lastDate,
                       isBeaten: heavierBest >= tally.best)
        }
    }

    /// The button and the screen's subtitle.
    var title: String {
        style == .timed ? "Hold records" : "Rep records"
    }

    /// `225 lb` · `137.5 lb` for a weighted lift; `BW` · `+45 lb` · `−40 lb`
    /// for bodyweight and timed ones.
    func loadText(_ load: Double) -> String {
        guard style != .external else {
            return "\(load.formatted(.number.precision(.fractionLength(0...1)))) lb"
        }
        return load == 0 ? "BW" : WorkoutSet.addedText(load)
    }

    /// Reps as a bare count, or a hold as `1:30`.
    func valueText(_ value: Double) -> String {
        guard style == .timed else { return "\(Int(value))" }
        return Duration.seconds(value).formatted(.time(pattern: .minuteSecond))
    }

    /// An average rarely lands on a whole rep: one decimal, dropped when it
    /// does (`8` · `8.3`). Holds round to the second — `1:07.5` would be
    /// false precision for a stopwatch you thumbed by hand.
    func averageText(_ value: Double) -> String {
        guard style == .timed else {
            return value.formatted(.number.precision(.fractionLength(0...1)))
        }
        return valueText(value.rounded())
    }
}

extension Collection where Element == SetKind {

    /// The most common `loadStyle` among the elements; `nil` when empty.
    /// Callers filter to `wasPerformed` first.
    var dominantLoadStyle: LoadStyle? {
        let counts = Dictionary(grouping: self, by: \.loadStyle).mapValues(\.count)
        return counts.max(by: { $0.value < $1.value })?.key
    }
}

private extension SetKind {

    /// What a record row is keyed on.
    var recordLoad: Double {
        switch self {
        case .weighted(let weight, _):    weight
        case .bodyweight(_, let added):   added
        case .timed(_, let added):        added
        case .cardio:                     0
        }
    }

    /// What a record row measures: reps, or seconds held.
    var recordValue: Double {
        switch self {
        case .weighted(_, let reps):      Double(reps)
        case .bodyweight(let reps, _):    Double(reps)
        case .timed(let seconds, _):      seconds
        case .cardio(let seconds, _, _):     seconds
        }
    }
}
