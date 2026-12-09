//
//  TemplateEditorView.swift
//  WorkoutTracker
//

import SwiftUI

/// Sheet for making a template, or looking at one that's already made.
///
/// Two modes, because a template is locked once it exists (`Templates.swift`):
///  * **New** — name, split, and the exercise list with each lift's set count
///    and rep range, all editable. Can start blank (from the Templates tab) or
///    drafted from a finished workout ("Save as Template").
///  * **Locked** — the same layout, read-only except the name. `Duplicate as
///    New` flips the sheet into New mode with everything copied over, which
///    is how you make a changed version without breaking the original's
///    comparisons.
struct TemplateEditorView: View {

    /// What a new template starts from.
    struct Draft {
        var name = ""
        var split: Split?
        var exercises: [TemplateExercise] = []
    }

    /// One exercise while it's being edited. The range ends are optional
    /// so an empty box reads as "no target" rather than a zero.
    private struct Row: Identifiable {
        let id = UUID()
        let exercise: Variant
        var sets: Int
        var low: Int?
        var high: Int?

        init(_ item: TemplateExercise) {
            exercise = item.exercise
            sets = item.sets
            low = item.target?.low
            high = item.target?.high
        }

        var template: TemplateExercise {
            TemplateExercise(exercise: exercise, sets: sets,
                             target: TargetRange(low: low ?? 0, high: high ?? 0))
        }
    }

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    /// The template being looked at, or `nil` while composing a new one.
    @State private var lockedID: UUID?
    /// The name it was opened with, so Save only lights up on a real change.
    @State private var originalName: String
    @State private var name: String
    @State private var split: Split?
    @State private var rows: [Row]
    @State private var showingPicker = false
    @State private var keyboardVisible = false

    init(draft: Draft = Draft()) {
        _lockedID = State(initialValue: nil)
        _originalName = State(initialValue: draft.name)
        _name = State(initialValue: draft.name)
        _split = State(initialValue: draft.split)
        _rows = State(initialValue: draft.exercises.map(Row.init))
    }

    init(locked template: WorkoutTemplate) {
        _lockedID = State(initialValue: template.id)
        _originalName = State(initialValue: template.name)
        _name = State(initialValue: template.name)
        _split = State(initialValue: template.split)
        _rows = State(initialValue: template.exercises.map(Row.init))
    }

    private var isLocked: Bool { lockedID != nil }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var nameTaken: Bool {
        !trimmedName.isEmpty && vm.templateNameExists(trimmedName, excluding: lockedID)
    }

    private var canCreate: Bool {
        !trimmedName.isEmpty && !nameTaken && split != nil && !rows.isEmpty
    }

