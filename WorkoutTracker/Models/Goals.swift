//
//  Goals.swift
//  WorkoutTracker
//

import Foundation

/// Everything the user is aiming at, saved as one `goals.json`.
///
/// Weekly targets only for now. Body and lift goals join this struct as new
/// fields later; every field is decoded with `decodeIfPresent`, so a file
/// written before (or after) a field existed still loads instead of resetting
/// every goal.
struct Goals: Codable, Equatable {

    /// A muscle the user hasn't set. 10 hard sets a week is the common
    /// hypertrophy guideline.
    static let defaultWeeklySets: Double = 10
    /// The standard guideline for moderate aerobic activity a week.
    static let defaultCardioMinutes: Double = 150

    /// Keyed by `MuscleGroup.rawValue`, not the enum: a key this build doesn't
    /// know (a muscle renamed or added in another version) is then just ignored
    /// instead of failing the whole decode. A missing key means "default"; a
    /// stored 0 means "no goal".
    private(set) var weeklySets: [String: Double] = [:]
    private(set) var weeklyCardioMinutes: Double = Goals.defaultCardioMinutes
    /// Body goals. `nil` = no goal; there's no sensible default weight.
    private(set) var bodyWeight: BodyTarget?
    private(set) var bodyFat: BodyTarget?
    /// Every diet switch, oldest first. Append-only from the UI — see
    /// `switchDiet` and `DietPhase.swift`.
    private(set) var dietSwitches: [DietSwitch] = []

    init() {}

    func weeklySetGoal(for muscle: MuscleGroup) -> Double {
        weeklySets[muscle.rawValue] ?? Self.defaultWeeklySets
    }

    /// Clamped so a typo can't produce a negative goal or a 3-digit one that
    /// breaks the GOAL column.
    mutating func setWeeklySetGoal(_ sets: Double, for muscle: MuscleGroup) {
        weeklySets[muscle.rawValue] = Self.clampedSets(sets)
    }

    mutating func setWeeklyCardioMinutes(_ minutes: Double) {
        weeklyCardioMinutes = Self.clampedMinutes(minutes)
    }

    /// The goal for `.weight` or `.bodyFat`; `nil` for any other site.
    func bodyGoal(for site: MeasurementSite) -> BodyTarget? {
        switch site {
        case .weight:  bodyWeight
        case .bodyFat: bodyFat
        default:       nil
        }
    }

    /// `nil`, or a value outside the site's range, clears the goal.
    ///
    /// Changing an existing goal keeps its `setOn`: nudging 175 to 172 is
    /// the same goal adjusted, and restarting the clock would wipe the
    /// progress you've made. Clearing it and setting a new one starts over.
    mutating func setBodyGoal(_ target: Double?, for site: MeasurementSite, now: Date = .now) {
        let valid = target.flatMap { site.validRange.contains($0) ? $0 : nil }
        let updated = valid.map { BodyTarget(target: $0, setOn: bodyGoal(for: site)?.setOn ?? now) }
        switch site {
        case .weight:  bodyWeight = updated
        case .bodyFat: bodyFat = updated
        default:       break
        }
    }

    private static func clampedSets(_ sets: Double) -> Double { min(max(sets, 0), 99) }
    private static func clampedMinutes(_ minutes: Double) -> Double { min(max(minutes, 0), 10_000) }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case weeklySets, weeklyCardioMinutes, bodyWeight, bodyFat, dietSwitches
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Clamped on the way in too: a hand-edited or corrupt file must not
        // hand the UI a value `Int(_:)` traps on, or a negative goal.
        weeklySets = (try c.decodeIfPresent([String: Double].self, forKey: .weeklySets) ?? [:])
            .mapValues(Self.clampedSets)
        weeklyCardioMinutes = Self.clampedMinutes(
            try c.decodeIfPresent(Double.self, forKey: .weeklyCardioMinutes)
                ?? Self.defaultCardioMinutes)
        // `try?` so one malformed body goal costs only itself; out-of-range
        // targets are dropped like a bad measurement.
        bodyWeight = (try? c.decodeIfPresent(BodyTarget.self, forKey: .bodyWeight))
            .flatMap { $0 }.flatMap { MeasurementSite.weight.validRange.contains($0.target) ? $0 : nil }
        bodyFat = (try? c.decodeIfPresent(BodyTarget.self, forKey: .bodyFat))
            .flatMap { $0 }.flatMap { MeasurementSite.bodyFat.validRange.contains($0.target) ? $0 : nil }
        // Element by element, so a switch this build can't read (a diet
        // added in a later version) costs only itself, not the whole history.
        dietSwitches = ((try? c.decodeIfPresent([LossyDietSwitch].self, forKey: .dietSwitches)) ?? nil)?
            .compactMap(\.value)
            .sorted { $0.date < $1.date } ?? []
    }

    /// Decodes to `nil` instead of throwing.
    private struct LossyDietSwitch: Decodable {
        let value: DietSwitch?
        init(from decoder: Decoder) throws {
            value = try? DietSwitch(from: decoder)
        }
    }
}

