//
//  SetRow.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// One editable set inside the active workout, laid out as a numbered readout.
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
        HStack(spacing: BP.Space.sm) {
            Text(String(format: "%02d", number))
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.accent.opacity(0.7))
                .frame(width: 22, alignment: .leading)

            fields

            Spacer(minLength: 0)

            // Replaces swipe-to-delete: this row no longer lives in a `List`,
            // and an explicit target works the same everywhere it's reused.
            Button {
                vm.deleteSet(set.id, fromEntry: entryID)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(BP.Color.textTertiary)
                    .frame(width: 28, height: 28)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var fields: some View {
        switch set.kind {
        case .weighted:
            TextField("0", value: weight, format: .number)
                .keyboardType(.decimalPad)
                .bpField(width: 62)
            unit("lb")
            Text("×")
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
            TextField("0", value: reps, format: .number)
                .keyboardType(.numberPad)
                .bpField(width: 40)
            unit("reps")

        case .bodyweight:
            TextField("0", value: reps, format: .number)
                .keyboardType(.numberPad)
                .bpField(width: 40)
            unit("reps")

        case .timed:
            TextField("0", value: seconds, format: .number)
                .keyboardType(.numberPad)
                .bpField(width: 62)
            unit("sec")
        }
    }

    /// Note: this is a modifier rather than a `field(value:)` helper because
    /// `.number` resolves to a different FormatStyle per numeric type, so it
    /// can't be passed through a generic `Binding<V: Numeric>`.
    private func unit(_ text: String) -> some View {
        Text(text)
            .bpLabel(BP.Color.textSecondary)
            .lineLimit(1)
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

/// The same row, read-only — used when looking back at a finished workout.
///
/// A separate view rather than a flag on `SetRow`: the editable version needs
/// the view model and an entry id to write through, and history has neither.
struct SetReadout: View {

    let number: Int
    let set: WorkoutSet

    var body: some View {
        HStack(spacing: BP.Space.sm) {
            Text(String(format: "%02d", number))
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.accent.opacity(0.7))
                .frame(width: 22, alignment: .leading)

            Text(set.summary)
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer(minLength: 0)
        }
    }
}
