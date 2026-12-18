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
struct Split: Identifiable, Codable, Equatable {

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

/// The tiles on the History grid, in the order they ship in.
///
/// A tile is a built-in feature, not something the user made, so this is an
/// enum rather than a struct: the set is fixed and only the *order* is theirs.
/// Persisted by raw value — renaming a case is free, renaming its string is not.
enum HistoryTileKind: String, CaseIterable, Codable, Identifiable {
    case workouts
    case calendar
    case recent
    case splitMix
    case totalVolume
    case byExercise
    case advancedMetrics
    case goals
    case cardio

    var id: String { rawValue }

    var title: String {
        switch self {
        case .workouts:    "Workouts"
        case .calendar:    "Calendar"
        case .recent:      "Recent"
        case .splitMix:    "Split Mix"
        case .totalVolume: "Total Volume"
        case .byExercise:  "By Exercise"
        case .advancedMetrics: "Advanced Metrics"
        case .goals:       "Goals"
        case .cardio:      "Cardio"
        }
    }
}

enum MuscleGroup: String, CaseIterable, Codable {
    case chest
    case biceps
    case triceps
    case forearms
    case lats
    /// The spinal erectors. Hinges and back extensions — the lifts that used
    /// to be filed under `.lats` for want of anywhere better.
    case lowerBack
    case frontDeltoids
    case sideDeltoids
    case rearDeltoids
    case traps
    case core
    case quads
    case hamstrings
    case glutes
    /// Inner thigh — pulls the leg in. Plié squats, the adduction machine.
    case adductors
    /// Outer hip (glute med/min) — pushes the leg out. Kept apart from
    /// `glutes`, which means the glute max: different job, different lifts.
    case abductors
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
                coPrimary: [], secondary: [], loading: category.loadStyle, selections: [])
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
enum SetKind: Codable, Equatable {
    case weighted(weight: Double, reps: Int)
    case timed(seconds: TimeInterval, added: Double = 0)
    case bodyweight(reps: Int, added: Double = 0)
    /// A cardio bout: how long, and how far. `meters` is 0 when the machine has
    /// no distance (stair stepper, jump rope) or you didn't note it.
    ///
    /// Distance is stored in meters — HealthKit's unit — and only converted to
    /// miles for display, so an Apple Watch import lands without a conversion
    /// step or a rounding drift between the two. More fields (avg heart rate,
    /// machine settings) can join later the same way `added` did: read with
    /// `decodeIfPresent`, so older files keep loading.
    ///
    /// `dials` is what the machine was set to (speed, incline, level). It
    /// rides on the set, not the variant, so 12% and 15% incline stay one
    /// exercise, and prefill copies it along with the time.
    case cardio(seconds: TimeInterval, meters: Double = 0, dials: CardioDials = .none)
}

/// A cardio machine's settings for one bout. Zero means "not noted": nobody
/// runs a treadmill at 0 mph, and a level-0 bike is no setting at all, so
/// zero doubles as empty without making every field optional.
///
/// Which dials a machine shows comes from `CardioCatalog.dials(for:)`; the set
/// itself just carries whichever were filled in.
struct CardioDials: Codable, Equatable {
    /// Treadmill belt speed, mph.
    var speed: Double = 0
    /// Treadmill incline, percent grade.
    var incline: Double = 0
    /// Bike resistance or stair stepper level.
    var level: Int = 0

    static let none = CardioDials()

