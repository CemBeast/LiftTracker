//
//  Models.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/15/26.
//

import Foundation


/// A named set of muscle groups you train together.
///
/// A struct rather than an enum because splits are user-editable: the eight
/// below are only seeds, and the real list lives in `WorkoutViewModel.splits`.
struct Split: Identifiable, Codable {

    /// Stable identity. The built-ins keep the exact strings the old enum
    /// persisted (`"push"`, `"pull"`, …) so workouts logged before splits were
    /// editable still resolve to the same split.
    let id: String
    var name: String
    var muscleGroups: [MuscleGroup]

    init(id: String = UUID().uuidString, name: String, muscleGroups: [MuscleGroup]) {
        self.id = id
        self.name = name
        self.muscleGroups = muscleGroups
    }
}

/// Identity is the id alone. Renaming "Push" or changing its groups must not
/// make it a *different* split, or the history donut would tear one slice in
/// two — `splitShares` groups workouts by this.
extension Split: Hashable {
    static func == (lhs: Split, rhs: Split) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

enum MuscleGroup: String, CaseIterable, Codable {
    case chest
    case biceps
    case triceps
    case forearms
    case lats
    case frontDeltoids
    case sideDeltoids
    case rearDeltoids
    case traps
    case core
    case quads
    case hamstrings
    case glutes
    case calves
}

enum ExerciseCategory: String, CaseIterable, Codable {
    case weighted
    case timed
    case bodyweight
}

/// **Legacy.** The flat exercise row this app logged before movements and
/// variants existed. Nothing creates one any more — it survives only so
/// `workouts.json` files written by that build still decode, and so
/// `LegacyExerciseTests` can check the catalog covers everything it shipped.
/// New code logs a `Variant`.
struct Exercise: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var muscleGroup: MuscleGroup
    var category: ExerciseCategory
}

extension Exercise {

    /// Last resort when an old id isn't in `LegacyExercises`, which can only
    /// happen with a file from a build we don't know about. Keeps the session
    /// readable — right name, right muscle, right set shape — with no movement
    /// behind it, rather than failing the whole history file.
    var asVariant: Variant {
        Variant(id: id, movementID: "", name: name, primary: muscleGroup,
                secondary: [], loading: category.loadStyle, selections: [])
    }
}

extension ExerciseCategory {
    var loadStyle: LoadStyle {
        switch self {
        case .weighted:   .external
        case .bodyweight: .bodyweight
        case .timed:      .timed
        }
    }
}

/// The shape of one set. Which case a set uses comes from its exercise's
/// `LoadStyle`, so the log row only ever shows the fields that lift has.
///
/// `added` is what you hang off yourself on top of your bodyweight, and it's
/// **signed**: `+45` is a dip belt, `-60` is the assisted pull-up machine. One
/// field rather than a `weighted`/`assisted` pair, because they're the same
/// quantity pointing opposite ways — and keeping it on the *set* rather than
/// the exercise is what stops a belted rep from forking its own history.
enum SetKind: Codable {
    case weighted(weight: Double, reps: Int)
    case timed(seconds: TimeInterval, added: Double = 0)
    case bodyweight(reps: Int, added: Double = 0)
}

// MARK: - Persistence
//
// Hand-written so `added` can be missing. The encoded shape is byte-identical
// to what the compiler used to synthesize — `{"bodyweight":{"reps":8}}` — so
// every `workouts.json` already on disk decodes without a migration pass, just
// with `added` defaulting to 0.

extension SetKind {

    private enum CaseKey: String, CodingKey { case weighted, timed, bodyweight }
    private enum WeightedKey: String, CodingKey { case weight, reps }
    private enum TimedKey: String, CodingKey { case seconds, added }
    private enum BodyweightKey: String, CodingKey { case reps, added }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CaseKey.self)

        if let fields = try? container.nestedContainer(keyedBy: WeightedKey.self, forKey: .weighted) {
            self = .weighted(weight: try fields.decode(Double.self, forKey: .weight),
                             reps:   try fields.decode(Int.self, forKey: .reps))
        } else if let fields = try? container.nestedContainer(keyedBy: TimedKey.self, forKey: .timed) {
            self = .timed(seconds: try fields.decode(TimeInterval.self, forKey: .seconds),
                          added:   try fields.decodeIfPresent(Double.self, forKey: .added) ?? 0)
        } else if let fields = try? container.nestedContainer(keyedBy: BodyweightKey.self, forKey: .bodyweight) {
            self = .bodyweight(reps:  try fields.decode(Int.self, forKey: .reps),
                               added: try fields.decodeIfPresent(Double.self, forKey: .added) ?? 0)
        } else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unrecognised set kind")
            )
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CaseKey.self)

        switch self {
        case .weighted(let weight, let reps):
            var fields = container.nestedContainer(keyedBy: WeightedKey.self, forKey: .weighted)
            try fields.encode(weight, forKey: .weight)
            try fields.encode(reps, forKey: .reps)

        case .timed(let seconds, let added):
            var fields = container.nestedContainer(keyedBy: TimedKey.self, forKey: .timed)
            try fields.encode(seconds, forKey: .seconds)
            try fields.encode(added, forKey: .added)

        case .bodyweight(let reps, let added):
            var fields = container.nestedContainer(keyedBy: BodyweightKey.self, forKey: .bodyweight)
            try fields.encode(reps, forKey: .reps)
            try fields.encode(added, forKey: .added)
        }
    }
}

