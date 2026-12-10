//
//  SetRow.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// One editable set, laid out as a numbered readout.
///
/// The row never writes to the model itself. Each field builds a `Binding`
/// whose setter hands the new `SetKind` to `update`, and the owner decides
/// where it lands: the active session (autosaved through the view model) or
/// a past workout's unsaved draft. That's what lets one row serve both.
struct SetRow: View {

    let number: Int
    let set: WorkoutSet

    /// Whether this exercise is showing its belt-weight column.
    ///
    /// Decided per *entry* rather than per set, and owned by the parent: if one
    /// set of dips has a 45 on the belt, every row in that panel shows the
    /// field, even the ones sitting at zero. Otherwise a single unweighted set
    /// would shunt its reps out of the column the others line up in — and
    /// columns lining up is the entire point of the monospaced type.
    /// Switched by the `[+WT]`/`[−WT]` button in the exercise's header.
    let showsAdded: Bool

    /// Whether a cardio set shows its miles field. Comes from the machine
    /// (`CardioCatalog.tracksDistance`), which the set itself doesn't know —
    /// a stair stepper never gets a distance box that would always sit empty.
    var showsDistance: Bool = false

    /// The machine settings this cardio set asks for, from
    /// `CardioCatalog.dials(for:)`. Empty for lifts and dial-less machines.
    var dials: [CardioDial] = []

    /// What this set should aim for, from a template's suggested targets.
    /// Shown as each empty field's dim prompt instead of `0` — a prompt, not
    /// a value: nothing is logged until you type, so a row you skip stays
    /// blank and is dropped at Finish.
    var target: SetKind? = nil

    let update: (SetKind) -> Void
    let delete: () -> Void

    /// Which way the belt-weight toggle points while the field reads zero —
    /// the only state `addedIsNegative` can't derive. See `addedField`.
    /// `nil` until tapped, so an empty field follows the target's sign: an
    /// assisted pull-up target reads `−55`, not `+55`.
    @State private var zeroIsNegative: Bool?

