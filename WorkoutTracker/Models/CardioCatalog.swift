//
//  CardioCatalog.swift
//  WorkoutTracker
//

import Foundation

// MARK: - Cardio catalog
//
// The machines you log cardio on. Each is a plain `Movement` with
// `loading: .cardio`, so it goes through the same picker, `Variant` key and
// prefill-from-last-time path as every lift. A second model just for cardio
// would have meant a second picker and a second history keying scheme.
//
// Ids are permanent, same rule as `MovementCatalog`.
//
// **`primary` is only a filing slot.** `Movement` requires one, so each machine
// names the muscle it leans on most. It is never credited: every muscle
// aggregate (recovery, weekly sets, volume, rep records) has to skip
// `.cardio` sets, which is the rule that keeps cardio out of lifting stats.
//
// Kept out of `MovementCatalog.all` (which is lifts, grouped by muscle) and
// appended to `WorkoutViewModel.library` instead, where `CatalogSearch` files
// them under their own CARDIO section.

enum CardioCatalog {

    static let all: [Movement] = [treadmill, outdoorRun, bike, stairStepper, jumpRope]

    /// Machines whose `.cardio` sets carry a distance. The stair stepper counts
    /// floors and a jump rope goes nowhere, so the log row hides the distance
    /// field for those rather than leaving an always-empty box.
    static let tracksDistance: Set<String> = [treadmill.id, outdoorRun.id, bike.id]

    /// The settings a machine's log row asks for, in row order.
    ///
    /// Keyed on the variant, not just the movement, because incline is the
    /// one dial that depends on it: a flat treadmill walk has no grade to
    /// note, so only the incline variant gets the % field. The outdoor run
    /// and jump rope have nothing to set.
    static func dials(for exercise: Variant) -> [CardioDial] {
        switch exercise.movementID {
        case treadmill.id:
            exercise.choice(on: .angle) == "incline" ? [.speed, .incline] : [.speed]
        case bike.id, stairStepper.id:
            [.level]
        default:
            []
        }
    }

    /// Walking or running, flat or inclined.
    ///
    /// Incline is a *variant*, not its own machine: `treadmill|angle=incline`
    /// prefills from your last incline walk and keeps its own history, while
    /// both still group under one Treadmill row in By Exercise. A separate
    /// "Incline Treadmill" movement would have split that row in two.
    ///
    /// Flat is the default and adds nothing to the key, so every treadmill
    /// set logged before this axis existed is still plain `treadmill`. The
    /// actual incline % is a per-set machine setting (phase 3), not a variant
    /// — 12% and 15% are the same exercise at different effort.
    static let treadmill = Movement(
        id: "treadmill",
        name: "Treadmill",
        primary: .quads,
        secondary: [.calves, .glutes],
        loading: .cardio,
        axes: [
            Axis(.angle, [
                Choice("flat", "Flat"),
                Choice("incline", "Incline", naming: .angle("Incline")),
            ]),
        ]
    )

    /// Kept apart from the treadmill: pace outdoors (wind, hills, no belt
    /// pulling you along) isn't comparable to belt pace.
    static let outdoorRun = Movement(
        id: "outdoor-run",
        name: "Outdoor Run",
        primary: .quads,
        secondary: [.calves, .hamstrings],
        loading: .cardio
    )

    static let bike = Movement(
        id: "bike",
        name: "Bike",
        primary: .quads,
        secondary: [.glutes],
        loading: .cardio
    )

    static let stairStepper = Movement(
        id: "stair-stepper",
        name: "Stair Stepper",
        primary: .glutes,
        secondary: [.quads, .calves],
        loading: .cardio
    )

    static let jumpRope = Movement(
        id: "jump-rope",
        name: "Jump Rope",
        primary: .calves,
        loading: .cardio
    )
}

/// One machine setting a cardio log row can show. Stored on `CardioDials`.
enum CardioDial: CaseIterable {
    case speed, incline, level

    /// The unit printed after the field, in the row's `.bpLabel()` style.
    var unit: String {
        switch self {
        case .speed:   "mph"
        case .incline: "%"
        case .level:   "lvl"
        }
    }
}
