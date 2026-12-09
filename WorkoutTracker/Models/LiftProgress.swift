//
//  LiftProgress.swift
//  WorkoutTracker
//

import Foundation

// The exercise progress chart's data. Two numbers per point, kept apart on
// purpose: how hard your best set was (the line), and how much work you did
// (the bars). Folding them into one — average weight × average reps, total
// volume — always hides one inside the other: a fourth set of 40 × 15 is real
// overload but doesn't make your best set any harder.

/// One mark on the chart: a single session, or a whole week of them.
struct ProgressPoint: Identifiable, Equatable {

    /// The session's date, or the start of the week for a weekly point.
    let date: Date
    /// The session (workout) this point is — for a week, the one whose set
    /// is the week's best. What tapping the point opens.
    let session: UUID
    /// The line value, in the series' `metric`: estimated 1RM for weighted
    /// lifts, reps for bodyweight, seconds for timed — or, in the `+LOAD`
    /// mode, the added load itself.
    let top: Double
    /// The best set's own number in the series' `unit` (e1RM, reps or
    /// seconds). The same as `top` except in the `+LOAD` mode, where `top` is
    /// the load and this is what was done with it — the `×5` by the point.
    let value: Double
    /// The belt (or, negative, the assistance) on the best set.
    /// Always 0 for weighted lifts — their load is already inside `top`.
    let added: Double
    /// Sets that actually happened. Blank rows don't count.
    let sets: Int
    /// Reps across every set (weighted, bodyweight) or seconds (timed). Lets
    /// the chart notice more work at the same set count.
    let total: Double
    /// A deload session — or a week of nothing but. Drawn hollow and left off
    /// the line, so a planned light week can't read as lost strength. Its sets
    /// still stand in the bars: the work happened.
    var isDeload = false

    var id: Date { date }

    /// Which point had the harder top set.
    ///
    /// Load first, then the line value: 5 reps with +25 on a belt is a harder
    /// set than 12 without, and we don't know your bodyweight, so the two
    /// can't be put on one scale — only ranked. Signed load makes assistance
    /// rank the same way: −40 beats −60. Weighted lifts always carry 0 load,
    /// so for them this is just the bigger estimated max.
    var rank: (Double, Double) { (added, value) }
}

/// What a series' line measures. Follows the lift's `LoadStyle`, except in the
/// `+LOAD` mode, where the line is the weight on the belt.
enum ProgressMetric: Equatable {
    case estimatedMax
    case reps
    case seconds
    case load
}

/// Which sets a bodyweight or timed chart draws, by what was hung off you.
///
/// Three, not a weighted/unweighted pair, because they don't share a scale:
/// 12 bare reps, 5 reps with +25 and 8 reps with −40 of assistance are three
/// different exercises as far as a line is concerned. Read per *set*, so a day
/// that mixed bare and belted sets shows up in both modes.
enum LoadMode: Hashable, CaseIterable {
    case bodyweight
    case loaded
    case assisted

    init(added: Double) {
        self = added > 0 ? .loaded : added < 0 ? .assisted : .bodyweight
    }

    /// Short enough that all three fit one row on an SE.
    var title: String {
        switch self {
        case .bodyweight: "BW"
        case .loaded:     "+Load"
        case .assisted:   "Assist"
        }
    }
}

/// Every session of one variant, reduced to chart points.
struct LiftProgress {

    /// What the line plots.
    let metric: ProgressMetric
    /// What each set is counted in — reps, seconds, or e1RM. Equal to
    /// `metric` except in the `+LOAD` mode, where it labels the points.
    let unit: ProgressMetric
    /// One per session, oldest first. Sessions with nothing logged are absent.
    let sessions: [ProgressPoint]

