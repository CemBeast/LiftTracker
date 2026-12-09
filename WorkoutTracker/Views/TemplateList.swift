//
//  TemplateList.swift
//  WorkoutTracker
//

import SwiftUI

/// The Start screen's Templates tab: every template, filed under its split.
///
/// Full-width cards rather than the split grid's two columns, because a
/// template's whole point is its exercise list, and `SQUAT 4×6–8` needs the
/// width. Tap starts a session; in edit mode, tap opens the template (rename,
/// duplicate) and `[X]` deletes it.
struct TemplateList: View {

    let isEditing: Bool
    let onOpen: (WorkoutTemplate) -> Void
    let onDelete: (WorkoutTemplate) -> Void

    @Environment(WorkoutViewModel.self) private var vm

    private struct SplitGroup: Identifiable {
        let split: Split
        let templates: [WorkoutTemplate]
        var id: String { split.id }
    }

    var body: some View {
        let palette = SplitPalette(vm.workouts)

        VStack(alignment: .leading, spacing: BP.Space.lg) {
            if vm.templates.isEmpty {
                emptyState
            } else {
                ForEach(groups) { group in
                    section(group, palette: palette)
                }
            }
        }
        .padding(.horizontal, BP.Space.lg)
        .padding(.vertical, BP.Space.md)
    }

    /// In the Start grid's split order, so the two tabs agree; templates of a
    /// split since deleted follow, under the name they kept.
    private var groups: [SplitGroup] {
        var order = vm.splits.map(\.id)
        for template in vm.templates where !order.contains(template.split.id) {
            order.append(template.split.id)
        }
        return order.compactMap { id in
            let members = vm.templates.filter { $0.split.id == id }
            guard let first = members.first else { return nil }
            return SplitGroup(split: first.split, templates: members)
        }
    }

    private func section(_ group: SplitGroup, palette: SplitPalette) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack(spacing: BP.Space.sm) {
                // The split's colour and token, as on Recent and the calendar —
                // a swatch is one of the places a trace is allowed.
                SplitSwatch(split: group.split, palette: palette)
                Text(group.split.name)
                    .bpLabel()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Text("\(group.templates.count)")
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textTertiary)
            }

            ForEach(group.templates) { template in
                card(for: template)
                    .contentShape(.rect)
                    // A tap gesture, not a Button, for the same reason as the
                    // split cards: the delete badge inside is a Button.
                    .onTapGesture {
                        if isEditing {
                            onOpen(template)
                        } else {
                            vm.startWorkout(template: template)
                        }
                    }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(isEditing ? "Opens the template" : "Starts a session")
            }
        }
    }

    private func card(for template: WorkoutTemplate) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack(spacing: BP.Space.xs) {
                Text("\(template.exercises.count) EX")
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent.opacity(0.75))
                Spacer(minLength: 0)
                if isEditing {
                    Button { onDelete(template) } label: {
                        Text("[X]")
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.danger)
                            .padding(BP.Space.sm)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .padding(-BP.Space.sm)
                    .accessibilityLabel("Delete \(template.name)")
                }
            }

            Text(template.name)
                .font(BP.Font.heading)
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(BP.Color.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)

            BPRule(faint: true)

            // Name left, prescription right — the prescriptions line up in a
            // column, which is what the monospaced type is for.
            VStack(alignment: .leading, spacing: BP.Space.xs) {
                ForEach(template.exercises) { item in
                    HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                        Text(item.exercise.name)
                            .font(BP.Font.micro)
                            .textCase(.uppercase)
                            .foregroundStyle(BP.Color.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: BP.Space.sm)
                        Text(item.prescription)
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.textPrimary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
        .bpCornerMarks(isEditing ? BP.Color.danger : BP.Color.accent)
    }

    private var emptyState: some View {
        VStack(spacing: BP.Space.sm) {
            Text("No Templates")
                .font(BP.Font.heading)
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(BP.Color.textSecondary)

            Text("Make one with + New Template, or open a finished workout in History and save it as one.")
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .bpPanel(padding: BP.Space.xl)
    }
}
