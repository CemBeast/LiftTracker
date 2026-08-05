//
//  WorkoutHistoryView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/23/26.
//

import SwiftUI

struct WorkoutHistoryView : View {

    @Environment(WorkoutViewModel.self) private var vm

    @State private var showingRecent = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body : some View {
        NavigationStack {
            ScrollView {
                grid
            }
            .navigationDestination(isPresented: $showingRecent) {
                RecentWorkoutsView()
            }
        }
    }

    // MARK: - Stat grid
    // Front end only, apart from the workout count and the Recent tile.

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: 12) {

            // Top left — how many workouts logged, all time.
            HistoryTile(title: "Workouts", systemImage: "checkmark.seal") {
                TileValue(value: "\(vm.workouts.count)",
                          unit: vm.workouts.count == 1 ? "session" : "sessions")
            }

            // Top right — TODO: calendar screen, days marked and colored by split.
            HistoryTile(title: "Calendar", systemImage: "calendar", action: {}) {
                Image(systemName: "calendar")
                    .font(.system(size: 42))
                    .foregroundStyle(.tint)
            }

            // Middle left — the full list of finished workouts.
            HistoryTile(title: "Recent", systemImage: "clock.arrow.circlepath",
                        action: { showingRecent = true }) {
                Image(systemName: "list.bullet.rectangle.portrait")
                    .font(.system(size: 42))
                    .foregroundStyle(.tint)
            }

            // Middle right — TODO: real pie of split percentages (Swift Charts).
            HistoryTile(title: "Split Mix", systemImage: "chart.pie", action: {}) {
                pieChartPlaceholder
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            // Bottom left — TODO: sum weight × reps across all history.
            HistoryTile(title: "Total Volume", systemImage: "scalemass") {
                TileValue(value: "—", unit: "lb")
            }

            // Bottom right — TODO: pick an exercise, see every logged set for
            // it with date, weight and reps.
            HistoryTile(title: "By Exercise", systemImage: "chart.xyaxis.line", action: {}) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 42))
                    .foregroundStyle(.tint)
            }
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    /// Static stand-in so the tile has the right shape and weight on screen.
    private var pieChartPlaceholder: some View {
        ZStack {
            segment(from: 0.00, to: 0.45, color: .blue)
            segment(from: 0.45, to: 0.78, color: .green)
            segment(from: 0.78, to: 1.00, color: .orange)
        }
        .rotationEffect(.degrees(-90))
        .frame(width: 52, height: 52)
    }

    private func segment(from start: CGFloat, to end: CGFloat, color: Color) -> some View {
        Circle()
            .trim(from: start, to: end)
            .stroke(color, style: StrokeStyle(lineWidth: 13, lineCap: .butt))
    }
}

#Preview {
    WorkoutHistoryView()
        .environment(WorkoutViewModel())
}
