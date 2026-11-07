//
//  Recovery.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 11/6/26.
//

import Foundation

extension MuscleGroup {

    /// Hours to fully recover from a hard day — 6+ sets, near failure, for
    /// someone who trains regularly. Lighter days finish sooner; see
    /// `Collection<Workout>.recovery(at:)`.
    ///
    /// Each number was reviewed one muscle at a time against the research
    /// (bench, squat and curl recovery studies in trained men; damage
    /// comparisons across muscles). About half have no direct study and lean on
    /// coaching practice — tune them freely, nothing else depends on the values.
    var recoveryHours: Double {
        switch self {
        case .hamstrings:    84
        case .quads:         72
        case .chest:         72
        case .biceps:        60
        case .lowerBack:     60
        case .glutes:        60
        case .triceps:       48
        case .lats:          48
        case .frontDeltoids: 48
        case .adductors:     48
        case .traps:         36
        case .sideDeltoids:  36
        case .rearDeltoids:  36
        case .abductors:     36
        case .calves:        30
        case .forearms:      24
        case .core:          24
        }
    }
}

/// Where one muscle is on its way back from training.
struct MuscleRecovery: Equatable {
    /// The colour band it has faded to so far.
    let load: MuscleLoad
    /// When it goes back to grey.
    let recoveredAt: Date
}

extension Collection<Workout> {

    /// Every muscle still recovering at `now`, and how far along it is.
    ///
    /// A training day starts at the colour its sets earned — the calendar's
    /// bands, so a muscle that's orange on the calendar starts orange here —
    /// and drops one band every third of the muscle's recovery time:
    ///
    ///     heavy   red ─⅓T─ orange ─⅓T─ yellow ─⅓T─ grey
    ///     light                        yellow ─⅓T─ grey
    ///
    /// So the muscle sets the clock and the sets set the starting point: six
    /// sets of wrist curls are red for 8 hours and gone in 24, six of squats
    /// stay coloured for three days.
    ///
    /// Sessions on the same calendar day pool their sets, matching the
    /// calendar, and the clock starts at the day's last session. When days
    /// overlap, the hotter colour shows and the later all-clear wins.
    func recovery(at now: Date, calendar: Calendar = .current) -> [MuscleGroup: MuscleRecovery] {
        let longest = MuscleGroup.allCases.map(\.recoveryHours).max() ?? 0
        let horizon = now.addingTimeInterval(-longest * 3600)
        let recent = filter { $0.date <= now && $0.date > horizon }
        let days = Dictionary(grouping: recent) { calendar.startOfDay(for: $0.date) }

        var result: [MuscleGroup: MuscleRecovery] = [:]
        for sessions in days.values {
            guard let clock = sessions.map(\.date).max() else { continue }
            let elapsed = now.timeIntervalSince(clock)

            for (muscle, sets) in sessions.flatMap(\.entries).setsByMuscle {
                guard let start = MuscleLoad(sets: sets) else { continue }
                let step = muscle.recoveryHours * 3600 / 3
                let faded = start.rawValue - Int(elapsed / step)
                guard let load = MuscleLoad(rawValue: faded) else { continue }

                let recoveredAt = clock.addingTimeInterval(step * Double(start.rawValue + 1))
                if let held = result[muscle] {
                    result[muscle] = MuscleRecovery(load: Swift.max(held.load, load),
                                                    recoveredAt: Swift.max(held.recoveredAt, recoveredAt))
                } else {
                    result[muscle] = MuscleRecovery(load: load, recoveredAt: recoveredAt)
                }
            }
        }
        return result
    }
}
