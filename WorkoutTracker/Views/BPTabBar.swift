//
//  BPTabBar.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/5/26.
//

import SwiftUI

/// The app's top-level destinations. Declaration order is bar order — avatar
/// first puts it bottom-left.
enum AppTab: String, CaseIterable, Identifiable {
    case avatar
    case workout
    case history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .avatar:  "Avatar"
        case .workout: "Workout"
        case .history: "History"
        }
    }

    var systemImage: String {
        switch self {
        case .avatar:  "figure.stand"
        case .workout: "square.grid.2x2"
        case .history: "chart.bar.doc.horizontal"
        }
    }
}

extension EnvironmentValues {
    /// Bumped each time the user taps the tab they're already on. A screen
    /// that pushes things watches it with `.onChange` and pops back.
    ///
    /// In the environment rather than passed down: the Workout tab's pushes
    /// live two and three views deep (Start → library, log → lift history),
    /// and each owner just reads it. A counter, not a Bool, so every tap means
    /// "pop" once with nothing to reset. `Main` keeps one per tab, so
    /// re-tapping History never yanks the Workout tab out from under you.
    @Entry var tabReselects = 0
}

/// Hand-drawn replacement for the system tab bar.
///
/// iOS 26's tab bar is a floating translucent capsule — the opposite of this
/// theme — and it can't be restyled far enough, so it's hidden and this stands
/// in. Flat, hard-edged, hairline on top, active tab marked by a solid cyan bar.
struct BPTabBar: View {

    @Binding var selection: AppTab
    /// Tapping the tab you're already on — the iOS convention for "take me
    /// back to the top of this tab". The owner decides what that means per tab.
    var onReselect: (AppTab) -> Void = { _ in }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                Button {
                    if tab == selection {
                        onReselect(tab)
                    } else {
                        withAnimation(.snappy(duration: 0.18)) { selection = tab }
                    }
                } label: {
                    item(for: tab)
                }
                .buttonStyle(.plain)
            }
        }
        .background(alignment: .top) { BPRule() }
        // The fill has to bleed past the bottom safe area or the home-indicator
        // strip shows the grid through it.
        .background(BP.Color.base.opacity(0.96).ignoresSafeArea(edges: .bottom))
    }

    private func item(for tab: AppTab) -> some View {
        let isActive = tab == selection

        return VStack(spacing: BP.Space.xs) {
            // Marker sits flush with the top rule; kept in the layout at zero
            // opacity when inactive so tabs don't shift as you switch.
            Rectangle()
                .fill(BP.Color.accent)
                .frame(height: 2)
                .opacity(isActive ? 1 : 0)

            Image(systemName: tab.systemImage)
                .font(.system(size: 15, weight: .medium))

            Text(tab.title)
                .font(BP.Font.micro)
                .textCase(.uppercase)
                .tracking(1.4)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(isActive ? BP.Color.accent : BP.Color.textTertiary)
        .padding(.bottom, BP.Space.sm)
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }
}

#Preview {
    VStack {
        Spacer()
        BPTabBar(selection: .constant(.workout))
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .bpScreen()
}
