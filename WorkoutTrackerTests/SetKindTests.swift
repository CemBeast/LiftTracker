//
//  SetKindTests.swift
//  WorkoutTrackerTests
//
//  Created by Cem Beyenal on 8/22/26.
//

import Foundation
import Testing
@testable import WorkoutTracker

/// `added` is signed and optional-on-disk, which are the two things most likely
/// to go wrong quietly: a lost belt weight reads as a lighter set, and a decode
/// failure would take a whole history file down with it.
struct SetKindTests {

    private func roundTrip(_ kind: SetKind) throws -> SetKind {
        let data = try JSONEncoder().encode(kind)
        return try JSONDecoder().decode(SetKind.self, from: data)
    }

    private func decode(_ json: String) throws -> SetKind {
        try JSONDecoder().decode(SetKind.self, from: Data(json.utf8))
    }

    // MARK: - Persistence

    @Test func everyKindSurvivesARoundTrip() throws {
        let kinds: [SetKind] = [
            .weighted(weight: 137.5, reps: 8),
            .bodyweight(reps: 12),
            .bodyweight(reps: 8, added: 45),
            .bodyweight(reps: 10, added: -60),
            .timed(seconds: 90),
            .timed(seconds: 45, added: 25),
        ]

        for kind in kinds {
            #expect(try roundTrip(kind).summary == kind.summary)
        }
    }

    /// The shape the compiler used to synthesize, as it sits in `workouts.json`
    /// right now — no `added` key anywhere.
    @Test func historyWrittenBeforeAddedWeightStillLoads() throws {
        let legacy = try decode(#"{"bodyweight":{"reps":12}}"#)
        #expect(legacy.added == 0)
        #expect(legacy.summary == "12 reps")

        let legacyTimed = try decode(#"{"timed":{"seconds":90}}"#)
        #expect(legacyTimed.added == 0)

        let legacyWeighted = try decode(#"{"weighted":{"weight":135,"reps":5}}"#)
        #expect(legacyWeighted.summary == "135 lb × 5 reps")
    }

    /// Encoding has to stay in the old shape too, or a file written by this
    /// build wouldn't open in one that predates it.
    @Test func encodedShapeIsUnchanged() throws {
        let data = try JSONEncoder().encode(SetKind.weighted(weight: 135, reps: 5))
        let json = try #require(String(data: data, encoding: .utf8))

        #expect(json.contains("\"weighted\""))
        #expect(json.contains("\"weight\""))
        #expect(json.contains("\"reps\""))
    }

    @Test func nonsenseFailsLoudlyRatherThanSilently() {
        #expect(throws: (any Error).self) { try decode(#"{"lightweight-baby":{"reps":8}}"#) }
    }

    // MARK: - Sign toggle

    @Test func theSignToggleRecombinesMagnitudeAndSign() {
        #expect(SetKind.signedAdded(45, negative: false) == 45)
        #expect(SetKind.signedAdded(45, negative: true) == -45)
        // The field only ever hands over a magnitude, but a value read back out
        // of a set carries its old sign — flipping must not cancel it out.
        #expect(SetKind.signedAdded(-45, negative: true) == -45)
        #expect(SetKind.signedAdded(-45, negative: false) == 45)
    }

    @Test func zeroIsNeverStoredSigned() {
        #expect(SetKind.signedAdded(0, negative: true).sign == .plus)
    }

    // MARK: - Summary

    @Test func addedWeightReadsAsSigned() {
        #expect(WorkoutSet(kind: .bodyweight(reps: 8, added: 45)).summary == "+45 lb × 8 reps")
        #expect(WorkoutSet(kind: .bodyweight(reps: 10, added: -60)).summary == "−60 lb × 10 reps")
        #expect(WorkoutSet(kind: .bodyweight(reps: 12)).summary == "12 reps")
        #expect(WorkoutSet(kind: .bodyweight(reps: 1, added: 45)).summary == "+45 lb × 1 rep")
    }

    @Test func timedSetsCarryTheirLoadToo() {
        #expect(WorkoutSet(kind: .timed(seconds: 90)).summary == "1:30")
        #expect(WorkoutSet(kind: .timed(seconds: 90, added: 25)).summary == "+25 lb · 1:30")
    }

    @Test func fractionalPlatesKeepTheirDecimal() {
        #expect(WorkoutSet(kind: .bodyweight(reps: 5, added: 2.5)).summary == "+2.5 lb × 5 reps")
        #expect(WorkoutSet(kind: .weighted(weight: 137.5, reps: 3)).summary == "137.5 lb × 3 reps")
    }

    // MARK: - Volume

    private func entry(_ kinds: [SetKind]) -> ExerciseEntry {
        ExerciseEntry(exercise: MovementCatalog.benchPress.defaultVariant,
                      sets: kinds.map { WorkoutSet(kind: $0) })
    }

    @Test func bodyweightVolumeCountsOnlyWhatYouAdded() {
        #expect([entry([.bodyweight(reps: 8, added: 45)])].volume == 360)
        #expect([entry([.bodyweight(reps: 10)])].volume == 0)
    }

    @Test func assistanceCountsAsZeroPounds() {
        // Assisted sets are bodyweight work: they count as sets and reps, never as lb.
        #expect([entry([.bodyweight(reps: 10, added: -60)])].volume == 0)
        #expect([entry([.bodyweight(reps: 10, added: -60),
                        .bodyweight(reps: 8, added: 45)])].volume == 360)
    }

    @Test func timedSetsStillContributeNothing() {
        // No reps to multiply by, loaded or not.
        #expect([entry([.timed(seconds: 60, added: 25)])].volume == 0)
    }

    @Test func mixedEntriesSumAcrossKinds() {
        let entries = [
            entry([.weighted(weight: 135, reps: 5), .weighted(weight: 155, reps: 3)]),
            entry([.bodyweight(reps: 8, added: 45), .bodyweight(reps: 8)]),
            entry([.timed(seconds: 60, added: 25)]),
        ]

        #expect(entries.volume == 675 + 465 + 360)
        #expect(entries.setCount == 5)
    }

    // MARK: - Editing

    @Test func addedWeightOnlyAttachesWhereItMakesSense() {
        #expect(SetKind.bodyweight(reps: 8).takesAddedWeight)
        #expect(SetKind.timed(seconds: 60).takesAddedWeight)
        // A barbell set's weight already *is* the load, so there's no belt row.
        #expect(SetKind.weighted(weight: 135, reps: 5).takesAddedWeight == false)

        #expect(SetKind.bodyweight(reps: 8).settingAdded(45).added == 45)
        #expect(SetKind.timed(seconds: 60).settingAdded(-20).added == -20)
        #expect(SetKind.weighted(weight: 135, reps: 5).settingAdded(45).added == 0)
    }

    /// Setting the load mustn't disturb the reps or the clock.
    @Test func settingAddedLeavesTheRestAlone() {
        #expect(SetKind.bodyweight(reps: 8, added: 10).settingAdded(45).summary
                == WorkoutSet(kind: .bodyweight(reps: 8, added: 45)).summary)
        #expect(SetKind.timed(seconds: 90, added: 10).settingAdded(0).summary == "1:30")
    }
}

private extension SetKind {
    var summary: String { WorkoutSet(kind: self).summary }
}
