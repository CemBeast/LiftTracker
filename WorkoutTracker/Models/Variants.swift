//
//  Variants.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/22/26.
//

import Foundation

// MARK: - Vocabulary
//
// A `Movement` is one real lift ("Bench Press"). What you actually log is a
// *variant* of it — the movement plus a choice on each of its axes. Storing the
// movement once and resolving variants on demand is what keeps the catalog at
// ~90 rows instead of the several hundred it would take to write out every
// combination by hand.
//
// The hard requirement is that a variant you can reach must be a lift people
// actually do. Two things enforce that, and neither is a runtime check that
// could be forgotten:
//
//  1. A movement only declares the axes and options that apply to it. Bench
//     press has no `attachment` axis, so a rope bench press cannot be spelled.
//  2. An option can be *gated* on earlier axes. A rope is only offered on a lat
//     pulldown when the grip is neutral, because a rope forces neutral hands.
//
// Gates only ever look backwards, at axes declared before them. That makes
// resolution a single forward pass with no cycles to worry about, and it's
// checked by a test over the whole catalog.

/// What a set of this lift is shaped like — which fields the log row shows.
enum LoadStyle: String, Codable, Hashable, CaseIterable {
    /// Weight × reps. A barbell, a dumbbell, a stack.
    case external
    /// Reps, plus an optional belt/dip-belt load that may be negative for assistance.
    case bodyweight
    /// A duration, plus the same optional load.
    case timed
    /// A duration and an optional distance — no load, no muscle credit.
    case cardio
}

/// One knob a movement can expose.
///
/// A closed set: these are the things that genuinely change how a lift is
/// performed, and keeping it closed means the configurator can lay every
/// movement out the same way. Options within an axis stay open-ended.
enum AxisKind: String, Codable, Hashable, CaseIterable {
    /// What you're holding — barbell, dumbbell, machine, cable…
    case equipment
    /// Hand orientation — pronated, supinated, neutral.
    case grip
    /// Hand spacing — close, standard, wide.
    case width
    /// What's clipped to the cable — lat bar, rope, V-bar…
    case attachment
    /// Bench or torso angle — flat, incline, seated, bent-over…
    case angle
    /// Where the load sits or travels relative to you — back/front/Zercher
    /// squat, a press or pulldown in front of or behind the neck.
    case position
    /// Foot placement — conventional, sumo, staggered…
    case stance
    /// How much of the movement you do — full, deficit, rack pull.
    case range
    /// One limb or two.
    case laterality
    /// How the rep is paced — standard, slow, paused. Never authored on a
    /// movement: `Movement.addingTempo()` appends it to every lift counted
    /// in reps.
    case tempo
    /// Whether sets are counted in reps or timed — a timed Russian twist is
    /// 45 seconds of them, not a count. Never authored either:
    /// `Movement.addingTiming()` appends it to bodyweight core lifts.
    case measure
}

/// A condition on an option: it's only offered when `axis` currently sits on
/// one of `anyOf`. Must name an axis declared *before* the one it's written on.
struct Gate: Codable, Hashable {
    let axis: AxisKind
    let anyOf: Set<String>

    init(_ axis: AxisKind, _ anyOf: String...) {
        self.init(axis, anyOf: Set(anyOf))
    }

    /// For gates built in code rather than written out in the catalog.
    init(_ axis: AxisKind, anyOf: Set<String>) {
        self.axis = axis
        self.anyOf = anyOf
    }
}

/// How an option changes the exercise's displayed name.
///
/// Most options change nothing — the default flat/standard/pronated choices are
/// what the plain name already means, so "Bench Press" doesn't become "Flat
/// Standard-Grip Barbell Bench Press".
struct Naming: Codable, Hashable {
    enum Position: String, Codable {
        /// "Incline" + "Bench Press".
        case prefix
        /// "Lat Pulldown" + " (Underhand)". Several suffixes share one paren group.
        case suffix
        /// Replaces the movement's name outright, for variants lifters call
        /// something else entirely — a supinated pull-up is a Chin-Up.
        case whole
    }

    var text: String
    var position: Position = .prefix
    /// Orders prefixes against each other, low first, so the name comes out in
    /// the order English wants: "Close-Grip (10) Incline (20) Dumbbell (30)".
    /// Independent of axis declaration order, which gates control instead.
    var rank: Int = 0

    static func prefix(_ text: String, rank: Int) -> Naming {
        Naming(text: text, position: .prefix, rank: rank)
    }

