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

    /// Two columns on every iPhone. `.adaptive` with a 150pt minimum lands on
    /// two from an SE through a Pro Max, so the layout never reshuffles between
    /// devices — one shape to design against instead of three.
    private let columns = [GridItem(.adaptive(minimum: 150), spacing: BP.Space.md)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: BP.Space.md) {
                    ForEach(Array(Split.allCases.enumerated()), id: \.element) { index, split in
                        Button {
                            vm.startWorkout(split: split)
                        } label: {
                            card(for: split, index: index + 1)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BP.Space.lg)
                .padding(.vertical, BP.Space.md)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                BPHeader(title: "Start", subtitle: "Select a split") {
                    BPStamp(text: Date.now.bpStamp)
                }
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func card(for split: Split, index: Int) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {

            // Index / count line — the drafting-sheet touch that makes the card
            // read as a catalogued item rather than a button.
            HStack(spacing: BP.Space.xs) {
                Text(String(format: "%02d", index))
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent.opacity(0.75))
                Spacer(minLength: 0)
                Text("\(split.muscleGroups.count) GRP")
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textTertiary)
                    .lineLimit(1)
            }

            Text(split.displayName)
                .font(BP.Font.heading)
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(BP.Color.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)

            BPRule(faint: true)

            Text(muscleSummary(for: split))
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        // maxHeight fills the row's height, so both cards in a row match even
        // when one has a longer muscle list.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .bpPanel()
        .bpCornerMarks()
    }

    private func muscleSummary(for split: Split) -> String {
        if split.muscleGroups.count == MuscleGroup.allCases.count {
            return "All groups"
        }
        return split.muscleGroups.map(\.displayName).joined(separator: " · ")
    }
}

#Preview {
    StartWorkoutView()
        .environment(WorkoutViewModel())
}
