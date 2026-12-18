//
//  StartWorkoutView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// Shown in the Workout tab when no session is in progress.
/// Tapping a split starts the workout immediately — no confirm step.
///
/// `[EDIT]` in the header puts the grid into a single edit mode, the way the
/// home screen does: one toggle, and inside it delete (the `[X]` in each card's
/// trailing corner — `[-]` on a built-in, which hides instead), edit (tapping
/// the card) and reorder (dragging it) are all live at once. Splitting those into separate top-level buttons would be three
/// modes to be lost between instead of one.
///
/// Two tabs share the screen: SPLITS (the grid, plus Cardio) and TEMPLATES
/// (split days with their lifts written down — `TemplateList`). Edit mode and
/// the add button follow whichever tab is showing.
struct StartWorkoutView: View {

    /// Persisted by raw value, so the screen reopens on the tab you use.
    enum Tab: String { case splits, templates }

    @Environment(WorkoutViewModel.self) private var vm
    /// Re-tapping the Workout tab — see `EnvironmentValues.tabReselects`.
    @Environment(\.tabReselects) private var popToRoot

    /// One optional drives both sheets — `nil` closes, `.new` composes, and
    /// `.existing` edits. Two independent booleans could both be true at once,
    /// which `.sheet` resolves by silently dropping one.
    @State private var editorTarget: EditorTarget?
    @State private var pendingDeletion: Split?
    @State private var isEditing = false
    @State private var showingLibrary = false

    @AppStorage("start-tab") private var tab: Tab = .splits
    @State private var templateTarget: TemplateTarget?
    @State private var pendingTemplateDeletion: WorkoutTemplate?

    /// Same one-optional-two-sheets reasoning as `EditorTarget`.
    private enum TemplateTarget: Identifiable {
        case new
        case existing(WorkoutTemplate)

        var id: String {
            switch self {
            case .new: "new"
            case .existing(let template): template.id.uuidString
            }
        }
    }

    @State private var reorder = BPReorder()

    private enum EditorTarget: Identifiable {
        case new
        case existing(Split)

        var id: String {
            switch self {
            case .new: "new"
            case .existing(let split): split.id
            }
        }
    }

    /// Two explicit columns rather than `.adaptive(minimum: 150)`. Adaptive
    /// landed on two everywhere from an SE to a Pro Max anyway, but it decided
    /// that at layout time — pinning it makes the column count a constant the
    /// reorder code can rely on instead of something to measure back out.
    private let columns = [GridItem(.flexible(), spacing: BP.Space.md),
                           GridItem(.flexible(), spacing: BP.Space.md)]

    var body: some View {
        NavigationStack {
            ScrollView {
                switch tab {
                case .splits:
                    if vm.splits.isEmpty {
                        emptyState
                    } else {
                        grid
                    }

                    cardioCard

                case .templates:
                    TemplateList(isEditing: isEditing,
                                 onOpen: { templateTarget = .existing($0) },
                                 onDelete: { pendingTemplateDeletion = $0 })
                }
            }
            // Locks hand scrolling while a card is held, and scrolls for you
            // when it's held near the top or bottom edge.
            .bpReorderScroll(reorder)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
            // Nothing left to edit — drop the mode rather than leave the user
            // staring at a `[DONE]` over an empty screen.
            .onChange(of: currentListIsEmpty) { _, empty in
                if empty { isEditing = false }
            }
            // Edit mode belongs to the tab it was switched on in.
            .onChange(of: tab) { isEditing = false }
            .sheet(item: $templateTarget) { target in
                switch target {
                case .new:                   TemplateEditorView()
                case .existing(let template): TemplateEditorView(locked: template)
                }
            }
            .bpConfirm(
                "Delete \(pendingTemplateDeletion?.name ?? "this template")?",
                message: "Sessions you've already logged from it are kept.",
                confirm: "Delete",
                cancel: "Keep",
                isPresented: .init(get: { pendingTemplateDeletion != nil },
                                   set: { if !$0 { pendingTemplateDeletion = nil } })
            ) { [target = pendingTemplateDeletion] in
                guard let target else { return }
                withAnimation(.snappy(duration: 0.2)) { vm.deleteTemplate(target.id) }
            }
            .sheet(item: $editorTarget) { target in
                switch target {
                case .new:
                    SplitEditorView { name, groups in
                        vm.addSplit(name: name, muscleGroups: groups)
                    }
                case .existing(let split):
                    SplitEditorView(editing: split) { name, groups in
                        vm.updateSplit(split.id, name: name, muscleGroups: groups)
                    }
                }
            }
            .navigationDestination(isPresented: $showingLibrary) {
                ExerciseLibraryView()
            }
            // Re-tapping Workout: first tap backs out of the library (its
            // detail page goes with it), the next one scrolls to the top.
            .onChange(of: popToRoot) {
                if showingLibrary {
                    showingLibrary = false
                } else {
                    reorder.scrollToTop()
                }
            }
            .bpConfirm(
                "Delete \(pendingDeletion?.name ?? "this split")?",
                message: "Workouts you've already logged with it are kept.",
                confirm: "Delete",
                cancel: "Keep",
                isPresented: .init(get: { pendingDeletion != nil },
                                   set: { if !$0 { pendingDeletion = nil } })
            ) { [target = pendingDeletion] in
                // Captured, not read: the action runs after the dialog dismisses,
                // and dismissing is what clears `pendingDeletion`.
                guard let target else { return }
                // Drop its measured slot too, or a dead rect keeps swallowing
                // drop targets in that corner of the grid.
                reorder.forget(target.id)
                withAnimation(.snappy(duration: 0.2)) { vm.deleteSplit(target.id) }
            }
        }
    }