    var body: some View {
        HStack(spacing: BP.Space.sm) {
            Text(String(format: "%02d", number))
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.accent.opacity(0.7))
                .frame(width: 22, alignment: .leading)

            fields

            if target != nil { fillButton }

            Spacer(minLength: 0)

            // Replaces swipe-to-delete: this row no longer lives in a `List`,
            // and an explicit target works the same everywhere it's reused.
            Button(action: delete) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(BP.Color.textTertiary)
                    .frame(width: 28, height: 28)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    /// `→` beside the reps: copies the whole target into the row, so a set
    /// done as suggested is one tap instead of two fields of typing.
    ///
    /// Only on an untouched row: once you've typed anything, the row is
    /// yours, and a tap that overwrote it would throw your numbers away.
    /// Drawn on every row that has a target (every row of a template lift or
    /// none) and faded where it doesn't apply, so the reps column still lines
    /// up down the panel.
    private var fillButton: some View {
        let fill = targetFill
        return Button {
            if let fill { update(fill) }
        } label: {
            Image(systemName: "arrow.right")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(BP.Color.accent)
                .frame(width: 28, height: 28)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(fill == nil ? 0 : 1)
        .disabled(fill == nil)
        .accessibilityLabel("Use suggested target")
    }

    /// What the arrow writes: the target, minus any belt weight while the WT
    /// column is shut — you closed it, so filling it back in (and popping
    /// the column open again) would undo that. Nil unless the row is blank.
    private var targetFill: SetKind? {
        guard let target, set.kind.isBlank else { return nil }
        return showsAdded ? target : target.settingAdded(0)
    }

    @ViewBuilder
    private var fields: some View {
        switch set.kind {
        case .weighted:
            TextField("0", value: weight.zeroAsEmpty, format: .number, prompt: prompt(targetWeight))
                .keyboardType(.decimalPad)
                .bpField(width: 62)
            unit("lb")
            separator("×")
            TextField("0", value: reps.zeroAsEmpty, format: .number, prompt: prompt(target?.count))
                .keyboardType(.numberPad)
                .bpField(width: 40)
            unit("reps")

        case .bodyweight:
            if showsAdded {
                addedField
                separator("×")
            }
            TextField("0", value: reps.zeroAsEmpty, format: .number, prompt: prompt(target?.count))
                .keyboardType(.numberPad)
                .bpField(width: 40)
            unit("reps")

        case .timed:
            if showsAdded {
                addedField
                separator("·")
            }
            TextField("0", value: seconds.zeroAsEmpty, format: .number, prompt: prompt(target?.count))
                .keyboardType(.numberPad)
                .bpField(width: 62)
            unit("sec")

        case .cardio:
            // Dials sit on their own line under time and distance. A treadmill
            // incline row (min, mi, mph, %) is four fields — too wide for an SE
            // on one line, and wrapping only some machines would break the
            // column that time lines up in.
            VStack(alignment: .leading, spacing: BP.Space.xs) {
                HStack(spacing: BP.Space.sm) {
                    // Minutes, not mm:ss: nobody reads a treadmill to the second,
                    // and one number pad beats two. Time comes first because
                    // it's the one every machine has.
                    TextField("0", value: minutes.zeroAsEmpty, format: .number, prompt: Self.zeroPrompt)
                        .keyboardType(.numberPad)
                        .bpField(width: Self.cardioFieldWidth)
                    unit("min")

                    if showsDistance {
                        separator("·")
                        TextField("0", value: miles.zeroAsEmpty, format: .number.precision(.fractionLength(0...2)), prompt: Self.zeroPrompt)
                            .keyboardType(.decimalPad)
                            .bpField(width: Self.cardioFieldWidth)
                        unit("mi")
                    }
                }

                if !dials.isEmpty {
                    HStack(spacing: BP.Space.sm) {
                        ForEach(Array(dials.enumerated()), id: \.element) { index, dial in
                            if index > 0 { separator("·") }
                            dialField(dial)
                            unit(dial.unit)
                        }
                    }
                }
            }
        }
    }

    /// What an empty field shows: a dim `0` the first keystroke replaces,
    /// instead of a real `0` you'd have to delete before typing.
    private static let zeroPrompt = Text("0").foregroundStyle(BP.Color.textTertiary)

    /// An empty field's prompt: the target's number when there is one, in the
    /// same dim ink as the `0` it replaces. Same ink on purpose — it reads as
    /// "not typed yet" either way, and typing over it works the same.
    private func prompt<V: BinaryFloatingPoint>(_ value: V?) -> Text {
        guard let value, value > 0 else { return Self.zeroPrompt }
        return Text(Double(value).formatted(.number.precision(.fractionLength(0...1))))
            .foregroundStyle(BP.Color.textTertiary)
    }

    private func prompt(_ value: Int?) -> Text {
        prompt(value.map(Double.init))
    }

    private var targetWeight: Double? {
        if case .weighted(let weight, _)? = target { weight } else { nil }
    }

    /// One width for every cardio box (time, distance, each dial), so the
    /// two lines form clean columns whatever the machine: MI sits over %, and
    /// MIN over MPH or LVL. Sized for the widest value, `12.25` miles.
    private static let cardioFieldWidth: CGFloat = 52

    @ViewBuilder
    private func dialField(_ dial: CardioDial) -> some View {
        switch dial {
        case .speed:
            TextField("0", value: dialValue(\.speed).zeroAsEmpty, format: .number.precision(.fractionLength(0...1)), prompt: Self.zeroPrompt)
                .keyboardType(.decimalPad)
                .bpField(width: Self.cardioFieldWidth)
        case .incline:
            TextField("0", value: dialValue(\.incline).zeroAsEmpty, format: .number.precision(.fractionLength(0...1)), prompt: Self.zeroPrompt)
                .keyboardType(.decimalPad)
                .bpField(width: Self.cardioFieldWidth)
        case .level:
            TextField("0", value: dialValue(\.level).zeroAsEmpty, format: .number, prompt: Self.zeroPrompt)
                .keyboardType(.numberPad)
                .bpField(width: Self.cardioFieldWidth)
        }
    }

    /// Belt weight, signed — the same field serves a dip belt and the assisted
    /// pull-up machine.
    ///
    /// The sign is a *button* rather than a character you type, so the number
    /// keeps a numeric pad. Typing the minus meant `.numbersAndPunctuation`,
    /// which hands you a full punctuation keyboard to enter two digits with; a
    /// tappable `+`/`\u{2212}` gets the same range out of `.decimalPad`.
    ///
    /// Tapping the sign writes through immediately, so what's stored is always
    /// what the row is showing — you don't have to retype the number to make a
    /// flip take.
    private var addedField: some View {
        Group {
            HStack(spacing: 0) {
                Button(action: toggleAddedSign) {
                    Text(addedIsNegative ? "\u{2212}" : "+")
                        .font(BP.Font.readout)
                        .foregroundStyle(BP.Color.accent)
                        .frame(width: 16)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)

                TextField("0", value: addedMagnitude.zeroAsEmpty, format: .number,
                          prompt: prompt(target.map { abs($0.added) }))
                    .keyboardType(.decimalPad)
                    .font(BP.Font.readout)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(BP.Color.textPrimary)
                    .frame(width: 42)
            }
            .bpWell(padding: BP.Space.xs)

            unit("lb")
        }
    }

    /// Which way the toggle points.
    ///
    /// Read off the stored value wherever it has a sign to give, so the glyph
    /// can never drift from what's saved. `zeroIsNegative` only covers the one
    /// case the model genuinely can't express — an empty field you've already
    /// tapped to minus, so the digits you type next land negative.
    // `self.` because a bare `set` at the start of a computed property's body
    // parses as the setter keyword, not this row's set.
    private var addedIsNegative: Bool {
        let added = self.set.kind.added
        return added == 0 ? (zeroIsNegative ?? ((target?.added ?? 0) < 0)) : added < 0
    }

    private func toggleAddedSign() {
        let negative = !addedIsNegative
        zeroIsNegative = negative
        added.wrappedValue = SetKind.signedAdded(set.kind.added, negative: negative)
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
            update(.weighted(weight: newValue, reps: reps))
        }
    }

    private var reps: Binding<Int> {
        Binding {
            switch set.kind {
            case .weighted(_, let reps):   return reps
            case .bodyweight(let reps, _): return reps
            case .timed, .cardio:          return 0
            }
        } set: { newValue in
            switch set.kind {
            case .weighted(let weight, _):
                update(.weighted(weight: weight, reps: newValue))
            case .bodyweight(_, let added):
                update(.bodyweight(reps: newValue, added: added))
            case .timed, .cardio:
                break   // timed and cardio sets have no reps
            }
        }
    }

    private var seconds: Binding<Double> {
        Binding {
            if case .timed(let seconds, _) = set.kind { return seconds }
            return 0
        } set: { newValue in
            guard case .timed(_, let added) = set.kind else { return }
            update(.timed(seconds: newValue, added: added))
        }
    }

    /// Whole minutes. Writing keeps any leftover seconds, so a watch import
    /// of 20:34 that you bump to 25 min stays 25:34 instead of silently
    /// losing the 34.
    private var minutes: Binding<Int> {
        Binding {
            guard case .cardio(let seconds, _, _) = set.kind else { return 0 }
            return Int(seconds / 60)
        } set: { newValue in
            editCardio { seconds, _, _ in
                seconds = Double(max(newValue, 0)) * 60 + seconds.truncatingRemainder(dividingBy: 60)
            }
        }
    }

    /// Miles on screen, meters on disk — see `SetKind.cardio`.
    private var miles: Binding<Double> {
        Binding {
            guard case .cardio(_, let meters, _) = set.kind else { return 0 }
            return meters / WorkoutSet.metersPerMile
        } set: { newValue in
            editCardio { _, meters, _ in meters = max(newValue, 0) * WorkoutSet.metersPerMile }
        }
    }

    /// One machine setting. Negatives clamp to 0, which reads as "not set".
    private func dialValue<V: Numeric & Comparable>(_ path: WritableKeyPath<CardioDials, V>) -> Binding<V> {
        Binding {
            guard case .cardio(_, _, let dials) = set.kind else { return .zero }
            return dials[keyPath: path]
        } set: { newValue in
            editCardio { _, _, dials in dials[keyPath: path] = max(newValue, .zero) }
        }
    }

    /// Rewrites one part of a cardio set and keeps the rest, so editing the
    /// minutes can never drop the distance or the dials.
    private func editCardio(_ change: (inout TimeInterval, inout Double, inout CardioDials) -> Void) {
        guard case .cardio(var seconds, var meters, var dials) = set.kind else { return }
        change(&seconds, &meters, &dials)
        update(.cardio(seconds: seconds, meters: meters, dials: dials))
    }

    private var added: Binding<Double> {
        Binding { set.kind.added } set: { newValue in
            update(set.kind.settingAdded(newValue))
        }
    }

    /// What the field shows: the unsigned number, with the toggle supplying the
    /// sign on the way back into the model.
    private var addedMagnitude: Binding<Double> {
        Binding { abs(set.kind.added) } set: { newValue in
            added.wrappedValue = SetKind.signedAdded(newValue, negative: addedIsNegative)
        }
    }
}

private extension Binding where Value: AdditiveArithmetic {
    /// Presents zero as an empty field.
    ///
    /// A `TextField` bound to a plain number formats `0` as the text "0", so a
    /// fresh set opened with real zeros in every box. Bound to an optional, an
    /// empty field is `nil` and the prompt shows instead. Zero still means
    /// "not entered" on disk, as it always has, so nothing about the model
    /// changes. Clearing a field now writes 0 back instead of being ignored.
    var zeroAsEmpty: Binding<Value?> {
        Binding<Value?> {
            wrappedValue == .zero ? nil : wrappedValue
        } set: {
            wrappedValue = $0 ?? .zero
        }
    }
}

/// The same row, read-only — used when looking back at a finished workout.
///
/// A separate view rather than a flag on `SetRow`: the editable version needs
/// somewhere to write through, and a read-back has nowhere to send edits.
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
