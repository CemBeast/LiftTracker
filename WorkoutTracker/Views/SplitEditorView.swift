//
//  SplitEditorView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/7/26.
//

import SwiftUI

/// Sheet for composing a split: a name, and the muscle groups it covers.
///
/// Selection is a `Set` rather than an ordered array — tapping groups in a
/// different order shouldn't produce a different split. The view model puts them
/// back in anatomical order on save.
///
/// One view serves both create and edit. Passing `editing:` seeds the fields and
/// relabels the header and the button; the caller still owns what `onSave` does,
/// so this view never needs to know the difference beyond its wording.
///
/// Creating also lists the built-ins you've hidden, under the form, each one a
/// tap from coming back — the one place they live while they're off the grid.
struct SplitEditorView: View {

    @Environment(WorkoutViewModel.self) private var vm

    let editing: Split?
    let onSave: (String, Set<MuscleGroup>) -> Void

    init(editing: Split? = nil, onSave: @escaping (String, Set<MuscleGroup>) -> Void) {
        self.editing = editing
        self.onSave = onSave
        // Seeded through the initial value rather than `.onAppear`, so the
        // fields are already populated on the sheet's first frame instead of
        // visibly filling in after it slides up.
        _name = State(initialValue: editing?.name ?? "")
        _selected = State(initialValue: Set(editing?.muscleGroups ?? []))
    }

    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var selected: Set<MuscleGroup>
    @FocusState private var nameFocused: Bool

    /// Same `.adaptive` trick as the split grid: a 108pt minimum lands on two
    /// columns on an SE and three on a Pro Max without a device check.
    private let columns = [GridItem(.adaptive(minimum: 108), spacing: BP.Space.sm)]

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !selected.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BP.Space.lg) {
                    nameField
                    groupPicker
                    if editing == nil, !vm.hiddenBuiltIns.isEmpty {
                        hiddenBuiltIns
                    }
                }
                .padding(.horizontal, BP.Space.lg)
                .padding(.vertical, BP.Space.md)
            }
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .safeAreaInset(edge: .bottom, spacing: 0) { saveBar }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationBackground(BP.Color.base)
    }

    // MARK: - Header

    private var header: some View {
        BPHeader(title: editing == nil ? "New Split" : "Edit Split",
                 subtitle: "\(selected.count) of \(MuscleGroup.allCases.count) groups") {
            Button { dismiss() } label: {
                Text("[X]")
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.textSecondary)
                    .padding(.leading, BP.Space.sm)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Name

    /// A built-in's title is shown, not edited: its name is locked so its
    /// colour means the same split on every phone. Same well, so the form
    /// keeps its shape — just no cursor, and a line saying why.
    @ViewBuilder
    private var nameField: some View {
        if let editing, editing.isBuiltIn {
            VStack(alignment: .leading, spacing: BP.Space.sm) {
                Text("Title · Locked").bpLabel()

                Text(editing.name)
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .bpWell(padding: BP.Space.sm)

                Text("Built-in names are fixed, like their colors. Muscle groups are yours to change.")
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            editableNameField
        }
    }

    private var editableNameField: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Title").bpLabel()

            TextField("", text: $name, prompt: Text("e.g. Chest & Triceps")
                .foregroundColor(BP.Color.textTertiary))
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textPrimary)
                .autocorrectionDisabled()
                .focused($nameFocused)
                .submitLabel(.done)
                .bpWell(padding: BP.Space.sm)
        }
    }

    // MARK: - Muscle groups

    private var groupPicker: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack {
                Text("Muscle Groups").bpLabel()
                Spacer(minLength: BP.Space.sm)
                // Only offered once something is selected — as a "clear", it has
                // nothing to do before then.
                if !selected.isEmpty {
                    Button("Clear") { selected.removeAll() }
                        .bpLabel(BP.Color.textTertiary)
                        .buttonStyle(.plain)
                }
            }

            LazyVGrid(columns: columns, spacing: BP.Space.sm) {
                ForEach(MuscleGroup.allCases, id: \.self) { group in
                    chip(for: group)
                }
            }
        }
    }

    private func chip(for group: MuscleGroup) -> some View {
        BPCheckTile(label: group.displayName, isOn: selected.contains(group)) {
            if selected.contains(group) { selected.remove(group) } else { selected.insert(group) }
        }
    }

    // MARK: - Hidden built-ins

    /// Below the form, behind a full rule, so it reads as a second way in
    /// rather than part of the split being composed. Restoring keeps the sheet
    /// open — you may want two back — and the row just leaves the list.
    private var hiddenBuiltIns: some View {
        let palette = SplitPalette(vm.workouts)

        return VStack(alignment: .leading, spacing: BP.Space.sm) {
            BPRule()
                .padding(.bottom, BP.Space.xs)

            Text("Hidden Built-ins").bpLabel()
            Text("Preloaded splits you've hidden. Each keeps its color.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(vm.hiddenBuiltIns) { split in
                hiddenRow(split, palette: palette)
            }
        }
    }

    private func hiddenRow(_ split: Split, palette: SplitPalette) -> some View {
        HStack(alignment: .center, spacing: BP.Space.md) {
            VStack(alignment: .leading, spacing: BP.Space.xs) {
                HStack(spacing: BP.Space.sm) {
                    // Its reserved colour, with its token so it reads in greyscale.
                    SplitSwatch(split: split, palette: palette)
                    Text(split.name)
                        .font(BP.Font.heading)
                        .textCase(.uppercase)
                        .tracking(0.8)
                        .foregroundStyle(BP.Color.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                // Wraps in full: Upper lists eleven groups, and "Forearm…"
                // hides what you're about to restore.
                Text(split.muscleSummary)
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button("+ Add") {
                withAnimation(.snappy(duration: 0.2)) { vm.restoreSplit(split.id) }
            }
            .buttonStyle(.bp)
            .fixedSize()
        }
        .bpPanel()
    }

    // MARK: - Save

    private var saveBar: some View {
        VStack(spacing: 0) {
            BPRule()

            // Outlined until it's usable, solid once it is. BPButtonStyle has no
            // disabled state of its own, and dimming the filled style just makes
            // a murky teal bar — swapping styles reads as "not ready yet".
            Button(editing == nil ? "Create Split" : "Save Changes") {
                onSave(name, selected)
                dismiss()
            }
            .buttonStyle(isValid ? .bpFilled : .bp)
            .disabled(!isValid)
            .opacity(isValid ? 1 : 0.5)
            .padding(.horizontal, BP.Space.lg)
            .padding(.top, BP.Space.md)
        }
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .bottom))
    }
}

#Preview {
    SplitEditorView { _, _ in }
        .environment(WorkoutViewModel())
}
