//
//  Main.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/15/26.
//

import SwiftUI

struct Main: View {

    @Environment(WorkoutViewModel.self) private var vm

    @State private var tab: AppTab = .workout
    /// How many times each tab has been re-tapped; handed to that tab as
    /// `\.tabReselects`, and its screens pop to their root on change.
    @State private var reselects: [AppTab: Int] = [:]

    var body: some View {
        // Still a real TabView, just with its own bar hidden: switching with a
        // plain `switch` would tear down the other screen and lose its state
        // (which exercises you'd collapsed, how far you'd scrolled). TabView
        // keeps both alive; BPTabBar only drives the selection.
        // A VStack rather than `.safeAreaInset(edge: .bottom)` on the TabView:
        // the inset did not shrink the tab content region, so a screen with its
        // own bottom bar (the active workout's Discard/Finish) drew underneath
        // this one. Stacking hands the TabView a region that genuinely ends
        // where the tab bar starts, and inner insets then sit on top of it.
        VStack(spacing: 0) {
            TabView(selection: $tab) {
                Tab(value: AppTab.avatar) {
                    AvatarView()
                        .toolbar(.hidden, for: .tabBar)
                        .environment(\.tabReselects, reselects[.avatar, default: 0])
                }
                Tab(value: AppTab.workout) {
                    WorkoutTabView()
                        .toolbar(.hidden, for: .tabBar)
                        .environment(\.tabReselects, reselects[.workout, default: 0])
                }
                Tab(value: AppTab.history) {
                    WorkoutHistoryView()
                        .toolbar(.hidden, for: .tabBar)
                        .environment(\.tabReselects, reselects[.history, default: 0])
                }
            }

            BPTabBar(selection: $tab) { reselected in
                reselects[reselected, default: 0] += 1
            }
        }
        // The grid is *not* applied here: a NavigationStack paints its own
        // opaque background over anything behind it, so each screen calls
        // `.bpScreen()` inside its own stack instead.
        .tint(BP.Color.accent)
        // Tab bar included. Not `opaque:` — that fills the tab bar's icons and
        // labels in as solid blocks. `base` behind it is what the blur's soft
        // outer edge fades into.
        .blur(radius: vm.finishedSummary == nil ? 0 : BP.Backdrop.blur)
        .background(BP.Color.base.ignoresSafeArea())
        .animation(.snappy(duration: 0.18), value: vm.finishedSummary == nil)
        // Here rather than in the Workout tab: finishing swaps that tab's whole
        // screen, and a cover attached to the outgoing one would go with it.
        .fullScreenCover(item: finishedSummary.withoutAnimation) { summary in
            WorkoutCompleteView(summary: summary)
                .presentationBackground(.clear)
        }
    }

    private var finishedSummary: Binding<WorkoutSummary?> {
        Binding(get: { vm.finishedSummary },
                set: { if $0 == nil { vm.closeSummary() } })
    }
}

#Preview {
    Main()
        .environment(WorkoutViewModel())
}
