//
//  MovementCatalogTests.swift
//  WorkoutTrackerTests
//
//  Created by Cem Beyenal on 8/22/26.
//

import Testing
@testable import WorkoutTracker

/// Whole-catalog invariants. `VariantTests` checks the engine against a handful
/// of movements by name; these run over all 56, which is the only way a data
/// file this size stays trustworthy as it grows.
struct MovementCatalogTests {

    // MARK: - Structure

    @Test func movementIDsAreUnique() {
        let ids = MovementCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func everyMovementIsReachableByID() {
        for movement in MovementCatalog.all {
            #expect(MovementCatalog.movement(id: movement.id) == movement)
        }
    }

    @Test func axesAndChoicesAreWellFormed() {
        for movement in MovementCatalog.all {
            let kinds = movement.axes.map(\.kind)
            #expect(Set(kinds).count == kinds.count, "\(movement.id) declares an axis twice")

            for axis in movement.axes {
                #expect(axis.choices.count > 1,
                        "\(movement.id)/\(axis.kind) has nothing to choose between")

                let ids = axis.choices.map(\.id)
                #expect(Set(ids).count == ids.count,
                        "\(movement.id)/\(axis.kind) repeats a choice id")
            }

            // Note there's deliberately no rule that `choices[0]` be ungated.
            // A lat pulldown's default attachment is a lat bar, which only
            // exists on a cable — pick the machine and the resolver falls
            // through to the first *legal* option, or drops the axis. What has
            // to hold is that the untouched variant still keys to the bare
            // movement id, which `defaultVariantKeyIsTheMovementID` checks.
        }
    }

    /// A gate may only look at an axis declared above it. If one looks forward,
    /// the axis it names hasn't been resolved yet and the option silently
    /// disappears from the picker — a bug that's near-invisible by inspection.
    @Test func gatesPointBackwards() {
        for movement in MovementCatalog.all {
            for (index, axis) in movement.axes.enumerated() {
                for choice in axis.choices {
                    for gate in choice.gates {
                        let target = movement.axes.firstIndex { $0.kind == gate.axis }
                        #expect(target != nil,
                                "\(movement.id)/\(choice.id) gates on \(gate.axis), which it doesn't declare")
                        #expect((target ?? .max) < index,
                                "\(movement.id)/\(choice.id) gates forward on \(gate.axis)")

                        let declared = Set(movement.axes[target ?? 0].choices.map(\.id))
                        #expect(gate.anyOf.isSubset(of: declared),
                                "\(movement.id)/\(choice.id) gates on options \(gate.axis) doesn't have")
                    }
                }
            }
        }
    }

    /// Every option has to be reachable from *some* combination, or it's dead
    /// weight in the picker that no one can ever tap.
    @Test func everyChoiceIsReachable() {
        for movement in MovementCatalog.all {
            var reached: Set<String> = []
            for request in movement.everyCombination {
                for (kind, id) in movement.resolve(request) {
                    reached.insert("\(kind.rawValue)=\(id)")
                }
            }

            for axis in movement.axes {
                for choice in axis.choices {
                    #expect(reached.contains("\(axis.kind.rawValue)=\(choice.id)"),
                            "\(movement.id)/\(axis.kind)/\(choice.id) is unreachable")
                }
            }
        }
    }

    // MARK: - Resolution, over the whole catalog

    /// The load-bearing one: no request, however contradictory, resolves to a
    /// combination whose gates don't hold.
    @Test func noIllegalVariantIsReachable() {
        for movement in MovementCatalog.all {
            for request in movement.everyCombination {
                let settled = movement.resolve(request)

                for (kind, choiceID) in settled {
                    let choice = movement.axis(kind)!.choices.first { $0.id == choiceID }!
                    for gate in choice.gates {
                        #expect(settled[gate.axis].map(gate.anyOf.contains) == true,
                                "\(movement.id): \(choiceID) survived with \(gate.axis)=\(settled[gate.axis] ?? "nil")")
                    }
                }
            }
        }
    }

    @Test func resolutionIsIdempotent() {
        for movement in MovementCatalog.all {
            for request in movement.everyCombination {
                let once = movement.resolve(request)
                #expect(movement.resolve(once) == once, "\(movement.id) drifts on re-resolve")
            }
        }
    }

    /// Two different variants sharing a key would share a progression history,
    /// and two names for one key would make the picker flicker between them.
    @Test func variantKeysAndNamesAgree() {
        var namesByKey: [String: String] = [:]

        for movement in MovementCatalog.all {
            for request in movement.everyCombination {
                let variant = movement.variant(request)
                if let existing = namesByKey[variant.id] {
                    #expect(existing == variant.name,
                            "key \(variant.id) names both '\(existing)' and '\(variant.name)'")
                }
                namesByKey[variant.id] = variant.name
            }
        }
    }

    /// The default variant's key is the bare movement id — that's what lets a
    /// movement grow a new axis later without renaming history.
    @Test func defaultVariantKeyIsTheMovementID() {
        for movement in MovementCatalog.all {
            #expect(movement.defaultVariant.id == movement.id)
            #expect(movement.defaultVariant.name.isEmpty == false)
        }
    }

    // MARK: - Coverage

    @Test func everyMuscleGroupHasSomethingToTrain() {
        for group in MuscleGroup.allCases {
            #expect(MovementCatalog.all.contains { $0.primary == group },
                    "nothing in the catalog is primarily \(group.displayName)")
        }
    }

    @Test func movementsAreGroupedInAnatomicalOrder() {
        let order = MuscleGroup.allCases
        let positions = MovementCatalog.all.map { order.firstIndex(of: $0.primary)! }
        #expect(positions == positions.sorted(),
                "MovementCatalog.all isn't in MuscleGroup.allCases order")
    }
}

