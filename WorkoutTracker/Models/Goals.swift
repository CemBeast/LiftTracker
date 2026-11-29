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

    private static func clampedSets(_ sets: Double) -> Double { min(max(sets, 0), 99) }
    private static func clampedMinutes(_ minutes: Double) -> Double { min(max(minutes, 0), 10_000) }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case weeklySets, weeklyCardioMinutes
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
