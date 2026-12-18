//
//  MovementCatalog.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/22/26.
//

import Foundation

// MARK: - Movement catalog
//
// The built-in lifts — 64 movements standing in for several thousand variants.
// Ids are permanent: renaming a movement or relabelling an option is free, but
// changing an `id` — a movement's or a `Choice`'s — orphans every workout that
// already logged it.
//
// Four rules for adding to this file, all about keeping variants honest:
//
//  * Declare an axis only when the movement really has that knob. Bench press
//    has no `attachment`, which is what makes "rope bench press" unspellable
//    rather than merely discouraged.
//  * Declare axes in gate order — a `Gate` may only name an axis above it.
//    `gatesPointBackwards` fails the build if one doesn't.
//  * `choices[0]` is the default and is what gets omitted from the variant key.
//    Reordering an axis's options renames every key under it.
//  * A default option may still contribute to the name. Curls default to a
//    barbell *and* say so, because "Bicep Curl" alone wouldn't tell you which.
//
// Note what is deliberately absent: there's no "weighted" or "assisted" option
// anywhere. A weighted pull-up is a pull-up with +45 on the set, and an assisted
// one is −60. Load belongs on the set, not the variant, or every belted rep
// would fork its own progression history.

enum MovementCatalog {

    static func movement(id: String) -> Movement? {
        byID[id]
    }

    /// Cardio machines included, so a logged Incline Treadmill resolves back
    /// to Treadmill for its name and can be swapped flat ↔ incline mid-session.
    /// `uniqueKeysWithValues` also traps at launch if a machine id ever
    /// collides with a lift's.
    private static let byID: [String: Movement] =
        Dictionary(uniqueKeysWithValues: (all + CardioCatalog.all).map { ($0.id, $0) })

    /// Everything, re-grouped into `MuscleGroup.allCases` order so the picker
    /// gets the same anatomical ordering it already uses for splits.
    ///
    /// The arrays below are authored by body part instead — chest, back, arms —
    /// because that's how you think when you're adding a lift. This sorts them
    /// without disturbing the order within a group.
    ///
    /// Also where generated axes are attached: Reps/Timed on bodyweight core
    /// lifts (`addingTiming`), then tempo on rep-counted ones (`addingTempo`) — in
    /// that order, so tempo can see a timed set has no reps to pace. The movements below
    /// are written without either. Reach lifts through `all` or
    /// `movement(id:)`; the individual `static let`s are the authored shapes,
    /// and only previews and tests touch them directly.
    static let all: [Movement] = {
        let authored = chest + back + traps + shoulders + arms + core + legs
        return MuscleGroup.allCases.flatMap { group in
            authored.filter { $0.primary == group }
        }
        .map { $0.addingTiming().addingTempo() }
    }()

    // MARK: - Chest

    static let chest: [Movement] = [benchPress, chestFly, cableCrossover, pushUp, dips]