// MARK: - Later additions

/// Lifts and options added after history existed. The thing to protect is the
/// keys of what was already logged — a new axis must be invisible to them.
struct CatalogAdditionTests {

    private let calf = MovementCatalog.calfRaise

    @Test func footAngleLeavesExistingCalfKeysAlone() {
        #expect(calf.defaultVariant.id == "calf-raise")
        #expect(calf.variant([.angle: "seated", .equipment: "dumbbell"]).id
                == "calf-raise|angle=seated|equipment=dumbbell")
    }

    @Test func footAngleReadsInTheName() {
        #expect(calf.variant([.stance: "toes-out"]).name == "Toes-Out Standing Calf Raise")
        #expect(calf.variant([.stance: "toes-in", .angle: "seated"]).name
                == "Toes-In Seated Calf Raise")
        // `.whole` swaps the base but keeps the prefix.
        #expect(calf.variant([.stance: "toes-out", .angle: "donkey"]).name
                == "Toes-Out Donkey Calf Raise")
    }

    @Test func eachFootAngleIsItsOwnHistory() {
        let ids = ["neutral", "toes-out", "toes-in"].map { calf.variant([.stance: $0]).id }
        #expect(Set(ids).count == 3)
    }

    @Test func pliéIsAStanceThatMakesAdductorsAFullTarget() {
        // The squat only pliés with a free weight or none — barbell is its default.
        let requests: [(Movement, [AxisKind: String])] = [
            (MovementCatalog.squat,    [.equipment: "bodyweight", .stance: "plie"]),
            (MovementCatalog.legPress, [.stance: "plie"]),
        ]
        for (movement, request) in requests {
            let plie = movement.variant(request)
            #expect(plie.choice(on: .stance) == "plie", "\(movement.id) offers plié")
            #expect(plie.primary == .quads, "\(movement.id) stays filed under quads")
            #expect(plie.fullCredit == [.quads, .adductors])
        }
        #expect(MovementCatalog.squat.variant([.equipment: "bodyweight", .stance: "plie"]).name
                == "Plié Bodyweight Squat")
        #expect(MovementCatalog.legPress.variant([.stance: "plie"]).name == "Plié Leg Press")
    }

    // MARK: Tempo
    //
    // Read through `movement(id:)`: tempo is attached when `all` is built, so
    // the authored `static let`s don't carry it.

    private func lift(_ id: String) -> Movement { MovementCatalog.movement(id: id)! }

    @Test func tempoLeavesExistingKeysAlone() {
        let bench = lift("bench-press")
        #expect(bench.defaultVariant.id == "bench-press")
        #expect(bench.variant([.angle: "incline", .equipment: "dumbbell"]).id
                == "bench-press|angle=incline|equipment=dumbbell")
    }

    @Test func eachTempoIsItsOwnHistory() {
        let bench = lift("bench-press")
        let ids = ["standard", "slow", "paused"].map { bench.variant([.tempo: $0]).id }
        #expect(ids == ["bench-press", "bench-press|tempo=slow", "bench-press|tempo=paused"])
    }

    @Test func tempoLeadsTheName() {
        let bench = lift("bench-press")
        #expect(bench.variant([.tempo: "paused"]).name == "Paused Bench Press")
        #expect(bench.variant([.tempo: "slow", .angle: "incline", .equipment: "dumbbell"]).name
                == "Slow Incline Dumbbell Bench Press")
    }

    /// The rule itself, over every combination in the catalog: a paced
    /// variant is always counted in reps, and every rep variant can be paced.
    @Test func tempoIsOfferedOnExactlyTheRepVariants() {
        for movement in MovementCatalog.all {
            for request in movement.everyCombination {
                let settled = movement.resolve(request)
                let variant = movement.variant(settled)

                if let pace = settled[.tempo], pace != "standard" {
                    #expect(variant.loading.countsReps, "\(variant.id) is paced but not counted in reps")
                }

                guard variant.loading.countsReps else { continue }
                for pace in ["slow", "paused"] {
                    let paced = movement.resolve(settled.merging([.tempo: pace]) { _, new in new })
                    #expect(paced[.tempo] == pace, "\(variant.id) can't be \(pace)")
                }
            }
        }
    }

    @Test func bodyweightLiftsArePacedToo() {
        #expect(lift("pull-up").variant([.tempo: "slow"]).name == "Slow Pull-Up")
        #expect(lift("pull-up").variant([.tempo: "slow"]).id == "pull-up|tempo=slow")
        #expect(lift("dips").variant([.tempo: "paused"]).id == "dips|tempo=paused")
        #expect(lift("push-up").variant([.tempo: "slow"]).id == "push-up|tempo=slow")
        // Bodyweight options of a weighted lift, and the other way round.
        #expect(lift("lunge").variant([.tempo: "slow"]).id == "lunge|tempo=slow")
        #expect(lift("lunge").variant([.equipment: "dumbbell", .tempo: "slow"]).name
                == "Slow Dumbbell Lunge")
        #expect(lift("squat").variant([.equipment: "bodyweight", .tempo: "paused"]).id
                == "squat|equipment=bodyweight|tempo=paused")
        // Unpaced history keeps its key.
        #expect(lift("pull-up").defaultVariant.id == "pull-up")

        #expect(lift("plank").axis(.tempo) == nil, "a timed lift has no reps to pace")
    }

    // MARK: Reps or timed

    /// Bodyweight core lifts can be held; loaded ones are dynamic reps.
    @Test func bodyweightCoreLiftsCanBeTimedLoadedOnesCannot() {
        for movement in MovementCatalog.all where movement.primary == .core {
            let hasMeasure = movement.axis(.measure) != nil
            let expected = movement.loading == .bodyweight && movement.holds != .never
            #expect(hasMeasure == expected,
                    "\(movement.id): measure axis \(hasMeasure ? "on" : "missing")")
        }
        for id in ["cable-crunch", "cable-woodchopper", "side-bend", "sit-up", "plank"] {
            #expect(lift(id).axis(.measure) == nil, "\(id) is never timed")
        }
        #expect(lift("bench-press").axis(.measure) == nil, "only core lifts")
    }

    @Test func holdsNarrowWhereTimedIsOffered() {
        let raise = lift("hanging-leg-raise")
        #expect(raise.variant([.range: "bent", .measure: "timed"]).name == "Timed Hanging Knee Raise")
        #expect(raise.variant([.range: "toes-to-bar", .measure: "timed"]).id
                == "hanging-leg-raise|range=toes-to-bar", "toes-to-bar is reps only")

        let crunch = lift("crunch")
        #expect(crunch.variant([.measure: "timed"]).loading == .timed)
        #expect(crunch.variant([.equipment: "machine", .measure: "timed"]).id
                == "crunch|equipment=machine", "the machine crunch is reps only")
    }

    @Test func timingLeavesExistingCoreKeysAlone() {
        #expect(lift("crunch").defaultVariant.id == "crunch")
        #expect(lift("crunch").variant([.angle: "decline"]).id == "crunch|angle=decline")
        #expect(lift("crunch").defaultVariant.loading == .bodyweight)
    }

    @Test func timedIsItsOwnLiftAndReadsFirst() {
        let twist = lift("russian-twist").variant([.measure: "timed"])
        #expect(twist.id == "russian-twist|measure=timed")
        #expect(twist.name == "Timed Russian Twist")
        #expect(twist.loading == .timed)

        #expect(lift("crunch").variant([.measure: "timed", .angle: "decline"]).name
                == "Timed Decline Crunch")
    }

    /// A timed hold keeps its belt field, for a plate between the feet.
    @Test func timedCoreKeepsItsBelt() {
        let hold = lift("hanging-leg-raise").variant([.measure: "timed"])
        #expect(hold.name == "Timed Hanging Leg Raise")
        #expect(hold.loading == .timed)
        #expect(hold.loading.takesAddedWeight)
    }

    /// A crunch counted in reps can be paced; a timed crunch can't.
    @Test func aTimedSetCannotBePaced() {
        let crunch = lift("crunch")
        #expect(crunch.variant([.equipment: "machine", .tempo: "slow"]).name == "Slow Machine Crunch")
        #expect(crunch.variant([.measure: "timed", .tempo: "slow"]).id == "crunch|measure=timed")
        #expect(lift("crunch").variant([.tempo: "slow"]).id == "crunch|tempo=slow")
        #expect(lift("cable-crunch").variant([.tempo: "paused"]).name == "Paused Cable Crunch")
    }

    /// Hands flat on the floor hold nothing, so no "Grip" — and the history
    /// key is untouched, since names aren't part of it.
    @Test func widePushUpHasNoGrip() {
        let wide = lift("push-up").variant([.width: "wide"])
        #expect(wide.name == "Wide Push-Up")
        #expect(wide.id == "push-up|width=wide")
        #expect(lift("push-up").variant([.width: "wide", .angle: "incline"]).name
                == "Incline Wide Push-Up")
    }

    @Test func scapularPullUpIsOneFixedLift() {
        let scap = MovementCatalog.scapularPullUp
        #expect(scap.variantCount == 1)
        #expect(scap.primary == .lats, "filed beside the pull-up, not under traps")
        #expect(scap.defaultVariant.loading == .bodyweight)
        #expect(scap.defaultVariant.id != MovementCatalog.pullUp.defaultVariant.id)
    }
}

