//
//  CardioView.swift
//  WorkoutTracker
//

import SwiftUI

/// What the History Cardio tile opens: this week against the one weekly goal,
/// split by machine, then every machine you've used — each opening its
/// records.
///
/// One goal, not one per machine: what the guideline asks for is total time,
/// and per-machine targets would mean five numbers to set before any of them
/// helped. Each machine's row is its *share* of that one goal instead.
struct CardioView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    private let calendar = TrainingWeek.calendar()

    var body: some View {
        let week = TrainingWeek.interval(containing: .now, calendar: calendar)
        // Live, like the tile: the session being logged counts this week.
        let byMachine = vm.trainedSessions.cardioMinutesByExercise(in: week)
        let machines = vm.workouts.cardioExercises

        ScrollView {
            VStack(alignment: .leading, spacing: BP.Space.lg) {
                weekPanel(byMachine)

                if !machines.isEmpty {
                    VStack(alignment: .leading, spacing: BP.Space.sm) {
                        Text("Machines").bpLabel()
                        machineList(machines)
                    }
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Cardio", subtitle: rangeText(week), onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    /// `Nov 29 – Dec 5`, Sunday to Saturday — same wording as Weekly Sets.
    private func rangeText(_ week: DateInterval) -> String {
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        let saturday = calendar.date(byAdding: .day, value: -1, to: week.end) ?? week.end
        return "\(week.start.formatted(style)) – \(saturday.formatted(style))"
    }

    // MARK: - This week

    private func weekPanel(_ byMachine: [(exercise: Variant, minutes: Double)]) -> some View {
        let goal = vm.goals.weeklyCardioMinutes
        let total = byMachine.reduce(0) { $0 + $1.minutes }

        return VStack(alignment: .leading, spacing: BP.Space.md) {
            Text("This week").bpLabel(BP.Color.textSecondary)

            TileValue(value: Int(total).formatted(),
                      unit: "/ \(Int(goal)) min",
                      color: GoalProgress(current: total, goal: goal)?.color ?? BP.Color.textPrimary)

            if byMachine.isEmpty {
                Text("No cardio logged this week.")
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textTertiary)
            } else {
                BPRule(faint: true)
                ForEach(byMachine, id: \.exercise.id) { item in
                    share(item.exercise.name, minutes: item.minutes, goal: goal)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    /// A machine's minutes, with a bar measured against the *goal* — so the
    /// bars stacked end to end are how far the week has got.
    private func share(_ name: String, minutes: Double, goal: Double) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                Text(name)
                    .font(BP.Font.body)
                    .textCase(.uppercase)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: BP.Space.sm)
                Text("\(Int(minutes)) min")
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(1)
                    .layoutPriority(1)
            }
            GeometryReader { proxy in
                Rectangle()
                    .fill(BP.Color.accent.opacity(0.7))
                    .frame(width: proxy.size.width * min(minutes / goal, 1))
            }
            .frame(height: BP.Space.xs)
        }
    }

    // MARK: - Machines

    private func machineList(_ machines: [Variant]) -> some View {
        ExerciseIndexPanel(items: machines) { exercise in
            NavigationLink {
                CardioMachineView(records: CardioRecords(exercise: exercise, workouts: vm.workouts))
            } label: {
                machineRow(CardioRecords(exercise: exercise, workouts: vm.workouts))
            }
            .buttonStyle(.plain)
        }
    }

    private func machineRow(_ records: CardioRecords) -> some View {
        HStack(spacing: BP.Space.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(records.exercise.name)
                    .font(BP.Font.body)
                    .textCase(.uppercase)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("\(records.bouts.count) \(records.bouts.count == 1 ? "bout" : "bouts") · \(WorkoutSet.cardioTime(records.totalSeconds)) total")
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: BP.Space.sm)
            Image(systemName: "chevron.right")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textTertiary)
        }
        .padding(.horizontal, BP.Space.md)
        .padding(.vertical, BP.Space.sm + 2)
        .contentShape(.rect)
    }
}

/// One cardio variant's bests: the headline records, then a row per level or
/// incline you've used — progress at a machine is doing better *at the same
/// setting*, so that's the comparison the table makes.
struct CardioMachineView: View {