    static func suffix(_ text: String) -> Naming {
        Naming(text: text, position: .suffix)
    }

    static func whole(_ text: String) -> Naming {
        Naming(text: text, position: .whole)
    }

    // Per-slot shorthands. The catalog reaches for these rather than spelling
    // out a rank, so an option can't accidentally be filed under the wrong slot
    // and drag the name out of order.

    static func equip(_ text: String)  -> Naming { .prefix(text, rank: NameRank.equipment) }
    static func angle(_ text: String)  -> Naming { .prefix(text, rank: NameRank.angle) }
    static func stance(_ text: String) -> Naming { .prefix(text, rank: NameRank.stance) }
    static func pos(_ text: String)    -> Naming { .prefix(text, rank: NameRank.position) }
    static func width(_ text: String)  -> Naming { .prefix(text, rank: NameRank.width) }
    static func side(_ text: String)   -> Naming { .prefix(text, rank: NameRank.laterality) }
    static func range(_ text: String)  -> Naming { .prefix(text, rank: NameRank.range) }
    static func tempo(_ text: String)  -> Naming { .prefix(text, rank: NameRank.tempo) }
    static func measure(_ text: String) -> Naming { .prefix(text, rank: NameRank.measure) }
}

/// Ranks for the prefix slots, so movements can't drift out of agreement about
/// whether width or angle comes first.
///
/// Ordered the way the words fall in English: "Deficit Sumo Deadlift",
/// "Single-Arm Dumbbell Row", "Close-Grip Incline Dumbbell Bench Press". These
/// are display only — changing them can't move a variant key.
enum NameRank {
    /// "Timed Decline Crunch". Never meets `tempo` — a timed set can't be paced.
    static let measure    = -10
    /// Before everything else: "Paused Deficit Deadlift", "Slow Incline Dumbbell
    /// Bench Press" — the way lifters say it.
    static let tempo      = -5
    static let range      = 0
    static let laterality = 5
    static let width      = 10
    static let position   = 15
    static let stance     = 18
    static let angle      = 20
    static let equipment  = 30
}

/// One option on one axis.
struct Choice: Identifiable, Codable, Hashable {
    /// Persisted inside the variant key. Permanent — changing it orphans
    /// history the same way changing a movement id would.
    let id: String
    /// What the chip reads.
    var label: String
    /// How picking this changes the exercise name. `nil` for the plain default.
    var naming: Naming?
    /// Only offered when every gate holds.
    var gates: [Gate] = []
    /// Overrides the movement's `loading` — a dip machine is a stack you press,
    /// even though dips off parallel bars are bodyweight.
    var loading: LoadStyle?
    /// Muscles this option pulls in beyond the movement's own — a close grip on
    /// a bench press recruits triceps that the standard grip doesn't.
    var addsMuscles: [MuscleGroup] = []
    /// Muscles this option makes a full target alongside the movement's
    /// primary — a plié stance turns a squat into an adductor lift as much as
    /// a quad one, so those sets count whole, not half.
    var promotesMuscles: [MuscleGroup] = []
    /// A phrase this option swaps in the finished name, for the few names that
    /// prefixes and suffixes can't spell: a captain's chair isn't "hanging",
    /// and a chest-supported row isn't "bent-over". Applied last, after every
    /// other option has had its say, and only if the phrase is there.
    var rewrite: Rewrite?

    init(_ id: String, _ label: String, naming: Naming? = nil, gates: [Gate] = [],
         loading: LoadStyle? = nil, addsMuscles: [MuscleGroup] = [],
         promotesMuscles: [MuscleGroup] = [], rewrite: Rewrite? = nil) {
        self.id = id
        self.label = label
        self.naming = naming
        self.gates = gates
        self.loading = loading
        self.addsMuscles = addsMuscles
        self.promotesMuscles = promotesMuscles
        self.rewrite = rewrite
    }
}

/// Replace `find` with `replace` in a variant's name. See `Choice.rewrite`.
struct Rewrite: Codable, Hashable {
    let find: String
    let replace: String

    init(_ find: String, _ replace: String) {
        self.find = find
        self.replace = replace
    }
}

/// One knob with its options. `choices[0]` is the default, and reordering the
/// list is therefore a breaking change to every variant key — see `Variant.id`.
struct Axis: Codable, Hashable {
    let kind: AxisKind
    var choices: [Choice]

    init(_ kind: AxisKind, _ choices: [Choice]) {
        self.kind = kind
        self.choices = choices
    }
}

