//
//  ExercisePickerView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// Sheet for adding an exercise to the active workout.
///
/// Browses *movements*, not variants — 63 rows rather than 588, because
/// scrolling past "Wide-Grip Decline Smith Machine Bench Press" to find the
/// plain one is nobody's idea of a picker. Tapping a movement with knobs on it
/// pushes the configurator; one without any is added on the spot.
///
/// Defaults to the muscle groups the split suggests, with an escape hatch to
/// the full library — the split mapping is a shortcut, not a restriction.
///
/// When the lift you want isn't here, `+ New Exercise` makes it and logs it in
/// one go, starting from whatever you'd typed into search.
struct ExercisePickerView: View {

    let split: Split
    /// Movement ids already in the workout, shown with a check.
    var addedMovements: Set<String> = []
    /// Exact variant ids already in the workout, for the configurator's button.
    var addedVariants: Set<String> = []
    let onSelect: (Variant) -> Void

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var showingAll = false
    @State private var configuring: Movement?
    @State private var creating = false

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
            .navigationDestination(item: $configuring) { movement in
                VariantConfiguratorView(movement: movement, alreadyAdded: addedVariants) { variant in
                    add(variant)
                }
            }
            .sheet(isPresented: $creating) {
                ExerciseEditorView(initialName: searchText) { name, primary, secondary, loading in
                    guard let movement = vm.addCustomMovement(
                        name: name, primary: primary, secondary: secondary, loading: loading)
                    else { return }
                    add(movement.defaultVariant)
                }
            }
        }
        // Without this the sheet keeps its own system-material backing and the
        // grid stops at the sheet's edge.
        .presentationBackground(BP.Color.base)
    }

    private func add(_ variant: Variant) {
        onSelect(variant)
        dismiss()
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

            BPSearchField(text: $searchText)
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
            segment(title: split.name, isActive: !showingAll) { showingAll = false }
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
        ExerciseCatalogList(
            sections: sections,
            isAdded: { addedMovements.contains($0.id) },
            onTap: { movement in
                // Nothing to decide means nothing to ask — skip straight to logging.
                if !movement.axes.isEmpty && movement.variantCount > 1 {
                    configuring = movement
                } else {
                    add(movement.defaultVariant)
                }
            },
            footer: { newExerciseButton })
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
                     : "Nothing in a \(split.name) muscle group matches.")
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textTertiary)
                    .multilineTextAlignment(.center)

                if !showingAll {
                    Button("Search All Exercises") { showingAll = true }
                        .buttonStyle(.bp)
                        .padding(.top, BP.Space.sm)
                }

                newExerciseButton
            }
            .padding(BP.Space.xl)
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity)
        }
    }

    /// At the foot of the list rather than in the header: you only reach for
    /// it after scrolling or searching and not finding the lift.
    private var newExerciseButton: some View {
        Button("+ New Exercise") { creating = true }
            .buttonStyle(.bp)
    }

    // MARK: - Filtering

    private var visibleGroups: [MuscleGroup] {
        showingAll ? MuscleGroup.allCases : split.muscleGroups
    }

    /// Grouped in the order the split lists its muscles.
    private var sections: [CatalogSection] {
        CatalogSearch.sections(of: vm.library, in: visibleGroups, matching: searchText)
    }

    private var matchCount: Int {
        sections.reduce(0) { $0 + $1.matches.count }
    }
}

#Preview {
    ExercisePickerView(split: .push) { _ in }
        .environment(WorkoutViewModel())
}