    let records: CardioRecords

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BP.Space.lg) {
                recordsPanel

                if let dial = CardioCatalog.groupingDial(for: records.exercise) {
                    VStack(alignment: .leading, spacing: BP.Space.sm) {
                        Text(dial == .level ? "By level" : "By incline").bpLabel()
                        settingsTable(dial)
                    }
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: records.exercise.name,
                     subtitle: "\(records.bouts.count) bouts · \(WorkoutSet.cardioTime(records.totalSeconds))",
                     onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Records

    private var recordsPanel: some View {
        VStack(spacing: BP.Space.sm) {
            if let bout = records.longest {
                record("Longest", WorkoutSet.cardioTime(bout.seconds), bout)
            }
            if let bout = records.farthest {
                record("Farthest", WorkoutSet.milesText(bout.meters), bout)
            }
            switch CardioCatalog.speed(for: records.exercise) {
            case .pace:
                if let bout = records.fastestPace() {
                    record("Best pace", paceText(bout), bout)
                }
                // Average pace over a long enough bout — not a measured split.
                if let bout = records.fastestPace(atLeast: WorkoutSet.metersPerMile) {
                    record("Pace ≥ 1 mi", paceText(bout), bout)
                }
                if let bout = records.fastestPace(atLeast: 5000) {
                    record("Pace ≥ 5k", paceText(bout), bout)
                }
            case .mph:
                if let bout = records.fastestMPH, let mph = bout.mph {
                    record("Best avg speed", mphText(mph), bout)
                }
            case nil:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity)
        .bpPanel()
    }

    private func record(_ label: String, _ value: String, _ bout: CardioBout) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
            Text(label)
                .bpLabel(BP.Color.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: BP.Space.sm)
            Text(value)
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.accent)
                .lineLimit(1)
                .layoutPriority(1)
            Text(bout.date.formatted(.dateTime.month(.twoDigits).day(.twoDigits).year(.twoDigits)))
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textTertiary)
                .lineLimit(1)
        }
    }

    // MARK: - By setting

    private func settingsTable(_ dial: CardioDial) -> some View {
        let rows = records.settingRows
        let showsSpeed = rows.contains { $0.bestMPH != nil }

        return Grid(alignment: .trailing, horizontalSpacing: BP.Space.md, verticalSpacing: BP.Space.sm) {
            GridRow {
                caption(dial == .level ? "Level" : "Incline").gridColumnAlignment(.leading)
                caption("Longest")
                if showsSpeed { caption("Best mph") }
                caption("Bouts")
            }
            BPRule(faint: true).gridCellUnsizedAxes(.horizontal)

            if rows.isEmpty {
                Text("Note a \(dial == .level ? "level" : "incline") when you log, and your bests at each show here.")
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gridCellColumns(showsSpeed ? 4 : 3)
            }

            ForEach(rows) { row in
                GridRow {
                    figure(settingText(row.value, dial), color: BP.Color.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    figure(WorkoutSet.cardioTime(row.longest), color: BP.Color.textPrimary)
                    if showsSpeed {
                        figure(row.bestMPH.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "—",
                               color: BP.Color.textPrimary)
                    }
                    figure("\(row.bouts)", color: BP.Color.textTertiary)
                }
            }
        }
        .bpPanel()
    }

    private func settingText(_ value: Double, _ dial: CardioDial) -> String {
        let number = value.formatted(.number.precision(.fractionLength(0...1)))
        return dial == .level ? "L\(number)" : "\(number)%"
    }

    private func figure(_ text: String, color: Color) -> some View {
        Text(text)
            .font(BP.Font.readout)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .bpLabel(BP.Color.textTertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    // MARK: - Formatting

    /// `8:42 /mi`
    private func paceText(_ bout: CardioBout) -> String {
        guard let pace = bout.secondsPerMile else { return "—" }
        return Duration.seconds(pace.rounded()).formatted(.time(pattern: .minuteSecond)) + " /mi"
    }

    private func mphText(_ mph: Double) -> String {
        "\(mph.formatted(.number.precision(.fractionLength(1)))) mph"
    }
}
