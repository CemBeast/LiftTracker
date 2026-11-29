//
//  RecentWorkoutsView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// Pushed from the "Recent" tile on the History screen.
struct RecentWorkoutsView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    /// Set while a delete is awaiting confirmation. A tap is much easier to hit
    /// by accident than the swipe this replaced, so it asks first.
    @State private var pendingDeletion: Workout?

    var body: some View {
        Group {
            if vm.recentWorkouts.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Recent",
                     subtitle: "\(vm.workouts.count) sessions",
                     onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
        .bpConfirm(
            "Delete this workout?",
            message: deletionSummary,
            confirm: "Delete",
            cancel: "Keep",
            isPresented: .init(get: { pendingDeletion != nil },
                               set: { if !$0 { pendingDeletion = nil } })
        ) { [target = pendingDeletion] in
            // Captured, not read: the action runs after the dialog dismisses,
            // and dismissing is what sets `pendingDeletion` back to nil. Reading
            // the state here would always find nil and delete nothing.
            if let target { vm.delete(target.id) }
        }
    }

    /// "Push · 08.05.26 · 12 sets" — names the session being deleted, since the
    /// dialog covers the row you tapped and you can't see it any more.
    private var deletionSummary: String? {
        guard let pendingDeletion else { return nil }
        return [pendingDeletion.split.name,
                pendingDeletion.date.bpStamp,
                "\(pendingDeletion.entries.setCount) sets"].joined(separator: " · ")
    }

    private var list: some View {
        // Built once per render from the full history, not per row — and from
        // `workouts`, not `recentWorkouts`, so colours are ranked exactly as the
        // calendar ranks them and the two screens always agree.
        let palette = SplitPalette(vm.workouts)

        return ScrollView {
            LazyVStack(spacing: BP.Space.md) {
                ForEach(vm.recentWorkouts) { workout in
                    NavigationLink {
                        WorkoutDetailView(workout: workout)
                    } label: {
                        row(for: workout, palette: palette)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
    }

    private func row(for workout: Workout, palette: SplitPalette) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                SplitSwatch(split: workout.split, palette: palette)

                Text(workout.split.name)
                    .font(BP.Font.heading)
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer(minLength: 0)

                Text(workout.date.bpStamp)
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent.opacity(0.8))

                Button {
                    pendingDeletion = workout
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(BP.Color.danger.opacity(0.7))
                        .frame(width: 26, height: 26)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }

            BPRule(faint: true)

            HStack(spacing: BP.Space.md) {
                Text("\(workout.entries.count) ex").bpLabel(BP.Color.textTertiary)
                Text("\(workout.entries.setCount) sets").bpLabel(BP.Color.textTertiary)
                if workout.entries.volume > 0 {
                    Text("\(workout.entries.volume.formatted(.number.precision(.fractionLength(0)))) lb")
                        .bpLabel(BP.Color.textTertiary)
                } else if let time = workout.entries.cardioOnlyTime {
                    Text(time).bpLabel(BP.Color.textTertiary)
                }
                Spacer(minLength: 0)
                Text("[>]")
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
        .bpCornerMarks()
    }

    private var emptyState: some View {
        VStack(spacing: BP.Space.md) {
            Text("No Workouts Yet")
                .font(BP.Font.title)
                .textCase(.uppercase)
                .foregroundStyle(BP.Color.textSecondary)
                .multilineTextAlignment(.center)

            Text("Finished workouts show up here.")
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(BP.Space.xl)
    }
}

#Preview {
    NavigationStack {
        RecentWorkoutsView()
            .environment(WorkoutViewModel())
    }
}