/// A body-weight or body-fat goal: where you're heading, and when you set off.
///
/// No stored starting value — the start is read off your measurements at
/// `setOn` (see `BodyGoalProgress`), so fixing an old entry fixes the start
/// too. Direction isn't stored either: a target below the start is a cut,
/// above it a gain.
struct BodyTarget: Codable, Equatable {
    var target: Double
    var setOn: Date
}

/// How far a body goal has come, from measurements alone.
struct BodyGoalProgress: Equatable {
    /// The value when the goal was set: the last reading on or before
    /// `setOn`, else the first after it. `nil` with no readings at all.
    let start: Double?
    let now: MeasurementPoint
    let target: Double

    /// Signed: what's left to gain (+) or lose (−).
    var toGo: Double { target - now.value }

    /// Share of the start-to-target distance covered, 0 or more. `nil` when
    /// the goal was set at the target, where there's no distance to cover.
    var covered: Double? {
        guard let start, start != target else { return nil }
        return max((start - now.value) / (start - target), 0)
    }

    /// The tint band. With no distance to cover, it's met while you're
    /// within a rounding step of the target and untinted otherwise.
    var band: GoalProgress? {
        if let covered { return GoalProgress(current: covered, goal: 1) }
        return abs(toGo) < 0.05 ? .met : nil
    }

    init?(goal: BodyTarget?, points: [MeasurementPoint]) {
        guard let goal, let now = points.last else { return nil }
        self.target = goal.target
        self.now = now
        start = (points.last { $0.date <= goal.setOn } ?? points.first { $0.date > goal.setOn })?.value
    }
}

/// What a goal field may hold while typing: digits only, cut to a length
/// that keeps it inside the goal's range. Making an out-of-range value
/// untypeable — rather than clamping it after — keeps what's on screen and
/// what's saved the same.
enum GoalFieldText {
    static func sanitized(_ text: String, maxDigits: Int) -> String {
        String(text.filter(\.isASCIIDigit).prefix(maxDigits))
    }
}

private extension Character {
    /// `isNumber` would also let through other scripts' digits and "½".
    var isASCIIDigit: Bool { isASCII && isNumber }
}

// MARK: - Diet

extension Goals {

    var dietTimeline: DietTimeline { DietTimeline(dietSwitches) }

    func dietChange(to diet: Diet, now: Date = .now, calendar: Calendar = .current) -> DietChange {
        let timeline = dietTimeline
        guard let current = timeline.current else { return .start }
        if current.diet == diet { return .unchanged }
        if calendar.isDate(current.date, inSameDayAs: now) { return .replaceToday }
        return .switchFrom(current.diet, days: timeline.dayCount(now: now, calendar: calendar) ?? 1)
    }

    /// Records the switch. A second switch the same day replaces the first —
    /// a confirmed misclick is still fixable that day — and replacing it with
    /// the diet before it removes it, so the old streak carries on.
    mutating func switchDiet(to diet: Diet, now: Date = .now, calendar: Calendar = .current) {
        var switches = dietTimeline.switches
        switch dietChange(to: diet, now: now, calendar: calendar) {
        case .unchanged:
            return
        case .start, .switchFrom:
            switches.append(DietSwitch(diet: diet, date: now))
        case .replaceToday:
            let last = switches.removeLast()
            if switches.last?.diet != diet {
                switches.append(DietSwitch(diet: diet, date: last.date))
            }
        }
        dietSwitches = switches
    }
}
