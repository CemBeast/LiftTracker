//
//  BodyGoalsView.swift
//  WorkoutTracker
//

import SwiftUI

/// The Body section of Goals: a target body weight and body fat, each
/// against your latest measurement.
///
/// There's no "current weight" field here on purpose — "now" is always the
/// newest Measurements entry, so weight is entered in exactly one place.
/// Same row layout as Weekly Goals; the goal field saves as you type.
struct BodyGoalsView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let sites: [MeasurementSite] = [.weight, .bodyFat]
    /// The diet tapped, waiting on the confirmation.
    @State private var pendingDiet: Diet?
    @State private var confirmingDiet = false
    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BP.Space.lg) {
                dietPanel
                VStack(spacing: BP.Space.sm) {
                    captions
                    ForEach(sites) { site in row(site) }
                }
                note
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Body Goals", subtitle: "Diet, weight and body fat",
                     onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
        .bpConfirm(dietDialog.title,
                   message: dietDialog.message,
                   confirm: dietDialog.confirm,
                   destructive: false,
                   isPresented: $confirmingDiet) { [pendingDiet] in
            if let pendingDiet { vm.switchDiet(to: pendingDiet) }
        }
    }

    // MARK: - Diet

    /// `CUT · DAY 23   SINCE NOV 17` over the four choices. Tapping one
    /// never switches straight away: it asks first, so a misclick can't
    /// rewrite history (there's no editing dates afterwards).
    private var dietPanel: some View {
        let timeline = vm.goals.dietTimeline
        // The picker only ever shows what's saved; its setter just asks.
        let selection = Binding<Diet?>(
            get: { timeline.current?.diet },
            set: { picked in
                guard let picked, vm.goals.dietChange(to: picked) != .unchanged else { return }
                pendingDiet = picked
                confirmingDiet = true
            })

        return VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Diet").bpLabel()
            HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                if let current = timeline.current, let days = timeline.dayCount() {
                    Text("\(current.diet.stamp) · DAY \(days)")
                        .font(BP.Font.heading)
                        .foregroundStyle(BP.Color.accent)
                    Spacer(minLength: BP.Space.sm)
                    Text("Since \(current.date.formatted(.dateTime.month(.abbreviated).day()))")
                        .bpLabel(BP.Color.textTertiary)
                } else {
                    Text("NOT SET")
                        .font(BP.Font.heading)
                        .foregroundStyle(BP.Color.textTertiary)
                    Spacer(minLength: 0)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            BPSegmented(options: Diet.allCases.map { (Optional($0), $0.title) },
                        selection: selection)
            Text(timeline.isEmpty
                 ? "Pick what you're eating for. It's dated today and can't be backdated."
                 : "Switching starts a new streak today. Dates can't be changed later.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    private var dietDialog: (title: String, message: String?, confirm: String) {
        guard let diet = pendingDiet else { return ("", nil, "OK") }
        let note = "Dates can't be changed later."
        switch vm.goals.dietChange(to: diet) {
        case .start, .unchanged:
            return ("Start \(diet.stamp)?", "Counted from today. \(note)", "Start")
        case let .switchFrom(old, days):
            return ("Switch to \(diet.stamp)?",
                    "Your \(old.noun) ends today after \(days) \(days == 1 ? "day" : "days"). \(note)",
                    "Switch")
        case .replaceToday:
            return ("Change today to \(diet.stamp)?",
                    "You already switched today; this replaces it.", "Change")
        }
    }

    private var captions: some View {
        HStack(spacing: BP.Space.sm) {
            if !isStacked {
                WeeklyCaption("Body").frame(maxWidth: .infinity, alignment: .leading)
            }
            WeeklyColumns(isStacked: isStacked) {
                WeeklyCaption("Now")
                WeeklyCaption("Goal")
                WeeklyCaption("To go")
            }
        }
        .padding(.horizontal, BP.Space.sm)
    }

    private func row(_ site: MeasurementSite) -> some View {
        let progress = vm.bodyGoalProgress(for: site)
        let now = vm.measurements.points(site, profile: vm.profile).last

        return VStack(alignment: .leading, spacing: BP.Space.xs) {
            WeeklyMuscleRow(name: site.title + " " + site.unit.label, isStacked: isStacked) {
                WeeklyColumns(isStacked: isStacked) {
                    // The goal's tint lands on "now" — the figure being
                    // measured — with the goal printed beside it (rule 3).
                    cell(now.map { ($0.isEstimate ? "~" : "") + site.format($0.value) } ?? "—",
                         color: progress?.band?.color
                            ?? (now == nil ? BP.Color.textTertiary : BP.Color.textPrimary))
                    BodyGoalField(site: site, value: vm.goals.bodyGoal(for: site)?.target) {
                        vm.setBodyGoal($0, for: site)
                    }
                    cell(progress.map { site.change($0.toGo) } ?? "—", color: BP.Color.textSecondary)
                }
            }
            if let progress, let goal = vm.goals.bodyGoal(for: site) {
                Text(detail(progress, goal: goal, site: site))
                    .bpLabel(BP.Color.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, BP.Space.sm)
            }
        }
    }

    /// `FROM 186 · SEP 2 · 54% THERE` — where the goal started, so the tint
    /// has a visible reason.
    private func detail(_ p: BodyGoalProgress, goal: BodyTarget, site: MeasurementSite) -> String {
        var parts: [String] = []
        if let start = p.start { parts.append("From \(site.format(start))") }
        parts.append("set \(goal.setOn.formatted(.dateTime.month(.abbreviated).day()))")
        if let covered = p.covered {
            parts.append(covered >= 1 ? "reached" : "\(Int((covered * 100).rounded(.down)))% there")
        }
        if p.now.isEstimate { parts.append("now is est") }
        return parts.joined(separator: " · ")
    }

    private func cell(_ text: String, color: Color) -> some View {
        Text(text)
            .font(BP.Font.readout)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    private var note: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Where now comes from").bpLabel()
            Text("Now is your newest Measurements entry. Body fat uses the tape estimate when you didn't enter a figure. Clear a goal to drop it; setting a new one starts its progress from that day.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            NavigationLink {
                MeasurementsView()
            } label: {
                Text("Open Measurements")
            }
            .buttonStyle(.bp)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }
}

/// A body goal's number field. String-backed and saved per keystroke, like
/// Weekly Goals' `GoalField`, but decimal — goal weights like 172.5 are real.
/// Emptying it clears the goal.
private struct BodyGoalField: View {
    let site: MeasurementSite
    let value: Double?
    let onChange: (Double?) -> Void

    @State private var text = ""

    var body: some View {
        TextField("", text: $text, prompt: Text("—").foregroundColor(BP.Color.textTertiary))
            .keyboardType(.decimalPad)
            .bpField()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .onAppear { text = value.map(site.format) ?? "" }
            .onChange(of: text) { _, typed in
                let clean = MeasurementFieldText.sanitized(typed, maxWholeDigits: site.maxWholeDigits)
                if clean != typed { text = clean; return }
                let typedValue = MeasurementFieldText.value(clean)
                // A number outside the range is skipped, not saved as a
                // clear: "1" and "17" on the way to 175 would otherwise drop
                // the goal and restart its start date. Only an empty field
                // clears it.
                if let typedValue, !site.validRange.contains(typedValue) { return }
                if typedValue != value { onChange(typedValue) }
            }
    }
}

#Preview {
    NavigationStack { BodyGoalsView() }
        .environment(WorkoutViewModel())
}
