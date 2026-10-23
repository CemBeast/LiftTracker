//
//  WorkoutTrackerApp.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/15/26.
//

import SwiftUI

@main
struct WorkoutTrackerApp: App {
    
    @State private var vm = WorkoutViewModel()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(vm)
                // Every surface is a hard-coded blueprint color, but system
                // chrome we don't draw — keyboards, sheets, the caret — still
                // follows the color scheme. Pinning it dark keeps those from
                // flashing white on a light-mode device.
                .preferredColorScheme(.dark)
                // Number pads have no return key, so dragging the content down
                // is the way out. Set once here: it flows through the
                // environment to every ScrollView in the app, sheets included,
                // so new fields get it without remembering to.
                .scrollDismissesKeyboard(.interactively)
                // Green accent app-wide while a session runs. `initial` covers
                // relaunching into a session left over from a force-quit.
                .onChange(of: vm.activeWorkout != nil, initial: true) { _, isLive in
                    withAnimation(.easeInOut(duration: 0.35)) {
                        BPTheme.shared.isLive = isLive
                    }
                }
        }
    }
}