    private var canRename: Bool {
        !trimmedName.isEmpty && !nameTaken && trimmedName != originalName
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                // Eager, not lazy — it holds text fields (keyboard-input rules).
                VStack(alignment: .leading, spacing: BP.Space.lg) {
                    nameField
                    splitSection
                    exercisesSection
                    if isLocked { lockedNote }
                }
                .padding(.horizontal, BP.Space.lg)
                .padding(.vertical, BP.Space.md)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !keyboardVisible { saveBar }
            }
            .trackingKeyboard($keyboardVisible)
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingPicker) { picker }
        }
        .presentationBackground(BP.Color.base)
    }

    // MARK: - Header

    private var header: some View {
        BPHeader(title: isLocked ? "Template" : "New Template", subtitle: subtitle) {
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

    private var subtitle: String {
        let count = rows.count == 1 ? "1 exercise" : "\(rows.count) exercises"
        guard let split else { return count }
        return "\(split.name) · \(count)"
    }

    // MARK: - Name

    private var nameField: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Title").bpLabel()

            TextField("", text: $name, prompt: Text("e.g. Push A")
                .foregroundColor(BP.Color.textTertiary))
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textPrimary)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .bpWell(padding: BP.Space.sm)

            if nameTaken {
                Text("Another template is already called that.")
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textSecondary)
            }
        }
    }

    // MARK: - Split

    /// Which split the sessions are logged as — what Split Mix and the
    /// calendar file them under, and what the exercise picker suggests.
    private var splitSection: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Split").bpLabel()

            if isLocked {
                Text(split?.name ?? "—")
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textSecondary)
            } else if splitChoices.isEmpty {
                Text("Add a split first — a template is a day of one.")
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textTertiary)
            } else {
                BPFlow {
                    ForEach(splitChoices) { choice in
                        BPChip(label: choice.name, isActive: split?.id == choice.id) {
                            split = choice
                        }
                    }
                }
            }
        }
    }

    /// The Start screen's splits, plus the drafted one if it's since been
    /// deleted — saving a workout from a deleted split still shows its name.
    private var splitChoices: [Split] {
        guard let split, !vm.splits.contains(where: { $0.id == split.id }) else { return vm.splits }
        return vm.splits + [split]
    }

    // MARK: - Exercises

    private var exercisesSection: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Exercises").bpLabel()

            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                exerciseRow(index: index, row: row)
            }

            if !isLocked {
                Button("+ Add Exercise") { showingPicker = true }
                    .buttonStyle(.bp)
                    .disabled(split == nil)
                    .opacity(split == nil ? 0.5 : 1)

                if split == nil {
                    Text("Pick a split to add exercises.")
                        .font(BP.Font.micro)
                        .foregroundStyle(BP.Color.textTertiary)
                }
            }
        }
    }

    private func exerciseRow(index: Int, row: Row) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack(alignment: .top, spacing: BP.Space.sm) {
                Text(String(format: "%02d", index + 1))
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent.opacity(0.7))

                Text(row.exercise.name)
                    .font(BP.Font.body)
                    .textCase(.uppercase)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                if isLocked {
                    Text(row.template.prescription)
                        .font(BP.Font.readout)
                        .foregroundStyle(BP.Color.textSecondary)
                        .lineLimit(1)
                } else {
                    Button {
                        rows.removeAll { $0.id == row.id }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(BP.Color.textTertiary)
                            .frame(width: 28, height: 28)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(row.exercise.name)")
                }
            }

            if !isLocked {
                // Two lines rather than one: sets and a two-ended range side
                // by side don't fit an SE's panel.
                setStepper(for: row)
                if let unit = TemplateExercise.unit(for: row.exercise.loading) {
                    rangeFields(for: row, unit: unit)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    private func setStepper(for row: Row) -> some View {
        HStack(spacing: BP.Space.sm) {
            Text("Sets").bpLabel(BP.Color.textSecondary)
                .frame(minWidth: 44, alignment: .leading)
            stepButton("[\u{2212}]", enabled: row.sets > TemplateExercise.setRange.lowerBound) {
                update(row.id) { $0.sets -= 1 }
            }
            Text(String(format: "%02d", row.sets))
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.textPrimary)
                .monospacedDigit()
            stepButton("[+]", enabled: row.sets < TemplateExercise.setRange.upperBound) {
                update(row.id) { $0.sets += 1 }
            }
        }
    }

    private func stepButton(_ label: String, enabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(BP.Font.readout)
                .foregroundStyle(enabled ? BP.Color.accent : BP.Color.textTertiary)
                .frame(minWidth: 36, minHeight: 28)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    /// `REPS [ 8 ]–[ 12 ]`. Either box may stay empty: one filled is a fixed
    /// target, none is no target at all.
    private func rangeFields(for row: Row, unit: String) -> some View {
        HStack(spacing: BP.Space.sm) {
            Text(unit).bpLabel(BP.Color.textSecondary)
                .frame(minWidth: 44, alignment: .leading)
            TextField("", value: binding(row.id, \.low), format: .number,
                      prompt: Text(unit == "sec" ? "30" : "8").foregroundStyle(BP.Color.textTertiary))
                .keyboardType(.numberPad)
                .bpField(width: 48)
            Text("–")
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
            TextField("", value: binding(row.id, \.high), format: .number,
                      prompt: Text(unit == "sec" ? "45" : "12").foregroundStyle(BP.Color.textTertiary))
                .keyboardType(.numberPad)
                .bpField(width: 48)
        }
    }

    /// Rows are looked up by id on every read and write, so a row removed
    /// while its field still has focus can't write into its neighbour.
    private func binding(_ id: Row.ID, _ path: WritableKeyPath<Row, Int?>) -> Binding<Int?> {
        Binding {
            rows.first { $0.id == id }?[keyPath: path]
        } set: { newValue in
            update(id) { $0[keyPath: path] = newValue.map { min(max($0, 0), 999) } }
        }
    }

    private func update(_ id: Row.ID, _ change: (inout Row) -> Void) {
        guard let i = rows.firstIndex(where: { $0.id == id }) else { return }
        change(&rows[i])
    }

    private var picker: some View {
        ExercisePickerView(
            split: split ?? Split(id: "template-any", name: "Any", muscleGroups: MuscleGroup.allCases),
            addedMovements: Set(rows.map(\.exercise.movementID)),
            addedVariants: Set(rows.map(\.exercise.id))
        ) { variant in
            rows.append(Row(TemplateExercise(exercise: variant, sets: 3, target: nil)))
        }
    }

    // MARK: - Locked

    private var lockedNote: some View {
        VStack(alignment: .leading, spacing: BP.Space.xs) {
            Text("Locked").bpLabel(BP.Color.accent)
            Text("Only the name can change. Sessions of a template compare against each other only while its exercises stay the same — duplicate it to make a changed version.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpWell(padding: BP.Space.sm)
    }

    // MARK: - Save

    private var saveBar: some View {
        VStack(spacing: 0) {
            BPRule()

            Group {
                if isLocked {
                    HStack(spacing: BP.Space.sm) {
                        Button("Duplicate as New") { duplicate() }
                            .buttonStyle(.bp)
                        Button("Save Name") {
                            if let lockedID { vm.renameTemplate(lockedID, to: trimmedName) }
                            dismiss()
                        }
                        .buttonStyle(canRename ? .bpFilled : .bp)
                        .disabled(!canRename)
                        .opacity(canRename ? 1 : 0.5)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                } else {
                    Button("Create Template") {
                        if let split {
                            vm.addTemplate(name: trimmedName, split: split,
                                           exercises: rows.map(\.template))
                        }
                        dismiss()
                    }
                    .buttonStyle(canCreate ? .bpFilled : .bp)
                    .disabled(!canCreate)
                    .opacity(canCreate ? 1 : 0.5)
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.top, BP.Space.md)
        }
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .bottom))
    }

    /// Becomes a new, unsaved template with the same contents, under the
    /// first free "Name 2", "Name 3"… so Create works straight away.
    private func duplicate() {
        var number = 2
        while vm.templateNameExists("\(originalName) \(number)") { number += 1 }
        withAnimation(.snappy(duration: 0.2)) {
            lockedID = nil
            name = "\(originalName) \(number)"
            originalName = ""
        }
    }
}

extension TemplateEditorView.Draft {

    /// "Save as Template" on a finished workout: its split, and each logged
    /// exercise with its set count and the rep range it actually did.
    init(workout: Workout) {
        self.init(name: "",
                  split: workout.split,
                  exercises: workout.entries
                    .filter { !$0.sets.isEmpty }
                    .map(TemplateExercise.init(drafting:)))
    }
}