// MARK: - Exercise audit

/// The 2026-12-10 audit (Docs/exercise-audit.md, section A): combinations the
/// gates used to allow that aren't lifts anyone does. Each must stay
/// unspellable — and where a fix chose which key survives, that it did.
struct ExerciseAuditTests {

    private func lift(_ id: String) -> Movement { MovementCatalog.movement(id: id)! }

    /// Every name the configurator can reach, tempo included.
    private func names(_ id: String) -> Set<String> {
        let movement = lift(id)
        let requests = movement.axes.reduce([[AxisKind: String]()]) { partials, axis in
            partials.flatMap { partial in
                axis.choices.map { partial.merging([axis.kind: $0.id]) { _, new in new } }
            }
        }
        return Set(requests.map { movement.variant($0).name })
    }

    @Test func goneFromThePicker() {
        let gone: [String: [String]] = [
            "cable-crunch":      ["Timed Cable Crunch"],
            "cable-woodchopper": ["Timed Cable Woodchopper"],
            "side-bend":         ["Timed Dumbbell Side Bend", "Timed Cable Side Bend"],
            "sit-up":            ["Timed Sit-Up", "Timed Decline Sit-Up"],
            "crunch":            ["Timed Machine Crunch"],
            "hanging-leg-raise": ["Timed Toes-to-Bar"],
            "squat":             ["Overhead Squat", "Front Plié Squat", "Zercher Plié Squat",
                                  "Front Plié Smith Machine Squat", "Plié Squat", "Plié Hack Squat",
                                  "Plié Belt Squat", "Plié Pendulum Squat"],
            "leg-press":         ["Single-Leg Wide-Stance Leg Press", "Single-Leg Plié Leg Press",
                                  "Single-Leg Narrow-Stance Vertical Leg Press"],
            "leg-curl":          ["Single-Leg Standing Leg Curl"],
            "lateral-raise":     ["Single-Arm Leaning Cable Lateral Raise"],
            "overhead-tricep-extension": [
                "Single-Arm Cable Overhead Tricep Extension (Straight Bar)",
                "Single-Arm Seated Cable Overhead Tricep Extension (Straight Bar)"],
            "wrist-curl":        ["Standing Dumbbell Reverse Wrist Curl",
                                  "Standing Barbell Reverse Wrist Curl"],
            "lat-pulldown":      ["Wide-Grip Lat Pulldown (Underhand)",
                                  "Wide-Grip Lat Pulldown (Underhand, Straight Bar)",
                                  "Close-Grip Lat Pulldown (Behind the Neck)",
                                  "Close-Grip Lat Pulldown (Straight Bar, Behind the Neck)"],
            "seated-cable-row":  ["Wide-Grip Seated Cable Row (Underhand)",
                                  "Machine Seated Cable Row"],
            "bent-over-row":     ["Machine Bent-Over Row", "Chest-Supported Machine Bent-Over Row",
                                  "Landmine Bent-Over Row", "Single-Arm Landmine Bent-Over Row"],
        ]
        for (id, banned) in gone {
            let reachable = names(id)
            for name in banned {
                #expect(!reachable.contains(name), "\(id) still offers \(name)")
            }
        }
    }

