//
//  SetRow.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// One editable set inside the active workout.
///
/// `activeWorkout` is `private(set)` on the view model, so these text fields
/// can't bind straight to the model. Each field builds a `Binding` whose setter
/// calls `vm.updateSet` instead — a little more code, but it means every edit
/// goes through the view model and gets autosaved.
struct SetRow: View {

    let number: Int
    let set: WorkoutSet
    let entryID: UUID

    @Environment(WorkoutViewModel.self) private var vm

    var body: some View {
        HStack(spacing: 8) {
            Text("\(number)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 18, alignment: .leading)

            fields

            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var fields: some View {
        switch set.kind {
        case .weighted:
            TextField("0", value: weight, format: .number)
                .keyboardType(.decimalPad)
                .frame(width: 62)
            Text("lb")
                .foregroundStyle(.secondary)
            Text("×")
                .foregroundStyle(.tertiary)
            TextField("0", value: reps, format: .number)
                .keyboardType(.numberPad)
                .frame(width: 40)
            Text("reps")
                .foregroundStyle(.secondary)

        case .bodyweight:
            TextField("0", value: reps, format: .number)
                .keyboardType(.numberPad)
                .frame(width: 40)
            Text("reps")
                .foregroundStyle(.secondary)

        case .timed:
            TextField("0", value: seconds, format: .number)
                .keyboardType(.numberPad)
                .frame(width: 62)
            Text("seconds")
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Bindings into the associated values of SetKind

    private var weight: Binding<Double> {
        Binding {
            if case .weighted(let weight, _) = set.kind { return weight }
            return 0
        } set: { newValue in
            guard case .weighted(_, let reps) = set.kind else { return }
            vm.updateSet(set.id, inEntry: entryID, to: .weighted(weight: newValue, reps: reps))
        }
    }

    private var reps: Binding<Int> {
        Binding {
            switch set.kind {
            case .weighted(_, let reps): return reps
            case .bodyweight(let reps):  return reps
            case .timed:                 return 0
            }
        } set: { newValue in
            switch set.kind {
            case .weighted(let weight, _):
                vm.updateSet(set.id, inEntry: entryID, to: .weighted(weight: weight, reps: newValue))
            case .bodyweight:
                vm.updateSet(set.id, inEntry: entryID, to: .bodyweight(reps: newValue))
            case .timed:
                break   // timed sets have no reps
            }
        }
    }

    private var seconds: Binding<Double> {
        Binding {
            if case .timed(let seconds) = set.kind { return seconds }
            return 0
        } set: { newValue in
            guard case .timed = set.kind else { return }
            vm.updateSet(set.id, inEntry: entryID, to: .timed(seconds: newValue))
        }
    }
}