extension SetKind {

    /// Load hung off your bodyweight, signed. Zero for a plain barbell set —
    /// that weight isn't *added* to anything.
    var added: Double {
        switch self {
        case .weighted:               0
        case .timed(_, let added):    added
        case .bodyweight(_, let added): added
        }
    }

    /// Whether this set has anywhere to put a belt. False for weighted sets:
    /// the stack already *is* the load, so the log row offers no `[+WT]`.
    var takesAddedWeight: Bool {
        if case .weighted = self { false } else { true }
    }

    /// Which shape this set is, so a variant swap can tell whether the log rows
    /// need reshaping at all.
    var loadStyle: LoadStyle {
        switch self {
        case .weighted:   .external
        case .bodyweight: .bodyweight
        case .timed:      .timed
        }
    }

    /// Reshape this set for a different loading style.
    ///
    /// Reps are the only thing two shapes genuinely share, so reps are the only
    /// thing that carries — swapping dips to the machine keeps your 8 and 6 and
    /// zeroes the load, because the 45 on your belt is not the same number as a
    /// stack setting and guessing that it is would quietly falsify the log.
    /// Anything involving a clock carries nothing.
    func recast(to loading: LoadStyle) -> SetKind {
        guard loading != loadStyle else { return self }

        let reps = switch self {
        case .weighted(_, let reps):   reps
        case .bodyweight(let reps, _): reps
        case .timed:                   0
        }

        return switch loading {
        case .external:   .weighted(weight: 0, reps: reps)
        case .bodyweight: .bodyweight(reps: reps)
        case .timed:      .timed(seconds: 0)
        }
    }

    /// A magnitude and a sign recombined into the signed number `added` stores.
    ///
    /// Zero comes back unsigned: `-0.0` would persist as `-0` and reload as a
    /// negative that reads as nothing. Which means the sign of an empty field
    /// can't survive a relaunch — a fair trade for never writing a `-0`.
    static func signedAdded(_ magnitude: Double, negative: Bool) -> Double {
        let magnitude = abs(magnitude)
        guard magnitude != 0 else { return 0 }
        return negative ? -magnitude : magnitude
    }

    /// The same set with its added load changed. Only bodyweight and timed sets
    /// have somewhere to put it; a weighted set is returned untouched.
    func settingAdded(_ value: Double) -> SetKind {
        switch self {
        case .weighted:                 self
        case .timed(let seconds, _):    .timed(seconds: seconds, added: value)
        case .bodyweight(let reps, _):  .bodyweight(reps: reps, added: value)
        }
    }
}

struct WorkoutSet: Identifiable, Codable {
    var id = UUID()
    var kind:  SetKind

    /// `135 lb × 8 reps` · `+45 lb × 8 reps` · `−60 lb × 8 reps` · `12 reps`
    ///
    /// The sign carries the meaning for bodyweight work: a leading `+` is
    /// weight you added, a leading `−` is weight the machine took off.
    var summary: String {
        switch kind {
        case .bodyweight(let reps, let added):
            guard added != 0 else { return Self.repsText(reps) }
            return "\(Self.addedText(added)) × \(Self.repsText(reps))"

        case .weighted(let weight, let reps):
            // 0...1 fraction digits: 135 stays "135", 137.5 stays "137.5"
            let weightText = weight.formatted(.number.precision(.fractionLength(0...1)))
            return "\(weightText) lb × \(Self.repsText(reps))"

        case .timed(let seconds, let added):
            let time = Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
            guard added != 0 else { return time }
            return "\(Self.addedText(added)) · \(time)"
        }
    }

    private static func repsText(_ reps: Int) -> String {
        "\(reps) \(reps == 1 ? "rep" : "reps")"
    }

    /// A true minus sign rather than a hyphen, so it lines up with the digits
    /// in a monospaced column instead of sitting high and short.
    private static func addedText(_ added: Double) -> String {
        let magnitude = abs(added).formatted(.number.precision(.fractionLength(0...1)))
        return "\(added < 0 ? "−" : "+")\(magnitude) lb"
    }
}