    /// Where an impossible combination was hidden, people logging it were
    /// doing the real lift — so the real lift keeps that key.
    @Test func keysThatSurvive() {
        #expect(lift("leg-curl").variant([.angle: "standing"]).id == "leg-curl|angle=standing")
        #expect(lift("leg-curl").variant([.angle: "standing"]).name == "Standing Leg Curl")

        let leaning = lift("lateral-raise").variant([.equipment: "cable", .angle: "leaning"])
        #expect(leaning.id == "lateral-raise|angle=leaning|equipment=cable")
        #expect(leaning.name == "Leaning Cable Lateral Raise")
        #expect(lift("lateral-raise").variant([.angle: "leaning"]).name
                == "Leaning Dumbbell Lateral Raise")

        let cableFly = lift("rear-delt-fly").variant([.equipment: "cable"])
        #expect(cableFly.id == "rear-delt-fly|equipment=cable")
        #expect(cableFly.name == "Cable Rear Delt Fly")

        let meadows = lift("bent-over-row").variant([.equipment: "landmine"])
        #expect(meadows.id == "bent-over-row|equipment=landmine|laterality=single")
        #expect(meadows.name == "Single-Arm Meadows Row")

        #expect(lift("seated-cable-row").variant([.equipment: "machine"]).name == "Seated Machine Row")
        #expect(lift("overhead-tricep-extension")
                    .variant([.equipment: "cable", .laterality: "single", .attachment: "d-handle"]).name
                == "Single-Arm Cable Overhead Tricep Extension (D-Handle)")
    }

    // Section B: muscles that do the work but weren't credited for it.

    @Test func everyDeadliftIsAGluteLiftToo() {
        for request: [AxisKind: String] in [[:], [.stance: "sumo"], [.range: "rack"],
                                            [.equipment: "trap-bar"]] {
            let pull = lift("deadlift").variant(request)
            #expect(pull.fullCredit == [.hamstrings, .glutes], "\(pull.name)")
            #expect(!pull.secondary.contains(.glutes), "counted once, as a whole set")
        }
    }

    @Test func goodMorningCreditsHamstringsInFull() {
        let gm = lift("good-morning").defaultVariant
        #expect(gm.primary == .lowerBack, "still filed where people look for it")
        #expect(gm.fullCredit == [.lowerBack, .hamstrings])
        #expect(gm.secondary == [.glutes])
    }

    @Test func optionsThatHandTheLiftToAnotherMuscle() {
        let reverse = lift("biceps-curl").variant([.grip: "pronated"])
        #expect(reverse.fullCredit == [.biceps, .forearms])

        #expect(lift("dips").variant([.equipment: "machine"]).fullCredit == [.chest, .triceps])
        #expect(lift("dips").defaultVariant.fullCredit == [.chest], "bar dips lean in")

        // Every deep single-leg knee bend works the adductors — lateral most.
        #expect(lift("lunge").variant([.stance: "lateral"]).secondary.contains(.adductors))
        #expect(lift("lunge").defaultVariant.secondary.contains(.adductors))
    }
}

