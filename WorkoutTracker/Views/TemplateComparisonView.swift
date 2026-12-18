//
//  TemplateComparisonView.swift
//  WorkoutTracker
//

import SwiftUI

/// Two sessions of one template, lift by lift: sets side by side (then | now)
/// and what changed. Opens on the two most recent; either date can be
/// swapped for any other session of the template.
///
/// Reads its sessions live from the view model by template id, so a session
/// deleted or edited elsewhere can't leave a stale pair on screen.
struct TemplateComparisonView: View {

    let templateID: UUID

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    /// The chosen pair, in no particular order — `TemplateComparison` puts
    /// the earlier one on the left. Nil means "the two most recent", so a
    /// session logged while this is open moves the default with it.
    @State private var chosen: (UUID, UUID)?

    /// Which column's date is being changed.
    @State private var picking: Side?

    /// Lifts folded shut. Collapsed rather than expanded, so everything is
    /// open by default — same as the workout log.
    @State private var collapsed: Set<String> = []

    /// ALL (`nil`) or one diet: only that diet's sessions can be picked, and
    /// the default pair is its two newest. A chosen pair outside it falls
    /// back to that default (see `pair`).
    @State private var dietFilter: Diet?

    enum Side: Identifiable {
        case then, now
        var id: Self { self }
    }