    /// `3.5 mph · 12% · L8`, only the dials that were set.
    var summary: String? {
        var parts: [String] = []
        if speed > 0 { parts.append("\(speed.formatted(.number.precision(.fractionLength(0...1)))) mph") }
        if incline > 0 { parts.append("\(incline.formatted(.number.precision(.fractionLength(0...1))))%") }
        if level > 0 { parts.append("L\(level)") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

// MARK: - Persistence
//
// Hand-written so `added` can be missing. The encoded shape is byte-identical
// to what the compiler used to synthesize — `{"bodyweight":{"reps":8}}` — so
// every `workouts.json` already on disk decodes without a migration pass, just
// with `added` defaulting to 0.

extension SetKind {

    private enum CaseKey: String, CodingKey { case weighted, timed, bodyweight, cardio }
    private enum WeightedKey: String, CodingKey { case weight, reps }
    private enum TimedKey: String, CodingKey { case seconds, added }
    private enum BodyweightKey: String, CodingKey { case reps, added }
    private enum CardioKey: String, CodingKey { case seconds, meters, speed, incline, level }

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
        } else if let fields = try? container.nestedContainer(keyedBy: CardioKey.self, forKey: .cardio) {
            let dials = CardioDials(
                speed:   try fields.decodeIfPresent(Double.self, forKey: .speed) ?? 0,
                incline: try fields.decodeIfPresent(Double.self, forKey: .incline) ?? 0,
                level:   try fields.decodeIfPresent(Int.self, forKey: .level) ?? 0)
            self = .cardio(seconds: try fields.decode(TimeInterval.self, forKey: .seconds),
                           meters:  try fields.decodeIfPresent(Double.self, forKey: .meters) ?? 0,
                           dials:   dials)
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

        case .cardio(let seconds, let meters, let dials):
            var fields = container.nestedContainer(keyedBy: CardioKey.self, forKey: .cardio)
            try fields.encode(seconds, forKey: .seconds)
            try fields.encode(meters, forKey: .meters)
            // Unset dials are left out, so a jump-rope set stays `{seconds, meters}`.
            if dials.speed > 0 { try fields.encode(dials.speed, forKey: .speed) }
            if dials.incline > 0 { try fields.encode(dials.incline, forKey: .incline) }
            if dials.level > 0 { try fields.encode(dials.level, forKey: .level) }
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
        case .cardio:                 0
        }
    }

    /// Whether this set has anywhere to put a belt. False for weighted sets
    /// (the stack already *is* the load, so the log row offers no `[+WT]`) and
    /// for cardio, which has no load at all.
    var takesAddedWeight: Bool {
        switch self {
        case .weighted, .cardio:   false
        case .timed, .bodyweight:  true
        }
    }

    /// Which shape this set is, so a variant swap can tell whether the log rows
    /// need reshaping at all.
    var loadStyle: LoadStyle {
        switch self {
        case .weighted:   .external
        case .bodyweight: .bodyweight
        case .timed:      .timed
        case .cardio:     .cardio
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
        case .timed, .cardio:          0
        }

        return switch loading {
        case .external:   .weighted(weight: 0, reps: reps)
        case .bodyweight: .bodyweight(reps: reps)
        case .timed:      .timed(seconds: 0)
        case .cardio:     .cardio(seconds: 0)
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
        case .cardio:                   self
        }
    }
}

struct WorkoutSet: Identifiable, Codable, Equatable {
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

        case .cardio(let seconds, let meters, let dials):
            // Time first, matching the log row: it's the field every machine has.
            var parts = [Self.cardioTime(seconds)]
            if meters > 0 { parts.append(Self.milesText(meters)) }
            if let dials = dials.summary { parts.append(dials) }
            return parts.joined(separator: " · ")
        }
    }

    /// Cardio runs long, so it gets hours once it needs them: `25:00`, `1:05:00`.
    static func cardioTime(_ seconds: TimeInterval) -> String {
        let pattern: Duration.TimeFormatStyle.Pattern =
            seconds >= 3600 ? .hourMinuteSecond : .minuteSecond
        return Duration.seconds(seconds).formatted(.time(pattern: pattern))
    }

    static let metersPerMile = 1609.344

    /// `3.1 mi` — two decimals at most, which is as fine as a treadmill reads.
    static func milesText(_ meters: Double) -> String {
        let miles = (meters / metersPerMile).formatted(.number.precision(.fractionLength(0...2)))
        return "\(miles) mi"
    }

    private static func repsText(_ reps: Int) -> String {
        "\(reps) \(reps == 1 ? "rep" : "reps")"
    }

    /// A true minus sign rather than a hyphen, so it lines up with the digits
    /// in a monospaced column instead of sitting high and short.
    static func addedText(_ added: Double) -> String {
        let magnitude = abs(added).formatted(.number.precision(.fractionLength(0...1)))
        return "\(added < 0 ? "−" : "+")\(magnitude) lb"
    }
}

