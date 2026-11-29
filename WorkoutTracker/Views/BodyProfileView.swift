//
//  BodyProfileView.swift
//  WorkoutTracker
//

import SwiftUI

/// Sheet for the two facts the body-fat estimate needs besides the tape: sex
/// and height. Set once; every past estimate follows a change, since
/// estimates are computed, never stored.
struct BodyProfileView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var sex: BodyProfile.Sex?
    @State private var feet = ""
    @State private var inches = ""
    @State private var keyboardVisible = false

    init(profile: BodyProfile) {
        _sex = State(initialValue: profile.sex)
        if let height = profile.heightInches {
            let total = Int(height.rounded())
            _feet = State(initialValue: String(total / 12))
            _inches = State(initialValue: String(total % 12))
        }
    }

    /// `nil` while either box is empty or the total is outside
    /// `BodyProfile.heightRange`.
    private var height: Double? {
        guard let ft = Double(feet), let inch = Double(inches.isEmpty ? "0" : inches),
              inch < 12 else { return nil }
        let total = ft * 12 + inch
        return BodyProfile.heightRange.contains(total) ? total : nil
    }

    private var heightTyped: Bool { !feet.isEmpty || !inches.isEmpty }

    /// Either half may be left unset, but a height that's typed must be real.
    private var canSave: Bool { !heightTyped || height != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BP.Space.lg) {
                    sexPicker
                    heightFields
                    explainer
                }
                .padding(.horizontal, BP.Space.lg)
                .padding(.vertical, BP.Space.md)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .top, spacing: 0) {
                BPHeader(title: "Profile", subtitle: "For the body-fat estimate") {
                    Button { dismiss() } label: {
                        Text("[X]")
                            .font(BP.Font.readout)
                            .foregroundStyle(BP.Color.textSecondary)
                            .padding(.leading, BP.Space.sm)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !keyboardVisible { saveBar }
            }
            .trackingKeyboard($keyboardVisible)
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationBackground(BP.Color.base)
    }

    private var sexPicker: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Sex").bpLabel()
            // Optional so a new profile starts with neither lit — the formula
            // differs by sex, so it shouldn't be guessed.
            BPSegmented(options: [(Optional(BodyProfile.Sex.male), "Male"),
                                  (Optional(BodyProfile.Sex.female), "Female")],
                        selection: $sex)
        }
    }

    private var heightFields: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Height").bpLabel()
            HStack(spacing: BP.Space.sm) {
                number($feet, maxDigits: 1, placeholder: "5", unit: "ft")
                number($inches, maxDigits: 2, placeholder: "10", unit: "in")
                Spacer(minLength: 0)
            }
            if heightTyped && height == nil {
                Text("Enter feet, and inches under 12").bpLabel(BP.Color.textSecondary)
            }
        }
    }

    private func number(_ text: Binding<String>, maxDigits: Int,
                        placeholder: String, unit: String) -> some View {
        HStack(spacing: BP.Space.xs) {
            TextField("", text: Binding(
                get: { text.wrappedValue },
                set: { text.wrappedValue = GoalFieldText.sanitized($0, maxDigits: maxDigits) }),
                      prompt: Text(placeholder).foregroundColor(BP.Color.textTertiary))
                .keyboardType(.numberPad)
                .bpField(width: 48)
                .lineLimit(1)
            Text(unit).bpLabel(BP.Color.textTertiary)
        }
    }

    private var explainer: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("How it's used").bpLabel()
            Text("""
                When an entry has no body-fat figure, it's estimated with the US Navy \
                tape method from that day's neck and waist (plus hips for women) and \
                your height. It's good to about ±3–4 points — marked EST wherever it \
                shows. A figure you enter always wins.
                """)
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    private var saveBar: some View {
        VStack(spacing: 0) {
            BPRule()
            Button("Save Profile") {
                vm.setProfile(BodyProfile(sex: sex, heightInches: height))
                dismiss()
            }
            .buttonStyle(canSave ? .bpFilled : .bp)
            .disabled(!canSave)
            .opacity(canSave ? 1 : 0.5)
            .padding(.horizontal, BP.Space.lg)
            .padding(.top, BP.Space.md)
        }
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .bottom))
    }
}

#Preview {
    BodyProfileView(profile: BodyProfile())
        .environment(WorkoutViewModel())
}
