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

    /// Whether this exercise is showing its belt-weight column.
    ///
    /// Decided per *entry* rather than per set, and owned by the parent: if one
    /// set of dips has a 45 on the belt, every row in that panel shows the
    /// field, even the ones sitting at zero. Otherwise a single unweighted set
    /// would shunt its reps out of the column the others line up in — and
    /// columns lining up is the entire point of the monospaced type.
    let showsAdded: Bool
    /// Called by `[+WT]`, which opens the column for the whole exercise.
    let revealAdded: () -> Void

    @Environment(WorkoutViewModel.self) private var vm

    var body: some View {
        HStack(spacing: BP.Space.sm) {
            Text(String(format: "%02d", number))
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.accent.opacity(0.7))
                .frame(width: 22, alignment: .leading)

            fields

            Spacer(minLength: 0)

            // Kept out of `fields` and past the spacer so revealing the weight
            // doesn't shove the reps field sideways.
            if set.kind.takesAddedWeight && !showsAdded {
                Button(action: revealAdded) {
                    Text("[+WT]")
                        .bpLabel(BP.Color.textTertiary)
                        .frame(height: 28)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }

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
            separator("×")
            TextField("0", value: reps, format: .number)
                .keyboardType(.numberPad)
                .bpField(width: 40)
            unit("reps")

        case .bodyweight:
            if showsAdded {
                addedField
                separator("×")
            }
            TextField("0", value: reps, format: .number)
                .keyboardType(.numberPad)
                .bpField(width: 40)
            unit("reps")

        case .timed:
            if showsAdded {
                addedField
                separator("·")
            }
            TextField("0", value: seconds, format: .number)
                .keyboardType(.numberPad)
                .bpField(width: 62)
            unit("sec")
        }
    }

    /// Belt weight, signed — the same field serves a dip belt and the assisted
    /// pull-up machine.
    ///
    /// `.numbersAndPunctuation` rather than the `.decimalPad` the other fields
    /// use, because the decimal pad has no minus key and there'd be no way to
    /// type an assisted set at all.
    private var addedField: some View {
        Group {
            TextField("0", value: added, format: .number.sign(strategy: .always()))
                .keyboardType(.numbersAndPunctuation)
                .bpField(width: 58)
            unit("lb")
        }
    }

    /// Note: this is a modifier rather than a `field(value:)` helper because
    /// `.number` resolves to a different FormatStyle per numeric type, so it
    /// can't be passed through a generic `Binding<V: Numeric>`.
    private func unit(_ text: String) -> some View {
        Text(text)
            .bpLabel(BP.Color.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private func separator(_ text: String) -> some View {
        Text(text)
            .font(BP.Font.body)
            .foregroundStyle(BP.Color.textTertiary)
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
            case .weighted(_, let reps):   return reps
            case .bodyweight(let reps, _): return reps
            case .timed:                   return 0
            }
        } set: { newValue in
            switch set.kind {
            case .weighted(let weight, _):
                vm.updateSet(set.id, inEntry: entryID, to: .weighted(weight: weight, reps: newValue))
            case .bodyweight(_, let added):
                vm.updateSet(set.id, inEntry: entryID, to: .bodyweight(reps: newValue, added: added))
            case .timed:
                break   // timed sets have no reps
            }
        }
    }

    private var seconds: Binding<Double> {
        Binding {
            if case .timed(let seconds, _) = set.kind { return seconds }
            return 0
        } set: { newValue in
            guard case .timed(_, let added) = set.kind else { return }
            vm.updateSet(set.id, inEntry: entryID, to: .timed(seconds: newValue, added: added))
        }
    }

    private var added: Binding<Double> {
        Binding { set.kind.added } set: { newValue in
            vm.updateSet(set.id, inEntry: entryID, to: set.kind.settingAdded(newValue))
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