    var body: some View {
        let diets = vm.goals.dietTimeline
        let sessions = diets.filter(vm.workouts.sessions(following: templateID), dietFilter)
        let comparison = pair(from: sessions).map { TemplateComparison($0.0, $0.1) }

        VStack(spacing: 0) {
            if !diets.isEmpty {
                BPSegmented(options: [(Diet?.none, "All")] + Diet.allCases.map { (Optional($0), $0.title) },
                            selection: $dietFilter)
                    .padding(.horizontal, BP.Space.lg)
                    .padding(.top, BP.Space.md)
            }
            if let comparison {
                content(comparison)
            } else if let dietFilter {
                BPEmptyState(title: "Nothing to Compare",
                             message: "Need two sessions of this template on a \(dietFilter.noun).")
                    .frame(maxHeight: .infinity)
            } else {
                // Reached only if sessions were deleted while this was open.
                BPEmptyState(title: "Nothing to Compare",
                             message: "This template needs two finished sessions that followed it.")
                    .frame(maxHeight: .infinity)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: comparison?.now.template?.name
                        ?? vm.templates.first { $0.id == templateID }?.name ?? "Compare",
                     subtitle: comparison.map { subtitle($0, count: sessions.count) },
                     onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $picking) { side in
            if let comparison {
                SessionPickerSheet(
                    sessions: sessions,
                    selected: side == .then ? comparison.then.id : comparison.now.id,
                    other: side == .then ? comparison.now.id : comparison.then.id
                ) { picked in
                    let other = side == .then ? comparison.now.id : comparison.then.id
                    chosen = (picked, other)
                }
            }
        }
    }

    /// The chosen pair if both still exist, else the two most recent.
    private func pair(from sessions: [Workout]) -> (Workout, Workout)? {
        if let chosen,
           let a = sessions.first(where: { $0.id == chosen.0 }),
           let b = sessions.first(where: { $0.id == chosen.1 }) {
            return (a, b)
        }
        guard sessions.count >= 2 else { return nil }
        return (sessions[0], sessions[1])
    }

    /// `14D APART · 6 SESSIONS`
    private func subtitle(_ comparison: TemplateComparison, count: Int) -> String {
        let days = Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: comparison.then.date),
            to: Calendar.current.startOfDay(for: comparison.now.date)).day ?? 0
        let diet = dietFilter.map { " · \($0.stamp)" } ?? ""
        return "\(days)D apart · \(count) sessions\(diet)"
    }

    // MARK: - Content

    private func content(_ comparison: TemplateComparison) -> some View {
        ScrollView {
            VStack(spacing: BP.Space.md) {
                datePicker(comparison)

                // Lazy is fine here: nothing on this screen takes focus.
                LazyVStack(spacing: BP.Space.md) {
                    ForEach(comparison.lifts) { lift in
                        panel(lift, comparison: comparison)
                    }
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
    }

    /// THEN and NOW, each a button that opens the session picker.
    private func datePicker(_ comparison: TemplateComparison) -> some View {
        HStack(spacing: BP.Space.md) {
            dateButton("Then", comparison.then, side: .then)
            Text("→")
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.textTertiary)
            dateButton("Now", comparison.now, side: .now)
        }
    }

    private func dateButton(_ label: String, _ session: Workout, side: Side) -> some View {
        Button { picking = side } label: {
            VStack(alignment: .leading, spacing: BP.Space.xs) {
                Text(label).bpLabel(BP.Color.textTertiary)
                HStack(spacing: BP.Space.xs) {
                    Text(session.date.bpStamp)
                        .font(BP.Font.readout)
                        .foregroundStyle(BP.Color.textPrimary)
                    Spacer(minLength: 0)
                    Text("[▾]")
                        .font(BP.Font.micro)
                        .foregroundStyle(BP.Color.accent)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .bpWell()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label): \(session.date.bpStamp). Change session")
    }

    // MARK: - One lift

    private func panel(_ lift: TemplateComparison.Lift, comparison: TemplateComparison) -> some View {
        let isExpanded = !collapsed.contains(lift.id)

        return VStack(alignment: .leading, spacing: BP.Space.sm) {
            ExerciseHeader(name: lift.variant.name,
                           // Folded, the headline change is all that shows.
                           detail: isExpanded ? nil : lift.best.map(changeLine),
                           isExpanded: isExpanded,
                           toggle: { toggle(lift.id, isExpanded: isExpanded) },
                           isDeload: lift.isDeload)

            if isExpanded {
                BPRule(faint: true)

                columnHeads(comparison)

                ForEach(0..<lift.rowCount, id: \.self) { index in
                    row(index + 1,
                        then: lift.then[safe: index],
                        now: lift.now[safe: index])
                }

                summary(lift)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    private func columnHeads(_ comparison: TemplateComparison) -> some View {
        row(label: "",
            then: Text(comparison.then.date.bpStamp),
            now: Text(comparison.now.date.bpStamp),
            style: { $0.bpLabel(BP.Color.textTertiary) })
    }

    private func row(_ number: Int, then: WorkoutSet?, now: WorkoutSet?) -> some View {
        row(label: String(format: "%02d", number),
            then: Text(then?.compactSummary ?? "—"),
            now: Text(now?.compactSummary ?? "—"),
            style: { text in
                text.font(BP.Font.readout).foregroundStyle(BP.Color.textPrimary)
            })
    }

    /// Number, then, now — the number in the same 22pt gutter as `SetRow`, the
    /// two sessions splitting what's left evenly so they read as columns.
    private func row<S: View>(label: String, then: Text, now: Text,
                              style: (Text) -> S) -> some View {
        HStack(spacing: BP.Space.sm) {
            Text(label)
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.accent.opacity(0.7))
                .frame(width: 22, alignment: .leading)
            style(then)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
            style(now)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Summary

    @ViewBuilder
    private func summary(_ lift: TemplateComparison.Lift) -> some View {
        if lift.isDeload {
            BPRule(faint: true)
            Text("Deload — not compared").bpLabel(BP.Color.textTertiary)
        } else if lift.best != nil || lift.volume != nil {
            BPRule(faint: true)
            VStack(alignment: .leading, spacing: BP.Space.xs) {
                if let best = lift.best { changeRow(best) }
                if let volume = lift.volume { changeRow(volume) }
            }
        }
    }

    /// `BEST E1RM   285 → 276   −9`
    private func changeRow(_ change: TemplateComparison.Change) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
            Text(change.measure.title)
                .bpLabel(BP.Color.textSecondary)
            Spacer(minLength: BP.Space.sm)
            Text("\(change.measure.format(change.then)) → \(change.measure.format(change.now))")
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.textPrimary)
            deltaText(change)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    /// Up in the interface accent, down in plain secondary ink — never red:
    /// `danger` is for destructive actions, and a lower number on one day
    /// isn't an alarm.
    private func deltaText(_ change: TemplateComparison.Change) -> some View {
        let delta = change.shownDelta
        return Text(change.measure.formatDelta(delta))
            .font(BP.Font.readout)
            .foregroundStyle(delta > 0 ? BP.Color.accent
                             : delta < 0 ? BP.Color.textSecondary
                             : BP.Color.textTertiary)
    }

    /// `E1RM 285 → 276 (−9)` — the folded panel's one line.
    private func changeLine(_ change: TemplateComparison.Change) -> String {
        "\(change.measure.title) \(change.measure.format(change.then)) → "
            + "\(change.measure.format(change.now)) (\(change.measure.formatDelta(change.shownDelta)))"
    }

    private func toggle(_ id: String, isExpanded: Bool) {
        withAnimation(.snappy(duration: 0.2)) {
            if isExpanded { collapsed.insert(id) } else { collapsed.remove(id) }
        }
    }
}

// MARK: - Picking a session

/// Every session of the template, newest first. The one already in the other
/// column can't be picked — comparing a session with itself says nothing.
private struct SessionPickerSheet: View {

    let sessions: [Workout]
    let selected: UUID
    let other: UUID
    let pick: (UUID) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: BP.Space.sm) {
                    ForEach(sessions) { session in
                        row(session)
                    }
                }
                .padding(.horizontal, BP.Space.lg)
                .padding(.vertical, BP.Space.md)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                BPHeader(title: "Session", subtitle: "\(sessions.count) on template") {
                    Button { dismiss() } label: {
                        Text("[X]")
                            .font(BP.Font.readout)
                            .foregroundStyle(BP.Color.textSecondary)
                            .padding(.leading, BP.Space.sm)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                // Clears the drag indicator, which sits over the sheet's top edge.
                .padding(.top, BP.Space.md)
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(BP.Color.base)
    }

    private func row(_ session: Workout) -> some View {
        let isSelected = session.id == selected
        let isOther = session.id == other

        return Button {
            pick(session.id)
            dismiss()
        } label: {
            HStack(spacing: BP.Space.sm) {
                Text(isSelected ? "[•]" : "[ ]")
                    .font(BP.Font.readout)
                    .foregroundStyle(isSelected ? BP.Color.accent : BP.Color.textTertiary)
                Text(session.date.bpStamp)
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.textPrimary)
                Text(session.date.bpDaysAgo)
                    .bpLabel(BP.Color.textTertiary)
                Spacer(minLength: BP.Space.sm)
                Text(isOther ? "In use" : session.entries.liftSetsText ?? session.entries.cardioTime ?? "")
                    .bpLabel(BP.Color.textTertiary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .bpPanel()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isOther)
        .opacity(isOther ? 0.4 : 1)
    }
}

// MARK: - Formatting

private extension TemplateComparison.Change.Measure {

    var title: String {
        switch self {
        case .estimatedMax: "Best e1RM"
        case .reps:         "Best reps"
        case .seconds:      "Longest"
        case .pounds:       "Volume lb"
        }
    }

    func format(_ value: Double) -> String {
        switch self {
        case .seconds:
            Duration.seconds(value).formatted(.time(pattern: .minuteSecond))
        default:
            value.formatted(.number.precision(.fractionLength(0)))
        }
    }

    /// `+9` · `−390` · `±0`. Takes `Change.shownDelta`, already whole.
    func formatDelta(_ rounded: Double) -> String {
        guard rounded != 0 else { return "±0" }
        let magnitude = abs(rounded)
        let text = self == .seconds
            ? "\(Int(magnitude))s"
            : magnitude.formatted(.number.precision(.fractionLength(0)))
        return (rounded > 0 ? "+" : "\u{2212}") + text
    }
}

private extension TemplateComparison.Change {
    /// The change between the two figures *as printed*. Rounding the raw
    /// delta instead could disagree with them: 291.3 → 297.7 prints
    /// `291 → 298` but rounds to `+6`.
    var shownDelta: Double { now.rounded() - then.rounded() }
}

private extension WorkoutSet {

    /// `summary` without its units, so two sessions fit side by side on an
    /// SE: `225 × 8` · `+25 × 8` · `8 reps` · `0:45`. The column heads and
    /// the panel's lift say what the numbers are.
    var compactSummary: String {
        let time = { (seconds: Double) in
            Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
        }
        switch kind {
        case .weighted(let weight, let reps):
            return "\(weight.formatted(.number.precision(.fractionLength(0...1)))) × \(reps)"
        case .bodyweight(let reps, let added):
            return added == 0 ? "\(reps) reps" : "\(Self.signed(added)) × \(reps)"
        case .timed(let seconds, let added):
            return added == 0 ? time(seconds) : "\(Self.signed(added)) · \(time(seconds))"
        case .cardio:
            return summary
        }
    }

    /// `+25` · `−60` — `addedText` without its unit.
    private static func signed(_ added: Double) -> String {
        (added < 0 ? "\u{2212}" : "+") + abs(added).formatted(.number.precision(.fractionLength(0...1)))
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
