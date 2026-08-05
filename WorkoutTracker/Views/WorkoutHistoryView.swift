//
//  WorkoutHistoryView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/23/26.
//

import SwiftUI

struct WorkoutHistoryView : View {
    
    @Environment(WorkoutViewModel.self) private var vm
    
    var body : some View {
        List(vm.recentWorkouts) { workout in
            Text("\(workout.split.rawValue) on \(workout.date, style: .date)") // styles .date July 23 2001, .time, .relative 2 days ago
        }
    }
}