struct ExerciseEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    /// The exact variant logged, copied in rather than referenced by id — same
    /// reason `Workout` copies its `Split`. Editing or deleting the movement
    /// this came from can't rewrite or orphan the session.
    var exercise: Variant
    var sets: [WorkoutSet] = []
    /// A deliberately light session of this lift.
    ///
    /// Per exercise, not per workout or week, so you can deload one lift and
    /// push the rest. The work still happened, so it counts everywhere work
    /// counts — weekly sets, recovery, sessions, total volume. It's kept out
    /// of anything that judges *performance*: rep records, the progress line
    /// (drawn hollow, off the line), and "last time" for prefill, so the week
    /// after a deload picks up from your real numbers.
    var isDeload = false

    enum CodingKeys: String, CodingKey { case id, exercise, sets, isDeload }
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
        // Everything logged before deloads existed was a normal session.
        isDeload = try container.decodeIfPresent(Bool.self, forKey: .isDeload) ?? false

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

/// `Equatable` so an edit's draft can be compared with what's stored —
/// that's how a past workout's edit mode knows whether leaving would lose
/// anything.
struct Workout: Identifiable, Codable, Equatable {
    var id = UUID()
    var date: Date // can modify if added for the wrong date
    var entries: [ExerciseEntry] = []
    /// The split as it was *at the time*, copied in rather than referenced by id,
    /// so deleting a split later can't orphan old sessions. The `muscleGroups`
    /// here stay frozen at what the split covered that day; the `name` is the one
    /// field `WorkoutViewModel.updateSplit` rewrites, since it's what History and
    /// the Split Mix donut label rows with.
    var split: Split
    /// The template this session was started from, if any. Whether it still
    /// *follows* that template is `followsTemplate`, worked out from what was
    /// logged — see `Templates.swift`.
    var template: TemplateStamp? = nil

    // Spelled out rather than synthesized because the decoder below needs them.
    enum CodingKeys: String, CodingKey { case id, date, entries, split, template }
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
        // Sessions from before templates existed weren't started from one.
        template = try container.decodeIfPresent(TemplateStamp.self, forKey: .template)

