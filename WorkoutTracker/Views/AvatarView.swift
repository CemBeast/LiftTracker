//
//  AvatarView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/6/26.
//

import SwiftUI

/// The avatar tab — the lifter's anatomy chart, lit by recovery.
///
/// Each muscle starts at the colour its sets earned that day (the calendar's
/// bands) and steps back toward grey over its recovery time. See
/// `Collection<Workout>.recovery(at:)` for the rule.
///
/// The clock for a session starts when it was started — sets carry no
/// timestamps — so a muscle hit at the end of a long session reads an hour or
/// two further along than it is. Against 24–84 hour recovery times that's
/// within the noise of the numbers themselves.
struct AvatarView: View {

    @Environment(WorkoutViewModel.self) private var vm

    var body: some View {
        NavigationStack {
            // Colours change on a whole-hour scale; a minute is plenty to keep
            // an open tab honest without redrawing for nothing.
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let recovery = vm.trainedSessions.recovery(at: context.date)

                // Header as a VStack sibling rather than a safeAreaInset, so the
                // chart gets exactly the space left under it and scales to fill —
                // the same reason WorkoutHistoryView does it.
                VStack(spacing: 0) {
                    BPHeader(title: "Avatar", subtitle: "Recovery") {
                        BPStamp(text: context.date.bpStamp)
                    }

                    VStack(spacing: BP.Space.sm) {
                        MuscleMap(tint: recovery.mapValues(\.load.colour))

                        MuscleKey(items: MuscleLoad.allCases.reversed().map {
                            ($0.recoveryLabel, $0.colour)
                        })

                        Text(readout(recovery, now: context.date))
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.textSecondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(4)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.horizontal, BP.Space.lg)
                    .padding(.vertical, BP.Space.md)
                }
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// `Grey in · Hamstrings 61h · Quads 49h`, longest wait first — the
    /// numbers behind the colours, so nothing on the map needs a tap.
    private func readout(_ recovery: [MuscleGroup: MuscleRecovery], now: Date) -> String {
        guard !recovery.isEmpty else { return "All recovered" }
        let rows = recovery
            .map { (muscle: $0.key, hours: Int(($0.value.recoveredAt.timeIntervalSince(now) / 3600).rounded(.up))) }
            .sorted { $0.hours != $1.hours ? $0.hours > $1.hours
                                           : $0.muscle.displayName < $1.muscle.displayName }
            .map { "\($0.muscle.displayName) \($0.hours)h" }
        return "Grey in · " + rows.joined(separator: " · ")
    }
}

private extension MuscleLoad {

    /// The key's wording on the Avatar, where a colour means "how recently".
    var recoveryLabel: String {
        switch self {
        case .heavy:    "Just hit"
        case .moderate: "Recovering"
        case .light:    "Almost"
        }
    }
}

#Preview {
    AvatarView()
        .environment(WorkoutViewModel())
}
