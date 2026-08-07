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
        }
    }
}
