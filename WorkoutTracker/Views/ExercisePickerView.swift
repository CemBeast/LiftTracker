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
/// the full library — the split mapping is a shortcut, not a restriction —
/// and a third scope for just the lifts you made yourself.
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
    @State private var scope: Scope = .split
    @State private var configuring: Movement?
    @State private var creating = false

    enum Scope: Hashable { case split, all, custom }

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

    /// This split's groups, the whole library, or only your own lifts.
    private var scopeToggle: some View {
        BPSegmented(options: [(.split, split.name), (.all, "All"), (.custom, "Custom")],
                    selection: $scope)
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
                Text(emptyTitle)
                    .font(BP.Font.title)
                    .textCase(.uppercase)
                    .foregroundStyle(BP.Color.textSecondary)

                Text(emptyMessage)
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textTertiary)
                    .multilineTextAlignment(.center)

                if scope == .split {
                    Button("Search All Exercises") { scope = .all }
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

    /// Custom with nothing made yet isn't a failed search, so it says so.
    private var emptyTitle: String {
        scope == .custom && vm.customMovements.isEmpty ? "No Custom Exercises" : "No Matches"
    }

    private var emptyMessage: String {
        switch scope {
        case .split where split.muscleGroups.isEmpty:
            "No \(split.name.lowercased()) machine matches."
        case .split:
            "Nothing in a \(split.name) muscle group matches."
        case .all:
            "Nothing in the library matches \"\(searchText)\"."
        case .custom where vm.customMovements.isEmpty:
            "Lifts you create show up here."
        case .custom:
            "None of your exercises match \"\(searchText)\"."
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
        scope == .split ? split.muscleGroups : MuscleGroup.allCases
    }

    /// Custom ignores the split on purpose: you made these, so you want to
    /// see all of them, not only the ones that happen to fit today.
    private var visibleMovements: [Movement] {
        scope == .custom ? vm.library.filter(\.isCustom) : vm.library
    }

    /// Grouped in the order the split lists its muscles.
    private var sections: [CatalogSection] {
        CatalogSearch.sections(of: visibleMovements, in: visibleGroups, matching: searchText)
    }

    private var matchCount: Int {
        sections.reduce(0) { $0 + $1.matches.count }
    }
}

#Preview {
    ExercisePickerView(split: .push) { _ in }
        .environment(WorkoutViewModel())
}