/// A catalog entry: one lift, with the knobs that genuinely apply to it.
struct Movement: Identifiable, Codable, Hashable {
    /// Permanent. Renaming is fine; changing this orphans every logged variant.
    let id: String
    var name: String
    var primary: MuscleGroup
    /// Worked as fully as `primary` in every variant — a deadlift is as much a
    /// glute lift as a hamstring one. Options can promote more on top
    /// (`Choice.promotesMuscles`); this is for when the movement itself does.
    /// Optional so `exercises.json` written before it existed still decodes.
    var coPrimary: [MuscleGroup]? = nil
    /// Also worked, but not the reason you're doing it. Feeds Avatar scoring.
    var secondary: [MuscleGroup] = []
    /// Default shape of a set; an option may override it.
    var loading: LoadStyle = .external
    /// Declared in gate order — a gate may only look at an axis above it.
    var axes: [Axis] = []
    /// Core lifts only: an exception to the rule for where `addingTiming`
    /// offers Timed. `nil` — almost every lift — leaves it to the rule.
    /// Optional so `exercises.json` written before it existed still decodes.
    var holds: Holds? = nil
    /// User-created movements live in the same list and behave identically;
    /// this only controls whether they can be edited or deleted.
    var isCustom: Bool = false
}

// MARK: - Selections

/// One axis pinned to one option. An array of these, sorted, is a variant.
struct AxisSelection: Codable, Hashable {
    let axis: AxisKind
    let choice: String
}

// MARK: - Resolution

extension Movement {

    func axis(_ kind: AxisKind) -> Axis? {
        axes.first { $0.kind == kind }
    }

    /// The options on `axis` that are legal given what's already picked.
    ///
    /// A gate pointing at an axis that hasn't been resolved yet fails closed:
    /// the option simply isn't offered. That can only happen if a movement
    /// declares its axes out of dependency order, which `gatesPointBackwards`
    /// catches in tests rather than leaving to be discovered in the picker.
    func choices(on axis: Axis, given selections: [AxisKind: String]) -> [Choice] {
        axis.choices.filter { choice in
            choice.gates.allSatisfy { gate in
                guard let current = selections[gate.axis] else { return false }
                return gate.anyOf.contains(current)
            }
        }
    }

    /// Fills in defaults and drops anything the gates have made illegal.
    ///
    /// This is also the cascade the configurator runs after every tap: change
    /// the grip on a pulldown away from neutral and the rope attachment, no
    /// longer legal, falls back to the lat bar instead of silently persisting
    /// as a combination nobody performs.
    ///
    /// An axis whose options are *all* gated out is omitted entirely — a
    /// barbell row has no attachment, so its variant says nothing about one.
    func resolve(_ requested: [AxisKind: String]) -> [AxisKind: String] {
        var settled: [AxisKind: String] = [:]

        for axis in axes {
            let legal = choices(on: axis, given: settled)
            guard let fallback = legal.first else { continue }

            if let wanted = requested[axis.kind], legal.contains(where: { $0.id == wanted }) {
                settled[axis.kind] = wanted
            } else {
                settled[axis.kind] = fallback.id
            }
        }

        return settled
    }

    /// Only worth showing in the configurator if there's a decision to make.
    /// A pull-up's width axis collapses to one option once the grip is neutral,
    /// so the row disappears rather than sitting there un-tappable.
    func isDecidable(_ axis: Axis, given selections: [AxisKind: String]) -> Bool {
        choices(on: axis, given: selections).count > 1
    }

    /// The variant you get by touching nothing — the plain lift.
    var defaultVariant: Variant { variant([:]) }

    /// Resolve a set of requested options into the variant you'd log.
    func variant(_ requested: [AxisKind: String]) -> Variant {
        let settled = resolve(requested)

        // Sorted by axis so the key and the selections are stable no matter
        // what order the user tapped the chips in.
        let selections = settled
            .map { AxisSelection(axis: $0.key, choice: $0.value) }
            .sorted { $0.axis.rawValue < $1.axis.rawValue }

        // Walked in *declaration* order, not the key's alphabetical order: the
        // sequence axes are written in is authored and meaningful, and it's what
        // decides how name fragments read.
        let picked: [Choice] = axes.compactMap { axis in
            guard let id = settled[axis.kind] else { return nil }
            return axis.choices.first { $0.id == id }
        }

        let alsoFull = Self.promoted(coPrimary ?? [], adding: picked, past: primary)

        return Variant(
            id: Self.key(movementID: id, selections: selections, axes: axes),
            movementID: id,
            name: Self.name(base: name, picked: picked),
            primary: primary,
            coPrimary: alsoFull,
            secondary: Self.muscles(secondary, adding: picked, full: [primary] + alsoFull),
            // Last override wins; in practice at most one option touches loading.
            loading: picked.compactMap(\.loading).last ?? loading,
            selections: selections
        )
    }

