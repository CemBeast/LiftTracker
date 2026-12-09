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
        for movement in [MovementCatalog.squat, MovementCatalog.legPress] {
            let plie = movement.variant([.stance: "plie"])
            #expect(plie.primary == .quads, "\(movement.id) stays filed under quads")
            #expect(plie.fullCredit == [.quads, .adductors])
        }
        #expect(MovementCatalog.squat.variant([.stance: "plie"]).name == "Plié Squat")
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
    /// variant is always weighted, and every weighted variant can be paced.
    @Test func tempoIsOfferedOnExactlyTheWeightedVariants() {
        for movement in MovementCatalog.all {
            for request in movement.everyCombination {
                let settled = movement.resolve(request)
                let variant = movement.variant(settled)

                if let pace = settled[.tempo], pace != "standard" {
                    #expect(variant.loading == .external, "\(variant.id) is paced but not weighted")
                }

                guard variant.loading == .external else { continue }
                for pace in ["slow", "paused"] {
                    let paced = movement.resolve(settled.merging([.tempo: pace]) { _, new in new })
                    #expect(paced[.tempo] == pace, "\(variant.id) can't be \(pace)")
                }
            }
        }
    }

    @Test func bodyweightLiftsArePacedOnlyWithWeight() {
        let lunge = lift("lunge")
        #expect(lunge.variant([.tempo: "slow"]).id == "lunge", "a bodyweight lunge has no tempo")
        #expect(lunge.variant([.equipment: "dumbbell", .tempo: "slow"]).name == "Slow Dumbbell Lunge")
        #expect(lift("crunch").variant([.equipment: "machine", .tempo: "paused"]).name
                == "Paused Machine Crunch")
        // And the reverse: a weighted lift's bodyweight option can't be paced.
        #expect(lift("squat").variant([.equipment: "bodyweight", .tempo: "paused"]).id
                == "squat|equipment=bodyweight")
        #expect(lift("squat").variant([.tempo: "paused"]).name == "Paused Squat")

        #expect(lift("pull-up").axis(.tempo) == nil)
        #expect(lift("plank").axis(.tempo) == nil)
    }

    // MARK: Reps or timed

    @Test func everyCoreLiftCanBeTimedExceptTheTimedOnes() {
        for movement in MovementCatalog.all where movement.primary == .core {
            let hasMeasure = movement.axis(.measure) != nil
            #expect(hasMeasure == (movement.loading != .timed),
                    "\(movement.id): measure axis \(hasMeasure ? "on" : "missing")")
        }
        #expect(lift("plank").axis(.measure) == nil)
        #expect(lift("bench-press").axis(.measure) == nil, "only core lifts")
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

    /// A weighted core lift keeps its weight when timed — the belt field.
    @Test func timedWeightedCoreKeepsItsLoad() {
        let crunch = lift("cable-crunch").variant([.measure: "timed"])
        #expect(crunch.name == "Timed Cable Crunch")
        #expect(crunch.loading == .timed)
        #expect(crunch.loading.takesAddedWeight)
    }

    /// The case that needs both axes: a machine crunch can be paced, a timed
    /// one can't, whatever the equipment.
    @Test func aTimedSetCannotBePaced() {
        let crunch = lift("crunch")
        #expect(crunch.variant([.equipment: "machine", .tempo: "slow"]).name == "Slow Machine Crunch")
        #expect(crunch.variant([.equipment: "machine", .measure: "timed", .tempo: "slow"]).id
                == "crunch|equipment=machine|measure=timed")
        #expect(lift("cable-crunch").variant([.measure: "timed", .tempo: "paused"]).id
                == "cable-crunch|measure=timed")
    }

    @Test func scapularPullUpIsOneFixedLift() {
        let scap = MovementCatalog.scapularPullUp
        #expect(scap.variantCount == 1)
        #expect(scap.defaultVariant.loading == .bodyweight)
        #expect(scap.defaultVariant.id != MovementCatalog.pullUp.defaultVariant.id)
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
