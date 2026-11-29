//
//  VariantConfiguratorView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/22/26.
//

import SwiftUI

/// Picks which version of a movement you're about to log — equipment, grip,
/// angle, whatever that lift actually has.
///
/// Every tap runs the whole selection back through `Movement.resolve`, which is
/// what keeps the result honest: switch a lat pulldown to a neutral grip and
/// the rope stays, switch it back to overhand and the rope — which can't be
/// held overhand — falls back to a lat bar on its own. An axis whose options
/// all gate out disappears from the screen entirely.
struct VariantConfiguratorView: View {

    let movement: Movement
    /// Variant ids already in the workout, so the button can say so. When
    /// editing an entry, its *own* variant is excluded — otherwise the screen
    /// would open with the button already disabled.
    var alreadyAdded: Set<String> = []
    /// Options to open on. Empty means the movement's defaults, which is the
    /// add flow; the edit flow passes the entry's current selections so you
    /// land on what you're already logging.
    var initial: [AxisKind: String] = [:]
    var actionTitle = "Add To Workout"
    /// Set when editing an entry that already has sets: if the swap changes how
    /// a set is shaped, the screen says so before you commit rather than after.
    var currentLoading: LoadStyle?
    let onAdd: (Variant) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var selections: [AxisKind: String] = [:]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BP.Space.md) {
                readout

                ForEach(decidableAxes, id: \.kind) { axis in
                    panel(for: axis)
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
        // The navigation bar is hidden app-wide, so a pushed screen has to carry
        // its own way back — see `BPHeader.onBack`.
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: movement.name,
                     subtitle: "\(movement.variantCount) variants",
                     onBack: { dismiss() })
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { addButton }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
        // Empty until it appears, so the first resolve happens with the real
        // movement rather than in an initialiser that runs on every re-render.
        .onAppear { if selections.isEmpty { selections = movement.resolve(initial) } }
    }

    private var variant: Variant { movement.variant(selections) }

    /// The axes still worth showing. One that's been gated down to a single
    /// option isn't a choice, so it comes off the screen rather than sitting
    /// there un-tappable.
    private var decidableAxes: [Axis] {
        movement.axes.filter { movement.isDecidable($0, given: selections) }
    }

    // MARK: - Readout

    /// The name as it will be logged, updating on every tap. This is the point
    /// of the screen: you watch "Bench Press" become "Incline Dumbbell Bench
    /// Press" as you choose, instead of trusting that it will.
    private var readout: some View {
        VStack(alignment: .leading, spacing: BP.Space.xs) {
            Text("Logging As").bpLabel()

            Text(variant.name)
                .font(BP.Font.title)
                .textCase(.uppercase)
                .foregroundStyle(BP.Color.accent)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
                .contentTransition(.opacity)

            Text(subtitle)
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textTertiary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            if let warning {
                Text(warning)
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.danger.opacity(0.9))
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, BP.Space.xs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
        .bpCornerMarks(BP.Color.accent)
    }

    /// "CHEST · WEIGHTED · ALSO FRONT DELTS, TRICEPS", or "QUADS + ADDUCTORS · …"
    /// when an option makes a second muscle a full target.
    private var subtitle: String {
        // A machine's muscles are only a filing slot, never credited.
        guard variant.loading != .cardio else { return LoadStyle.cardio.displayName.uppercased() }
        var parts = [variant.fullCredit.map { $0.displayName.uppercased() }.joined(separator: " + "),
                     variant.loading.displayName.uppercased()]
        if !variant.secondary.isEmpty {
            parts.append("ALSO " + variant.secondary
                .map { $0.displayName.uppercased() }
                .joined(separator: ", "))
        }
        return parts.joined(separator: " · ")
    }

    /// Shown while editing, when the chosen variant is logged differently from
    /// the one already in the workout — a machine dip is a stack, not a belt,
    /// so those rows can't just carry over unchanged.
    private var warning: String? {
        guard let currentLoading, currentLoading != variant.loading else { return nil }
        return "Logged as \(variant.loading.displayName.lowercased()) rather than "
             + "\(currentLoading.displayName.lowercased()) — your sets keep their reps "
             + "and the weights reset."
    }

    // MARK: - Axes

    private func panel(for axis: Axis) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text(axis.kind.label).bpLabel()

            BPFlow {
                ForEach(movement.choices(on: axis, given: selections)) { choice in
                    BPChip(label: choice.label,
                           isActive: selections[axis.kind] == choice.id) {
                        select(choice, on: axis)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    /// Merge the tap in, then re-resolve everything — the cascade has to run
    /// over the later axes, not just the one that was touched.
    private func select(_ choice: Choice, on axis: Axis) {
        withAnimation(.snappy(duration: 0.2)) {
            selections = movement.resolve(
                selections.merging([axis.kind: choice.id]) { _, new in new }
            )
        }
    }

    // MARK: - Add

    private var addButton: some View {
        VStack(spacing: 0) {
            Button(isAdded ? "Already Added" : actionTitle) { onAdd(variant) }
                .buttonStyle(.bpFilled)
                .disabled(isAdded)
                .opacity(isAdded ? 0.35 : 1)
        }
        .padding(.horizontal, BP.Space.lg)
        .padding(.vertical, BP.Space.md)
        .background(alignment: .top) { BPRule() }
        .background(BP.Color.base.opacity(0.97))
    }

    private var isAdded: Bool {
        alreadyAdded.contains(variant.id)
    }
}

#Preview {
    NavigationStack {
        VariantConfiguratorView(movement: MovementCatalog.latPulldown) { _ in }
    }
}
