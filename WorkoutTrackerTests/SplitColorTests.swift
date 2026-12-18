//
//  SplitColorTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Built-in splits wear the same fill on every phone; your own splits take the
/// fills after them. And Lower is gone — folded into Legs.
struct SplitColorTests {

    private func day(_ n: Int, _ split: Split) -> Workout {
        Workout(date: Date(timeIntervalSince1970: Double(n) * 86_400), split: split)
    }

    // MARK: - Fixed fills

    @Test func builtInsHaveTheirFillWithNoHistoryAtAll() {
        let palette = SplitPalette([])
        #expect(palette.fill(for: .push) == SplitFill(hue: BP.Color.trace(0), pattern: .solid))
        #expect(palette.fill(for: .legs) == SplitFill(hue: BP.Color.trace(2), pattern: .solid))
        #expect(palette.fill(for: .cardio) == SplitFill(hue: BP.Color.trace(4), pattern: .solid))
        #expect(palette.fill(for: .chestAndBack) == SplitFill(hue: BP.Color.trace(0), pattern: .hatch))
        #expect(palette.fill(for: .armAndShoulders) == SplitFill(hue: BP.Color.trace(1), pattern: .hatch))
        // Lime hatch: hue 3 (lime), second texture — index 8, not 7.
        #expect(palette.fill(for: .fullBody) == SplitFill(hue: BP.Color.trace(3), pattern: .hatch))
    }

    /// What you trained first no longer matters for a built-in.
    @Test func builtInFillsIgnoreTrainingOrder() {
        let legsFirst = SplitPalette([day(1, .legs), day(2, .push)])
        let pushFirst = SplitPalette([day(1, .push), day(2, .legs)])
        #expect(legsFirst.fill(for: .push) == pushFirst.fill(for: .push))
        #expect(legsFirst.fill(for: .legs) == pushFirst.fill(for: .legs))
    }

    @Test func everyBuiltInHasItsOwnFill() {
        let indices = Split.builtIns.map { SplitPalette.reserved[$0.id] } + [SplitPalette.reserved[Split.cardio.id]]
        #expect(!indices.contains(nil), "every built-in, Cardio included, is reserved")
        #expect(Set(indices).count == indices.count)
    }

    /// Splits run together in one program never share a hue.
    @Test func programsNeverShareAHue() {
        let programs: [[Split]] = [
            [.push, .pull, .legs, .cardio],
            [.upper, .legs, .cardio],
            [.upper, .push, .pull, .legs, .cardio],
            [.chestAndBack, .armAndShoulders, .legs, .cardio],
            // Full Body is run on its own; it shares lime with Upper by design.
            [.fullBody, .cardio],
        ]
        for program in programs {
            let hues = program.map { SplitPalette.reserved[$0.id]! % BP.Color.traces.count }
            #expect(Set(hues).count == program.count, "\(program.map(\.name))")
        }
    }

    // MARK: - Your own splits

    /// Your splits fill the free indices in first-logged order: 7 (the gap
    /// Full Body skips), then 9 onward.
    @Test func customSplitsTakeTheFreeIndicesByFirstLogged() {
        let arms = Split(name: "Arms", muscleGroups: [.biceps])
        let back = Split(name: "Back", muscleGroups: [.lats])
        let core = Split(name: "Core", muscleGroups: [.core])
        // Built-ins logged in between don't push your splits' ranks around.
        let ranks = SplitPalette.ranks([day(1, .push), day(2, back), day(3, .legs),
                                        day(4, arms), day(5, core)])

        #expect(ranks[back.id] == 7)
        #expect(ranks[arms.id] == 9)
        #expect(ranks[core.id] == 10)
        #expect(ranks[Split.push.id] == 0)
        #expect(Set(ranks.values).count == ranks.count, "no two splits share a fill")
    }

    // MARK: - Hidden built-ins

    /// Hidden means "missing from the list" — no flag to fall out of step.
    @Test func hiddenBuiltInsAreTheOnesMissingFromTheList() {
        let custom = Split(name: "Arms", muscleGroups: [.biceps])
        let hidden = [Split.push, .legs, custom].hiddenBuiltIns.map(\.id)
        #expect(hidden == ["upper", "pull", "chestAndBack", "armAndShoulders", "fullBody"])
        #expect(Split.builtIns.hiddenBuiltIns.isEmpty)
    }

    /// By id, so editing a built-in's muscles doesn't make it custom.
    @Test func builtInIsDecidedByID() {
        #expect(Split(id: "legs", name: "Legs", muscleGroups: [.quads]).isBuiltIn)
        #expect(!Split(name: "Legs", muscleGroups: Split.legs.muscleGroups).isBuiltIn)
        #expect(!Split.cardio.isBuiltIn, "Cardio is fixed, never on the grid to hide")
    }

    // MARK: - Lower → Legs

    @Test func lowerIsNoLongerABuiltIn() {
        #expect(!Split.builtIns.contains { $0.id == Split.lower.id })
        #expect(Split.builtIns.contains(.legs))
    }

    @Test func lowerTakesLegsPlaceInTheList() {
        #expect([Split.upper, .lower, .push].resolvingMerges.map(\.id) == ["upper", "legs", "push"])
    }

    @Test func lowerIsDroppedWhenLegsIsAlreadyThere() {
        let merged = [Split.lower, .push, .legs].resolvingMerges
        #expect(merged.map(\.id) == ["push", "legs"])
        #expect(merged.resolvingMerges == merged, "running it twice changes nothing")
    }

    /// A Lower session becomes a Legs one, keeping the muscles it was logged for.
    @Test func lowerSessionsBecomeLegsSessions() {
        let lowerDay = day(1, Split(id: "lower", name: "Lower", muscleGroups: [.quads, .calves]))
        let merged = lowerDay.withResolvedSplit
        #expect(merged.split.id == "legs")
        #expect(merged.split.name == "Legs")
        #expect(merged.split.muscleGroups == [.quads, .calves])

        let pushDay = day(2, .push)
        #expect(pushDay.withResolvedSplit == pushDay)
    }

    // MARK: - Locked names

    /// A built-in renamed before the lock gets its name back; its muscles and
    /// a custom split's name are left alone.
    @Test func builtInNamesAreLocked() {
        let renamed = Split(id: "push", name: "Chest Day", muscleGroups: [.chest])
        #expect(renamed.resolved == Split(id: "push", name: "Push", muscleGroups: [.chest]))

        let custom = Split(name: "Chest Day", muscleGroups: [.chest])
        #expect(custom.resolved == custom)

        #expect([renamed, .pull].resolvingMerges.map(\.name) == ["Push", "Pull"])
        #expect(day(1, renamed).withResolvedSplit.split.name == "Push")
    }

    /// Enum-era files stored the split as a bare string; "lower" still has to load.
    @Test func legacyLowerStillDecodes() throws {
        let json = #"{"id":"\#(UUID().uuidString)","date":0,"split":"lower"}"#
        let decoded = try JSONDecoder().decode(Workout.self, from: Data(json.utf8))
        #expect(decoded.split.name == "Lower")
        #expect(decoded.withResolvedSplit.split.id == "legs")
    }
}
