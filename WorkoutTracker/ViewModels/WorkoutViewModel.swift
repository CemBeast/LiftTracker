//
//  WorkoutViewModel.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/23/26.
//

import SwiftUI
import Foundation
import Observation


// use @Observable instead of inheriting from ObservableObject as it saves everything as @Published
@Observable final class WorkoutViewModel {
    
    private(set) var workouts: [Workout] = []
    private let fileURL: URL

    init() {
        let folder = URL.documentsDirectory
        fileURL = folder.appending(path: "workouts.json")
        load() // pull saved data on startup
    }
    
    private func save() {
        do {
            let data = try JSONEncoder().encode(workouts)
            try data.write(to: fileURL)
        } catch {
            print("Couldn't save: \(error)")
        }
    }
    
    private func load() {
        do {
            let data = try Data(contentsOf: fileURL)
            workouts = try JSONDecoder().decode([Workout].self, from: data)
        } catch {
            // no history
            workouts = []
        }
    }
    
    func add(_ workout: Workout) {
        workouts.append(workout)
        save()
    }
    
    func delete(at offsets: IndexSet) {
        workouts.remove(atOffsets: offsets)
        save()
    }
    
    
    
    
    // computed property for sorting recent workous
    var recentWorkouts: [Workout] {
        workouts.sorted { $0.date > $1.date}
    }
    
}
