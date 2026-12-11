//
//  GoalsView.swift
//  WorkoutTracker
//

import SwiftUI

/// The sections of the Goals hub, in the order shown.
///
/// Same shape as `AdvancedMetric`: a new section is a case here plus an arm in
/// `GoalsView.destination`, and an unbuilt one shows as a dimmed SOON panel.
/// Measurements live here rather than on a tile of their own — people
/// measure over long spans, not daily.
enum GoalSection: String, CaseIterable, Identifiable {
    case body
    case lifts
    case weekly
    case measurements

    var id: String { rawValue }

    var title: String {
        switch self {
        case .body:         "Body"
        case .lifts:        "Lifts"
        case .weekly:       "Weekly"
        case .measurements: "Measurements"
        }
    }

    var subtitle: String {
        switch self {
        case .body:         "Diet, body weight and body fat vs goal"
        case .lifts:        "Targets per lift: weight × reps or hold time"
        case .weekly:       "Sets per muscle and cardio minutes each week"
        case .measurements: "Weight, body fat and tape sizes over time"
        }
    }

    /// SF Symbol name.
    var glyph: String {
        switch self {
        case .body:         "figure.stand"
        case .lifts:        "dumbbell"
        case .weekly:       "calendar"
        case .measurements: "ruler"
        }
    }

    var isAvailable: Bool {
        switch self {
        case .body, .weekly, .measurements: true
        case .lifts:                        false
        }
    }
}

/// A column of panels, one per `GoalSection`. Pushed from the History tile.
struct GoalsView: View {

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: BP.Space.md) {
                ForEach(GoalSection.allCases) { section in
                    let panel = HubPanel(glyph: section.glyph, title: section.title,
                                         subtitle: section.subtitle,
                                         isAvailable: section.isAvailable)
                    if section.isAvailable {
                        // A destination link for the same reason as on
                        // Advanced Metrics: History's typed path drops values
                        // of any other type.
                        NavigationLink {
                            destination(section)
                        } label: {
                            panel.bpCornerMarks()
                        }
                        .buttonStyle(.plain)
                    } else {
                        panel
                    }
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Goals", onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private func destination(_ section: GoalSection) -> some View {
        switch section {
        case .weekly:       WeeklyGoalsView()
        case .measurements: MeasurementsView()
        case .body:         BodyGoalsView()
        // Not reachable while `isAvailable` is false; a slot for the next step.
        case .lifts:        EmptyView()
        }
    }
}
