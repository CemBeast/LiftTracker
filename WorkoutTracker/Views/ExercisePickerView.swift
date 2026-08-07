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
    /// Exercise ids already in the workout, shown with a check.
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
                    list
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { controls }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
        // Without this the sheet keeps its own system-material backing and the
        // grid stops at the sheet's edge.
        .presentationBackground(BP.Color.base)
    }

    // MARK: - Header, search, filter

    private var controls: some View {
        VStack(spacing: BP.Space.md) {
            BPHeader(title: "Add", subtitle: "\(matchCount) exercises") {
                Button { dismiss() } label: {
                    Text("[X]")
                        .font(BP.Font.readout)
                        .foregroundStyle(BP.Color.textSecondary)
                        .padding(.leading, BP.Space.sm)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: BP.Space.sm) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(BP.Color.textTertiary)

                TextField("Search", text: $searchText)
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(BP.Color.textTertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .bpWell(padding: BP.Space.sm)
            .padding(.horizontal, BP.Space.lg)

            scopeToggle
                .padding(.horizontal, BP.Space.lg)
        }
        .padding(.bottom, BP.Space.md)
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .top))
    }

    /// Two-state segmented control: this split's groups, or the whole library.
    private var scopeToggle: some View {
        HStack(spacing: 0) {
            segment(title: split.displayName, isActive: !showingAll) { showingAll = false }
            segment(title: "All", isActive: showingAll) { showingAll = true }
        }
        .overlay(
            RoundedRectangle(cornerRadius: BP.Radius.control)
                .strokeBorder(BP.Color.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
    }

    private func segment(title: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .bpLabel(isActive ? BP.Color.accent : BP.Color.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, BP.Space.sm)
                .background(isActive ? BP.Color.accent.opacity(0.12) : .clear)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    // MARK: - List

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: BP.Space.lg) {
                ForEach(sections, id: \.group) { section in
                    VStack(alignment: .leading, spacing: BP.Space.sm) {
                        Text(section.group.displayName)
                            .bpLabel()

                        // One panel per muscle group, rows divided by faint
                        // rules — reads as a table rather than loose cards.
                        VStack(spacing: 0) {
                            ForEach(Array(section.exercises.enumerated()), id: \.element.id) { index, exercise in
                                if index > 0 { BPRule(faint: true) }
                                row(for: exercise)
                            }
                        }
                        .bpPanel(padding: 0)
                    }
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
    }

    private func row(for exercise: Exercise) -> some View {
        let isAdded = alreadyAdded.contains(exercise.id)

        return Button {
            onSelect(exercise)
            dismiss()
        } label: {
            HStack(spacing: BP.Space.sm) {
                Text(exercise.name)
                    .font(BP.Font.body)
                    .foregroundStyle(isAdded ? BP.Color.textTertiary : BP.Color.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: BP.Space.sm)

                // weighted is the default assumption; only tag the others
                if exercise.category != .weighted {
                    Text(exercise.category.code)
                        .bpLabel(BP.Color.textTertiary)
                }

                if isAdded {
                    Text("✓")
                        .font(BP.Font.readout)
                        .foregroundStyle(BP.Color.accent)
                }
            }
            .padding(.horizontal, BP.Space.md)
            .padding(.vertical, BP.Space.sm + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)   // make the whole row tappable, not just the text
        }
        .buttonStyle(.plain)
    }

    /// Wrapped in a `ScrollView` for the same reason the list is: both branches
    /// have to anchor their content to the top, or the screen visibly jumps
    /// when a search stops matching.
    private var emptyState: some View {
        ScrollView {
            VStack(spacing: BP.Space.md) {
                Text("No Matches")
                    .font(BP.Font.title)
                    .textCase(.uppercase)
                    .foregroundStyle(BP.Color.textSecondary)

                Text(showingAll
                     ? "Nothing in the library matches \"\(searchText)\"."
                     : "Nothing in a \(split.displayName) muscle group matches.")
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textTertiary)
                    .multilineTextAlignment(.center)

                if !showingAll {
                    Button("Search All Exercises") { showingAll = true }
                        .buttonStyle(.bp)
                        .padding(.top, BP.Space.sm)
                }
            }
            .padding(BP.Space.xl)
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity)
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

    private var matchCount: Int {
        sections.reduce(0) { $0 + $1.exercises.count }
    }

    private func matchesSearch(_ exercise: Exercise) -> Bool {
        searchText.isEmpty || exercise.name.localizedCaseInsensitiveContains(searchText)
    }
}

#Preview {
    ExercisePickerView(split: .push) { _ in }
}
