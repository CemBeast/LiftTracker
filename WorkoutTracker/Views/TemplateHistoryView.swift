//
//  TemplateHistoryView.swift
//  WorkoutTracker
//

import SwiftUI

/// Pushed from the "Workouts" tile on the History screen: every template
/// you've followed, each opening a comparison of its sessions.
///
/// Listed from history (`templateHistories`) rather than the Start screen's
/// templates, so a deleted template's sessions stay comparable.
struct TemplateHistoryView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let histories = vm.workouts.templateHistories

        Group {
            if histories.isEmpty {
                BPEmptyState(title: "No Template Sessions",
                             message: "Start a workout from a template. Do it twice and you can compare the two here.")
            } else {
                list(histories)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Workouts",
                     subtitle: "\(vm.workouts.count) sessions · compare by template",
                     onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func list(_ histories: [TemplateHistory]) -> some View {
        // Ranked on the whole history, as Recent and the calendar do, so a
        // split's colour is the same here as everywhere else.
        let palette = SplitPalette(vm.workouts)

        return ScrollView {
            LazyVStack(spacing: BP.Space.md) {
                ForEach(histories) { history in
                    if history.isComparable {
                        NavigationLink {
                            TemplateComparisonView(templateID: history.id)
                        } label: {
                            card(history, palette: palette)
                        }
                        .buttonStyle(.plain)
                    } else {
                        card(history, palette: palette)
                    }
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
    }

    private func card(_ history: TemplateHistory, palette: SplitPalette) -> some View {
        let count = history.sessions.count

        return VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                SplitSwatch(split: history.split, palette: palette)

                Text(history.name)
                    .font(BP.Font.heading)
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer(minLength: 0)

                Text(history.sessions[0].date.bpStamp)
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent.opacity(0.8))
            }

            BPRule(faint: true)

            HStack(spacing: BP.Space.md) {
                Text("\(count) \(count == 1 ? "session" : "sessions")")
                    .bpLabel(BP.Color.textTertiary)
                Spacer(minLength: 0)
                // Only a comparable card gets the "opens" cue; a lone
                // session says what it's waiting for instead.
                if history.isComparable {
                    Text("Compare [>]").bpLabel(BP.Color.accent)
                } else {
                    Text("Log again to compare").bpLabel(BP.Color.textTertiary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
        .bpCornerMarks()
        .opacity(history.isComparable ? 1 : 0.6)
    }
}

#Preview {
    NavigationStack {
        TemplateHistoryView()
            .environment(WorkoutViewModel())
    }
}
