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
        }
    }
}
