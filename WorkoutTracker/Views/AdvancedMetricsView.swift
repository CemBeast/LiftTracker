//
//  AdvancedMetricsView.swift
//  WorkoutTracker
//

import SwiftUI

/// Every screen the Advanced Metrics hub can open, in the order shown.
///
/// The hub is built entirely from this enum, so it's the one place to change:
/// a new metric is a case here plus an arm in `AdvancedMetricsView.destination`;
/// reordering is moving a case; a metric that isn't built yet sets
/// `isAvailable` false and shows as a dimmed SOON row — the hub doubles as the
/// to-do list. The History tile lists these titles too, so it stays in step.
enum AdvancedMetric: String, CaseIterable, Identifiable {
    case weeklySets
    case neglectedMuscles

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weeklySets:       "Weekly Sets"
        case .neglectedMuscles: "Neglected Muscles"
        }
    }

    var subtitle: String {
        switch self {
        case .weeklySets:       "Sets per muscle, this week vs last"
        case .neglectedMuscles: "Muscles you haven't trained lately"
        }
    }

    /// SF Symbol name.
    var glyph: String {
        switch self {
        case .weeklySets:       "chart.bar.doc.horizontal"
        case .neglectedMuscles: "figure.strengthtraining.traditional"
        }
    }

    var isAvailable: Bool {
        switch self {
        case .weeklySets:       true
        case .neglectedMuscles: false
        }
    }
}

/// A column of buttons, one per `AdvancedMetric`. Pushed from the History tile.
struct AdvancedMetricsView: View {

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: BP.Space.md) {
                ForEach(AdvancedMetric.allCases) { metric in
                    if metric.isAvailable {
                        // A destination link, not `NavigationLink(value:)`:
                        // History's path is typed to its own `Route`s and
                        // silently drops a value of any other type, so a
                        // value link here does nothing on tap.
                        NavigationLink {
                            destination(metric)
                        } label: {
                            panel(metric).bpCornerMarks()
                        }
                        .buttonStyle(.plain)
                    } else {
                        panel(metric)
                    }
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Advanced Metrics", onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    /// The hub owns its destinations, so adding a metric never touches the
    /// History screen's routes.
    @ViewBuilder
    private func destination(_ metric: AdvancedMetric) -> some View {
        switch metric {
        case .weeklySets:       WeeklySetsView()
        // Not reachable while `isAvailable` is false; here so the switch is
        // exhaustive and the next screen has an obvious slot.
        case .neglectedMuscles: EmptyView()
        }
    }

    /// Icon, title and one line of what it shows. An unbuilt metric is the
    /// same panel in tertiary grey with a SOON tag and no action.
    private func panel(_ metric: AdvancedMetric) -> some View {
        let tint = metric.isAvailable ? BP.Color.accent.opacity(0.85) : BP.Color.textTertiary

        return HStack(spacing: BP.Space.md) {
            Image(systemName: metric.glyph)
                .font(BP.Font.title)
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: BP.Space.xs) {
                HStack(spacing: BP.Space.sm) {
                    Text(metric.title.uppercased())
                        .font(BP.Font.heading)
                        .foregroundStyle(metric.isAvailable ? BP.Color.textPrimary
                                                            : BP.Color.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)

                    if !metric.isAvailable {
                        Text("Soon").bpLabel(BP.Color.textTertiary)
                    }
                }

                Text(metric.subtitle)
                    .font(BP.Font.micro)
                    .foregroundStyle(metric.isAvailable ? BP.Color.textSecondary
                                                        : BP.Color.textTertiary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)
        }
        .bpPanel()
        .contentShape(.rect)
    }
}
