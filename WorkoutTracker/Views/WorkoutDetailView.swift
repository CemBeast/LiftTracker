//
//  WorkoutDetailView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/5/26.
//

import SwiftUI

/// A finished workout, read back exercise by exercise.
///
/// Uses the same `ExerciseHeader` as the active workout on purpose: an exercise
/// and its sets look and behave the same whether you're logging it or reviewing
/// it, so tapping the name folds it open or shut in both places.
struct WorkoutDetailView: View {

    let workout: Workout

    @Environment(\.dismiss) private var dismiss

    /// Starts fully collapsed — the point of this screen is to scan the day's
    /// exercises first, then open the one you care about. The active workout
    /// tracks the inverse (collapsed ids) because there a new exercise should
    /// arrive open.
    @State private var expanded: Set<UUID> = []

    var body: some View {
        ScrollView {
            LazyVStack(spacing: BP.Space.md) {
                ForEach(workout.entries) { entry in
                    panel(for: entry)
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: workout.split.displayName,
                     subtitle: subtitle,
                     onBack: { dismiss() }) {
                BPStamp(text: workout.date.bpStamp)
            }
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private var subtitle: String {
        var parts = ["\(workout.entries.count) ex", "\(workout.entries.setCount) sets"]
        if workout.entries.volume > 0 {
            parts.append("\(workout.entries.volume.formatted(.number.precision(.fractionLength(0)))) lb")
        }
        return parts.joined(separator: " · ")
    }

    private func panel(for entry: ExerciseEntry) -> some View {
        let isExpanded = expanded.contains(entry.id)

        return VStack(alignment: .leading, spacing: BP.Space.sm) {
            ExerciseHeader(
                name: entry.exercise.name,
                // Unlike the logging screen, the summary stays visible while
                // collapsed — here it's the whole point of the row.
                detail: detail(for: entry),
                isExpanded: isExpanded,
                toggle: {
                    withAnimation(.snappy(duration: 0.2)) {
                        if isExpanded {
                            expanded.remove(entry.id)
                        } else {
                            expanded.insert(entry.id)
                        }
                    }
                }
            )

            if isExpanded {
                BPRule(faint: true)

                ForEach(Array(entry.sets.enumerated()), id: \.element.id) { index, set in
                    SetReadout(number: index + 1, set: set)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
        .bpCornerMarks(isExpanded ? BP.Color.accent : BP.Color.accent.opacity(0.4))
    }

    /// "3 sets · 3,030 lb" — enough to decide whether to open the row.
    private func detail(for entry: ExerciseEntry) -> String {
        var parts = ["\(entry.sets.count) \(entry.sets.count == 1 ? "set" : "sets")"]
        if [entry].volume > 0 {
            parts.append("\([entry].volume.formatted(.number.precision(.fractionLength(0)))) lb")
        }
        return parts.joined(separator: " · ")
    }
}