    // MARK: Key

    /// Identity for history and PRs — see the `Variant.id` doc.
    ///
    /// Only *non-default* selections are written in, which is what lets a
    /// movement grow a new axis later without renaming every variant already
    /// in `workouts.json`. Adding an axis whose default is silent is invisible
    /// to existing history; reordering an axis's options is not.
    private static func key(movementID: String,
                            selections: [AxisSelection],
                            axes: [Axis]) -> String {
        let parts = selections.compactMap { selection -> String? in
            guard let axis = axes.first(where: { $0.kind == selection.axis }),
                  axis.choices.first?.id != selection.choice
            else { return nil }
            return "\(selection.axis.rawValue)=\(selection.choice)"
        }

        return ([movementID] + parts).joined(separator: "|")
    }

    // MARK: Name

    /// Assembles the display name from whatever the picked options contribute.
    ///
    /// A `.whole` naming swaps the base out but still takes prefixes and
    /// suffixes, so a close-grip supinated pull-up reads "Close-Grip Chin-Up"
    /// rather than losing either half of what makes it specific.
    ///
    /// `picked` arrives in axis declaration order, which is the order suffixes
    /// use. Prefixes override it with `rank`, because English wants
    /// "Close-Grip Incline Dumbbell" regardless of how the axes are laid out
    /// for gating. Both sorts break ties on position rather than relying on
    /// `sorted(by:)`, which isn't stable.
    private static func name(base: String, picked: [Choice]) -> String {
        let namings = picked.compactMap(\.naming).enumerated()

        var stem = namings.last { $0.element.position == .whole }?.element.text ?? base

        let prefixes = namings
            .filter { $0.element.position == .prefix }
            .sorted { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }
            .map(\.element.text)

        if !prefixes.isEmpty {
            stem = prefixes.joined(separator: " ") + " " + stem
        }

        let suffixes = namings.filter { $0.element.position == .suffix }.map(\.element.text)
        if !suffixes.isEmpty {
            stem += " (" + suffixes.joined(separator: ", ") + ")"
        }

        for rewrite in picked.compactMap(\.rewrite) {
            stem = stem.replacingOccurrences(of: rewrite.find, with: rewrite.replace)
        }

        return stem
    }

    /// Movement's own secondary muscles plus anything the options recruit,
    /// de-duplicated and in anatomical order so two variants that reach the
    /// same set never list it differently. A muscle an option promotes to full
    /// credit leaves this list — it's counted once, as a whole set.
    private static func muscles(_ base: [MuscleGroup], adding picked: [Choice],
                                full: [MuscleGroup]) -> [MuscleGroup] {
        let all = Set(base + picked.flatMap(\.addsMuscles)).subtracting(full)
        return MuscleGroup.allCases.filter(all.contains)
    }

    /// Full-credit muscles beyond the primary: the movement's own co-primaries
    /// plus whatever the options promote.
    private static func promoted(_ base: [MuscleGroup], adding picked: [Choice],
                                 past primary: MuscleGroup) -> [MuscleGroup] {
        let all = Set(base + picked.flatMap(\.promotesMuscles)).subtracting([primary])
        return MuscleGroup.allCases.filter(all.contains)
    }
}

// MARK: - Reps or timed

extension Movement {

    /// The movement with a Reps / Timed axis on the end, if it's a bodyweight
    /// core lift counted in reps.
    ///
    /// A lot of bodyweight core work is done for time — a knee-raise hold, 45
    /// seconds of Russian twists — so those lifts get the option, generated
    /// like tempo so the next one added gets it too. "Timed" switches the set
    /// to seconds, keeping its belt field: a weighted hold logs `10 lb · 30 sec`.
    /// It's its own variant, so time never lands in a rep history.
    ///
    /// Loaded core lifts (cable crunch, woodchopper, side bend) don't get it:
    /// they're dynamic, and nobody holds one still against a stack. `holds`
    /// covers the exceptions either way — a machine crunch inside the crunch
    /// movement, and rep-only lifts like the sit-up and toes-to-bar.
    ///
    /// Already-timed lifts (plank) are left alone, and so is history: Reps is
    /// the default and stays out of the key.
    ///
    /// Must run before `addingTempo`, which needs to see that a timed set
    /// can't be paced.
    func addingTiming() -> Movement {
        guard primary == .core, loading == .bodyweight, axis(.measure) == nil else { return self }

        let gates: [Gate]
        switch holds {
        case nil:               gates = []
        case .never:            return self
        case .only(let only):   gates = only
        }

        var timed = self
        timed.axes.append(Axis(.measure, [
            Choice("reps",  "Reps"),
            Choice("timed", "Timed", naming: .measure("Timed"), gates: gates, loading: .timed),
        ]))
        return timed
    }
}

