//
//  ExerciseSessionsView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/24/26.
//

import SwiftUI

/// The bottom of the By Exercise drill-down: every time you've trained one
/// exact variant, newest first, each folding open to what you actually did.
///
/// Built from the same `ExerciseHeader` + `SetReadout` pair as the active
/// workout and the workout detail, because it's the same thing again — a
/// heading with its sets under it. Only the heading differs: there it names the
/// exercise, here the exercise is the screen and the heading names the day.
///
/// Takes a title and sessions rather than a `LoggedExercise`, so it doesn't
/// care whether it was pushed from the index directly or by way of the variant
/// list.
struct ExerciseSessionsView: View {

    let title: String
    let sessions: [LoggedSession]

    @Environment(\.dismiss) private var dismiss

    /// Starts fully collapsed, matching `WorkoutDetailView`: the list of dates
    /// is the thing you scan first, then you open the one you're curious about.
    /// The exception: arriving via `[↗]` from a past workout opens that
    /// workout's session, so you land on the day you came from.
    @State private var expanded: Set<UUID>

    init(title: String, sessions: [LoggedSession], focus: UUID? = nil) {
        self.title = title
        self.sessions = sessions
        _expanded = State(initialValue: focus.map { [$0] } ?? [])
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: BP.Space.md) {
                if let progress = LiftProgress(sessions: sessions) {
                    LiftProgressChart(progress: progress)
                }

                ForEach(sessions) { session in
                    panel(for: session)
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: title, subtitle: subtitle, onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private var subtitle: String {
        var parts = ["\(sessions.count) \(sessions.count == 1 ? "session" : "sessions")"]
        parts.append("\(sessions.flatMap(\.sets).count) sets")
        return parts.joined(separator: " · ")
    }

    private func panel(for session: LoggedSession) -> some View {
        let isExpanded = expanded.contains(session.id)

        return VStack(alignment: .leading, spacing: BP.Space.sm) {
            ExerciseHeader(
                name: session.date.bpStamp,
                detail: session.sets.summaryLine,
                isExpanded: isExpanded,
                toggle: {
                    withAnimation(.snappy(duration: 0.2)) {
                        if isExpanded {
                            expanded.remove(session.id)
                        } else {
                            expanded.insert(session.id)
                        }
                    }
                }
            ) {
                // How long ago sits where the workout detail puts its delete
                // button. It's what the previous screen showed for this row, so
                // it has to survive the tap that got you here.
                Text(session.date.bpDaysAgo)
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent.opacity(0.8))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            if isExpanded {
                BPRule(faint: true)

                ForEach(Array(session.sets.enumerated()), id: \.element.id) { index, set in
                    SetReadout(number: index + 1, set: set)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
        .bpCornerMarks(isExpanded ? BP.Color.accent : BP.Color.accent.opacity(0.4))
    }
}