    // MARK: - Grid

    private var grid: some View {
        let order = vm.splits.map(\.id)

        return LazyVGrid(columns: columns, spacing: BP.Space.md) {
            ForEach(Array(vm.splits.enumerated()), id: \.element.id) { index, split in
                BPReorderCell(id: split.id,
                              order: order,
                              isEditing: isEditing,
                              seed: Double(index % 3) / 3,
                              reorder: reorder,
                              onMove: { vm.moveSplit(from: $0, to: $1) }) {
                    card(for: split, index: index + 1)
                        .contentShape(.rect)
                        // A tap gesture rather than wrapping the card in a
                        // Button: the delete badge is itself a Button, and a
                        // Button inside a Button's label has famously unreliable
                        // hit-testing. A descendant Button beats an ancestor's
                        // tap gesture cleanly.
                        .onTapGesture {
                            guard !reorder.isDragging else { return }
                            if isEditing {
                                editorTarget = .existing(split)
                            } else {
                                vm.startWorkout(split: split)
                            }
                        }
                }
            }
        }
        .padding(.horizontal, BP.Space.lg)
        .padding(.vertical, BP.Space.md)
        .bpReorderSpace(reorder)
    }

    // MARK: - Cardio

    /// The fixed CARDIO card under the grid — a session on `Split.cardio`.
    ///
    /// Full width and outside the grid, so it can't be dragged into the user's
    /// splits or take an index number. A `Button` is safe here (the grid cards
    /// use a tap gesture only because they nest a delete button). In edit mode
    /// it dims and stops taking taps: there's nothing on it to edit.
    private var cardioCard: some View {
        Button { vm.startWorkout(split: .cardio) } label: {
            VStack(alignment: .leading, spacing: BP.Space.sm) {
                HStack(spacing: BP.Space.xs) {
                    Text("Built-in")
                        .bpLabel(BP.Color.accent.opacity(0.75))
                    Spacer(minLength: 0)
                    Text("\(CardioCatalog.all.count) MACH")
                        .font(BP.Font.micro)
                        .foregroundStyle(BP.Color.textTertiary)
                        .lineLimit(1)
                }

                Text(Split.cardio.name)
                    .font(BP.Font.heading)
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                BPRule(faint: true)

                Text(CardioCatalog.all.map(\.name).joined(separator: " · "))
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textSecondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .bpPanel()
            .bpCornerMarks(BP.Color.accent)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(isEditing ? 0.4 : 1)
        .allowsHitTesting(!isEditing)
        .padding(.horizontal, BP.Space.lg)
        .padding(.bottom, BP.Space.md)
    }

    private var emptyState: some View {
        VStack(spacing: BP.Space.sm) {
            Text("No Splits")
                .font(BP.Font.heading)
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(BP.Color.textSecondary)

            Text("Add one above to start logging.")
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .bpPanel(padding: BP.Space.xl)
        .padding(.horizontal, BP.Space.lg)
        .padding(.vertical, BP.Space.md)
    }

    // MARK: - Header

    /// The add button rides *inside* the pinned header block rather than at the
    /// top of the scroll content, so it stays reachable once the list of splits
    /// grows past a screen.
    private var header: some View {
        VStack(spacing: BP.Space.md) {
            BPHeader(title: "Start", subtitle: subtitle) {
                HStack(spacing: BP.Space.md) {
                    BPStamp(text: Date.now.bpStamp)
                    // Hidden rather than removed when there's nothing to edit,
                    // so the datestamp doesn't slide sideways as splits come
                    // and go.
                    BPEditToggle(isEditing: $isEditing)
                        .opacity(currentListIsEmpty ? 0 : 1)
                        .allowsHitTesting(!currentListIsEmpty)
                }
            }

            BPSegmented(options: [(Tab.splits, "Splits"), (Tab.templates, "Templates")],
                        selection: $tab)
                .padding(.horizontal, BP.Space.lg)

            // Side by side: stacking them would push the grid down another
            // row on an SE. The library is where exercises are created, so
            // this opens it rather than jumping straight to a blank form.
            HStack(spacing: BP.Space.sm) {
                switch tab {
                case .splits:    Button("+ Add Split") { editorTarget = .new }
                case .templates: Button("+ New Template") { templateTarget = .new }
                }
                Button("Exercises ›") { showingLibrary = true }
            }
            .buttonStyle(.bp)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, BP.Space.lg)
        }
        .padding(.bottom, BP.Space.sm)
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .top))
    }

