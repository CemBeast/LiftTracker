//
//  StartWorkoutView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// Shown in the Workout tab when no session is in progress.
/// Tapping a split starts the workout immediately — no confirm step.
struct StartWorkoutView: View {

    @Environment(WorkoutViewModel.self) private var vm

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Split.allCases, id: \.self) { split in
                        Button {
                            vm.startWorkout(split: split)
                        } label: {
                            card(for: split)
                        }
                        .buttonStyle(.plain)   // keep the card styling, drop the blue tint
                    }
                }
                .padding()
            }
            .navigationTitle("Start Workout")
        }
    }

    private func card(for split: Split) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(split.displayName)
                .font(.headline)
            Text(muscleSummary(for: split))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func muscleSummary(for split: Split) -> String {
        if split.muscleGroups.count == MuscleGroup.allCases.count {
            return "Everything"
        }
        return split.muscleGroups.map(\.displayName).joined(separator: ", ")
    }
}

#Preview {
    StartWorkoutView()
        .environment(WorkoutViewModel())
}
