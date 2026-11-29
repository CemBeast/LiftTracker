//
//  ExerciseIndexView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/24/26.
//

import SwiftUI

/// Pushed from the "By Exercise" tile: every movement you've logged, grouped by
/// muscle the way the exercise picker groups the catalog.
///
/// The picker is the index of what you *could* do; this is the index of what
/// you *have* done. A row is a name and how long ago — nothing else, because
/// this screen's job is to get you to the lift you're thinking about, and set
/// counts on the way there are just noise to read past.
struct ExerciseIndexView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if sections.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "By Exercise", subtitle: subtitle, onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private var subtitle: String {
        guard !exercises.isEmpty else { return "Nothing logged yet" }
        let groups = sections.filter { $0.id != "cardio" }.count
        return "\(exercises.count) exercises · \(groups) muscle \(groups == 1 ? "group" : "groups")"
    }

    // MARK: - List

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: BP.Space.lg) {
                ForEach(sections, id: \.id) { section in
                    VStack(alignment: .leading, spacing: BP.Space.sm) {
                        Text(section.title).bpLabel()

                        ExerciseIndexPanel(items: section.exercises) { exercise in
                            NavigationLink {
                                LoggedExerciseDestination(exercise: exercise)
                            } label: {
                                ExerciseIndexRow(label: exercise.name,
                                                 date: exercise.lastPerformed)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
    }

    private var emptyState: some View {
        VStack(spacing: BP.Space.md) {
            Text("Nothing Logged")
                .font(BP.Font.title)
                .textCase(.uppercase)
                .foregroundStyle(BP.Color.textSecondary)
                .multilineTextAlignment(.center)

            Text("Exercises show up here once you've logged a set of one.")
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(BP.Space.xl)
        .frame(maxWidth: 420)
    }

    // MARK: - Data

    private var exercises: [LoggedExercise] {
        vm.workouts.loggedExercises
    }

    /// Grouped in the catalog's own muscle order, empty groups dropped — the
    /// same shape `ExercisePickerView.sections` builds, so the two screens
    /// always agree about where a lift lives — cardio included, in its own
    /// section after the muscles.
    private var sections: [(id: String, title: String, exercises: [LoggedExercise])] {
        let lifts = exercises.filter { $0.loading != .cardio }
        let byGroup = Dictionary(grouping: lifts, by: \.primary)
        let muscles = MuscleGroup.allCases.compactMap { group -> (id: String, title: String, exercises: [LoggedExercise])? in
            guard let matches = byGroup[group], !matches.isEmpty else { return nil }
            return (group.rawValue, group.displayName, matches)
        }
        let cardio = exercises.filter { $0.loading == .cardio }
        return cardio.isEmpty ? muscles : muscles + [("cardio", "Cardio", cardio)]
    }
}

/// Where tapping a logged movement goes. Shared by By Exercise and Total
/// Volume so a Bench Press row opens the same screen from either.
///
/// One variant means there's nothing to pick between, so that screen is
/// skipped and the sessions open directly — a list you have to tap through
/// with a single row on it is a door, not a screen.
struct LoggedExerciseDestination: View {

    let exercise: LoggedExercise

    var body: some View {
        if let only = exercise.soleVariant {
            ExerciseSessionsView(title: only.name, sessions: only.sessions)
        } else {
            ExerciseVariantsView(exercise: exercise)
        }
    }
}

#Preview {
    NavigationStack {
        ExerciseIndexView()
            .environment(WorkoutViewModel())
    }
}
