//
//  ExerciseHistoryLink.swift
//  WorkoutTracker
//

import SwiftUI

/// The `[↗]` in an `ExerciseHeader`'s trailing slot when reading back a past
/// session: jumps from "what I did that day" to "every time I've done this",
/// i.e. the same sessions screen By Exercise ends on.
///
/// Bracketed like the `[+]` it sits opposite — `[+]` opens the row in place,
/// `[↗]` leaves for the trend. Same font and colour so the two read as a pair.
struct ExerciseHistoryLink: View {

    /// The exact variant, not the movement: you tapped *this* bench press, so
    /// the variant picker in between would only ask what you already said.
    let variantID: String
    let title: String
    /// The workout the tap came from — opened on arrival so you can see where
    /// that day sits among the rest. Nil for the session in progress, which
    /// isn't in history yet.
    let workoutID: UUID?

    var body: some View {
        NavigationLink {
            ExerciseHistoryDestination(variantID: variantID,
                                       title: title,
                                       focus: workoutID)
        } label: {
            Text("[↗]")
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.accent)
                // Grow the hit area without growing the glyph.
                .padding(BP.Space.sm)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) history")
    }
}

/// Resolves the variant's sessions only once the link is followed.
///
/// `NavigationLink` builds its destination value for every row on every render,
/// so folding the whole history in that initializer would run once per
/// exercise on screen. Doing it in `body` here runs it once, on push.
///
/// Also the target of a long-press on an active workout's exercise header,
/// which passes no `focus`: today's session isn't in history yet, so there's
/// no day to land on and it opens the way By Exercise does.
struct ExerciseHistoryDestination: View {

    let variantID: String
    let title: String
    var focus: UUID? = nil

    @Environment(WorkoutViewModel.self) private var vm

    var body: some View {
        ExerciseSessionsView(title: title,
                             sessions: vm.workouts.loggedVariant(id: variantID)?.sessions ?? [],
                             focus: focus)
    }
}