    /// The subtitle is the only place the drag is explained — a jiggling card
    /// says "you can delete this", not "you can move this".
    private var subtitle: String {
        switch tab {
        case .splits:    isEditing ? "Tap to edit · hold to reorder" : "Select a split"
        case .templates: isEditing ? "Tap to rename or duplicate" : "Select a template"
        }
    }

    /// Whether the showing tab has anything for `[EDIT]` to act on.
    private var currentListIsEmpty: Bool {
        switch tab {
        case .splits:    vm.splits.isEmpty
        case .templates: vm.templates.isEmpty
        }
    }

    // MARK: - Card

    private func card(for split: Split, index: Int) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {

            // Index / count line — the drafting-sheet touch that makes the card
            // read as a catalogued item rather than a button.
            HStack(spacing: BP.Space.xs) {
                Text(String(format: "%02d", index))
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent.opacity(0.75))
                    // Reorder mutates the array under the finger, so this is the
                    // running position, not a snapshot. The numeric transition
                    // rolls the digits instead of hard-cutting them.
                    .contentTransition(.numericText())

                Spacer(minLength: 0)

                countOrDelete(for: split)
            }

            Text(split.name)
                .font(BP.Font.heading)
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(BP.Color.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)

            BPRule(faint: true)

            Text(split.muscleSummary)
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        // maxHeight fills the row's height, so both cards in a row match even
        // when one has a longer muscle list.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .bpPanel()
        // Red only where the badge deletes: a built-in's `[-]` hides, so its
        // corners stay interface-cyan.
        .bpCornerMarks(isEditing && !split.isBuiltIn ? BP.Color.danger : BP.Color.accent)
    }

    /// Delete takes over the group counter's corner rather than the index's.
    /// The index has to stay visible and keep counting while you drag a card
    /// around, and the group count is the one thing on the card you don't need
    /// while rearranging.
    ///
    /// A built-in shows `[-]` instead and hides at once, with no confirm: it's
    /// one tap from coming back under Add Split, so there's nothing to lose.
    /// Not red either — `danger` is for things that can't be undone.
    private func countOrDelete(for split: Split) -> some View {
        ZStack(alignment: .trailing) {
            Text("\(split.muscleGroups.count) GRP")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textTertiary)
                .lineLimit(1)
                .opacity(isEditing ? 0 : 1)

            Button {
                if split.isBuiltIn {
                    hide(split)
                } else {
                    pendingDeletion = split
                }
            } label: {
                Text(split.isBuiltIn ? "[-]" : "[X]")
                    .font(BP.Font.micro)
                    .foregroundStyle(split.isBuiltIn ? BP.Color.accent : BP.Color.danger)
                    // Padded out to a usable target, then pulled back out of the
                    // layout so the row keeps its height. The extra area grows
                    // into the panel's own inset, so `bpPanel`'s clip never eats
                    // it.
                    .padding(BP.Space.sm)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(-BP.Space.sm)
            .opacity(isEditing ? 1 : 0)
            .allowsHitTesting(isEditing)
        }
    }

    /// Same clean-up as a delete: drop the measured slot, or a dead rect keeps
    /// swallowing drop targets in that corner of the grid.
    private func hide(_ split: Split) {
        reorder.forget(split.id)
        withAnimation(.snappy(duration: 0.2)) { vm.deleteSplit(split.id) }
    }
}

#Preview {
    StartWorkoutView()
        .environment(WorkoutViewModel())
}
