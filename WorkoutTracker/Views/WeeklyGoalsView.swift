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
                            GoalField(value: vm.goals.weeklySetGoal(for: muscle),
                                      maxDigits: 2, isLocked: isEditing) {
                                vm.setWeeklySetGoal($0, for: muscle)
                            }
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
                GoalField(value: vm.goals.weeklyCardioMinutes,
                          maxDigits: 4, isLocked: isEditing) {
                    vm.setWeeklyCardioGoal($0)
                }
            }
        }
    }
}

/// One goal's number field. Backed by the text being typed rather than a
/// formatted number: a `TextField(value:format:)` only commits when focus
/// ends (a number pad has no return key) and doesn't redraw while focused, so
/// a clamped value could sit on screen as something else. Here every keystroke
/// is filtered to digits, cut to `maxDigits` so it can't leave the goal's
/// range, and saved — what you see is what's stored.
///
/// An emptied field saves 0 ("no goal") rather than snapping back to the
/// default, so clearing means what it looks like. Locked while rearranging so
/// a hold on a row lifts it instead of starting to type.
private struct GoalField: View {
    let value: Double
    let maxDigits: Int
    let isLocked: Bool
    let onChange: (Double) -> Void

    @State private var text = ""

    var body: some View {
        TextField("0", text: $text)
            .keyboardType(.numberPad)
            .bpField()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .disabled(isLocked)
            .onAppear { text = String(Int(value)) }
            .onChange(of: text) { _, typed in
                let clean = GoalFieldText.sanitized(typed, maxDigits: maxDigits)
                // Rewriting `text` re-enters this handler once with the clean
                // value, which is then a no-op.
                if clean != typed { text = clean; return }
                // Filling the field on appear lands here too; only a real edit saves.
                let typedValue = Double(clean) ?? 0
                if typedValue != value { onChange(typedValue) }
            }
    }
}