/// Sections C–F of the audit: trims, renames, credit touch-ups, additions.
struct ExerciseAuditFollowUpTests {

    private func lift(_ id: String) -> Movement { MovementCatalog.movement(id: id)! }

    /// A rename must not move the key, or the history behind the old name is
    /// orphaned. Each of these was logged under exactly this id before.
    @Test func renamesKeepTheirKeys() {
        let renamed: [(String, [AxisKind: String], String, String)] = [
            ("calf-raise", [.equipment: "leg-press"], "calf-raise|equipment=leg-press",
             "Leg Press Calf Raise"),
            ("calf-raise", [.equipment: "smith"], "calf-raise|equipment=smith",
             "Smith Machine Calf Raise"),
            ("bench-press", [.equipment: "machine"], "bench-press|equipment=machine",
             "Machine Chest Press"),
            ("cable-crossover", [.position: "high"], "cable-crossover|position=high",
             "High-to-Low Cable Crossover"),
            ("hanging-leg-raise", [.equipment: "captains-chair", .range: "bent"],
             "hanging-leg-raise|equipment=captains-chair|range=bent", "Captain's Chair Knee Raise"),
            ("wrist-curl", [.angle: "standing", .equipment: "barbell"],
             "wrist-curl|angle=standing|equipment=barbell", "Behind-the-Back Barbell Wrist Curl"),
            ("bent-over-row", [.angle: "chest-supported", .equipment: "dumbbell"],
             "bent-over-row|angle=chest-supported|equipment=dumbbell", "Chest-Supported Dumbbell Row"),
            ("overhead-press", [.angle: "seated"], "overhead-press|angle=seated",
             "Seated Barbell Overhead Press"),
            ("cable-kickback", [:], "cable-kickback", "Cable Glute Kickback"),
            ("biceps-curl", [.equipment: "machine"], "biceps-curl|equipment=machine",
             "Machine Bicep Curl"),
            ("tricep-kickback", [.equipment: "cable"], "tricep-kickback|equipment=cable",
             "Cable Tricep Kickback"),
            ("seated-cable-row", [.attachment: "lat-bar", .grip: "pronated"],
             "seated-cable-row|attachment=lat-bar|grip=pronated|width=wide",
             "Wide-Grip Seated Cable Row (Overhand)"),
        ]
        for (id, request, key, name) in renamed {
            let variant = lift(id).variant(request)
            #expect(variant.id == key, "\(name)")
            #expect(variant.name == name)
        }
    }

