//
//  VolumeRankingTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

struct VolumeRankingTests {

    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func workout(_ entries: [(Movement, [SetKind])]) -> Workout {
        Workout(date: start,
                entries: entries.map { movement, kinds in
                    ExerciseEntry(exercise: movement.defaultVariant,
                                  sets: kinds.map { WorkoutSet(kind: $0) })
                },
                split: Split.builtIns[0])
    }

    private func names(_ ranks: [VolumeRank]) -> [String] { ranks.map(\.exercise.name) }

    @Test func setsRankEveryMovementWithShares() {
        let history = [workout([
            (MovementCatalog.pullUp, [.bodyweight(reps: 10)]),
            (MovementCatalog.benchPress, Array(repeating: .weighted(weight: 135, reps: 5), count: 3)),
        ])]

        let ranks = history.volumeRanking(by: .sets)
        #expect(names(ranks) == ["Bench Press", "Pull-Up"])
        #expect(ranks.map(\.value) == [3, 1])
        #expect(ranks.map(\.share) == [0.75, 0.25])
        #expect(ranks[0].barFraction == 1)
        #expect(abs(ranks[1].barFraction - 1.0 / 3) < 0.0001)
    }

    @Test func repsIncludeBodyweightAndAssistedButNotHolds() {
        let history = [workout([
            (MovementCatalog.pullUp, [.bodyweight(reps: 10), .bodyweight(reps: 6, added: -40)]),
            (MovementCatalog.plank, [.timed(seconds: 60)]),
        ])]

        let ranks = history.volumeRanking(by: .reps)
        #expect(names(ranks) == ["Pull-Up"])
        #expect(ranks.first?.value == 16)
    }

    @Test func lbExcludesBodyweightOnlyAndAssistedOnly() {
        let history = [workout([
            (MovementCatalog.benchPress, [.weighted(weight: 100, reps: 5)]),
            (MovementCatalog.pullUp, [.bodyweight(reps: 10, added: -40), .bodyweight(reps: 8)]),
        ])]

        let ranks = history.volumeRanking(by: .lb)
        #expect(names(ranks) == ["Bench Press"])
        #expect(ranks.first?.value == 500)
        #expect(ranks.first?.hasBeltWeight == false)
    }

    @Test func mixedPullUpsSplitAcrossTabs() {
        let history = [workout([
            (MovementCatalog.pullUp, [.bodyweight(reps: 8, added: 45), .bodyweight(reps: 10, added: -40)]),
        ])]

        let lb = history.volumeRanking(by: .lb)
        #expect(lb.first?.value == 360)
        #expect(lb.first?.hasBeltWeight == true)
        #expect(history.volumeRanking(by: .reps).first?.value == 18)
        #expect(history.volumeRanking(by: .sets).first?.value == 2)
    }

    @Test func timeIgnoresWeight() {
        let history = [workout([
            (MovementCatalog.plank, [.timed(seconds: 60, added: 25), .timed(seconds: 90)]),
            (MovementCatalog.benchPress, [.weighted(weight: 100, reps: 5)]),
        ])]

        let ranks = history.volumeRanking(by: .time)
        #expect(names(ranks) == ["Plank"])
        #expect(ranks.first?.value == 150)
    }

    @Test func tiesBreakByName() {
        let history = [workout([
            (MovementCatalog.pullUp, [.bodyweight(reps: 5), .bodyweight(reps: 5)]),
            (MovementCatalog.benchPress, [.weighted(weight: 100, reps: 5), .weighted(weight: 100, reps: 5)]),
        ])]

        #expect(names(history.volumeRanking(by: .sets)) == ["Bench Press", "Pull-Up"])
    }

    @Test func availableMetricsHideEmptyTabs() {
        let benchOnly = [workout([(MovementCatalog.benchPress, [.weighted(weight: 100, reps: 5)])])]
        #expect(benchOnly.availableVolumeMetrics == [.sets, .reps, .lb])
        #expect([Workout]().availableVolumeMetrics == [])
    }

    /// The screen folds history once and reads every tab from the result, so
    /// that single pass has to agree with ranking each tab on its own.
    @Test func oneFoldMatchesEachTabRankedAlone() {
        let history = [workout([
            (MovementCatalog.benchPress, [.weighted(weight: 100, reps: 5)]),
            (MovementCatalog.pullUp, [.bodyweight(reps: 8, added: 45), .bodyweight(reps: 10, added: -40)]),
            (MovementCatalog.plank, [.timed(seconds: 60)]),
        ])]

        let all = history.volumeRankings
        #expect(Set(all.keys) == Set(VolumeMetric.allCases))
        for metric in VolumeMetric.allCases {
            let alone = history.volumeRanking(by: metric)
            #expect(all[metric]?.map(\.id) == alone.map(\.id))
            #expect(all[metric]?.map(\.value) == alone.map(\.value))
        }
    }

    @Test func holdTimeFormatting() {
        #expect((270.0).holdTimeText == "4:30")
        #expect((3599.0).holdTimeText == "59:59")
        #expect((3600.0).holdTimeText == "1h 0m")
        #expect((4320.0).holdTimeText == "1h 12m")
    }

    @Test func totalTextReadsPerTab() {
        #expect(VolumeMetric.sets.totalText(1180) == "1,180 sets")
        #expect(VolumeMetric.reps.totalText(9420) == "9,420 reps")
        #expect(VolumeMetric.time.totalText(6120) == "1h 42m")
        // Spelled out, not `1.1M lb` — the header has room for the real number.
        #expect(VolumeMetric.lb.totalText(1_123_456.4) == "1,123,456 lb")
    }
}