    /// `nil` when nothing in `sessions` was actually performed — no chart to
    /// draw — or when `mode` matches none of it.
    ///
    /// A variant's sets share one `LoadStyle`, but a hand-edited or legacy
    /// history could mix them; the most common style wins and stray sets of
    /// another shape are ignored, since reps and seconds can't share a line.
    ///
    /// `mode` keeps only the sets with that kind of load. It's for bodyweight
    /// and timed lifts; a barbell set's load is inside its e1RM, so it has no
    /// mode and asking for one gives `nil`.
    init?(sessions logged: [LoggedSession], mode: LoadMode? = nil) {
        let performed = logged.flatMap(\.sets).map(\.kind).filter(\.wasPerformed)
        guard let style = performed.dominantLoadStyle else { return nil }
        if mode != nil && style == .external { return nil }
        // Cardio gets its own chart (pace, minutes) later; e1RM and reps say
        // nothing about a treadmill.
        if style == .cardio { return nil }

        unit = switch style {
        case .external:   .estimatedMax
        case .bodyweight: .reps
        case .timed, .cardio: .seconds
        }
        let plotsLoad = mode == .loaded
        metric = plotsLoad ? .load : unit

        sessions = logged
            .compactMap { session in
                let kinds = session.sets.map(\.kind).filter { kind in
                    kind.wasPerformed && kind.loadStyle == style
                        && (mode == nil || LoadMode(added: kind.added) == mode)
                }
                return Self.point(session: session, kinds: kinds, plotsLoad: plotsLoad)
            }
            .sorted { $0.date < $1.date }

        guard !sessions.isEmpty else { return nil }
    }

    /// The 6M view: one point per calendar week, dated to the week's start.
    ///
    /// The week's hardest set is its `top`; sets and totals add up. Summed
    /// weekly sets is the usual way to count training volume, so the bars mean
    /// more at this zoom rather than less.
    func weekly(calendar: Calendar = .current) -> [ProgressPoint] {
        let weeks = Dictionary(grouping: sessions) { point in
            calendar.dateInterval(of: .weekOfYear, for: point.date)?.start ?? point.date
        }

        return weeks
            .compactMap { start, points in
                // A week's best comes from its real sessions; only a week of
                // nothing but deloads is a deload point.
                let real = points.filter { !$0.isDeload }
                let pool = real.isEmpty ? points : real
                guard let best = pool.max(by: { $0.rank < $1.rank }) else { return nil }
                return ProgressPoint(date: start,
                                     session: best.session,
                                     top: best.top,
                                     value: best.value,
                                     added: best.added,
                                     sets: points.map(\.sets).reduce(0, +),
                                     total: points.map(\.total).reduce(0, +),
                                     isDeload: real.isEmpty)
            }
            .sorted { $0.date < $1.date }
    }

    // MARK: - Reduction

    private static func point(session: LoggedSession, kinds: [SetKind],
                              plotsLoad: Bool) -> ProgressPoint? {
        let marks = kinds.map(Mark.init)
        guard let best = marks.max(by: { $0.rank < $1.rank }) else { return nil }

        return ProgressPoint(date: session.date,
                             session: session.id,
                             top: plotsLoad ? best.added : best.top,
                             value: best.top,
                             added: best.added,
                             sets: kinds.count,
                             total: marks.map(\.amount).reduce(0, +),
                             isDeload: session.isDeload)
    }

    /// One set as its line value, its load, and its share of `total`.
    private struct Mark {
        let top: Double
        let added: Double
        let amount: Double

        init(_ kind: SetKind) {
            switch kind {
            case .weighted(let weight, let reps):
                top = LiftProgress.estimatedMax(weight: weight, reps: reps)
                added = 0
                amount = Double(reps)
            case .bodyweight(let reps, let load):
                top = Double(reps)
                added = load
                amount = Double(reps)
            case .timed(let seconds, let load):
                top = seconds
                added = load
                amount = seconds
            case .cardio(let seconds, _, _):
                // Unreachable — `init` turns cardio away — but total.
                top = seconds
                added = 0
                amount = seconds
            }
        }

        var rank: (Double, Double) { (added, top) }
    }

    /// Epley: `weight × (1 + reps / 30)`. A single is its own max — Epley
    /// would put a 1-rep set 3% above what you actually lifted.
    ///
    /// Loose above ~12 reps, which is fine for this: the line only ever
    /// compares a lift against its own history, scored the same way each time.
    static func estimatedMax(weight: Double, reps: Int) -> Double {
        reps <= 1 ? weight : weight * (1 + Double(reps) / 30)
    }
}

extension SetKind {

    /// A blank or zeroed row — added to the log but never filled in — isn't a
    /// set you did, and counting it would inflate the bars. A weighted set at
    /// 0 lb still counts: an empty bar for 15 reps is real work.
    var wasPerformed: Bool {
        switch self {
        case .weighted(_, let reps):   reps > 0
        case .bodyweight(let reps, _): reps > 0
        case .timed(let seconds, _):   seconds > 0
        case .cardio(let seconds, _, _):  seconds > 0
        }
    }
}