    @Test func aRenameReachesHistory() {
        var old = MovementCatalog.calfRaise.variant([.equipment: "leg-press"])
        old = Variant(id: old.id, movementID: old.movementID, name: "Standing Leg Press Calf Raise",
                      primary: old.primary, coPrimary: old.coPrimary, secondary: old.secondary,
                      loading: old.loading,
                      selections: old.selections + [AxisSelection(axis: .angle, choice: "standing")])
        #expect(old.withCatalogName.name == "Leg Press Calf Raise")
        #expect(old.withCatalogName.id == old.id)

        // Gated off since: it resolves to a different key, so it keeps its name.
        let gone = Variant(id: "squat|position=overhead", movementID: "squat", name: "Overhead Squat",
                           primary: .quads, coPrimary: [], secondary: [], loading: .external,
                           selections: [AxisSelection(axis: .position, choice: "overhead")])
        #expect(gone.withCatalogName.name == "Overhead Squat")
    }

    @Test func newLifts() {
        let added: [(String, [AxisKind: String], String, LoadStyle)] = [
            ("calf-raise", [.equipment: "bodyweight"], "Bodyweight Calf Raise", .bodyweight),
            ("dips", [.angle: "upright"], "Tricep Dip", .bodyweight),
            ("biceps-curl", [.equipment: "cable", .angle: "bayesian"], "Bayesian Cable Bicep Curl", .external),
            ("lying-leg-raise", [.range: "bent"], "Reverse Crunch", .bodyweight),
            ("bicycle-crunch", [:], "Bicycle Crunch", .bodyweight),
            ("lunge", [.stance: "split", .equipment: "dumbbell"], "Dumbbell Split Squat", .external),
            ("squat", [.equipment: "dumbbell", .position: "hanging"], "Dumbbell Squat", .external),
            ("back-extension", [.angle: "machine"], "Machine Back Extension", .external),
            ("leg-curl", [.equipment: "cable"], "Standing Cable Leg Curl", .external),
            ("leg-curl", [.equipment: "dumbbell"], "Lying Dumbbell Leg Curl", .external),
            ("rear-delt-row", [:], "Dumbbell Rear Delt Row", .external),
            ("bent-over-row", [.angle: "pendlay"], "Pendlay Row", .external),
            ("lat-pulldown", [.grip: "neutral", .attachment: "wide-neutral"],
             "Wide-Grip Lat Pulldown (Neutral-Grip)", .external),
            ("high-row", [:], "Machine High Row", .external),
            ("bench-press", [.grip: "supinated"], "Reverse-Grip Bench Press", .external),
            ("hip-thrust", [.laterality: "b-stance"], "B-Stance Hip Thrust", .external),
            ("hip-thrust", [.equipment: "bodyweight"], "Bodyweight Hip Thrust", .bodyweight),
            ("shrug", [.equipment: "dumbbell", .angle: "incline"], "Incline Dumbbell Shrug", .external),
            ("overhead-tricep-extension", [.equipment: "machine"], "Machine Tricep Extension", .external),
            ("jm-press", [:], "JM Press", .external),
        ]
        for (id, request, name, loading) in added {
            let variant = lift(id).variant(request)
            #expect(variant.name == name)
            #expect(variant.loading == loading, "\(name)")
        }
        #expect(lift("dips").variant([.angle: "upright"]).fullCredit == [.chest, .triceps])
        #expect(lift("lying-leg-raise").variant([.range: "bent", .measure: "timed"]).loading == .bodyweight,
                "a reverse crunch is never held")
        #expect(lift("bicycle-crunch").axis(.measure) == nil)
    }

    @Test func creditTouchUps() {
        #expect(!lift("hanging-leg-raise").variant([.equipment: "captains-chair"]).secondary.contains(.forearms))
        #expect(lift("hanging-leg-raise").defaultVariant.secondary.contains(.forearms))
        #expect(!lift("squat").variant([.equipment: "belt"]).secondary.contains(.core))
        #expect(lift("squat").defaultVariant.secondary.contains(.core))
        #expect(!lift("deadlift").variant([.range: "rack"]).secondary.contains(.quads))
        #expect(lift("deadlift").defaultVariant.secondary.contains(.quads))
        #expect(lift("farmers-carry").variant([.laterality: "single"]).fullCredit == [.forearms, .core])
        #expect(lift("pullover").defaultVariant.fullCredit == [.lats, .chest], "primary first")
        #expect(lift("pullover").variant([.equipment: "cable"]).fullCredit == [.lats])
        #expect(lift("hip-abduction").defaultVariant.secondary == [.glutes])
        #expect(lift("hip-abduction").axis(.equipment)?.choices.map(\.id) == ["machine", "cable"])
    }
}