    /// Width is gated to the bar: dumbbells have no fixed hand spacing, and a
    /// machine's handles are where they are. (The close-grip *dumbbell* press
    /// lifters do is the squeeze press — a different movement, not this one.)
    static let benchPress = Movement(
        id: "bench-press",
        name: "Bench Press",
        primary: .chest,
        secondary: [.frontDeltoids, .triceps],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell",  "Barbell"),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                // Nobody calls the seated press machine a bench.
                Choice("machine",  "Machine",  naming: .whole("Machine Chest Press")),
                Choice("smith",    "Smith",    naming: .equip("Smith Machine")),
            ]),
            Axis(.angle, [
                Choice("flat",    "Flat"),
                Choice("incline", "Incline", naming: .angle("Incline")),
                Choice("decline", "Decline", naming: .angle("Decline")),
            ]),
            Axis(.width, [
                Choice("standard", "Standard"),
                Choice("close", "Close",
                       naming: .width("Close-Grip"),
                       gates: [Gate(.equipment, "barbell", "smith")],
                       promotesMuscles: [.triceps]),
                Choice("wide", "Wide",
                       naming: .width("Wide-Grip"),
                       gates: [Gate(.equipment, "barbell", "smith")]),
            ]),
            // Palms toward you on a fixed bar, at a normal width: the
            // upper-chest variant, with the biceps holding the bar path.
            Axis(.grip, [
                Choice("pronated", "Overhand"),
                Choice("supinated", "Reverse",
                       naming: .width("Reverse-Grip"),
                       gates: [Gate(.equipment, "barbell", "smith"), Gate(.width, "standard")],
                       addsMuscles: [.biceps]),
            ]),
        ]
    )

    /// A pec deck is its own name, so the machine option renames the movement
    /// outright and its angle axis gates away — the seat is where it is.
    static let chestFly = Movement(
        id: "chest-fly",
        name: "Chest Fly",
        primary: .chest,
        secondary: [.frontDeltoids],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
                Choice("machine",  "Machine",  naming: .whole("Pec Deck")),
            ]),
            Axis(.angle, [
                Choice("flat", "Flat", gates: [Gate(.equipment, "dumbbell", "cable")]),
                Choice("incline", "Incline",
                       naming: .angle("Incline"),
                       gates: [Gate(.equipment, "dumbbell", "cable")]),
                // Lower-chest cable work is the high-to-low crossover.
                Choice("decline", "Decline",
                       naming: .angle("Decline"),
                       gates: [Gate(.equipment, "dumbbell")]),
            ]),
        ]
    )

    /// Its own movement rather than `chest-fly` on a cable, because to anyone
    /// who lifts they aren't the same thing: a fly is done lying on a bench
    /// through a fixed arc, a crossover standing with the stack behind you. The
    /// `position` axis is the height the cables are set to.
    static let cableCrossover = Movement(
        id: "cable-crossover",
        name: "Cable Crossover",
        primary: .chest,
        secondary: [.frontDeltoids],
        loading: .external,
        axes: [
            Axis(.position, [
                Choice("mid",  "Mid"),
                Choice("high", "High", naming: .pos("High-to-Low")),
                Choice("low",  "Low",  naming: .pos("Low-to-High")),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm", naming: .side("Single-Arm")),
            ]),
        ]
    )

    static let pushUp = Movement(
        id: "push-up",
        name: "Push-Up",
        primary: .chest,
        secondary: [.frontDeltoids, .triceps, .core],
        loading: .bodyweight,
        axes: [
            Axis(.equipment, [
                Choice("floor", "Floor"),
                Choice("rings", "Rings", naming: .suffix("Rings")),
            ]),
            Axis(.angle, [
                Choice("standard", "Standard"),
                // Hands elevated / feet elevated, named the way a bench is.
                Choice("incline", "Incline",
                       naming: .angle("Incline"), gates: [Gate(.equipment, "floor")]),
                Choice("decline", "Decline",
                       naming: .angle("Decline"), gates: [Gate(.equipment, "floor")]),
            ]),
            Axis(.width, [
                Choice("standard", "Standard"),
                Choice("close", "Close",
                       naming: .whole("Diamond Push-Up"),
                       gates: [Gate(.equipment, "floor")],
                       promotesMuscles: [.triceps]),
                // Just "Wide": hands are flat on the floor, so there's no grip.
                Choice("wide", "Wide",
                       naming: .width("Wide"), gates: [Gate(.equipment, "floor")]),
            ]),
        ]
    )

    /// Bodyweight by default, but a dip machine is a stack you press — one of
    /// the few places an option overrides the movement's `loading`. The seated
    /// machine keeps you upright, which makes it as much a triceps lift.
    static let dips = Movement(
        id: "dips",
        name: "Dips",
        primary: .chest,
        secondary: [.triceps, .frontDeltoids],
        loading: .bodyweight,
        axes: [
            Axis(.equipment, [
                Choice("parallel-bars", "Parallel Bars"),
                Choice("rings", "Rings", naming: .suffix("Rings")),
                Choice("machine", "Machine",
                       naming: .equip("Machine"), loading: .external,
                       promotesMuscles: [.triceps]),
            ]),
            // Lean forward and it's a chest dip; stay upright, elbows in, and
            // it's a tricep dip — same bars, different lift. The machine seats
            // you upright already, so it has nothing to choose.
            Axis(.angle, [
                Choice("lean", "Chest Lean"),
                Choice("upright", "Upright",
                       naming: .whole("Tricep Dip"),
                       gates: [Gate(.equipment, "parallel-bars", "rings")],
                       promotesMuscles: [.triceps]),
            ]),
        ]
    )

    // MARK: - Back

    static let back: [Movement] = [latPulldown, pullUp, scapularPullUp, seatedCableRow,
                                   bentOverRow, highRow, invertedRow, pullover,
                                   straightArmPulldown, backExtension]

    /// The worked example for gating. A V-bar forces your palms to face each
    /// other, so it's offered only under a neutral grip — and a
    /// lat bar or straight bar can't be held neutral, so they're offered only
    /// under the other two. Width then hangs off the attachment, because you can
    /// only choose your spacing on a bar.
    static let latPulldown = Movement(
        id: "lat-pulldown",
        name: "Lat Pulldown",
        primary: .lats,
        secondary: [.biceps, .forearms, .rearDeltoids],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("cable",   "Cable"),
                Choice("machine", "Machine", naming: .equip("Machine")),
            ]),
            Axis(.grip, [
                Choice("pronated",  "Overhand"),
                Choice("supinated", "Underhand",
                       naming: .suffix("Underhand"), promotesMuscles: [.biceps]),
                Choice("neutral",   "Neutral", naming: .suffix("Neutral-Grip")),
            ]),
            Axis(.attachment, [
                Choice("lat-bar", "Lat Bar",
                       gates: [Gate(.equipment, "cable"),
                               Gate(.grip, "pronated", "supinated")]),
                Choice("straight-bar", "Straight Bar",
                       naming: .suffix("Straight Bar"),
                       gates: [Gate(.equipment, "cable"),
                               Gate(.grip, "pronated", "supinated")]),
                Choice("v-bar", "V-Bar",
                       naming: .suffix("V-Bar"),
                       gates: [Gate(.equipment, "cable"), Gate(.grip, "neutral")]),
                Choice("d-handle", "D-Handle",
                       naming: .suffix("D-Handle"),
                       gates: [Gate(.equipment, "cable")]),
                // The parallel-handled MAG-style bar: neutral grip, wide hands.
                Choice("wide-neutral", "Wide Neutral Bar",
                       naming: .width("Wide-Grip"),
                       gates: [Gate(.equipment, "cable"), Gate(.grip, "neutral")]),
            ]),
            Axis(.position, [
                Choice("front", "Front"),
                Choice("behind-neck", "Behind Neck",
                       naming: .suffix("Behind the Neck"),
                       gates: [Gate(.grip, "pronated"),
                               Gate(.attachment, "lat-bar", "straight-bar")]),
            ]),
            // Wide is overhand only — a wide underhand bar wrecks wrists and
            // elbows, and nobody does it. Behind the neck is a wide-bar lift,
            // so close spacing keeps the bar in front.
            Axis(.width, [
                Choice("standard", "Standard"),
                Choice("wide", "Wide",
                       naming: .width("Wide-Grip"),
                       gates: [Gate(.grip, "pronated"),
                               Gate(.attachment, "lat-bar", "straight-bar")]),
                Choice("close", "Close",
                       naming: .width("Close-Grip"),
                       gates: [Gate(.attachment, "lat-bar", "straight-bar"),
                               Gate(.position, "front")]),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.attachment, "d-handle")]),
            ]),
        ]
    )

    /// A supinated pull-up isn't a "Pull-Up (Underhand)" to anyone who lifts —
    /// it's a Chin-Up. That's what `Naming.whole` is for, and prefixes still
    /// apply on top, so the close-grip version reads "Close-Grip Chin-Up".
    static let pullUp = Movement(
        id: "pull-up",
        name: "Pull-Up",
        primary: .lats,
        secondary: [.biceps, .forearms, .rearDeltoids, .traps],
        loading: .bodyweight,
        axes: [
            Axis(.equipment, [
                Choice("bar",   "Bar"),
                Choice("rings", "Rings", naming: .suffix("Rings")),
            ]),
            Axis(.grip, [
                Choice("pronated",  "Overhand"),
                Choice("supinated", "Underhand",
                       naming: .whole("Chin-Up"), promotesMuscles: [.biceps]),
                Choice("neutral",   "Neutral", naming: .suffix("Neutral-Grip")),
            ]),
            Axis(.width, [
                Choice("standard", "Standard"),
                // Rings rotate and neutral handles are fixed, so spacing is only
                // yours to choose on a bar.
                Choice("wide", "Wide",
                       naming: .width("Wide-Grip"),
                       gates: [Gate(.equipment, "bar"), Gate(.grip, "pronated")]),
                Choice("close", "Close",
                       naming: .width("Close-Grip"),
                       gates: [Gate(.equipment, "bar"),
                               Gate(.grip, "pronated", "supinated")]),
            ]),
        ]
    )

    /// Defaults to the V-bar because that's what's clipped on when you sit down
    /// at one — so the plain "Seated Cable Row" is the close, neutral row people
    /// mean by the name.
    ///
    /// The machine is the chest-padded seated row, and the only home for it —
    /// the bent-over row used to offer the same machine as a second history.
    static let seatedCableRow = Movement(
        id: "seated-cable-row",
        name: "Seated Cable Row",
        primary: .lats,
        secondary: [.biceps, .rearDeltoids, .traps],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("cable",   "Cable"),
                Choice("machine", "Machine", naming: .whole("Seated Machine Row")),
            ]),
            Axis(.grip, [
                Choice("neutral",   "Neutral"),
                Choice("pronated",  "Overhand", naming: .suffix("Overhand")),
                Choice("supinated", "Underhand",
                       naming: .suffix("Underhand"), addsMuscles: [.biceps]),
            ]),
            Axis(.attachment, [
                Choice("v-bar", "V-Bar",
                       gates: [Gate(.equipment, "cable"), Gate(.grip, "neutral")]),
                // The wide bar *is* the wide grip: it settles on Wide (the key
                // that was always named "Wide-Grip"), never Standard. Overhand
                // only, like the pulldown.
                Choice("lat-bar", "Wide Bar",
                       gates: [Gate(.equipment, "cable"), Gate(.grip, "pronated")]),
                Choice("straight-bar", "Straight Bar",
                       naming: .suffix("Straight Bar"),
                       gates: [Gate(.equipment, "cable"),
                               Gate(.grip, "pronated", "supinated")]),
                Choice("rope", "Rope",
                       naming: .suffix("Rope"),
                       gates: [Gate(.equipment, "cable"), Gate(.grip, "neutral")]),
                Choice("d-handle", "D-Handle",
                       naming: .suffix("D-Handle"),
                       gates: [Gate(.equipment, "cable")]),
                Choice("wide-neutral", "Wide Neutral Bar",
                       naming: .width("Wide-Grip"),
                       gates: [Gate(.equipment, "cable"), Gate(.grip, "neutral")]),
            ]),
            Axis(.width, [
                Choice("standard", "Standard",
                       gates: [Gate(.attachment, "v-bar", "straight-bar", "rope", "d-handle",
                                    "wide-neutral")]),
                Choice("wide", "Wide",
                       naming: .width("Wide-Grip"),
                       gates: [Gate(.grip, "pronated"), Gate(.attachment, "lat-bar", "straight-bar")]),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.attachment, "d-handle")]),
            ]),
        ]
    )

    /// No machine: the chest-padded row machine is `seatedCableRow`'s, and
    /// there's no machine you row from unsupported. A landmine is always one
    /// arm — rowed with two hands it's just a T-bar row — and one-arm off the
    /// end of the bar is a Meadows row.
    static let bentOverRow = Movement(
        id: "bent-over-row",
        name: "Bent-Over Row",
        primary: .lats,
        secondary: [.biceps, .rearDeltoids, .traps],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell",  "Barbell"),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("t-bar",    "T-Bar",    naming: .whole("T-Bar Row")),
                Choice("landmine", "Landmine", naming: .whole("Meadows Row")),
                Choice("smith",    "Smith",    naming: .equip("Smith Machine")),
            ]),
            Axis(.grip, [
                Choice("pronated", "Overhand"),
                // The underhand barbell row — a Yates row to anyone who'd know.
                Choice("supinated", "Underhand",
                       naming: .width("Underhand"),
                       gates: [Gate(.equipment, "barbell", "smith")],
                       addsMuscles: [.biceps]),
                Choice("neutral", "Neutral",
                       naming: .suffix("Neutral-Grip"),
                       gates: [Gate(.equipment, "dumbbell", "t-bar")]),
            ]),
            Axis(.angle, [
                // Holding the hinge is the lower back's whole job here, so
                // lying on a bench takes it out.
                Choice("bent-over", "Bent-Over", addsMuscles: [.lowerBack]),
                // Barbell is in here for the seal row — same lift, face down on
                // a raised bench, and the reason it's not its own movement is
                // that it shares a progression with the rest of these.
                Choice("chest-supported", "Chest-Supported",
                       naming: .angle("Chest-Supported"),
                       gates: [Gate(.equipment, "barbell", "dumbbell", "t-bar")],
                       rewrite: Rewrite("Bent-Over Row", "Row")),
                // Torso flat, every rep from a dead stop on the floor.
                Choice("pendlay", "Pendlay",
                       naming: .whole("Pendlay Row"),
                       gates: [Gate(.equipment, "barbell"), Gate(.grip, "pronated")],
                       addsMuscles: [.lowerBack]),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both",
                       gates: [Gate(.equipment, "barbell", "dumbbell", "t-bar", "smith")]),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.equipment, "dumbbell", "landmine")]),
            ]),
        ]
    )

    /// The iso-lateral row that pulls down and back from overhead — between
    /// a pulldown and a row, so neither of them.
    static let highRow = Movement(
        id: "high-row",
        name: "High Row",
        primary: .lats,
        secondary: [.biceps, .rearDeltoids, .traps],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("machine", "Machine", naming: .equip("Machine")),
                Choice("cable",   "Cable",   naming: .equip("Cable")),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm", naming: .side("Single-Arm")),
            ]),
        ]
    )

    static let invertedRow = Movement(
        id: "inverted-row",
        name: "Inverted Row",
        primary: .lats,
        secondary: [.biceps, .rearDeltoids, .traps, .core],
        loading: .bodyweight,
        axes: [
            Axis(.equipment, [
                Choice("barbell", "Barbell"),
                Choice("rings",   "Rings", naming: .suffix("Rings")),
                Choice("smith",   "Smith", naming: .equip("Smith Machine")),
            ]),
            Axis(.grip, [
                Choice("pronated",  "Overhand"),
                Choice("supinated", "Underhand",
                       naming: .suffix("Underhand"), addsMuscles: [.biceps]),
                Choice("neutral", "Neutral",
                       naming: .suffix("Neutral-Grip"), gates: [Gate(.equipment, "rings")]),
            ]),
            Axis(.width, [
                Choice("standard", "Standard"),
                Choice("wide", "Wide",
                       naming: .width("Wide-Grip"),
                       gates: [Gate(.equipment, "barbell", "smith")]),
            ]),
        ]
    )

    /// Free-weight pullovers across a bench are the old-school chest lift as
    /// much as a lat one, so they credit both in full. The cable version is
    /// lying, cable behind your head — standing is the straight-arm pulldown.
    static let pullover = Movement(
        id: "pullover",
        name: "Pullover",
        primary: .lats,
        secondary: [.chest, .triceps],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell"), promotesMuscles: [.chest]),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
                Choice("barbell",  "Barbell",  naming: .equip("Barbell"), promotesMuscles: [.chest]),
                Choice("machine",  "Machine",  naming: .equip("Machine")),
            ]),
        ]
    )

    static let straightArmPulldown = Movement(
        id: "straight-arm-pulldown",
        name: "Straight-Arm Pulldown",
        primary: .lats,
        secondary: [.triceps, .core],
        loading: .external,
        axes: [
            Axis(.attachment, [
                Choice("straight-bar", "Straight Bar"),
                Choice("rope", "Rope", naming: .suffix("Rope")),
                Choice("ez-bar", "EZ-Bar", naming: .suffix("EZ-Bar")),
                // One hand on a single handle — the only way to do it one-armed.
                Choice("d-handle", "D-Handle", naming: .side("Single-Arm")),
            ]),
        ]
    )

    /// Its own movement, not a `range` option on the pull-up: the arms never
    /// bend, so it's a shoulder-blade drill (depression and retraction), and
    /// lumping its reps into pull-up history would wreck that progression.
    /// Filed under lats beside the pull-up it warms you up for; the lower and
    /// middle traps doing the depression and retraction are its secondary.
    /// Bodyweight; a band or the assist stack goes on the set.
    static let scapularPullUp = Movement(
        id: "scapular-pull-up",
        name: "Scapular Pull-Up",
        primary: .lats,
        secondary: [.traps],
        loading: .bodyweight
    )

    /// Bodyweight by default, which is the point: this is one of the lifts you
    /// load by hugging a plate.
    static let backExtension = Movement(
        id: "back-extension",
        name: "Back Extension",
        primary: .lowerBack,
        secondary: [.glutes, .hamstrings],
        loading: .bodyweight,
        axes: [
            Axis(.angle, [
                Choice("angled", "45°"),
                Choice("horizontal", "Horizontal", naming: .angle("Horizontal")),
                // The seated lumbar machine: a stack, not a plate you hug.
                Choice("machine", "Machine", naming: .equip("Machine"), loading: .external),
            ]),
        ]
    )

    // MARK: - Traps

    static let traps: [Movement] = [shrug]

    static let shrug = Movement(
        id: "shrug",
        name: "Shrug",
        primary: .traps,
        secondary: [.forearms],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell",  "Barbell"),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("trap-bar", "Trap Bar", naming: .equip("Trap Bar")),
                Choice("machine",  "Machine",  naming: .equip("Machine")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
                Choice("smith",    "Smith",    naming: .equip("Smith Machine")),
            ]),
            Axis(.position, [
                Choice("front", "Front"),
                Choice("behind-back", "Behind Back",
                       naming: .suffix("Behind the Back"),
                       gates: [Gate(.equipment, "barbell", "smith")]),
            ]),
            // Face down on an incline bench (the Kelso shrug): squeezing the
            // shoulder blades together works the middle traps, not the upper.
            Axis(.angle, [
                Choice("standing", "Standing"),
                Choice("incline", "Incline",
                       naming: .angle("Incline"),
                       gates: [Gate(.equipment, "dumbbell")],
                       addsMuscles: [.rearDeltoids]),
            ]),
        ]
    )

    static let uprightRow = Movement(
        id: "upright-row",
        name: "Upright Row",
        primary: .sideDeltoids,
        secondary: [.frontDeltoids, .biceps, .traps],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell",  "Barbell"),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
                Choice("ez-bar",   "EZ-Bar",   naming: .equip("EZ-Bar")),
                Choice("smith",    "Smith",    naming: .equip("Smith Machine")),
            ]),
            Axis(.width, [
                Choice("standard", "Standard"),
                Choice("wide", "Wide",
                       naming: .width("Wide-Grip"),
                       gates: [Gate(.equipment, "barbell", "ez-bar", "cable", "smith")]),
                Choice("close", "Close",
                       naming: .width("Close-Grip"),
                       gates: [Gate(.equipment, "barbell", "ez-bar", "cable", "smith")]),
            ]),
        ]
    )

    // MARK: - Shoulders

    static let shoulders: [Movement] = [overheadPress, arnoldPress, frontRaise,
                                        lateralRaise, uprightRow, facePull, rearDeltFly,
                                        rearDeltRow]

    /// Single-arm and alternating need a load per hand, so both are gated to the
    /// implements you hold one of. A machine has no standing option, so picking
    /// it resolves the angle for you.
    static let overheadPress = Movement(
        id: "overhead-press",
        name: "Overhead Press",
        primary: .frontDeltoids,
        secondary: [.sideDeltoids, .triceps, .traps],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell",    "Barbell"),
                Choice("dumbbell",   "Dumbbell",   naming: .equip("Dumbbell")),
                Choice("kettlebell", "Kettlebell", naming: .equip("Kettlebell")),
                Choice("smith",      "Smith",      naming: .equip("Smith Machine")),
                Choice("machine",    "Machine",    naming: .equip("Machine")),
            ]),
            // A kettlebell is pressed standing, one arm at a time — the
            // bodybuilding way to use one. Seated barbell says "Barbell",
            // because a bare "Seated Overhead Press" reads as dumbbells.
            Axis(.angle, [
                Choice("standing", "Standing",
                       gates: [Gate(.equipment, "barbell", "dumbbell", "kettlebell", "smith")]),
                Choice("seated", "Seated",
                       naming: .angle("Seated"),
                       gates: [Gate(.equipment, "barbell", "dumbbell", "smith", "machine")],
                       rewrite: Rewrite("Seated Overhead Press", "Seated Barbell Overhead Press")),
            ]),
            Axis(.position, [
                Choice("front", "Front"),
                Choice("behind-neck", "Behind Neck",
                       naming: .suffix("Behind the Neck"),
                       gates: [Gate(.equipment, "barbell", "smith")]),
            ]),
            // Iso-lateral press machines take one arm at a time too.
            Axis(.laterality, [
                Choice("bilateral", "Both",
                       gates: [Gate(.equipment, "barbell", "dumbbell", "smith", "machine")]),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.equipment, "dumbbell", "kettlebell", "machine")]),
                Choice("alternating", "Alternating",
                       naming: .side("Alternating"),
                       gates: [Gate(.equipment, "dumbbell")]),
            ]),
        ]
    )

    static let arnoldPress = Movement(
        id: "arnold-press",
        name: "Arnold Press",
        primary: .frontDeltoids,
        secondary: [.sideDeltoids, .triceps],
        loading: .external,
        axes: [
            Axis(.angle, [
                Choice("seated",   "Seated"),
                Choice("standing", "Standing", naming: .angle("Standing")),
            ]),
        ]
    )

    static let frontRaise = Movement(
        id: "front-raise",
        name: "Front Raise",
        primary: .frontDeltoids,
        secondary: [.sideDeltoids, .chest],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
                Choice("barbell",  "Barbell",  naming: .equip("Barbell")),
                Choice("plate",    "Plate",    naming: .equip("Plate")),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.equipment, "dumbbell", "cable")]),
                Choice("alternating", "Alternating",
                       naming: .side("Alternating"),
                       gates: [Gate(.equipment, "dumbbell")]),
            ]),
        ]
    )

    /// Leaning is the one-arm lean-away — free hand on an upright, cable or
    /// dumbbell — so it's never offered two-handed, and doesn't say Single-Arm:
    /// the lean already does. That keeps it on the key it was always logged as.
    static let lateralRaise = Movement(
        id: "lateral-raise",
        name: "Lateral Raise",
        primary: .sideDeltoids,
        secondary: [.frontDeltoids, .traps],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
                Choice("machine",  "Machine",  naming: .equip("Machine")),
            ]),
            Axis(.angle, [
                Choice("standing", "Standing"),
                Choice("seated", "Seated",
                       naming: .angle("Seated"), gates: [Gate(.equipment, "dumbbell")]),
                // Hanging off an upright to lengthen the bottom of the range.
                Choice("leaning", "Leaning",
                       naming: .angle("Leaning"), gates: [Gate(.equipment, "cable", "dumbbell")]),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.equipment, "dumbbell", "cable", "machine"),
                               Gate(.angle, "standing", "seated")]),
            ]),
        ]
    )

    static let facePull = Movement(
        id: "face-pull",
        name: "Face Pull",
        primary: .rearDeltoids,
        secondary: [.traps],
        loading: .external,
        axes: [
            Axis(.attachment, [
                Choice("rope", "Rope"),
                Choice("straight-bar", "Straight Bar", naming: .suffix("Straight Bar")),
            ]),
            Axis(.angle, [
                Choice("standing", "Standing"),
                Choice("seated",   "Seated",   naming: .angle("Seated")),
                Choice("kneeling", "Kneeling", naming: .angle("Kneeling")),
            ]),
        ]
    )

    /// The cable version is the standing reverse crossover — upright, cables
    /// crossed at shoulder height — so cable takes no angle at all. Bending
    /// over a cable is a dumbbell habit nobody brings to the stack.
    static let rearDeltFly = Movement(
        id: "rear-delt-fly",
        name: "Rear Delt Fly",
        primary: .rearDeltoids,
        secondary: [.traps],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
                Choice("machine",  "Machine",  naming: .whole("Reverse Pec Deck")),
            ]),
            Axis(.angle, [
                Choice("bent-over", "Bent-Over",
                       gates: [Gate(.equipment, "dumbbell")]),
                Choice("chest-supported", "Chest-Supported",
                       naming: .angle("Chest-Supported"),
                       gates: [Gate(.equipment, "dumbbell")]),
                Choice("seated", "Seated",
                       naming: .angle("Seated"), gates: [Gate(.equipment, "dumbbell")]),
            ]),
            // One arm across the body on a cable, or sideways on the pec deck.
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.equipment, "cable", "machine")]),
            ]),
        ]
    )

    /// Elbows flared out to 90°, torso near flat, light weight: a row aimed at
    /// the rear delts, not the lats. Too different in load and intent to share
    /// a progression with the bent-over row.
    static let rearDeltRow = Movement(
        id: "rear-delt-row",
        name: "Rear Delt Row",
        primary: .rearDeltoids,
        secondary: [.traps, .lats],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("barbell",  "Barbell",  naming: .equip("Barbell")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"), gates: [Gate(.equipment, "dumbbell")]),
            ]),
        ]
    )

    // MARK: - Arms

    static let arms: [Movement] = [bicepsCurl, concentrationCurl,
                                   tricepPushdown, overheadTricepExtension, skullCrusher,
                                   jmPress, tricepKickback, benchDip,
                                   wristCurl, deadHang, farmersCarry]

    /// The default option here isn't silent: "Bicep Curl" on its own wouldn't
    /// say which implement, so barbell names itself and still costs nothing in
    /// the key. A neutral grip renames the whole thing to a hammer curl, and a
    /// pronated one to a reverse curl — nobody calls them anything else.
    static let bicepsCurl = Movement(
        id: "biceps-curl",
        name: "Bicep Curl",
        primary: .biceps,
        secondary: [.forearms],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell",  "Barbell",  naming: .equip("Barbell")),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("ez-bar",   "EZ-Bar",   naming: .equip("EZ-Bar")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
                Choice("machine",  "Machine",  naming: .equip("Machine")),
            ]),
            Axis(.grip, [
                Choice("supinated", "Underhand"),
                Choice("neutral", "Neutral",
                       naming: .whole("Hammer Curl"),
                       gates: [Gate(.equipment, "dumbbell", "cable")]),
                // Palms down hands the lift to the brachioradialis — a forearm
                // muscle — so the forearms count in full.
                Choice("pronated", "Overhand",
                       naming: .whole("Reverse Curl"),
                       gates: [Gate(.equipment, "barbell", "ez-bar", "cable", "dumbbell")],
                       promotesMuscles: [.forearms]),
                // Supinate up, pronate down. Only possible with a free hand.
                Choice("rotating", "Rotating",
                       naming: .whole("Zottman Curl"),
                       gates: [Gate(.equipment, "dumbbell")]),
            ]),
            // The curl machine is one machine — a seated preacher-pad curl — so
            // it takes no angle at all and stays "Machine Bicep Curl". A
            // Zottman's free rotation is a standing or seated thing.
            Axis(.angle, [
                Choice("standing", "Standing",
                       gates: [Gate(.equipment, "barbell", "dumbbell", "ez-bar", "cable")]),
                Choice("preacher", "Preacher",
                       naming: .angle("Preacher"),
                       gates: [Gate(.equipment, "barbell", "dumbbell", "ez-bar", "cable"),
                               Gate(.grip, "supinated", "neutral", "pronated")]),
                Choice("incline", "Incline",
                       naming: .angle("Incline"),
                       gates: [Gate(.equipment, "dumbbell"), Gate(.grip, "supinated", "neutral")]),
                Choice("seated", "Seated",
                       naming: .angle("Seated"),
                       gates: [Gate(.equipment, "dumbbell")]),
                Choice("spider", "Spider",
                       naming: .angle("Spider"),
                       gates: [Gate(.equipment, "barbell", "dumbbell", "ez-bar"),
                               Gate(.grip, "supinated", "neutral")]),
                // Facing away from the stack, arm trailing behind you: the
                // curl loaded hardest where the biceps is most stretched.
                Choice("bayesian", "Bayesian",
                       naming: .angle("Bayesian"),
                       gates: [Gate(.equipment, "cable"), Gate(.grip, "supinated")]),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.equipment, "dumbbell", "cable")]),
                Choice("alternating", "Alternating",
                       naming: .side("Alternating"),
                       gates: [Gate(.equipment, "dumbbell")]),
            ]),
        ]
    )

    /// Its own movement rather than a curl variant: it's single-arm and braced
    /// against your thigh by definition, so there'd be nothing left to choose.
    static let concentrationCurl = Movement(
        id: "concentration-curl",
        name: "Concentration Curl",
        primary: .biceps,
        secondary: [.forearms],
        loading: .external
    )

    static let tricepPushdown = Movement(
        id: "tricep-pushdown",
        name: "Tricep Pushdown",
        primary: .triceps,
        loading: .external,
        axes: [
            Axis(.attachment, [
                Choice("straight-bar", "Straight Bar"),
                Choice("rope",     "Rope",     naming: .suffix("Rope")),
                Choice("v-bar",    "V-Bar",    naming: .suffix("V-Bar")),
                Choice("ez-bar",   "EZ-Bar",   naming: .suffix("EZ-Bar")),
                Choice("d-handle", "D-Handle", naming: .suffix("D-Handle")),
            ]),
            Axis(.grip, [
                Choice("pronated", "Overhand"),
                Choice("supinated", "Underhand",
                       naming: .suffix("Underhand"),
                       gates: [Gate(.attachment, "straight-bar", "ez-bar", "d-handle")]),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.attachment, "d-handle")]),
            ]),
        ]
    )

    /// Laterality comes before the attachment so the attachment can depend on
    /// it: a bar takes two hands, and one arm on a cable holds a rope end or a
    /// D-handle. Axis order only steers gating and the configurator's rows —
    /// keys are sorted by axis, so moving one renames nothing.
    static let overheadTricepExtension = Movement(
        id: "overhead-tricep-extension",
        name: "Overhead Tricep Extension",
        primary: .triceps,
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
                Choice("ez-bar",   "EZ-Bar",   naming: .equip("EZ-Bar")),
                Choice("barbell",  "Barbell",  naming: .equip("Barbell")),
                // The seated elbow-extension machine — it is what it's called.
                Choice("machine",  "Machine",  naming: .whole("Machine Tricep Extension")),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.equipment, "dumbbell", "cable")]),
            ]),
            Axis(.attachment, [
                Choice("rope", "Rope", gates: [Gate(.equipment, "cable")]),
                Choice("straight-bar", "Straight Bar",
                       naming: .suffix("Straight Bar"),
                       gates: [Gate(.equipment, "cable"), Gate(.laterality, "bilateral")]),
                Choice("d-handle", "D-Handle",
                       naming: .suffix("D-Handle"),
                       gates: [Gate(.equipment, "cable"), Gate(.laterality, "single")]),
            ]),
            // The machine seats you; there's nothing to choose.
            Axis(.angle, [
                Choice("standing", "Standing",
                       gates: [Gate(.equipment, "dumbbell", "cable", "ez-bar", "barbell")]),
                Choice("seated",   "Seated",
                       naming: .angle("Seated"),
                       gates: [Gate(.equipment, "dumbbell", "cable", "ez-bar", "barbell")]),
            ]),
        ]
    )

    static let skullCrusher = Movement(
        id: "skull-crusher",
        name: "Skull Crusher",
        primary: .triceps,
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("ez-bar",   "EZ-Bar",   naming: .equip("EZ-Bar")),
                Choice("barbell",  "Barbell",  naming: .equip("Barbell")),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
            ]),
            // A cable skull crusher is a flat-bench lift.
            Axis(.angle, [
                Choice("flat",    "Flat"),
                Choice("incline", "Incline",
                       naming: .angle("Incline"),
                       gates: [Gate(.equipment, "ez-bar", "barbell", "dumbbell")]),
                Choice("decline", "Decline",
                       naming: .angle("Decline"),
                       gates: [Gate(.equipment, "ez-bar", "barbell", "dumbbell")]),
            ]),
        ]
    )

    /// Halfway between a close-grip bench and a skull crusher: the bar comes
    /// down toward the throat with the elbows forward, then presses back up.
    static let jmPress = Movement(
        id: "jm-press",
        name: "JM Press",
        primary: .triceps,
        secondary: [.chest, .frontDeltoids],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell", "Barbell"),
                Choice("smith",   "Smith", naming: .equip("Smith Machine")),
            ]),
        ]
    )

    /// The cable kickback is a one-arm lift, so cable takes no laterality and
    /// "Cable Tricep Kickback" is already the single-arm one.
    static let tricepKickback = Movement(
        id: "tricep-kickback",
        name: "Tricep Kickback",
        primary: .triceps,
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both", gates: [Gate(.equipment, "dumbbell")]),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"), gates: [Gate(.equipment, "dumbbell")]),
            ]),
        ]
    )

    static let benchDip = Movement(
        id: "bench-dip",
        name: "Bench Dip",
        primary: .triceps,
        secondary: [.frontDeltoids],
        loading: .bodyweight,
        axes: [
            Axis(.angle, [
                Choice("feet-flat", "Feet Flat"),
                Choice("feet-elevated", "Feet Elevated", naming: .angle("Feet-Elevated")),
            ]),
        ]
    )

    static let wristCurl = Movement(
        id: "wrist-curl",
        name: "Wrist Curl",
        primary: .forearms,
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("barbell",  "Barbell",  naming: .equip("Barbell")),
                Choice("ez-bar",   "EZ-Bar",   naming: .equip("EZ-Bar")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
            ]),
            Axis(.grip, [
                Choice("supinated", "Underhand"),
                Choice("pronated",  "Overhand", naming: .whole("Reverse Wrist Curl")),
            ]),
            Axis(.angle, [
                Choice("seated",   "Seated"),
                // Bar behind the hips, palms back — a flexion lift. Reversed,
                // with the arms hanging, the wrist has no range left to move.
                // The EZ camber fouls the hips, so it's a straight-bar lift.
                Choice("standing", "Behind the Back",
                       naming: .angle("Behind-the-Back"),
                       gates: [Gate(.grip, "supinated"),
                               Gate(.equipment, "dumbbell", "barbell", "cable")]),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Arm",
                       naming: .side("Single-Arm"),
                       gates: [Gate(.equipment, "dumbbell", "cable")]),
            ]),
        ]
    )

    static let deadHang = Movement(
        id: "dead-hang",
        name: "Dead Hang",
        primary: .forearms,
        secondary: [.lats],
        loading: .timed,
        axes: [
            Axis(.equipment, [
                Choice("bar",   "Bar"),
                Choice("rings", "Rings", naming: .suffix("Rings")),
                Choice("towel", "Towel", naming: .equip("Towel")),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "One-Arm", naming: .side("One-Arm")),
            ]),
        ]
    )

    static let farmersCarry = Movement(
        id: "farmers-carry",
        name: "Farmer's Carry",
        primary: .forearms,
        secondary: [.traps, .core],
        loading: .timed,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell",   "Dumbbell",   naming: .equip("Dumbbell")),
                Choice("trap-bar",   "Trap Bar",   naming: .equip("Trap Bar")),
                Choice("kettlebell", "Kettlebell", naming: .equip("Kettlebell")),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                // Loaded on one side, the core's whole job is not bending over.
                Choice("single", "One Side",
                       naming: .whole("Suitcase Carry"),
                       gates: [Gate(.equipment, "dumbbell", "kettlebell")],
                       promotesMuscles: [.core]),
            ]),
        ]
    )

    // MARK: - Core

    static let core: [Movement] = [plank, hangingLegRaise, lyingLegRaise, cableCrunch,
                                   crunch, bicycleCrunch, sitUp, russianTwist, abWheelRollout,
                                   cableWoodchopper, sideBend]

    static let plank = Movement(
        id: "plank",
        name: "Plank",
        primary: .core,
        secondary: [],
        loading: .timed,
        axes: [
            Axis(.angle, [
                Choice("forearm", "Forearm"),
                Choice("high",    "High",  naming: .angle("High")),
                Choice("side",    "Side",  naming: .whole("Side Plank")),
            ]),
        ]
    )

    static let hangingLegRaise = Movement(
        id: "hanging-leg-raise",
        name: "Hanging Leg Raise",
        primary: .core,
        loading: .bodyweight,
        axes: [
            // On a captain's chair you rest on your forearms rather than hang,
            // so it's not "hanging" and there's no grip to train.
            Axis(.equipment, [
                Choice("bar", "Bar", addsMuscles: [.forearms]),
                Choice("captains-chair", "Captain's Chair",
                       rewrite: Rewrite("Hanging", "Captain's Chair")),
                Choice("rings", "Rings", naming: .suffix("Rings"), addsMuscles: [.forearms]),
            ]),
            Axis(.range, [
                Choice("straight", "Straight Leg"),
                Choice("bent", "Bent Knee", naming: .whole("Hanging Knee Raise")),
                Choice("toes-to-bar", "Toes to Bar",
                       naming: .whole("Toes-to-Bar"), gates: [Gate(.equipment, "bar")]),
            ]),
        ],
        // A leg-raise or knee-tuck hold is real; toes-to-bar is a swinging rep.
        holds: .only([Gate(.range, "straight", "bent")])
    )

    /// Bend the knees and curl the hips off the bench and it's a reverse
    /// crunch — the same lift shortened, as the hanging knee raise is to the
    /// hanging leg raise. That's a rep, not a hold.
    static let lyingLegRaise = Movement(
        id: "lying-leg-raise",
        name: "Lying Leg Raise",
        primary: .core,
        loading: .bodyweight,
        axes: [
            Axis(.angle, [
                Choice("flat",    "Flat"),
                Choice("decline", "Decline", naming: .angle("Decline")),
            ]),
            Axis(.range, [
                Choice("straight", "Straight Leg"),
                Choice("bent", "Bent Knee", naming: .whole("Reverse Crunch")),
            ]),
        ],
        holds: .only([Gate(.range, "straight")])
    )

    static let cableCrunch = Movement(
        id: "cable-crunch",
        name: "Cable Crunch",
        primary: .core,
        loading: .external,
        axes: [
            Axis(.attachment, [
                Choice("rope", "Rope"),
                Choice("straight-bar", "Straight Bar", naming: .suffix("Straight Bar")),
            ]),
            Axis(.angle, [
                Choice("kneeling", "Kneeling"),
                Choice("standing", "Standing", naming: .angle("Standing")),
            ]),
        ]
    )

    static let crunch = Movement(
        id: "crunch",
        name: "Crunch",
        primary: .core,
        loading: .bodyweight,
        axes: [
            Axis(.equipment, [
                Choice("bodyweight", "Bodyweight"),
                Choice("machine", "Machine", naming: .equip("Machine"), loading: .external),
            ]),
            Axis(.angle, [
                Choice("flat", "Flat"),
                Choice("decline", "Decline",
                       naming: .angle("Decline"), gates: [Gate(.equipment, "bodyweight")]),
            ]),
        ],
        // The machine is a loaded rep like the cable crunch — no holding it.
        holds: .only([Gate(.equipment, "bodyweight")])
    )

    /// Its own movement: elbow to opposite knee with a pedalling twist isn't a
    /// crunch done differently, and it's never held.
    static let bicycleCrunch = Movement(
        id: "bicycle-crunch",
        name: "Bicycle Crunch",
        primary: .core,
        loading: .bodyweight,
        holds: .never
    )

    static let sitUp = Movement(
        id: "sit-up",
        name: "Sit-Up",
        primary: .core,
        loading: .bodyweight,
        axes: [
            Axis(.angle, [
                Choice("flat",    "Flat"),
                Choice("decline", "Decline", naming: .angle("Decline")),
            ]),
        ],
        holds: .never
    )

    static let russianTwist = Movement(
        id: "russian-twist",
        name: "Russian Twist",
        primary: .core,
        loading: .bodyweight
    )

    static let abWheelRollout = Movement(
        id: "ab-wheel-rollout",
        name: "Ab Wheel Rollout",
        primary: .core,
        secondary: [.lats, .lowerBack],
        loading: .bodyweight,
        axes: [
            Axis(.angle, [
                Choice("kneeling", "Kneeling"),
                Choice("standing", "Standing", naming: .angle("Standing")),
            ]),
        ]
    )

    static let cableWoodchopper = Movement(
        id: "cable-woodchopper",
        name: "Cable Woodchopper",
        primary: .core,
        loading: .external,
        axes: [
            Axis(.position, [
                Choice("high", "High-to-Low"),
                Choice("low",  "Low-to-High", naming: .pos("Low-to-High")),
            ]),
            Axis(.angle, [
                Choice("standing", "Standing"),
                Choice("kneeling", "Kneeling", naming: .angle("Kneeling")),
            ]),
        ]
    )

    static let sideBend = Movement(
        id: "side-bend",
        name: "Side Bend",
        primary: .core,
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
            ]),
        ]
    )

    // MARK: - Legs

    static let legs: [Movement] = [squat, legPress, legExtension, lunge,
                                   bulgarianSplitSquat, stepUp, sissySquat,
                                   deadlift, romanianDeadlift, stiffLegDeadlift,
                                   legCurl, goodMorning, nordicCurl, gluteHamRaise,
                                   hipThrust, gluteBridge, cableKickback, cablePullThrough,
                                   reverseHyperextension, hipAbduction, hipAdduction,
                                   calfRaise]

    /// `position` is what a bar-path axis buys you: front and Zercher squats
    /// are the same movement held somewhere else, and each is gated to the
    /// implements that can actually be held that way. A dumbbell or kettlebell
    /// can only be held goblet, so picking one resolves to it. (No overhead
    /// squat: it's an Olympic drill limited by the shoulders, not the quads.)
    static let squat = Movement(
        id: "squat",
        name: "Squat",
        primary: .quads,
        secondary: [.glutes, .hamstrings],
        loading: .external,
        axes: [
            Axis(.equipment, [
                // Only a free bar loads the spine enough to count — a hack,
                // belt or pendulum squat, or a goblet, leaves the lower back out.
                // And only a load you hold works the core: the machines brace
                // you (hack, pendulum) or hang it off your hips (belt).
                Choice("barbell",    "Barbell",    addsMuscles: [.lowerBack, .core]),
                Choice("dumbbell",   "Dumbbell",   naming: .equip("Dumbbell"), addsMuscles: [.core]),
                Choice("kettlebell", "Kettlebell", naming: .equip("Kettlebell"), addsMuscles: [.core]),
                Choice("smith",      "Smith",      naming: .equip("Smith Machine"), addsMuscles: [.core]),
                Choice("machine",    "Machine",    naming: .whole("Hack Squat")),
                Choice("bodyweight", "Bodyweight",
                       naming: .equip("Bodyweight"), loading: .bodyweight, addsMuscles: [.core]),
                // Neither of these has a bar, so every `position` option gates
                // out and the axis vanishes — which is exactly right.
                Choice("belt",      "Belt",      naming: .whole("Belt Squat")),
                Choice("pendulum",  "Pendulum",  naming: .whole("Pendulum Squat")),
            ]),
            Axis(.position, [
                Choice("back", "Back",
                       gates: [Gate(.equipment, "barbell", "smith", "machine", "bodyweight")]),
                Choice("front", "Front",
                       naming: .pos("Front"), gates: [Gate(.equipment, "barbell", "smith")]),
                Choice("zercher", "Zercher",
                       naming: .pos("Zercher"), gates: [Gate(.equipment, "barbell")]),
                Choice("goblet", "Goblet",
                       naming: .whole("Goblet Squat"),
                       gates: [Gate(.equipment, "dumbbell", "kettlebell")]),
                // Dumbbells at your sides, or one hanging between the legs —
                // the plain "Dumbbell Squat" and the classic dumbbell plié.
                Choice("hanging", "Hanging",
                       gates: [Gate(.equipment, "dumbbell", "kettlebell")]),
            ]),
            // Adductors work at any depth-reaching width, and become a full
            // target with the toes turned out wide. A narrow stance is quads.
            Axis(.stance, [
                Choice("standard", "Standard", addsMuscles: [.adductors]),
                Choice("wide",   "Wide",   naming: .stance("Wide-Stance"),
                       addsMuscles: [.adductors]),
                Choice("narrow", "Narrow", naming: .stance("Narrow-Stance")),
                // The ballerina stance: very wide, toes turned well out. That
                // turnout moves the work to the inner thigh. It's a free-weight
                // lift held in front or between the legs — nobody pliés under a
                // racked bar or on a fixed sled, where Wide covers it.
                Choice("plie",   "Plié",   naming: .stance("Plié"),
                       gates: [Gate(.equipment, "dumbbell", "kettlebell", "bodyweight")],
                       promotesMuscles: [.adductors]),
            ]),
        ]
    )

    static let legPress = Movement(
        id: "leg-press",
        name: "Leg Press",
        primary: .quads,
        secondary: [.glutes, .hamstrings],
        loading: .external,
        axes: [
            Axis(.angle, [
                Choice("angled",     "45°"),
                Choice("horizontal", "Horizontal", naming: .angle("Horizontal")),
                Choice("vertical",   "Vertical",   naming: .angle("Vertical")),
            ]),
            // Same adductor rule as the squat.
            // The vertical press is a niche machine with a small platform:
            // standard or narrow feet, nothing fancier.
            Axis(.stance, [
                Choice("standard", "Standard", addsMuscles: [.adductors]),
                Choice("wide",   "Wide",   naming: .stance("Wide-Stance"),
                       gates: [Gate(.angle, "angled", "horizontal")],
                       addsMuscles: [.adductors]),
                Choice("narrow", "Narrow", naming: .stance("Narrow-Stance")),
                Choice("high",   "High",   naming: .stance("High-Foot"),
                       gates: [Gate(.angle, "angled", "horizontal")],
                       addsMuscles: [.adductors]),
                Choice("low",    "Low",    naming: .stance("Low-Foot"),
                       gates: [Gate(.angle, "angled", "horizontal")],
                       addsMuscles: [.adductors]),
                Choice("plie",   "Plié",   naming: .stance("Plié"),
                       gates: [Gate(.angle, "angled", "horizontal")],
                       promotesMuscles: [.adductors]),
            ]),
            // One foot has no stance width, so single-leg keeps only the foot
            // heights.
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Leg",
                       naming: .side("Single-Leg"),
                       gates: [Gate(.stance, "standard", "high", "low")]),
            ]),
        ]
    )

    static let legExtension = Movement(
        id: "leg-extension",
        name: "Leg Extension",
        primary: .quads,
        loading: .external,
        axes: [
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Leg", naming: .side("Single-Leg")),
            ]),
        ]
    )

    /// Bodyweight until you pick something up — the equipment options each
    /// override `loading`, which is how one movement covers both.
    static let lunge = Movement(
        id: "lunge",
        name: "Lunge",
        primary: .quads,
        secondary: [.glutes, .hamstrings, .adductors],
        loading: .bodyweight,
        axes: [
            Axis(.equipment, [
                Choice("bodyweight", "Bodyweight"),
                Choice("dumbbell",   "Dumbbell",   naming: .equip("Dumbbell"),   loading: .external),
                Choice("barbell",    "Barbell",    naming: .equip("Barbell"),    loading: .external),
                Choice("kettlebell", "Kettlebell", naming: .equip("Kettlebell"), loading: .external),
                Choice("smith",      "Smith",      naming: .equip("Smith Machine"), loading: .external),
            ]),
            // A fixed bar can't travel forward with you, so the Smith machine
            // takes the reverse lunge or the static split squat.
            Axis(.stance, [
                Choice("forward", "Forward",
                       gates: [Gate(.equipment, "bodyweight", "dumbbell", "barbell", "kettlebell")]),
                Choice("reverse", "Reverse", naming: .stance("Reverse")),
                Choice("walking", "Walking",
                       naming: .stance("Walking"),
                       gates: [Gate(.equipment, "bodyweight", "dumbbell", "barbell", "kettlebell")]),
                Choice("lateral", "Lateral",
                       naming: .stance("Lateral"),
                       gates: [Gate(.equipment, "bodyweight", "dumbbell", "kettlebell")]),
                // Feet stay put, back foot on the floor; the Bulgarian is the
                // same with it up on a bench.
                Choice("split", "Split Squat", naming: .whole("Split Squat")),
            ]),
        ]
    )

    static let bulgarianSplitSquat = Movement(
        id: "bulgarian-split-squat",
        name: "Bulgarian Split Squat",
        primary: .quads,
        secondary: [.glutes, .hamstrings, .adductors],
        loading: .bodyweight,
        axes: [
            Axis(.equipment, [
                Choice("bodyweight", "Bodyweight"),
                Choice("dumbbell",   "Dumbbell", naming: .equip("Dumbbell"), loading: .external),
                Choice("barbell",    "Barbell",  naming: .equip("Barbell"),  loading: .external),
                Choice("smith",      "Smith",    naming: .equip("Smith Machine"), loading: .external),
            ]),
        ]
    )

    static let stepUp = Movement(
        id: "step-up",
        name: "Step-Up",
        primary: .quads,
        secondary: [.glutes, .hamstrings],
        loading: .bodyweight,
        axes: [
            Axis(.equipment, [
                Choice("bodyweight", "Bodyweight"),
                Choice("dumbbell",   "Dumbbell", naming: .equip("Dumbbell"), loading: .external),
                Choice("barbell",    "Barbell",  naming: .equip("Barbell"),  loading: .external),
            ]),
            Axis(.stance, [
                Choice("standard", "Standard"),
                Choice("lateral",  "Lateral", naming: .stance("Lateral")),
            ]),
        ]
    )

    static let sissySquat = Movement(
        id: "sissy-squat",
        name: "Sissy Squat",
        primary: .quads,
        loading: .bodyweight,
        axes: [
            Axis(.equipment, [
                Choice("bodyweight", "Bodyweight"),
                Choice("machine", "Machine", naming: .equip("Machine"), loading: .external),
            ]),
        ]
    )


    /// Kept apart from the Romanian deadlift on purpose. They're often conflated
    /// online, but on a gym floor they're distinct lifts — the RDL starts at the
    /// top and stops at mid-shin with the knees soft, this one starts from the
    /// floor with the legs straight. Splitting them keeps two progressions.
    static let stiffLegDeadlift = Movement(
        id: "stiff-leg-deadlift",
        name: "Stiff-Leg Deadlift",
        primary: .hamstrings,
        secondary: [.glutes, .lowerBack, .lats, .forearms],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell",  "Barbell"),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
            ]),
        ]
    )

    /// Sumo, deficit and rack pulls are all barbell-only — a trap bar's handles
    /// fix your stance, and there's no rack position for dumbbells.
    /// Filed under hamstrings, but the glutes extend the hip at least as hard —
    /// the hamstrings barely change length when hip and knee open together —
    /// so they take full credit too. The erectors stay secondary: they hold
    /// the back still rather than move it.
    static let deadlift = Movement(
        id: "deadlift",
        name: "Deadlift",
        primary: .hamstrings,
        coPrimary: [.glutes],
        secondary: [.lowerBack, .lats, .traps, .forearms],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell",  "Barbell"),
                Choice("trap-bar", "Trap Bar", naming: .equip("Trap Bar")),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
            ]),
            Axis(.stance, [
                Choice("conventional", "Conventional"),
                Choice("sumo", "Sumo",
                       naming: .stance("Sumo"), gates: [Gate(.equipment, "barbell")],
                       addsMuscles: [.adductors]),
            ]),
            // From the floor the knees open too, so the quads help; a rack
            // pull starts above them and leaves them out.
            Axis(.range, [
                Choice("full", "Full", addsMuscles: [.quads]),
                Choice("deficit", "Deficit",
                       naming: .range("Deficit"), gates: [Gate(.equipment, "barbell")],
                       addsMuscles: [.quads]),
                Choice("rack", "Rack Pull",
                       naming: .whole("Rack Pull"), gates: [Gate(.equipment, "barbell")]),
            ]),
        ]
    )

    static let romanianDeadlift = Movement(
        id: "romanian-deadlift",
        name: "Romanian Deadlift",
        primary: .hamstrings,
        secondary: [.glutes, .lowerBack, .lats, .forearms],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell",  "Barbell"),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("smith",    "Smith",    naming: .equip("Smith Machine")),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Leg",
                       naming: .side("Single-Leg"),
                       gates: [Gate(.equipment, "dumbbell")]),
            ]),
        ]
    )

    static let legCurl = Movement(
        id: "leg-curl",
        name: "Leg Curl",
        primary: .hamstrings,
        secondary: [.calves],
        loading: .external,
        axes: [
            // A cable ankle cuff is the standing curl without the machine; a
            // dumbbell between the feet is the old-school lying curl.
            Axis(.equipment, [
                Choice("machine",  "Machine"),
                Choice("cable",    "Cable",    naming: .equip("Cable")),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
            ]),
            Axis(.angle, [
                Choice("seated",   "Seated",
                       naming: .angle("Seated"), gates: [Gate(.equipment, "machine")]),
                Choice("lying",    "Lying",
                       naming: .angle("Lying"), gates: [Gate(.equipment, "machine", "dumbbell")]),
                Choice("standing", "Standing",
                       naming: .angle("Standing"), gates: [Gate(.equipment, "machine", "cable")]),
            ]),
            // A standing curl machine only ever takes one leg, so there's
            // nothing to choose and nothing to say: "Standing Leg Curl" is
            // already the one-leg lift, on the key it was always logged as.
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Leg",
                       naming: .side("Single-Leg"),
                       gates: [Gate(.equipment, "machine"), Gate(.angle, "seated", "lying")]),
            ]),
        ]
    )

    /// Filed under lower back, where people look for it, but a hinge that
    /// loads the hamstrings as hard as the erectors — the mirror of the RDL.
    static let goodMorning = Movement(
        id: "good-morning",
        name: "Good Morning",
        primary: .lowerBack,
        coPrimary: [.hamstrings],
        secondary: [.glutes],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell", "Barbell"),
                Choice("smith",   "Smith", naming: .equip("Smith Machine")),
            ]),
        ]
    )

    static let nordicCurl = Movement(
        id: "nordic-curl",
        name: "Nordic Curl",
        primary: .hamstrings,
        secondary: [.calves],
        loading: .bodyweight
    )

    static let gluteHamRaise = Movement(
        id: "glute-ham-raise",
        name: "Glute-Ham Raise",
        primary: .hamstrings,
        secondary: [.glutes, .calves],
        loading: .bodyweight
    )

    static let hipThrust = Movement(
        id: "hip-thrust",
        name: "Hip Thrust",
        primary: .glutes,
        secondary: [.hamstrings],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("barbell",  "Barbell"),
                Choice("machine",  "Machine",  naming: .equip("Machine")),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell")),
                Choice("smith",    "Smith",    naming: .equip("Smith Machine")),
                Choice("bodyweight", "Bodyweight",
                       naming: .equip("Bodyweight"), loading: .bodyweight),
            ]),
            // B-stance: one heel forward, toes of the other back — most of the
            // load on one leg without balancing on it.
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Leg",
                       naming: .side("Single-Leg"),
                       gates: [Gate(.equipment, "barbell", "dumbbell", "machine", "bodyweight")]),
                Choice("b-stance", "B-Stance",
                       naming: .side("B-Stance"),
                       gates: [Gate(.equipment, "barbell", "dumbbell", "smith", "bodyweight")]),
            ]),
        ]
    )

    static let gluteBridge = Movement(
        id: "glute-bridge",
        name: "Glute Bridge",
        primary: .glutes,
        secondary: [.hamstrings],
        loading: .bodyweight,
        axes: [
            Axis(.equipment, [
                Choice("bodyweight", "Bodyweight"),
                Choice("barbell",  "Barbell",  naming: .equip("Barbell"),  loading: .external),
                Choice("dumbbell", "Dumbbell", naming: .equip("Dumbbell"), loading: .external),
            ]),
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Leg",
                       naming: .side("Single-Leg"), gates: [Gate(.equipment, "bodyweight", "dumbbell")]),
            ]),
        ]
    )

    static let cableKickback = Movement(
        id: "cable-kickback",
        name: "Glute Kickback",
        primary: .glutes,
        secondary: [.hamstrings],
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("cable",   "Cable",   naming: .equip("Cable")),
                Choice("machine", "Machine", naming: .equip("Machine")),
            ]),
        ]
    )

    static let cablePullThrough = Movement(
        id: "cable-pull-through",
        name: "Cable Pull-Through",
        primary: .glutes,
        secondary: [.hamstrings],
        loading: .external,
        axes: [
            Axis(.attachment, [
                Choice("rope", "Rope"),
                Choice("straight-bar", "Straight Bar", naming: .suffix("Straight Bar")),
            ]),
        ]
    )

    /// No axes: it's one machine, and the only thing you change is the stack.
    static let reverseHyperextension = Movement(
        id: "reverse-hyperextension",
        name: "Reverse Hyperextension",
        primary: .glutes,
        secondary: [.hamstrings, .lowerBack],
        loading: .external
    )

    static let hipAbduction = Movement(
        id: "hip-abduction",
        name: "Hip Abduction",
        primary: .abductors,
        secondary: [.glutes],
        loading: .external,
        axes: [
            // No band: its resistance has no number to log.
            Axis(.equipment, [
                Choice("machine", "Machine"),
                Choice("cable",   "Cable", naming: .equip("Cable")),
            ]),
        ]
    )

    /// The other half of the machine pair — abduction pushes out, this pulls in.
    static let hipAdduction = Movement(
        id: "hip-adduction",
        name: "Hip Adduction",
        primary: .adductors,
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("machine", "Machine"),
                Choice("cable",   "Cable", naming: .equip("Cable")),
            ]),
        ]
    )

    /// Seated calf raises are gated off the leg press and Smith: the seat is
    /// the machine, and you can't sit under either of those for it.
    static let calfRaise = Movement(
        id: "calf-raise",
        name: "Calf Raise",
        primary: .calves,
        loading: .external,
        axes: [
            Axis(.equipment, [
                Choice("machine",   "Machine"),
                Choice("barbell",   "Barbell",   naming: .equip("Barbell")),
                Choice("dumbbell",  "Dumbbell",  naming: .equip("Dumbbell")),
                Choice("smith",     "Smith",     naming: .equip("Smith Machine")),
                Choice("leg-press", "Leg Press", naming: .equip("Leg Press")),
                // On a step, both feet or one — load on the set if you hold any.
                Choice("bodyweight", "Bodyweight",
                       naming: .equip("Bodyweight"), loading: .bodyweight),
            ]),
            // "Standing" only names the lift where there's a seated version to
            // tell it from. In a Smith or off your own feet you can only stand,
            // and on a leg press you're reclined — so those take no angle.
            Axis(.angle, [
                Choice("standing", "Standing",
                       naming: .angle("Standing"),
                       gates: [Gate(.equipment, "machine", "barbell", "dumbbell")]),
                Choice("seated", "Seated",
                       naming: .angle("Seated"),
                       gates: [Gate(.equipment, "machine", "dumbbell", "barbell")]),
                Choice("donkey", "Donkey",
                       naming: .whole("Donkey Calf Raise"),
                       gates: [Gate(.equipment, "machine")]),
            ]),
            // A bar across the back (or knees) won't balance over one foot.
            Axis(.laterality, [
                Choice("bilateral", "Both"),
                Choice("single", "Single-Leg",
                       naming: .side("Single-Leg"),
                       gates: [Gate(.equipment, "machine", "dumbbell", "smith", "leg-press",
                                    "bodyweight")]),
            ]),
            // Appended last with a silent default, so every calf raise already
            // logged keeps its key. Toes out biases the inner (medial) head of
            // the gastrocnemius, toes in the outer — a real but modest shift,
            // and worth its own history if you rotate them on purpose.
            Axis(.stance, [
                Choice("neutral",  "Neutral"),
                Choice("toes-out", "Toes Out", naming: .stance("Toes-Out")),
                Choice("toes-in",  "Toes In",  naming: .stance("Toes-In")),
            ]),
        ]
    )
}
