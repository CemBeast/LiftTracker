//
//  ExerciseEditorView.swift
//  WorkoutTracker
//

import SwiftUI

/// Sheet for making your own lift: a name, how a set is logged, the muscle
/// it's for, and anything else it works.
///
/// Deliberately has no variant options. A custom lift is one fixed exercise —
/// "Band Pull-Apart", not a menu — so it resolves to a single variant and the
/// picker adds it without a configurator. If two angles of a lift need their
/// own history, they're two lifts.
///
/// Same shape as `SplitEditorView`: one view for create and edit, collecting
/// values and handing them to `onSave`. The caller decides what saving means
/// — store it, store it and log it, or update an existing lift.
struct ExerciseEditorView: View {

    typealias Save = (_ name: String, _ primary: MuscleGroup,
                      _ secondary: Set<MuscleGroup>, _ loading: LoadStyle) -> Void

    let editing: Movement?
    /// The lift already has logged sets, so its set type can't change.
    let loadingLocked: Bool
    let onSave: Save

    /// `initialName` carries over whatever was typed into the picker's search,
    /// since that's usually the name of the lift it couldn't find. Everything
    /// is seeded through initial values so the fields are filled on the
    /// sheet's first frame.
    init(editing: Movement? = nil, loadingLocked: Bool = false,
         initialName: String = "", onSave: @escaping Save) {
        self.editing = editing
        self.loadingLocked = loadingLocked
        self.onSave = onSave
        _name = State(initialValue: editing?.name ?? initialName)
        _loading = State(initialValue: editing?.loading ?? .external)
        _primary = State(initialValue: editing?.primary)
        _secondary = State(initialValue: Set(editing?.secondary ?? []))
    }

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var loading: LoadStyle
    /// No default: every lift has a real answer, and preselecting Chest would
    /// quietly file half of them in the wrong section.
    @State private var primary: MuscleGroup?
    @State private var secondary: Set<MuscleGroup>
    @State private var keyboardVisible = false

    /// Same column rule as the split editor, so the two muscle grids match.
    private let columns = [GridItem(.adaptive(minimum: 108), spacing: BP.Space.sm)]

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isDuplicate: Bool {
        !trimmedName.isEmpty && vm.exerciseNameExists(trimmedName, excluding: editing?.id)
    }

    private var isValid: Bool {
        !trimmedName.isEmpty && !isDuplicate && primary != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BP.Space.lg) {
                    nameField
                    setTypePicker
                    primaryPicker
                    secondaryPicker
                }
                .padding(.horizontal, BP.Space.lg)
                .padding(.vertical, BP.Space.md)
            }
            .safeAreaInset(edge: .top, spacing: 0) { header }
            // Hidden while typing so it doesn't ride up on the keyboard and
            // cover the grid you're about to tap next.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !keyboardVisible { saveBar }
            }
            .trackingKeyboard($keyboardVisible)
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationBackground(BP.Color.base)
    }

    // MARK: - Header

    private var header: some View {
        BPHeader(title: editing == nil ? "New Exercise" : "Edit Exercise", subtitle: subtitle) {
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

    /// Reads back what's been chosen, so the header doubles as a summary.
    private var subtitle: String {
        guard let primary else { return "Pick its main muscle" }
        return "\(loading.displayName) · \(primary.displayName)"
            + (secondary.isEmpty ? "" : " +\(secondary.count)")
    }

    // MARK: - Name

    private var nameField: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Name").bpLabel()

            TextField("", text: $name, prompt: Text("e.g. Band Pull-Apart")
                .foregroundColor(BP.Color.textTertiary))
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textPrimary)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .bpWell(padding: BP.Space.sm)

            // Not red: red means "this destroys something", and this is only
            // a reason the button is still disabled.
            if isDuplicate {
                Text("Already in the library")
                    .bpLabel(BP.Color.textSecondary)
            }
        }
    }

    // MARK: - Set type

    /// Chips, like a configurator axis: pick exactly one. This decides the
    /// set row — weight × reps, reps with an optional belt, or a duration.
    private var setTypePicker: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Set Type").bpLabel()

            BPFlow {
                // No custom cardio yet: it would need its own distance flag,
                // and custom machines are deferred in the cardio plan.
                ForEach(LoadStyle.allCases.filter { $0 != .cardio }, id: \.self) { style in
                    BPChip(label: style.displayName, isActive: loading == style) {
                        loading = style
                    }
                    // The current one stays bright so you can still read it.
                    .opacity(loadingLocked && loading != style ? 0.4 : 1)
                }
            }
            .disabled(loadingLocked)

            if loadingLocked {
                Text("Locked · this lift has logged sets")
                    .bpLabel(BP.Color.textTertiary)
            }
        }
    }

    // MARK: - Muscles

    private var primaryPicker: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Main Muscle").bpLabel()

            LazyVGrid(columns: columns, spacing: BP.Space.sm) {
                ForEach(MuscleGroup.allCases, id: \.self) { group in
                    BPCheckTile(label: group.displayName, isOn: primary == group) {
                        primary = group
                        // A muscle can't be both the point and a side effect.
                        secondary.remove(group)
                    }
                }
            }
        }
    }

    /// Optional, and only shown once there's a main muscle to leave out.
    @ViewBuilder
    private var secondaryPicker: some View {
        if let primary {
            VStack(alignment: .leading, spacing: BP.Space.sm) {
                HStack {
                    Text("Also Works").bpLabel()
                    Spacer(minLength: BP.Space.sm)
                    if !secondary.isEmpty {
                        Button("Clear") { secondary.removeAll() }
                            .bpLabel(BP.Color.textTertiary)
                            .buttonStyle(.plain)
                    }
                }

                LazyVGrid(columns: columns, spacing: BP.Space.sm) {
                    ForEach(MuscleGroup.allCases.filter { $0 != primary }, id: \.self) { group in
                        BPCheckTile(label: group.displayName, isOn: secondary.contains(group)) {
                            if secondary.contains(group) {
                                secondary.remove(group)
                            } else {
                                secondary.insert(group)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Save

    private var saveBar: some View {
        VStack(spacing: 0) {
            BPRule()

            // Outlined until usable, solid once it is — same as the split editor.
            Button(editing == nil ? "Create Exercise" : "Save Changes") {
                guard let primary else { return }
                onSave(trimmedName, primary, secondary, loading)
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
    ExerciseEditorView { _, _, _, _ in }
        .environment(WorkoutViewModel())
}
