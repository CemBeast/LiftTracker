//
//  Main.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/15/26.
//

import SwiftUI

struct Main: View {
    var body: some View {
        TabView {
            Tab("Workout", systemImage: "figure.strengthtraining.traditional") {
                WorkoutTabView()
            }
            Tab("History", systemImage: "book") {
                WorkoutHistoryView()
            }
        }
    }
}

#Preview {
    Main()
        .environment(WorkoutViewModel())
}
