//
//  ExerciseDetailView.swift
//  WorkoutTracker
//

import SwiftUI

/// One lift from the library: what it trains, how a set is logged, and — for
/// a built-in — the options it can be configured with.
///
/// Read-only for built-ins. A custom lift adds `[EDIT]` in the header and a
/// delete button at the foot; those two controls are the only difference, so
/// the page reads the same whichever kind you opened.
struct ExerciseDetailView: View {

    let movementID: String

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var editing = false
    @State private var confirmingDelete = false

    /// Looked up live rather than passed in, so a saved edit shows here at
    /// once instead of the page holding a stale copy.
    private var movement: Movement? {
        vm.library.first { $0.id == movementID }
    }

    var body: some View {
        Group {
            if let movement {
                content(for: movement)
            } else {
                // Only reachable for a frame, mid-pop after a delete.
                Color.clear
            }
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func content(for movement: Movement) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BP.Space.lg) {
                facts(for: movement)
                if !movement.axes.isEmpty { options(for: movement) }
                if movement.isCustom { deleteButton }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
        .safeAreaInset(edge: .top, spacing: 0) { header(for: movement) }
        .sheet(isPresented: $editing) {
            ExerciseEditorView(editing: movement,
                               loadingLocked: vm.hasLoggedSets(movement.id)) { name, primary, secondary, _ in
                vm.updateCustomMovement(movement.id, name: name,
                                        primary: primary, secondary: secondary)
            }
        }
        .bpConfirm(
            "Delete \(movement.name)?",
            message: "Workouts you've already logged with it are kept.",
            confirm: "Delete",
            cancel: "Keep",
            isPresented: $confirmingDelete
        ) {
            // Pop first: once the lift is gone this page has nothing to show.
            dismiss()
            vm.deleteCustomMovement(movement.id)
        }
    }

    // MARK: - Header

    private func header(for movement: Movement) -> some View {
        BPHeader(title: movement.name, subtitle: subtitle(for: movement), onBack: { dismiss() }) {
            if movement.isCustom {
                Button { editing = true } label: {
                    Text("[EDIT]")
                        .font(BP.Font.readout)
                        .foregroundStyle(BP.Color.textSecondary)
                        .lineLimit(1)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func subtitle(for movement: Movement) -> String {
        let count = movement.axes.isEmpty ? 1 : movement.variantCount
        return (movement.isCustom ? "Custom" : "Built-in")
            + " · \(count) \(count == 1 ? "variant" : "variants")"
    }

    // MARK: - Facts

    /// Label/value rows in one panel — a spec sheet, not a form.
    private func facts(for movement: Movement) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if movement.loading == .cardio {
                // A machine's muscles are only a filing slot and never
                // credited, so they aren't printed as if they were.
                fact("Sets", movement.loading.displayName)
                BPRule(faint: true)
                fact("Logs", CardioCatalog.tracksDistance.contains(movement.id)
                     ? "Time · Distance" : "Time")
            } else {
                liftFacts(for: movement)
            }
        }
        .bpPanel(padding: 0)
    }

    @ViewBuilder
    private func liftFacts(for movement: Movement) -> some View {
        fact("Main", movement.primary.displayName)
        BPRule(faint: true)
        fact("Also", movement.secondary.isEmpty
             ? "—"
             : movement.secondary.map(\.displayName).joined(separator: " · "))
        BPRule(faint: true)
        fact("Sets", movement.loading.displayName)
    }

    private func fact(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: BP.Space.md) {
            Text(label)
                .bpLabel()
                .lineLimit(1)
                .fixedSize()

            Text(value)
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textPrimary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, BP.Space.md)
        .padding(.vertical, BP.Space.sm + 2)
    }

    // MARK: - Options

    /// What the configurator offers, axis by axis. Display only — you pick
    /// options when you add the lift to a workout, not here.
    private func options(for movement: Movement) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Options").bpLabel()

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(movement.axes.enumerated()), id: \.element.kind) { index, axis in
                    if index > 0 { BPRule(faint: true) }
                    VStack(alignment: .leading, spacing: BP.Space.xs) {
                        Text(axis.kind.label)
                            .bpLabel(BP.Color.textTertiary)
                        Text(axis.choices.map(\.label).joined(separator: " · "))
                            .font(BP.Font.body)
                            .foregroundStyle(BP.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, BP.Space.md)
                    .padding(.vertical, BP.Space.sm + 2)
                }
            }
            .bpPanel(padding: 0)
        }
    }

    // MARK: - Delete

    private var deleteButton: some View {
        Button("Delete Exercise") { confirmingDelete = true }
            .buttonStyle(.bpDestructive)
            .padding(.top, BP.Space.sm)
    }
}

#Preview {
    NavigationStack {
        ExerciseDetailView(movementID: MovementCatalog.calfRaise.id)
    }
    .environment(WorkoutViewModel())
}
