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
struct SplitEditorView: View {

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

    private var nameField: some View {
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
        let isOn = selected.contains(group)

        return Button {
            // No animation on the set itself — the chip's own fill/border
            // transition is the feedback, and animating the grid makes the whole
            // layout twitch when a longer name changes the row height.
            if isOn { selected.remove(group) } else { selected.insert(group) }
        } label: {
            HStack(spacing: BP.Space.xs) {
                Text(group.displayName)
                    .font(BP.Font.body)
                    .foregroundStyle(isOn ? BP.Color.accent : BP.Color.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer(minLength: 0)

                // Same check the exercise picker uses for "already added".
                Text(isOn ? "✓" : "")
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.accent)
            }
            .padding(.horizontal, BP.Space.sm)
            .padding(.vertical, BP.Space.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isOn ? BP.Color.accent.opacity(0.14) : BP.Color.well)
            .overlay(
                RoundedRectangle(cornerRadius: BP.Radius.control)
                    .strokeBorder(isOn ? BP.Color.accent.opacity(0.8) : BP.Color.hairlineFaint,
                                  lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.12), value: isOn)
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
}
