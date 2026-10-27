//
//  ExerciseLibraryView.swift
//  WorkoutTracker
//

import SwiftUI

/// Every exercise the app knows — built-in and yours — pushed from the Start
/// screen's `EXERCISES` button.
///
/// The picker's twin: same `ExerciseCatalogList`, same search, but a tap opens
/// the lift's detail page instead of logging it, and there's no split filter,
/// because you're managing the library rather than training a split. This is
/// also where custom lifts are created, edited and deleted.
struct ExerciseLibraryView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var customOnly = false
    @State private var creating = false
    /// An id rather than a `Movement`, so the detail page re-reads the lift
    /// from the view model and shows an edit the moment it's saved.
    @State private var viewing: String?

    var body: some View {
        Group {
            if sections.isEmpty {
                emptyState
            } else {
                ExerciseCatalogList(sections: sections,
                                    everyRowNavigates: true,
                                    onTap: { viewing = $0.id },
                                    footer: { newExerciseButton })
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { controls }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $viewing) { id in
            ExerciseDetailView(movementID: id)
        }
        .sheet(isPresented: $creating) {
            ExerciseEditorView(initialName: searchText) { name, primary, secondary, loading in
                vm.addCustomMovement(name: name, primary: primary,
                                     secondary: secondary, loading: loading)
            }
        }
    }

    // MARK: - Header

    private var controls: some View {
        VStack(spacing: BP.Space.md) {
            BPHeader(title: "Exercises", subtitle: subtitle, onBack: { dismiss() })

            BPSearchField(text: $searchText)
                .padding(.horizontal, BP.Space.lg)

            // Same control as the picker's scope, minus the split.
            BPSegmented(options: [(false, "All"), (true, "Custom")], selection: $customOnly)
                .padding(.horizontal, BP.Space.lg)
        }
        .padding(.bottom, BP.Space.md)
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .top))
    }

    private var subtitle: String {
        let shown = sections.reduce(0) { $0 + $1.matches.count }
        let custom = vm.customMovements.count
        return "\(shown) exercises" + (custom == 0 ? "" : " · \(custom) custom")
    }

    // MARK: - List

    private var sections: [CatalogSection] {
        CatalogSearch.sections(of: customOnly ? vm.library.filter(\.isCustom) : vm.library,
                               in: MuscleGroup.allCases, matching: searchText)
    }

    private var newExerciseButton: some View {
        Button("+ New Exercise") { creating = true }
            .buttonStyle(.bp)
    }

    /// Custom with nothing made yet isn't a failed search, so it says so.
    private var nothingMade: Bool {
        customOnly && vm.customMovements.isEmpty
    }

    /// Same top-anchored `ScrollView` as the picker's, so the screen doesn't
    /// jump when a search stops matching.
    private var emptyState: some View {
        ScrollView {
            VStack(spacing: BP.Space.md) {
                Text(nothingMade ? "No Custom Exercises" : "No Matches")
                    .font(BP.Font.title)
                    .textCase(.uppercase)
                    .foregroundStyle(BP.Color.textSecondary)

                Text(nothingMade
                     ? "Lifts you create show up here."
                     : customOnly
                     ? "None of your exercises match \"\(searchText)\"."
                     : "Nothing in the library matches \"\(searchText)\".")
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textTertiary)
                    .multilineTextAlignment(.center)

                newExerciseButton
                    .padding(.top, BP.Space.sm)
            }
            .padding(BP.Space.xl)
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity)
        }
    }
}

#Preview {
    NavigationStack {
        ExerciseLibraryView()
    }
    .environment(WorkoutViewModel())
}
