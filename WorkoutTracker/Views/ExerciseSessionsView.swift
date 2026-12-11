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

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    /// Starts fully collapsed, matching `WorkoutDetailView`: the list of dates
    /// is the thing you scan first, then you open the one you're curious about.
    /// The exception: arriving via `[↗]` from a past workout opens that
    /// workout's session, so you land on the day you came from.
    @State private var expanded: Set<UUID>
    /// The session whose chart point is lit. Set by tapping a point, or by
    /// arriving via `[↗]`; never by opening a row yourself — with several rows
    /// open there'd be no saying which one the point meant. Goes dark when
    /// that row closes or another opens (see `toggle`), or when you leave.
    @State private var selected: UUID?

    init(title: String, sessions: [LoggedSession], focus: UUID? = nil) {
        self.title = title
        self.sessions = sessions
        _expanded = State(initialValue: focus.map { [$0] } ?? [])
        _selected = State(initialValue: focus)
    }

    var body: some View {
        ScrollViewReader { scroller in
            ScrollView {
                LazyVStack(spacing: BP.Space.md) {
                    if let records = RepRecords(sessions: sessions) {
                        NavigationLink {
                            RepRecordsView(title: title, sessions: sessions,
                                           diets: vm.goals.dietTimeline)
                        } label: {
                            Text(records.title.uppercased())
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bp)
                    }

                    if let modes = LiftProgress.Modes(sessions: sessions) {
                        LiftProgressChart(modes: modes, selected: selected,
                                          diets: vm.goals.dietTimeline) { id in
                            select(id, scroller: scroller)
                        }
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

    /// A tapped point: that session open, every other closed, and the list
    /// moved just far enough to show it — no anchor, so a row already in view
    /// doesn't make the chart jump away.
    private func select(_ id: UUID, scroller: ScrollViewProxy) {
        withAnimation(.snappy(duration: 0.25)) {
            selected = id
            expanded = [id]
            scroller.scrollTo(id)
        }
    }

    /// Opening or closing a row by hand. Closing the lit one, or opening any
    /// other, puts the point out — the list no longer matches it.
    private func toggle(_ id: UUID) {
        withAnimation(.snappy(duration: 0.2)) {
            if expanded.contains(id) {
                expanded.remove(id)
                if id == selected { selected = nil }
            } else {
                expanded.insert(id)
                if id != selected { selected = nil }
            }
        }
    }

    private func panel(for session: LoggedSession) -> some View {
        let isExpanded = expanded.contains(session.id)

        return VStack(alignment: .leading, spacing: BP.Space.sm) {
            ExerciseHeader(
                name: session.date.bpStamp,
                detail: session.sets.summaryLine,
                isExpanded: isExpanded,
                toggle: { toggle(session.id) },
                isDeload: session.isDeload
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