struct ExerciseEntry: Identifiable, Codable {
    var id = UUID()
    /// The exact variant logged, copied in rather than referenced by id — same
    /// reason `Workout` copies its `Split`. Editing or deleting the movement
    /// this came from can't rewrite or orphan the session.
    var exercise: Variant
    var sets: [WorkoutSet] = []

    enum CodingKeys: String, CodingKey { case id, exercise, sets }
}

extension ExerciseEntry {

    /// Entries used to hold a flat `Exercise` (`{"id":"lat-pulldown-wide",…}`).
    /// Decode that shape by looking the old id up in `LegacyExercises`, so a
    /// history file written before variants existed loads with every session
    /// pointing at the movement it actually meant.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id   = try container.decode(UUID.self, forKey: .id)
        sets = try container.decodeIfPresent([WorkoutSet].self, forKey: .sets) ?? []

        if let variant = try? container.decode(Variant.self, forKey: .exercise) {
            exercise = variant
        } else {
            // A legacy blob has no `movementID`, so the decode above throws and
            // we land here rather than having to sniff the shape ourselves.
            let legacy = try container.decode(Exercise.self, forKey: .exercise)
            exercise = LegacyExercises.variant(for: legacy.id) ?? legacy.asVariant
        }
    }
}

struct Workout: Identifiable, Codable {
    var id = UUID()
    var date: Date // can modify if added for the wrong date
    var entries: [ExerciseEntry] = []
    /// The split as it was *at the time*, copied in rather than referenced by id,
    /// so deleting a split later can't orphan old sessions. The `muscleGroups`
    /// here stay frozen at what the split covered that day; the `name` is the one
    /// field `WorkoutViewModel.updateSplit` rewrites, since it's what History and
    /// the Split Mix donut label rows with.
    var split: Split

    // Spelled out rather than synthesized because the decoder below needs them.
    enum CodingKeys: String, CodingKey { case id, date, entries, split }
}

extension Workout {

    /// Splits used to be an enum and persisted as a bare string (`"split": "push"`).
    /// Decode that shape into the matching built-in so `workouts.json` written by
    /// an older build still loads.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id      = try container.decode(UUID.self, forKey: .id)
        date    = try container.decode(Date.self, forKey: .date)
        entries = try container.decodeIfPresent([ExerciseEntry].self, forKey: .entries) ?? []

        if let legacyID = try? container.decode(String.self, forKey: .split) {
            // An unrecognised id can only come from a build we don't know about;
            // keep the session rather than failing the whole file.
            split = Split.builtIns.first { $0.id == legacyID }
                ?? Split(id: legacyID, name: legacyID.capitalized,
                         muscleGroups: MuscleGroup.allCases)
        } else {
            split = try container.decode(Split.self, forKey: .split)
        }
    }
}

// MARK: - Display

// Raw values are persistence identity and must never change. These are what the
// UI shows, so they're free to be edited at any time.

extension MuscleGroup {
    var displayName: String {
        switch self {
        case .chest:         "Chest"
        case .biceps:        "Biceps"
        case .triceps:       "Triceps"
        case .forearms:      "Forearms"
        case .lats:          "Back"
        case .frontDeltoids: "Front Delts"
        case .sideDeltoids:  "Side Delts"
        case .rearDeltoids:  "Rear Delts"
        case .traps:         "Traps"
        case .core:          "Core"
        case .quads:         "Quads"
        case .hamstrings:    "Hamstrings"
        case .glutes:        "Glutes"
        case .calves:        "Calves"
        }
    }
}

extension ExerciseCategory {
    var displayName: String {
        switch self {
        case .weighted:   "Weighted"
        case .timed:      "Timed"
        case .bodyweight: "Bodyweight"
        }
    }

    /// Short tag for dense rows where the full name won't fit.
    var code: String {
        switch self {
        case .weighted:   "WT"
        case .timed:      "TIME"
        case .bodyweight: "BW"
        }
    }
}

// MARK: - Totals

extension Collection<ExerciseEntry> {

    /// Weight × reps, summed.
    ///
    /// A bodyweight set counts only what you *added* — 8 dips with a 45 on the
    /// belt is 360 lb, and 10 unweighted ones is still 0. Counting the rest
    /// would mean knowing your bodyweight and how much of it each movement
    /// actually lifts, which is a feature, not a guess to slip in here.
    ///
    /// Assisted sets go negative for the same reason: the machine really did
    /// take that load off the bar. Timed sets contribute nothing either way,
    /// since there are no reps to multiply by.
    var volume: Double {
        reduce(0) { total, entry in
            total + entry.sets.reduce(0) { subtotal, set in
                switch set.kind {
                case .weighted(let weight, let reps):   subtotal + weight * Double(reps)
                case .bodyweight(let reps, let added):  subtotal + added * Double(reps)
                case .timed:                            subtotal
                }
            }
        }
    }