// MARK: - Legacy migration

/// `workouts.json` written by the flat-library build has to keep loading, and
/// each old id has to land on the variant it actually meant.
struct LegacyExerciseTests {

    @Test func everyOldExerciseIDIsMapped() {
        for exercise in ExerciseLibrary.all {
            #expect(LegacyExercises.byID[exercise.id] != nil,
                    "\(exercise.id) ('\(exercise.name)') has nowhere to migrate to")
        }
    }

    @Test func everyMappingNamesARealMovement() {
        for (legacyID, mapping) in LegacyExercises.byID {
            #expect(MovementCatalog.movement(id: mapping.movementID) != nil,
                    "\(legacyID) maps to unknown movement \(mapping.movementID)")
        }
    }

    /// The subtle failure this catches: a mapping asking for an option the
    /// gates reject, which `resolve` would quietly swap for the default. The
    /// migration would "work" and land on the wrong lift.
    @Test func mappedSelectionsSurviveResolution() {
        for (legacyID, mapping) in LegacyExercises.byID {
            let movement = MovementCatalog.movement(id: mapping.movementID)!
            let settled = movement.resolve(mapping.selections)

            for (axis, choice) in mapping.selections {
                #expect(settled[axis] == choice,
                        "\(legacyID) asked for \(axis)=\(choice) but resolved to \(settled[axis] ?? "nothing")")
            }
        }
    }

    @Test func everyMappingProducesAVariant() {
        for legacyID in LegacyExercises.byID.keys {
            #expect(LegacyExercises.variant(for: legacyID) != nil)
        }
        #expect(LegacyExercises.variant(for: "not-a-real-exercise") == nil)
    }

    /// Loading style has to survive the move, or a bodyweight lift would come
    /// back asking for a barbell weight.
    @Test func loadingStyleSurvivesMigration() {
        for exercise in ExerciseLibrary.all {
            guard let variant = LegacyExercises.variant(for: exercise.id) else { continue }

            let expected: LoadStyle = switch exercise.category {
            case .weighted:   .external
            case .bodyweight: .bodyweight
            case .timed:      .timed
            }

            #expect(variant.loading == expected,
                    "\(exercise.id) was \(exercise.category) but migrates to \(variant.loading)")
        }
    }

    @Test func migratedMusclesMatchTheOldLibrary() {
        for exercise in ExerciseLibrary.all {
            guard let variant = LegacyExercises.variant(for: exercise.id) else { continue }
            #expect(variant.primary == exercise.muscleGroup,
                    "\(exercise.id) moves from \(exercise.muscleGroup) to \(variant.primary)")
        }
    }
}

extension Movement {

    /// Every combination of every option, legal or not — the input space the
    /// resolver has to survive.
    var everyCombination: [[AxisKind: String]] {
        axes.reduce([[:]]) { partials, axis in
            partials.flatMap { partial in
                axis.choices.map { partial.merging([axis.kind: $0.id]) { _, new in new } }
            }
        }
    }
}