/// Where a core lift may be held for time, when the default rule is wrong.
enum Holds: Codable, Hashable {
    /// Reps only: a sit-up "for time" means reps in a minute, not a hold.
    case never
    /// Timed only where these hold — the bodyweight crunch, not the machine.
    case only([Gate])
}

// MARK: - Tempo

extension Movement {

    /// The movement with a Standard / Slow / Paused tempo axis on the end, if
    /// it's counted in reps.
    ///
    /// Generated rather than written onto each movement: "every rep lift" is a
    /// rule, and a rule applied in one place can't miss the next lift someone
    /// adds. A slow bench press — or a slow pull-up — is its own variant: its
    /// own history, records and prefill, so it never drags down the regular one.
    ///
    /// Rep-counted means the *set* is `external` or `bodyweight`
    /// (`LoadStyle.countsReps`), and that's decided per variant, not per
    /// movement. Any axis with an option that changes the set's shape has a
    /// say, so every combination of those axes is tried and Slow/Paused are
    /// gated to the ones that come out counted in reps:
    ///  * Crunch: anything counted in reps, machine or bodyweight — a timed
    ///    crunch is a hold, so it can't be paced.
    ///  * No such axis: the movement decides. Bench press, pull-ups, push-ups
    ///    and dips get all three; planks and cardio get nothing.
    ///
    /// Safe for history: Standard is the default and defaults stay out of the
    /// variant key, so everything logged before this keeps its key. The axis
    /// goes last so its gates can look at any axis above it.
    func addingTempo() -> Movement {
        guard axis(.tempo) == nil, loading != .cardio else { return self }

        // Declaration order, because that's how `variant` settles loading:
        // the last option to override it wins.
        let deciding = axes.filter { axis in axis.choices.contains { $0.loading != nil } }
        let combinations: [[Choice]] = deciding.reduce([[]]) { partials, axis in
            partials.flatMap { partial in axis.choices.map { partial + [$0] } }
        }
        let paceable = combinations.filter { ($0.compactMap(\.loading).last ?? loading).countsReps }
        guard !paceable.isEmpty else { return self }

        // One gate per axis that's narrowed. Gates all have to hold, so they
        // can only describe "this axis is one of these, AND that axis is one
        // of those" — fine for every lift so far, and checked here so a lift
        // that ever needed an OR fails loudly instead of offering a slow
        // timed anything. `tempoIsOfferedOnExactlyTheRepVariants`
        // backs it up over the whole catalog.
        var gates: [Gate] = []
        var describable = 1
        for (index, axis) in deciding.enumerated() {
            let ids = Set(paceable.map { $0[index].id })
            describable *= ids.count
            if ids.count < axis.choices.count {
                gates.append(Gate(axis.kind, anyOf: ids))
            }
        }
        guard describable == paceable.count else {
            assertionFailure("\(id): its rep-counted variants can't be described with gates")
            return self
        }

        var paced = self
        paced.axes.append(Axis(.tempo, [
            Choice("standard", "Standard"),
            Choice("slow",     "Slow",   naming: .tempo("Slow"),   gates: gates),
            Choice("paused",   "Paused", naming: .tempo("Paused"), gates: gates),
        ]))
        return paced
    }
}

// MARK: - Variant

/// A movement with every axis settled — the thing you log, and the thing
/// history is keyed on.
///
/// Deliberately a flat snapshot rather than a reference: the same reason
/// `Workout` copies its `Split` in. Once this is inside a logged entry, editing
/// or deleting the movement it came from can't rewrite or orphan the session.
struct Variant: Identifiable, Codable, Hashable {

