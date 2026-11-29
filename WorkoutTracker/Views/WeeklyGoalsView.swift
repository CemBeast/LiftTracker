//
//  WeeklyGoalsView.swift
//  WorkoutTracker
//

import SwiftUI

/// Where the weekly targets are set: one goal per muscle, plus weekly cardio
/// minutes. Weekly Sets' GOAL column and the Cardio tile read these.
///
/// Built from the same row layout as Weekly Sets (`WeeklyMuscleTable.swift`),
/// with only the GOAL column, so the two screens read as one table. Its row
/// order is its own (`weeklyGoalsOrder`): arranging this screen never moves
/// Weekly Sets, and the other way round.
///
/// Every edit goes straight through the view model, which saves — there's no
/// Save button to forget.
struct WeeklyGoalsView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var isEditing = false
    @State private var reorder = BPReorder()

    var body: some View {
        ScrollView {
            VStack(spacing: BP.Space.sm) {
                captions
                rows
                BPRule(faint: true)
                    .padding(.vertical, BP.Space.xs)
                cardioRow
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .scrollDisabled(reorder.isDragging)
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Weekly Goals",
                     subtitle: isEditing ? "Hold a row to reorder" : "Sets per muscle each week",
                     onBack: { dismiss() }) {
                BPEditToggle(isEditing: $isEditing)
            }
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    private var captions: some View {
        HStack(spacing: BP.Space.sm) {
            if !isStacked {
                WeeklyCaption("Muscle")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            WeeklyColumns(isStacked: isStacked) {
                WeeklyCaption("Goal")
            }
        }
        .padding(.horizontal, BP.Space.sm)
    }

    /// A plain `VStack`, not the `LazyVGrid` Weekly Sets uses: these rows hold
    /// text fields, and a lazy container releases the focused row when the
    /// keyboard shrinks the viewport, dropping focus. One column needs no grid,
    /// and `BPReorderCell` only needs the named coordinate space.
    private var rows: some View {
        let order = vm.weeklyGoalsOrder.map(\.rawValue)

        return VStack(spacing: BP.Space.sm) {
            ForEach(Array(vm.weeklyGoalsOrder.enumerated()), id: \.element) { index, muscle in
                BPReorderCell(id: muscle.rawValue,
                              order: order,
                              isEditing: isEditing,
                              seed: Double(index % 3) / 3,
                              reorder: reorder,
                              onMove: { vm.moveWeeklyGoalsMuscle(from: $0, to: $1) }) {
                    WeeklyMuscleRow(name: muscle.displayName, isStacked: isStacked) {
                        WeeklyColumns(isStacked: isStacked) {
                            goalField(Binding(
                                get: { vm.goals.weeklySetGoal(for: muscle) },
                                set: { vm.setWeeklySetGoal($0, for: muscle) }))
                        }
                    }
                }
            }
        }
        .bpReorderSpace(reorder)
    }

    /// Fixed below the muscles: it's minutes, not sets, so it isn't part of the
    /// muscle order. The unit rides in the name to keep the GOAL column as
    /// narrow as the muscles'.
    private var cardioRow: some View {
        WeeklyMuscleRow(name: "Cardio min", isStacked: isStacked) {
            WeeklyColumns(isStacked: isStacked) {
                goalField(Binding(
                    get: { vm.goals.weeklyCardioMinutes },
                    set: { vm.setWeeklyCardioGoal($0) }))
            }
        }
    }

    /// Whole numbers only. An emptied field is stored as 0 — "no goal" — rather
    /// than snapping back to the default, so clearing means what it looks like.
    /// Locked while rearranging so a hold on a row lifts it instead of
    /// starting to type.
    private func goalField(_ goal: Binding<Double>) -> some View {
        TextField("0", value: Binding<Int?>(
            get: { Int(goal.wrappedValue) },
            set: { goal.wrappedValue = Double($0 ?? 0) }), format: .number)
            .keyboardType(.numberPad)
            .bpField()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .disabled(isEditing)
    }
}
