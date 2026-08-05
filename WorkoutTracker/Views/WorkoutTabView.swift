//
//  WorkoutTabView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// Router for the Workout tab. `activeWorkout` being nil or not is the entire
/// state machine: start a session and this flips to the logging screen, finish
/// or cancel and it flips back.
struct WorkoutTabView: View {

    @Environment(WorkoutViewModel.self) private var vm

    var body: some View {
        if vm.activeWorkout == nil {
            StartWorkoutView()
        } else {
            ActiveWorkoutView()
        }
    }
}

#Preview {
    WorkoutTabView()
        .environment(WorkoutViewModel())
}
