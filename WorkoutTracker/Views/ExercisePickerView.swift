//
//  ExercisePickerView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// Sheet for adding an exercise to the active workout.
///
/// Defaults to the muscle groups the split suggests, with an escape hatch to
/// the full library — the split mapping is a shortcut, not a restriction.
struct ExercisePickerView: View {

    let split: Split
    /// Exercise ids already in the workout, shown with a checkmark.
    var alreadyAdded: Set<String> = []
    let onSelect: (Exercise) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var showingAll = false

    var body: some View {
        NavigationStack {
            Group {
                if sections.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(sections, id: \.group) { section in
                            Section(section.group.displayName) {
                                ForEach(section.exercises) { exercise in
                                    row(for: exercise)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Search exercises")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(showingAll ? "\(split.displayName) Only" : "Show All") {
                        showingAll.toggle()
                    }
                }
            }
        }
    }

    private func row(for exercise: Exercise) -> some View {
        Button {
            onSelect(exercise)
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name)
                    // weighted is the default assumption; only call out the others
                    if exercise.category != .weighted {
                        Text(exercise.category.displayName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if alreadyAdded.contains(exercise.id) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(.rect)   // make the whole row tappable, not just the text
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var emptyState: some View {
        if !showingAll {
            ContentUnavailableView {
                Label("No Matches", systemImage: "magnifyingglass")
            } description: {
                Text("Nothing in a \(split.displayName) muscle group matches.")
            } actions: {
                Button("Search All Exercises") { showingAll = true }
            }
        } else {
            ContentUnavailableView.search(text: searchText)
        }
    }

    // MARK: - Filtering

    private var visibleGroups: [MuscleGroup] {
        showingAll ? MuscleGroup.allCases : split.muscleGroups
    }

    /// Grouped in the order the split lists its muscles, with empty groups
    /// dropped so searching doesn't leave a page of bare headers.
    private var sections: [(group: MuscleGroup, exercises: [Exercise])] {
        visibleGroups.compactMap { group in
            let matches = ExerciseLibrary.all.filter {
                $0.muscleGroup == group && matchesSearch($0)
            }
            return matches.isEmpty ? nil : (group, matches)
        }
    }

    private func matchesSearch(_ exercise: Exercise) -> Bool {
        searchText.isEmpty || exercise.name.localizedCaseInsensitiveContains(searchText)
    }
}

#Preview {
    ExercisePickerView(split: .push) { _ in }
}