    var setCount: Int {
        reduce(0) { $0 + $1.sets.count }
    }
}

/// One split's share of your training, with the arc it occupies on the donut.
struct SplitShare: Identifiable {
    let split: Split
    let count: Int
    let fraction: Double
    /// Position around the circle, 0...1.
    let start: CGFloat
    let end: CGFloat

    var id: Split { split }

    var percentText: String {
        "\(Int((fraction * 100).rounded()))%"
    }
}

extension Collection<Workout> {

    /// Share of sessions per split, largest first, with running arc positions.
    ///
    /// Computed once and shared by the History tile and the Split Mix screen so
    /// the two can't disagree about ordering — which would also mean disagreeing
    /// about colour, since the shade comes from position in this list.
    var splitShares: [SplitShare] {
        guard !isEmpty else { return [] }

        let total = Double(count)
        let ranked = Dictionary(grouping: self, by: \.split)
            .map { (split: $0.key, count: $0.value.count) }
            // Count first, then name, so equal shares don't reshuffle between
            // launches the way Dictionary ordering otherwise would.
            .sorted { ($0.count, $1.split.name) > ($1.count, $0.split.name) }

        var cursor: CGFloat = 0
        return ranked.map { entry in
            let fraction = Double(entry.count) / total
            let end = cursor + CGFloat(fraction)
            defer { cursor = end }
            return SplitShare(split: entry.split, count: entry.count,
                              fraction: fraction, start: cursor, end: end)
        }
    }
}

extension Double {

    /// Volume shortened to fit a stat tile.
    ///
    /// `9,450` · `18.5k` · `200k` · `1.5M` · `2.4B`
    ///
    /// Exact below 10k, where the precision still means something. Above that
    /// it steps through units, keeping one decimal only while the number is
    /// small enough to need it — so it reads `200k`, not `200.0k`.
    var abbreviatedVolume: String {
        guard self >= 10_000 else {
            return formatted(.number.precision(.fractionLength(0)))
        }

        let units = ["", "k", "M", "B", "T"]
        var value = self
        var unit = 0

        // 999.5 rather than 1000: without it, 999,999 would round up and print
        // as "1,000k" instead of stepping to "1M".
        while value >= 999.5, unit < units.count - 1 {
            value /= 1000
            unit += 1
        }

        let digits = value < 100 ? 1 : 0
        return value.formatted(.number.precision(.fractionLength(0...digits))) + units[unit]
    }
}

// MARK: - Built-in splits
//
// The list every install starts with. A split's `muscleGroups` are what the
// exercise picker suggests first — a shortcut, not a restriction, since the
// picker can always switch to the whole library.

extension Split {

    static let upper = Split(id: "upper", name: "Upper",
                             muscleGroups: [.chest, .lats, .frontDeltoids, .sideDeltoids,
                                            .rearDeltoids, .traps, .biceps, .triceps,
                                            .forearms, .core])

    static let lower = Split(id: "lower", name: "Lower",
                             muscleGroups: [.quads, .hamstrings, .glutes, .calves])

    static let push = Split(id: "push", name: "Push",
                            muscleGroups: [.chest, .frontDeltoids, .sideDeltoids, .triceps])

    static let pull = Split(id: "pull", name: "Pull",
                            muscleGroups: [.lats, .rearDeltoids, .traps, .biceps, .forearms])

    static let legs = Split(id: "legs", name: "Legs",
                            muscleGroups: [.quads, .hamstrings, .glutes, .calves])

    static let chestAndBack = Split(id: "chestAndBack", name: "Chest & Back",
                                    muscleGroups: [.chest, .lats])

    static let armAndShoulders = Split(id: "armAndShoulders", name: "Arms & Shoulders",
                                       muscleGroups: [.frontDeltoids, .sideDeltoids,
                                                      .rearDeltoids, .traps, .biceps,
                                                      .triceps, .forearms])

    static let fullBody = Split(id: "fullBody", name: "Full Body",
                                muscleGroups: MuscleGroup.allCases)

    /// Seeds `splits.json` on first launch. Once that file exists it is the sole
    /// source of truth — a split added here later won't appear for an existing
    /// install, which is the price of letting the list be edited at all.
    static let builtIns: [Split] = [.upper, .lower, .push, .pull, .legs,
                                    .chestAndBack, .armAndShoulders, .fullBody]
}
