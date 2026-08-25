//
//  ExerciseVariantsView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/24/26.
//

import SwiftUI

/// The middle step of the By Exercise drill-down: which bench press did you
/// mean?
///
/// Only ever reached for a movement you've trained more than one way, and it
/// lists only the ways you actually have — this is history, not the catalog, so
/// the 47 variants of a lat pulldown you've never done aren't here.
struct ExerciseVariantsView: View {

    let exercise: LoggedExercise

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BP.Space.lg) {
                ExerciseIndexPanel(items: exercise.variants) { variant in
                    NavigationLink {
                        ExerciseSessionsView(title: variant.name, sessions: variant.sessions)
                    } label: {
                        ExerciseIndexRow(label: variant.name, date: variant.lastPerformed)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: exercise.name,
                     subtitle: "\(exercise.variants.count) variants · \(exercise.primary.displayName)",
                     onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }
}
