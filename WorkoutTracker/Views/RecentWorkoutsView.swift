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

    var body: some View {
        Group {
            if vm.recentWorkouts.isEmpty {
                ContentUnavailableView(
                    "No Workouts Yet",
                    systemImage: "figure.strengthtraining.traditional",
                    description: Text("Finished workouts show up here.")
                )
            } else {
                List(vm.recentWorkouts) { workout in
                    row(for: workout)
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                vm.delete(workout.id)
                            }
                        }
                }
            }
        }
        .navigationTitle("Recent")
    }

    private func row(for workout: Workout) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(workout.split.displayName)
                .font(.headline)
            // styles .date July 23 2001, .time, .relative 2 days ago
            Text(workout.date, style: .date)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(summary(for: workout))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    private func summary(for workout: Workout) -> String {
        let exercises = workout.entries.count
        let sets = workout.entries.reduce(0) { $0 + $1.sets.count }
        return "\(exercises) \(exercises == 1 ? "exercise" : "exercises")"
             + " · \(sets) \(sets == 1 ? "set" : "sets")"
    }
}

#Preview {
    NavigationStack {
        RecentWorkoutsView()
            .environment(WorkoutViewModel())
    }
}
