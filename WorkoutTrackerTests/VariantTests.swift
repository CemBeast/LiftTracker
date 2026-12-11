//
//  VariantTests.swift
//  WorkoutTrackerTests
//
//  Created by Cem Beyenal on 8/22/26.
//

import Foundation
import Testing
@testable import WorkoutTracker

/// The catalog's promise is that every variant you can reach is a lift someone
/// actually performs. These are what hold it up — especially `noIllegalVariant`
/// and `gatesPointBackwards`, which check the whole catalog rather than the
/// handful of cases spelled out by name.
struct VariantTests {

    // MARK: - Naming

    @Test func defaultVariantIsThePlainLift() {
        let variant = MovementCatalog.benchPress.defaultVariant

        #expect(variant.name == "Bench Press")
        // Nothing non-default is selected, so the key is the bare movement id —
        // which is what lets a new axis be added later without renaming it.
        #expect(variant.id == "bench-press")
        #expect(variant.loading == .external)
    }

    @Test func prefixesComeOutInEnglishOrder() {
        let variant = MovementCatalog.benchPress.variant([
            .equipment: "dumbbell",
            .angle: "incline",
        ])

        #expect(variant.name == "Incline Dumbbell Bench Press")
        #expect(variant.id == "bench-press|angle=incline|equipment=dumbbell")
    }

    @Test func wholeNamingReplacesTheStemButKeepsPrefixes() {
        let movement = MovementCatalog.pullUp

        #expect(movement.variant([.grip: "supinated"]).name == "Chin-Up")
        #expect(movement.variant([.grip: "supinated", .width: "close"]).name == "Close-Grip Chin-Up")
    }

    @Test func suffixesShareOneParenGroup() {
        let variant = MovementCatalog.latPulldown.variant([
            .grip: "supinated",
            .attachment: "straight-bar",
        ])

        #expect(variant.name == "Lat Pulldown (Underhand, Straight Bar)")
    }

    // MARK: - Structural impossibility

    @Test func benchPressCannotTakeAnAttachment() {
        // Not "rejected at runtime" — there is no axis to put a rope on.
        #expect(MovementCatalog.benchPress.axis(.attachment) == nil)

        let variant = MovementCatalog.benchPress.variant([.attachment: "rope"])
        #expect(variant.id == "bench-press")
        #expect(variant.choice(on: .attachment) == nil)
    }

    @Test func dumbbellBenchHasNoGripWidthToChoose() {
        let movement = MovementCatalog.benchPress
        let settled = movement.resolve([.equipment: "dumbbell", .width: "close"])

        // The illegal request falls back rather than sticking.
        #expect(settled[.width] == "standard")

        // And the configurator hides the row entirely: one option is no choice.
        let width = movement.axis(.width)!
        #expect(movement.isDecidable(width, given: settled) == false)
        #expect(movement.isDecidable(width, given: movement.resolve([.equipment: "barbell"])))
    }

    // MARK: - Gating and cascade

    @Test func vBarRequiresANeutralGrip() {
        let movement = MovementCatalog.latPulldown

        let neutral = movement.resolve([.grip: "neutral", .attachment: "v-bar"])
        #expect(neutral[.attachment] == "v-bar")

        // Switching the grip out from under it cascades: a V-bar can't be held
        // overhand, so the attachment falls back to the first legal option.
        let overhand = movement.resolve([.grip: "pronated", .attachment: "v-bar"])
        #expect(overhand[.attachment] == "lat-bar")
    }

    @Test func aCascadeCarriesDownstream() {
        let movement = MovementCatalog.latPulldown

        // Width hangs off the attachment, which hangs off the grip. Going
        // neutral drops the bar, which has to drop the width with it.
        let settled = movement.resolve([
            .grip: "neutral",
            .attachment: "lat-bar",   // illegal under neutral
            .width: "wide",           // legal only on a bar
        ])

        #expect(settled[.attachment] == "v-bar")
        #expect(settled[.width] == "standard")
    }

    @Test func anAxisWithEveryOptionGatedOutIsOmitted() {
        // A machine pulldown has no cable, so it has no attachment at all.
        let variant = MovementCatalog.latPulldown.variant([.equipment: "machine"])

        #expect(variant.choice(on: .attachment) == nil)
        #expect(variant.name == "Machine Lat Pulldown")
    }

    // MARK: - Loading

    @Test func anOptionCanOverrideHowTheLiftIsLoaded() {
        let movement = MovementCatalog.dips

        #expect(movement.defaultVariant.loading == .bodyweight)
        #expect(movement.variant([.equipment: "rings"]).loading == .bodyweight)
        // A dip machine is a stack you press, not your bodyweight.
        #expect(movement.variant([.equipment: "machine"]).loading == .external)
    }

    @Test func optionsContributeTheMusclesTheyRecruit() {
        let squat = MovementCatalog.squat
        #expect(squat.variant([.stance: "wide"]).secondary.contains(.adductors))
        #expect(!squat.variant([.stance: "narrow"]).secondary.contains(.adductors))

        let row = MovementCatalog.bentOverRow
        #expect(row.defaultVariant.secondary.contains(.lowerBack))
        #expect(!row.variant([.angle: "chest-supported"]).secondary.contains(.lowerBack))

        // Anatomical order, so two variants never list the same set differently.
        let wide = squat.variant([.stance: "wide"])
        #expect(wide.secondary == MuscleGroup.allCases.filter(wide.secondary.contains))
    }

    @Test func anOptionCanMakeASecondMuscleAFullTarget() {
        let close = MovementCatalog.benchPress.variant([.equipment: "barbell", .width: "close"])
        #expect(close.fullCredit == [.chest, .triceps])
        // Counted once, as a whole set — not again as a half.
        #expect(!close.secondary.contains(.triceps))

        let chinUp = MovementCatalog.pullUp.variant([.grip: "supinated"])
        #expect(chinUp.fullCredit == [.lats, .biceps])

        #expect(MovementCatalog.benchPress.defaultVariant.coPrimary.isEmpty)
    }

    /// Entries logged before `coPrimary` existed have no such key on disk.
    @Test func aVariantSavedBeforeFullCreditStillLoads() throws {
        let saved = try JSONEncoder().encode(MovementCatalog.benchPress.defaultVariant)
        var object = try JSONSerialization.jsonObject(with: saved) as! [String: Any]
        object.removeValue(forKey: "coPrimary")
        let old = try JSONSerialization.data(withJSONObject: object)

        let variant = try JSONDecoder().decode(Variant.self, from: old)
        #expect(variant.fullCredit == [.chest])
        #expect(variant.secondary == MovementCatalog.benchPress.defaultVariant.secondary)
    }

    // Whole-catalog invariants — gates pointing backwards, no illegal variant
    // being reachable, key uniqueness — live in `MovementCatalogTests`, which
    // runs them over all 56 movements rather than the five named here.
}