        if let legacyID = try? container.decode(String.self, forKey: .split) {
            // An unrecognised id can only come from a build we don't know about;
            // keep the session rather than failing the whole file.
            split = (Split.builtIns + [.lower]).first { $0.id == legacyID }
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
        case .lowerBack:     "Lower Back"
        case .frontDeltoids: "Front Delts"
        case .sideDeltoids:  "Side Delts"
        case .rearDeltoids:  "Rear Delts"
        case .traps:         "Traps"
        case .core:          "Core"
        case .quads:         "Quads"
        case .hamstrings:    "Hamstrings"
        case .glutes:        "Glutes"
        case .adductors:     "Adductors"
        case .abductors:     "Abductors"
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

extension Collection<WorkoutSet> {

    /// Weight × reps, summed.
    ///
    /// A bodyweight set counts only what you *added* — 8 dips with a 45 on the
    /// belt is 360 lb, and 10 unweighted ones is still 0. Counting the rest
    /// would mean knowing your bodyweight and how much of it each movement
    /// actually lifts, which is a feature, not a guess to slip in here.
    ///
    /// Assisted sets count 0, not a negative: lb measures what you loaded, and
    /// an assisted pull-up is bodyweight work that still counts as sets and
    /// reps. The −60 stays stored and shown on the set row. Timed sets
    /// contribute nothing either way, since there are no reps to multiply by,
    /// and cardio never counts toward volume.
    var volume: Double {
        reduce(0) { total, set in
            switch set.kind {
            case .weighted(let weight, let reps):   total + weight * Double(reps)
            case .bodyweight(let reps, let added):  total + Swift.max(added, 0) * Double(reps)
            case .timed, .cardio:                   total
            }
        }
    }

    /// `Total 35:00 · 3.2 mi` — a cardio entry's footer. Distance is left off
    /// when none was logged, same as the set summary.
    var cardioTotal: String {
        var seconds = 0.0, meters = 0.0
        for set in self {
            if case .cardio(let s, let m, _) = set.kind { seconds += s; meters += m }
        }
        let time = WorkoutSet.cardioTime(seconds)
        return "Total " + (meters > 0 ? "\(time) · \(WorkoutSet.milesText(meters))" : time)
    }

    /// `3 sets · 3,030 lb` — the line under a collapsed exercise, enough to
    /// decide whether to open it. Shared so the workout detail and the exercise
    /// history can't word the same fact two ways.
    ///
    /// Volume is dropped when it's zero rather than printed as "0 lb": an
    /// unweighted set of chin-ups didn't move nothing, it's just not something
    /// this app can weigh.
    var summaryLine: String {
        var parts = ["\(count) \(count == 1 ? "set" : "sets")"]
        if volume > 0 {
            parts.append("\(volume.formatted(.number.precision(.fractionLength(0)))) lb")
        }
        return parts.joined(separator: " · ")
    }
}

extension Collection<ExerciseEntry> {

    /// Every set in every entry, summed.
    var volume: Double {
        reduce(0) { $0 + $1.sets.volume }
    }

    /// Every logged set, cardio included — "has anything been logged?".
    /// Not for display: readouts print `liftSetCount` beside `cardioTime`.
    var setCount: Int {
        reduce(0) { $0 + $1.sets.count }
    }

    /// Sets of lifts only — the "sets" in every session readout. Cardio is
    /// reported as time by `cardioTime`, so counting a 35-minute walk as a
    /// set too would count it twice and blur what "18 sets" means.
    var liftSetCount: Int {
        filter { $0.exercise.loading != .cardio }.setCount
    }

    /// `18 sets` for a readout, or `nil` on a cardio-only session, whose time
    /// says it all — "0 sets · 35:00 cardio" reads like a session that failed.
    /// A lifting session with nothing logged yet keeps its `0 sets`: no cardio
    /// time stands in for it, and the count is what it's waiting to grow.
    var liftSetsText: String? {
        let count = liftSetCount
        if count == 0, cardioTime != nil { return nil }
        return "\(count) sets"
    }

    /// `35:00 cardio` — the session's total cardio time, for the readout
    /// beside its sets and LB. `nil` when no cardio entry is in it.
    ///
    /// Shown on mixed days too, not only cardio-only ones: a lift day with a
    /// 35-minute walk should say so, not hide the walk behind its LB figure.
    /// The word "cardio" is part of the text because next to sets and pounds
    /// a bare `35:00` could be anything — rest, session length.
    var cardioTime: String? {
        guard contains(where: { $0.exercise.loading == .cardio }) else { return nil }
        let seconds = flatMap(\.sets).reduce(0.0) { total, set in
            if case .cardio(let seconds, _, _) = set.kind { total + seconds } else { total }
        }
        return "\(WorkoutSet.cardioTime(seconds)) cardio"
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

// MARK: - Exercise history
//
// The By Exercise index and its two drill-downs read from one fold of the
// history: movement → variant → session. Built here rather than in the views so
// the three screens can't disagree about what counts as a session.

/// One time you trained a variant. The sets are carried along unused for now —
/// the session list only shows the date — so the screen that shows what you
/// actually did doesn't need a second pass over the history.
struct LoggedSession: Identifiable {
    /// The workout it came from, which is also what makes it one session.
    let id: UUID
    let date: Date
    var sets: [WorkoutSet]
    /// Every entry of this lift in that workout was marked deload — see
    /// `ExerciseEntry.isDeload`.
    var isDeload = false
}

/// One exact variant you've logged, with every session of it, newest first.
struct LoggedVariant: Identifiable {
    let id: String
    let name: String
    let sessions: [LoggedSession]

    var lastPerformed: Date { sessions.first?.date ?? .distantPast }
}

/// One movement you've logged, with the variants of it you've actually done.
///
/// Keyed on the *movement*, not the variant: "Bench Press" is one row on the
/// index whether you pressed it flat with a barbell or inclined with dumbbells.
/// Telling those apart is what the variant screen is for.
struct LoggedExercise: Identifiable {

    /// The movement id, or — for a legacy entry with no movement behind it —
    /// the variant's own id, so those rows still stand apart from each other.
    let id: String
    let name: String
    let primary: MuscleGroup
    /// So the index can file a machine under CARDIO instead of its `primary`.
    let loading: LoadStyle
    /// Newest-trained first. Never empty.
    let variants: [LoggedVariant]

    var lastPerformed: Date { variants.first?.lastPerformed ?? .distantPast }

    /// The only variant, when there's just one. A movement you've done exactly
    /// one way has nothing to choose between, so the index skips its variant
    /// screen and opens the sessions directly.
    var soleVariant: LoggedVariant? {
        variants.count == 1 ? variants.first : nil
    }
}

extension Variant {

    /// What folds variants of the same lift into one index row. Legacy entries
    /// carry no `movementID`, so they fall back to their own id rather than all
    /// collapsing into one nameless bucket.
    var movementKey: String {
        movementID.isEmpty ? id : movementID
    }
}

/// Running totals while `loggedExercises` folds the history. Declared out here
/// because a generic function can't nest a type.
private struct VariantBucket {
    var name: String
    /// Keyed by workout, so a variant logged twice in one session — two
    /// entries, maybe side by side in a superset — is still one session.
    var sessions: [UUID: LoggedSession] = [:]
}

private struct ExerciseBucket {
    var sample: Variant
    var variants: [String: VariantBucket] = [:]
}

extension Collection<Workout> {

    /// Every movement in this history, newest-trained first.
    ///
    /// Entries with no sets are skipped — an exercise you added and then never
    /// logged isn't something you've done, and letting it in would put a row on
    /// the index with nothing behind it to show.
    var loggedExercises: [LoggedExercise] {
        var buckets: [String: ExerciseBucket] = [:]

        for workout in self {
            for entry in workout.entries where !entry.sets.isEmpty {
                let key = entry.exercise.movementKey
                var bucket = buckets[key] ?? ExerciseBucket(sample: entry.exercise)
                var variant = bucket.variants[entry.exercise.id]
                    ?? VariantBucket(name: entry.exercise.name)

                // Starts as a deload and stays one only while every entry of
                // the lift that day was — one real set of it is a real session.
                var session = variant.sessions[workout.id]
                    ?? LoggedSession(id: workout.id, date: workout.date, sets: [], isDeload: true)
                session.sets += entry.sets
                session.isDeload = session.isDeload && entry.isDeload

                variant.sessions[workout.id] = session
                bucket.variants[entry.exercise.id] = variant
                buckets[key] = bucket
            }
        }

        return buckets.map { key, bucket in
            // The catalog's name where there is one: a legacy row, or a
            // movement since deleted from the catalog, keeps the name it was
            // logged under rather than vanishing.
            let movement = MovementCatalog.movement(id: key)

            let variants = bucket.variants.map { id, variant in
                LoggedVariant(id: id, name: variant.name,
                              sessions: variant.sessions.values.sorted { $0.date > $1.date })
            }

            return LoggedExercise(id: key,
                                  name: movement?.name ?? bucket.sample.name,
                                  primary: movement?.primary ?? bucket.sample.primary,
                                  loading: bucket.sample.loading,
                                  variants: variants.recencyRanked)
        }
        .recencyRanked
    }

    /// One exact variant's sessions, for jumping straight to its history from
    /// a logged entry. Goes through the same fold as the index so the two
    /// routes can't disagree about what counts as a session.
    func loggedVariant(id: String) -> LoggedVariant? {
        loggedExercises.lazy.flatMap(\.variants).first { $0.id == id }
    }
}

/// Newest first, name breaking ties — otherwise two lifts trained in the same
/// session would reshuffle between launches the way Dictionary ordering does.
///
/// Recency rather than volume because recency is the only thing these rows
/// show: a list sorted by something invisible looks unsorted.
private protocol RecencyRanked: Identifiable {
    var name: String { get }
    var lastPerformed: Date { get }
}

extension LoggedExercise: RecencyRanked {}
extension LoggedVariant: RecencyRanked {}

private extension Array where Element: RecencyRanked {
    var recencyRanked: [Element] {
        sorted { ($0.lastPerformed, $1.name) > ($1.lastPerformed, $0.name) }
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
                             muscleGroups: [.chest, .lats, .lowerBack, .frontDeltoids,
                                            .sideDeltoids, .rearDeltoids, .traps, .biceps,
                                            .triceps, .forearms, .core])

    /// Retired: merged into Legs, which trains exactly the same muscles. Kept
    /// only so a `workouts.json` from the enum era that says `"lower"` still
    /// decodes — `resolvingMerge` then turns it into Legs. Not in `builtIns`.
    static let lower = Split(id: "lower", name: "Lower",
                             muscleGroups: [.quads, .hamstrings, .glutes,
                                            .adductors, .abductors, .calves])

    static let push = Split(id: "push", name: "Push",
                            muscleGroups: [.chest, .frontDeltoids, .sideDeltoids, .triceps])

    static let pull = Split(id: "pull", name: "Pull",
                            muscleGroups: [.lats, .lowerBack, .rearDeltoids, .traps, .biceps,
                                           .forearms])

    static let legs = Split(id: "legs", name: "Legs",
                            muscleGroups: [.quads, .hamstrings, .glutes,
                                           .adductors, .abductors, .calves])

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
    static let builtIns: [Split] = [.upper, .push, .pull, .legs,
                                    .chestAndBack, .armAndShoulders, .fullBody]

    /// The fixed split behind the Start screen's CARDIO card.
    ///
    /// Deliberately **not** in `builtIns` or `WorkoutViewModel.splits`: those
    /// are the user's to rename, delete and reorder, and this one has to be
    /// there every time. Every split mutator looks the id up in `splits`
    /// first, so keeping it out of that list is what makes it uneditable — no
    /// special-casing needed in the view model.
    ///
    /// No muscle groups, so the picker's split scope shows only its CARDIO
    /// section. Past sessions copy it in like any split, which is how it gets
    /// a Split Mix slice and a calendar colour by seniority, with no new hue.
    /// The id `"cardio"` is permanent; a user split can't collide with it
    /// because theirs are UUIDs.
    static let cardio = Split(id: "cardio", name: "Cardio", muscleGroups: [])
}

// MARK: - Hidden built-ins
//
// A built-in can't be deleted, only hidden: its colour is reserved on every
// phone (`SplitPalette.reserved`), so it should always be one tap from coming
// back. Hidden isn't stored anywhere — a built-in is hidden exactly when it's
// missing from the user's list. That also brings back any built-in deleted
// before this existed.

extension Split {

    /// One of the preloaded splits, by id — so it stays true after its muscle
    /// groups are edited.
    var isBuiltIn: Bool {
        Split.builtIns.contains { $0.id == id }
    }

    /// `Chest · Triceps`, or `All groups` — the card's and the restore row's
    /// muscle line, shared so they can't word it two ways.
    var muscleSummary: String {
        if muscleGroups.count == MuscleGroup.allCases.count { return "All groups" }
        return muscleGroups.map(\.displayName).joined(separator: " · ")
    }
}

extension [Split] {

    /// Built-ins not in this list, in their shipping order — what Add Split
    /// offers to bring back. As shipped: a hidden split's edits went with it.
    var hiddenBuiltIns: [Split] {
        Split.builtIns.filter { builtIn in !contains { $0.id == builtIn.id } }
    }
}

// MARK: - Merged splits and locked names
//
// What this build files a saved split under, applied every launch in memory —
// the next save writes it, like `withCatalogNames`:
//
//  * Merged: two built-ins that train the same thing split one kind of day
//    across two colours and two Split Mix slices. Lower was folded into Legs
//    (2026-12-17).
//  * Locked names: a built-in's name is fixed, like its colour — "Push" is
//    cyan on every phone, and a Push renamed "Shoulders" would carry Push's
//    cyan onto something else. Renames from before the lock are undone here.

extension Split {

    /// Retired id → the split it now counts as.
    static let mergedInto: [String: Split] = [Split.lower.id: .legs]

    /// The shipping copy of a built-in, by id.
    static func builtIn(id: String) -> Split? {
        builtIns.first { $0.id == id }
    }

    /// This split as the app files it: under the split it was merged into, and
    /// with a built-in's locked name.
    ///
    /// Keeps its own `muscleGroups`: on a logged session they're the record of
    /// what that day was for, and on the Start screen they're still yours to edit.
    var resolved: Split {
        let target = Split.mergedInto[id]?.id ?? id
        let name = Split.builtIn(id: target)?.name ?? name
        return Split(id: target, name: name, muscleGroups: muscleGroups)
    }
}

extension [Split] {

    /// The Start screen's list, resolved: Lower becomes Legs in its place, or
    /// is dropped if Legs is already there; built-ins get their names back.
    /// Running it twice changes nothing.
    var resolvingMerges: [Split] {
        var result: [Split] = []
        for split in self {
            let resolved = split.resolved
            let isDuplicate = resolved.id != split.id && contains { $0.id == resolved.id }
            guard !isDuplicate, !result.contains(where: { $0.id == resolved.id }) else { continue }
            result.append(resolved)
        }
        return result
    }
}

extension Workout {

    /// The session under its resolved split — a Lower day becomes a Legs day,
    /// and a renamed Push day reads "Push" again.
    var withResolvedSplit: Workout {
        var resolved = self
        resolved.split = split.resolved
        return resolved
    }
}
