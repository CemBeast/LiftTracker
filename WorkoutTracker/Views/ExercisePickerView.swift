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
        ScrollView {
            LazyVStack(alignment: .leading, spacing: BP.Space.lg) {
                ForEach(sections, id: \.group) { section in
                    VStack(alignment: .leading, spacing: BP.Space.sm) {
                        Text(section.group.displayName)
                            .bpLabel()

                        // One panel per muscle group, rows divided by faint
                        // rules — reads as a table rather than loose cards.
                        VStack(spacing: 0) {
                            ForEach(Array(section.matches.enumerated()), id: \.element.movement.id) { index, match in
                                if index > 0 { BPRule(faint: true) }
                                row(for: match)
                            }
                        }
                        .bpPanel(padding: 0)
                    }
                }

                newExerciseButton
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
    }

    private func row(for match: Match) -> some View {
        let movement = match.movement
        let isAdded = addedMovements.contains(movement.id)
        let variants = movement.axes.isEmpty ? 0 : movement.variantCount

        return Button {
            // Nothing to decide means nothing to ask — skip straight to logging.
            if variants > 1 {
                configuring = movement
            } else {
                add(movement.defaultVariant)
            }
        } label: {
            HStack(spacing: BP.Space.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(movement.name)
                        .font(BP.Font.body)
                        .foregroundStyle(isAdded ? BP.Color.textTertiary : BP.Color.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)

                    // Says why a row you didn't search for is showing: type
                    // "chin" and Pull-Up appears, labelled with what matched.
                    if let via = match.matchedVariantName {
                        Text(via)
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.accent.opacity(0.8))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }

                Spacer(minLength: BP.Space.sm)

                // weighted is the default assumption; only tag the others
                if movement.loading != .external {
                    Text(movement.loading.code)
                        .bpLabel(BP.Color.textTertiary)
                }

                if isAdded {
                    Text("✓")
                        .font(BP.Font.readout)
                        .foregroundStyle(BP.Color.accent)
                }

                // A count, not a chevron: it tells you how much is behind the
                // row as well as that there's somewhere to go.
                if variants > 1 {
                    Text("\(variants) ›")
                        .font(BP.Font.micro)
                        .foregroundStyle(BP.Color.textTertiary)
                        .lineLimit(1)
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

    /// A movement that matched, and — when the query hit one of its variants
    /// rather than its own name — what that variant is called.
    struct Match {
        let movement: Movement
        var matchedVariantName: String?
    }

    private var visibleGroups: [MuscleGroup] {
        showingAll ? MuscleGroup.allCases : split.muscleGroups
    }

    /// Grouped in the order the split lists its muscles, with empty groups
    /// dropped so searching doesn't leave a page of bare headers.
    private var sections: [(group: MuscleGroup, matches: [Match])] {
        visibleGroups.compactMap { group in
            let matches = vm.library
                .filter { $0.primary == group }
                .compactMap { match($0, query: searchText) }
            return matches.isEmpty ? nil : (group, matches)
        }
    }

    private var matchCount: Int {
        sections.reduce(0) { $0 + $1.matches.count }
    }

    /// Matches the movement's own name first, then the names its options
    /// produce — otherwise a Chin-Up, a Pec Deck, a Hack Squat or a Rack Pull
    /// would be unfindable, since none of those words appear in the row you'd
    /// have to already know to tap.
    func match(_ movement: Movement, query: String) -> Match? {
        guard !query.isEmpty else { return Match(movement: movement) }

        if movement.name.localizedCaseInsensitiveContains(query) {
            return Match(movement: movement)
        }

        for axis in movement.axes {
            for choice in axis.choices {
                let hit = choice.naming?.text.localizedCaseInsensitiveContains(query) ?? false
                    || choice.label.localizedCaseInsensitiveContains(query)
                guard hit else { continue }

                // Resolve it so the label we show is a name you could actually
                // log, not the raw option text.
                let variant = movement.variant([axis.kind: choice.id])
                return Match(movement: movement, matchedVariantName: variant.name)
            }
        }

        return nil
    }
}

extension Movement {

    /// How many distinct variants this movement can produce. Shown on the row
    /// so you know whether tapping opens a decision or just adds the lift.
    var variantCount: Int {
        var keys: Set<String> = []
        var stack: [[AxisKind: String]] = [[:]]

        for axis in axes {
            stack = stack.flatMap { partial in
                axis.choices.map { partial.merging([axis.kind: $0.id]) { _, new in new } }
            }
        }

        for request in stack { keys.insert(variant(request).id) }
        return keys.count
    }
}

#Preview {
    ExercisePickerView(split: .push) { _ in }
        .environment(WorkoutViewModel())
}