    /// `bench-press|angle=incline|equipment=dumbbell`, or plain `bench-press`
    /// for the default. This is the progression key: incline dumbbell prefills
    /// from incline dumbbell, never from flat barbell.
    let id: String
    /// Groups every variant of the lift, for a future movement-level view.
    let movementID: String
    let name: String
    /// Where the lift is filed — its picker group, its "Main" line.
    let primary: MuscleGroup
    /// Other muscles worked as fully as the primary, like adductors on a plié
    /// squat. Empty for most lifts, and for every entry logged before this
    /// existed, which is exactly what those entries meant.
    let coPrimary: [MuscleGroup]
    let secondary: [MuscleGroup]
    let loading: LoadStyle
    let selections: [AxisSelection]

    /// Every muscle a set counts whole for, primary first.
    var fullCredit: [MuscleGroup] { [primary] + coPrimary }

    func choice(on axis: AxisKind) -> String? {
        selections.first { $0.axis == axis }?.choice
    }

    /// This variant's selections in the shape `Movement.resolve` takes, so the
    /// configurator can be reopened on exactly what's already being logged.
    var asRequest: [AxisKind: String] {
        Dictionary(uniqueKeysWithValues: selections.map { ($0.axis, $0.choice) })
    }
}

extension Variant {

    private enum CodingKeys: String, CodingKey {
        case id, movementID, name, primary, coPrimary, secondary, loading, selections
    }

    /// Hand-written only so entries saved before `coPrimary` existed still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        movementID = try c.decode(String.self, forKey: .movementID)
        name = try c.decode(String.self, forKey: .name)
        primary = try c.decode(MuscleGroup.self, forKey: .primary)
        coPrimary = try c.decodeIfPresent([MuscleGroup].self, forKey: .coPrimary) ?? []
        secondary = try c.decode([MuscleGroup].self, forKey: .secondary)
        loading = try c.decode(LoadStyle.self, forKey: .loading)
        selections = try c.decode([AxisSelection].self, forKey: .selections)
    }
}

// MARK: - Catalog renames

extension Variant {

    /// This snapshot under the name the catalog gives it today — so a lift the
    /// catalog has since renamed ("Machine Bench Press" → "Machine Chest
    /// Press") reads the same in old sessions as in new ones.
    ///
    /// Only the name moves, and only when the catalog still resolves these
    /// exact selections to this exact key. Muscles and loading stay frozen,
    /// like the rest of the snapshot; a combination the catalog has since
    /// gated off resolves elsewhere, fails the key check, and keeps the name
    /// it was logged under. Custom lifts aren't in the catalog and are
    /// renamed by `updateCustomMovement` instead.
    var withCatalogName: Variant {
        guard let movement = MovementCatalog.movement(id: movementID) else { return self }
        let requested = Dictionary(selections.map { ($0.axis, $0.choice) },
                                   uniquingKeysWith: { _, last in last })
        let current = movement.variant(requested)
        guard current.id == id, current.name != name else { return self }
        return Variant(id: id, movementID: movementID, name: current.name, primary: primary,
                       coPrimary: coPrimary, secondary: secondary, loading: loading,
                       selections: selections)
    }
}

extension Workout {
    /// Every entry under its current catalog name. See `Variant.withCatalogName`.
    var withCatalogNames: Workout {
        var renamed = self
        for i in renamed.entries.indices {
            renamed.entries[i].exercise = renamed.entries[i].exercise.withCatalogName
        }
        return renamed
    }
}

// MARK: - Display

extension AxisKind {
    /// Label above the row of chips in the configurator.
    var label: String {
        switch self {
        case .equipment:  "Equipment"
        case .grip:       "Grip"
        case .width:      "Width"
        case .attachment: "Attachment"
        case .angle:      "Angle"
        case .position:   "Position"
        case .stance:     "Stance"
        case .range:      "Range"
        case .laterality: "Limbs"
        case .tempo:      "Tempo"
        case .measure:    "Measure"
        }
    }
}

extension LoadStyle {

    /// Whether sets of this style are counted in reps — the ones a tempo can
    /// pace. A timed set has no reps to slow down, and cardio has neither.
    var countsReps: Bool {
        self == .external || self == .bodyweight
    }

    /// Whether sets of this style can carry a belt load — the `[+WT]` button.
    var takesAddedWeight: Bool {
        self == .bodyweight || self == .timed
    }

    var displayName: String {
        switch self {
        case .external:   "Weighted"
        case .bodyweight: "Bodyweight"
        case .timed:      "Timed"
        case .cardio:     "Cardio"
        }
    }

    /// Short tag for dense rows where the full name won't fit.
    var code: String {
        switch self {
        case .external:   "WT"
        case .bodyweight: "BW"
        case .timed:      "TIME"
        case .cardio:     "CARDIO"
        }
    }
}
