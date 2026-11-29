//
//  WeeklySetsView.swift
//  WorkoutTracker
//

import SwiftUI

/// Sets per muscle this Sunday–Saturday week, beside last week's and the
/// goal. Last week is the number to mimic; the goal is the floor that keeps a
/// bad week from setting a low bar, so CUR is tinted by progress toward the
/// goal, not toward last week.
///
/// Live: CUR counts the session in progress too, and since the view model is
/// `@Observable` the rows move as sets are logged.
///
/// Row layout is shared with Weekly Goals — see `WeeklyMuscleTable.swift`.
struct WeeklySetsView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var isEditing = false
    @State private var reorder = BPReorder()

    private let calendar = TrainingWeek.calendar()
    private let column = [GridItem(.flexible())]

    var body: some View {
        let thisWeek = TrainingWeek.interval(containing: .now, calendar: calendar)
        let lastWeek = TrainingWeek.previous(thisWeek, calendar: calendar)
        // Finished sessions only for last week; this week also counts the one
        // being logged, which is what makes the screen live.
        let last = vm.workouts.setsByMuscle(in: lastWeek)
        let current = vm.trainedSessions.setsByMuscle(in: thisWeek)

        ScrollView {
            VStack(spacing: BP.Space.sm) {
                captions
                rows(last: last, current: current)
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .scrollDisabled(reorder.isDragging)
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Weekly Sets",
                     subtitle: isEditing ? "Hold a row to reorder" : rangeText(thisWeek),
                     onBack: { dismiss() }) {
                BPEditToggle(isEditing: $isEditing)
            }
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    /// `Nov 22 – Nov 28`: the end shown is Saturday, the last day *in* the
    /// week, not the interval's exclusive Sunday end.
    private func rangeText(_ week: DateInterval) -> String {
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        let saturday = calendar.date(byAdding: .day, value: -1, to: week.end) ?? week.end
        return "\(week.start.formatted(style)) – \(saturday.formatted(style))"
    }

    // MARK: - Table

    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    /// Padded like a well so the captions sit over the numbers below them.
    private var captions: some View {
        HStack(spacing: BP.Space.sm) {
            if !isStacked {
                WeeklyCaption("Muscle")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            WeeklyColumns(isStacked: isStacked) {
                WeeklyCaption("Last")
                WeeklyCaption("Cur")
                WeeklyCaption("Goal")
            }
        }
        .padding(.horizontal, BP.Space.sm)
    }

    private func rows(last: [MuscleGroup: Double], current: [MuscleGroup: Double]) -> some View {
        let order = vm.weeklySetsOrder.map(\.rawValue)

        return LazyVGrid(columns: column, spacing: BP.Space.sm) {
            ForEach(Array(vm.weeklySetsOrder.enumerated()), id: \.element) { index, muscle in
                BPReorderCell(id: muscle.rawValue,
                              order: order,
                              isEditing: isEditing,
                              seed: Double(index % 3) / 3,
                              reorder: reorder,
                              onMove: { vm.moveWeeklySetsMuscle(from: $0, to: $1) }) {
                    row(muscle,
                        last: last[muscle] ?? 0,
                        current: current[muscle] ?? 0,
                        goal: vm.goals.weeklySetGoal(for: muscle))
                }
            }
        }
        .bpReorderSpace(reorder)
    }

    private func row(_ muscle: MuscleGroup, last: Double, current: Double, goal: Double) -> some View {
        WeeklyMuscleRow(name: muscle.displayName, isStacked: isStacked) {
            WeeklyColumns(isStacked: isStacked) {
                figure(last, color: BP.Color.textSecondary)
                // Uncoloured when there's no goal to measure against.
                figure(current, color: GoalProgress(current: current, goal: goal)?.color
                                        ?? BP.Color.textPrimary)
                figure(goal, color: BP.Color.textTertiary)
            }
        }
    }

    private func figure(_ value: Double, color: Color) -> some View {
        Text(value.setCountText)
            .font(BP.Font.readout)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}
