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
        .confirmationDialog(
            "Delete this workout?",
            isPresented: .init(get: { pendingDeletion != nil },
                               set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let pendingDeletion { vm.delete(pendingDeletion.id) }
                pendingDeletion = nil
            }
            Button("Cancel", role: .cancel) { pendingDeletion = nil }
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: BP.Space.md) {
                ForEach(vm.recentWorkouts) { workout in
                    NavigationLink {
                        WorkoutDetailView(workout: workout)
                    } label: {
                        row(for: workout)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
    }

    private func row(for workout: Workout) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                Text(workout.split.displayName)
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
