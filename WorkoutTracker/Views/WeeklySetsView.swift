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
/// Each muscle is its own well rather than a row in one `Grid`, because the
/// rows reorder and a lifted row needs a body of its own. Columns still line
/// up: every number cell takes the same share of the screen's width.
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
                caption("Muscle")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            numberColumns {
                caption("Last")
                caption("Cur")
                caption("Goal")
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

    /// Side by side normally; at accessibility type sizes the name takes a
    /// line of its own, as on Rep Records — four columns can't share an SE there.
    @ViewBuilder
    private func row(_ muscle: MuscleGroup, last: Double, current: Double, goal: Double) -> some View {
        let name = Text(muscle.displayName.uppercased())
            .font(BP.Font.body)
            .foregroundStyle(BP.Color.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, alignment: .leading)

        let numbers = numberColumns {
            figure(last, color: BP.Color.textSecondary)
            // Uncoloured when there's no goal to measure against.
            figure(current, color: GoalProgress(current: current, goal: goal)?.color
                                    ?? BP.Color.textPrimary)
            figure(goal, color: BP.Color.textTertiary)
        }

        Group {
            if isStacked {
                VStack(alignment: .leading, spacing: BP.Space.xs) { name; numbers }
            } else {
                HStack(spacing: BP.Space.sm) { name; numbers }
            }
        }
        .bpWell()
        // So the whole row, not just its text, picks up a reorder hold.
        .contentShape(.rect)
    }

    /// The three number columns. Each is a sixth of the scroll view's width
    /// rather than a fixed width, so they line up row to row, widen on a big
    /// phone, and leave the name the rest. In the stacked layout they spread
    /// across the row instead.
    @ViewBuilder
    private func numberColumns<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if isStacked {
            HStack(spacing: BP.Space.sm) {
                content().frame(maxWidth: .infinity, alignment: .trailing)
            }
        } else {
            HStack(spacing: BP.Space.sm) {
                content()
                    .containerRelativeFrame(.horizontal, count: 6, span: 1, spacing: 0,
                                            alignment: .trailing)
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

    private func caption(_ text: String) -> some View {
        Text(text)
            .bpLabel(BP.Color.textTertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}