// MARK: - Windows
//
// The chart shows one window of time at a time and pages between them, the
// way Health does. Windows start on the 1st of a month — that's what swiping
// snaps to — so the readout above always names whole months.

/// How much history the chart shows at once.
enum ProgressRange: Hashable, CaseIterable {
    /// One month, a point per session.
    case month
    /// Six months, a point per week.
    case halfYear

    var title: String {
        switch self {
        case .month:    "1M"
        case .halfYear: "6M"
        }
    }

    var months: Int {
        switch self {
        case .month:    1
        case .halfYear: 6
        }
    }

    /// The width Swift Charts keeps on screen, which has to be one fixed
    /// length. 31-day months so the longest month always fits whole; a shorter
    /// one shows a day or so of the next at the edge.
    var visibleLength: TimeInterval { Double(months) * 31 * 86_400 }

    /// The 1st of whichever month `date` is closest to — where a drag that
    /// stopped at `date` comes to rest.
    func nearestStart(to date: Date, calendar: Calendar = .current) -> Date {
        let month = calendar.dateInterval(of: .month, for: date)!
        return date.timeIntervalSince(month.start) < month.duration / 2
            ? month.start : month.end
    }

    /// The window starting at `start`.
    func interval(from start: Date, calendar: Calendar = .current) -> DateInterval {
        DateInterval(start: start,
                     end: calendar.date(byAdding: .month, value: months, to: start)!)
    }

    /// The newest window: the one ending with the current month.
    func latestStart(now: Date = .now, calendar: Calendar = .current) -> Date {
        let thisMonth = calendar.dateInterval(of: .month, for: now)!.start
        return calendar.date(byAdding: .month, value: 1 - months, to: thisMonth)!
    }

    /// The oldest window worth scrolling to: the one holding your first
    /// session, or the newest window if that's earlier still.
    func earliestStart(first: Date?, now: Date = .now, calendar: Calendar = .current) -> Date {
        let latest = latestStart(now: now, calendar: calendar)
        guard let first else { return latest }
        return min(calendar.dateInterval(of: .month, for: first)!.start, latest)
    }
}

// MARK: - Modes

extension LiftProgress {

    /// One lift's history, ready to chart whichever way you pick.
    ///
    /// Every mode's series is built up front: the chart re-renders on every
    /// scroll frame, and re-folding the history there would redo this each time.
    struct Modes {
        /// Every set — what a barbell lift draws.
        let all: LiftProgress
        /// One series per mode that has sets, for bodyweight and timed lifts.
        /// Empty for barbell lifts.
        let byMode: [LoadMode: LiftProgress]
        /// The mode of your newest session's best set — what the chart opens
        /// on, so arriving from a workout shows the kind of set you did there.
        let latest: LoadMode?

        /// The modes worth offering, in a fixed order so the picker's segments
        /// don't move between lifts.
        var available: [LoadMode] { LoadMode.allCases.filter { byMode[$0] != nil } }

        /// `nil` when there's nothing to chart at all.
        init?(sessions: [LoggedSession]) {
            guard let all = LiftProgress(sessions: sessions) else { return nil }
            self.all = all

            var byMode: [LoadMode: LiftProgress] = [:]
            for mode in LoadMode.allCases {
                byMode[mode] = LiftProgress(sessions: sessions, mode: mode)
            }
            self.byMode = byMode
            latest = byMode.isEmpty ? nil : all.sessions.last.map { LoadMode(added: $0.added) }
        }

        /// The mode of one session's best set — what arriving from that
        /// workout opens on. Ranked like everything else, load first, so a day
        /// of bare and belted sets opens on `+LOAD`.
        func mode(of session: UUID) -> LoadMode? {
            guard !byMode.isEmpty else { return nil }
            return all.sessions.first { $0.session == session }.map { LoadMode(added: $0.added) }
        }

        /// The series for `mode`, or every set when there's no such series.
        func series(_ mode: LoadMode?) -> LiftProgress {
            mode.flatMap { byMode[$0] } ?? all
        }
    }
}

extension LiftProgress {

    /// The chart's points at this zoom: sessions for a month, weeks for six.
    func points(for range: ProgressRange, calendar: Calendar = .current) -> [ProgressPoint] {
        switch range {
        case .month:    sessions
        case .halfYear: weekly(calendar: calendar)
        }
    }
}
