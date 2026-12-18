//
//  CalendarView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/26/26.
//

import SwiftUI

/// Pushed from the "Calendar" tile: one month at a time, every trained day
/// filled with its split's colour, and the selected day read back underneath.
///
/// One month rather than an endless scroll of them. A month is the unit you
/// actually think in — "how was August" — and paging makes the comparison
/// deliberate instead of something you slide past. `trainingMonths` hands back a
/// contiguous array, so paging is an index into it and the ends of the range
/// come for free.
struct CalendarView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    /// Nil until the first layout, which is what lets the default be "the last
    /// month" without knowing how many months there are at init.
    @State private var monthIndex: Int?
    @State private var selectedDay: Date?
    @State private var expanded: Set<UUID> = []
    /// Which way the last page went, so the grid slides the way your thumb did.
    @State private var wentForward = true

    private let columns = Array(repeating: GridItem(.flexible(), spacing: BP.Space.xs),
                                count: 7)

    var body: some View {
        // `trainedSessions`, not `workouts`: the session in progress lands on
        // today's square and in the readback the moment it starts, the same
        // way the Avatar lights each set as it's logged.
        let months = vm.trainedSessions.trainingMonths()
        let index = clamped(monthIndex, in: months)
        let month = months.indices.contains(index) ? months[index] : nil

        ScrollView {
            VStack(spacing: BP.Space.lg) {
                if let month {
                    pager(month: month, index: index, count: months.count)
                    calendar(month: month)
                    selection(in: month)
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Calendar", subtitle: subtitle(for: month), onBack: { dismiss() }) {
                BPStamp(text: Date.now.bpStamp)
            }
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { selectMostRecentDay(in: months) }
    }

    // MARK: - Month paging

    private func pager(month: TrainingMonth, index: Int, count: Int) -> some View {
        HStack(spacing: BP.Space.md) {
            step("[<]", enabled: index > 0) { page(to: index - 1, forward: false) }

            VStack(spacing: 2) {
                Text(month.title)
                    .font(BP.Font.title)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    // The month name is what changes when you page, so it gets
                    // the numeric transition rather than a hard swap.
                    .contentTransition(.numericText())

                Text(monthSummary(month))
                    .bpLabel(BP.Color.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)

            step("[>]", enabled: index < count - 1) { page(to: index + 1, forward: true) }
        }
        .bpPanel()
    }

    private func step(_ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(BP.Font.title)
                .foregroundStyle(enabled ? BP.Color.accent : BP.Color.textTertiary.opacity(0.5))
                // A generous tap target: the glyph itself is barely 30pt and
                // this is the control you hit most on the screen.
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func page(to index: Int, forward: Bool) {
        wentForward = forward
        withAnimation(.snappy(duration: 0.25)) {
            monthIndex = index
            // Clearing the selection stops the panel below showing a day from
            // the month you just left, which reads as the page not having moved.
            selectedDay = nil
            expanded = []
        }
    }

    // MARK: - Grid

    private func calendar(month: TrainingMonth) -> some View {
        VStack(spacing: BP.Space.sm) {
            HStack(spacing: BP.Space.xs) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .bpLabel(BP.Color.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                }
            }

            BPRule(faint: true)

            LazyVGrid(columns: columns, spacing: BP.Space.xs) {
                // Placeholders, not spacing: the 1st has to land under its own
                // weekday column, and an empty cell of the same shape is what
                // holds that place.
                ForEach(0..<month.leadingBlanks, id: \.self) { blank in
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .id("blank\(blank)")
                }

                ForEach(month.days) { day in
                    DayCell(day: day,
                            palette: palette,
                            isToday: Calendar.current.isDateInToday(day.date),
                            isSelected: selectedDay == day.date) {
                        select(day)
                    }
                }
            }
            // Re-keyed per month so the whole grid transitions as one object
            // instead of 30 cells each animating their own number change.
            .id(month.id)
            .transition(.asymmetric(
                insertion: .move(edge: wentForward ? .trailing : .leading).combined(with: .opacity),
                removal: .opacity))
        }
        .bpPanel()
        .clipped()
    }

    private func select(_ day: TrainingDay) {
        withAnimation(.snappy(duration: 0.2)) {
            selectedDay = selectedDay == day.date ? nil : day.date
            expanded = []
        }
    }

    /// Locale-correct and rotated to match `firstWeekday`, so a Monday-first
    /// region gets a Monday-first header over a Monday-first grid.
    private var weekdaySymbols: [String] {
        let calendar = Calendar.current
        let symbols = calendar.veryShortWeekdaySymbols
        let shift = calendar.firstWeekday - 1
        guard symbols.indices.contains(shift) else { return symbols }
        return Array(symbols[shift...] + symbols[..<shift])
    }

    // MARK: - Selected day

    @ViewBuilder
    private func selection(in month: TrainingMonth) -> some View {
        if let day = month.days.first(where: { $0.date == selectedDay }) {
            DayPanel(day: day, palette: palette, liveID: vm.activeWorkout?.id,
                     expanded: $expanded)
                .transition(.opacity)
        } else {
            hint(for: month)
        }
    }

    private func hint(for month: TrainingMonth) -> some View {
        VStack(spacing: BP.Space.sm) {
            Text(month.trainedDayCount == 0 ? "Nothing logged" : "Pick a day")
                .font(BP.Font.body)
                .textCase(.uppercase)
                .foregroundStyle(BP.Color.textSecondary)

            Text(month.trainedDayCount == 0
                 ? "No sessions this month."
                 : "Tap a square to read that session back.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textTertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, BP.Space.xl)
    }

    // MARK: - Helpers

    /// Ranked over the live session too, so a split you're trying for the
    /// first time gets its own trace today instead of the unranked grey.
    /// Seniority is first-logged order, so the newcomer only ever takes the
    /// next free rank — nothing already on the calendar re-colours.
    private var palette: SplitPalette { SplitPalette(vm.trainedSessions) }

    /// Opens on the newest month, and on the last day you actually trained, so
    /// the panel below has something in it the moment the screen appears.
    private func selectMostRecentDay(in months: [TrainingMonth]) {
        guard monthIndex == nil, let last = months.last else { return }
        monthIndex = months.count - 1
        selectedDay = last.days.last(where: \.isTrained)?.date
    }

    /// The stored index can outlive the range it pointed into — finishing a
    /// workout in a new month grows the array underneath it.
    private func clamped(_ index: Int?, in months: [TrainingMonth]) -> Int {
        let fallback = Swift.max(0, months.count - 1)
        guard let index else { return fallback }
        return Swift.min(Swift.max(index, 0), fallback)
    }

    private func subtitle(for month: TrainingMonth?) -> String {
        guard let month, month.sessionCount > 0 else { return "Tap a day to read it back" }
        let splits = Set(month.days.compactMap(\.split?.id)).count
        return "\(month.sessionCount) sessions · \(splits) \(splits == 1 ? "split" : "splits")"
    }

    private func monthSummary(_ month: TrainingMonth) -> String {
        month.trainedDayCount == 0
            ? "Untrained"
            : "\(month.trainedDayCount) of \(month.days.count) days"
    }
}

// MARK: - Day cell

/// One square. Trained days are filled with their split's trace colour and
/// stamped with its token; rest days stay empty wells.
///
/// The token is not decoration — it's what makes the colour readable. Fill
/// alone would leave a colour-blind reader, or anyone with more than five
/// splits, unable to tell two cells apart.
///
/// A day with several sessions is cut into one wedge per session (`DayCut`)
/// and stamped `N×` instead — a token per wedge won't fit, so the tokens move
/// to the day panel's heading swatches, one tap away.
private struct DayCell: View {

    let day: TrainingDay
    let palette: SplitPalette
    let isToday: Bool
    let isSelected: Bool
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            ZStack {
                if day.isTrained {
                    // One wedge per session, earliest first — see `DayCut`
                    // for the shapes. Each is the split's full fill clipped,
                    // so hatch and dot textures survive the cut.
                    let pieces = DayCut.pieces(count: day.workouts.count)
                    ForEach(Array(zip(day.workouts, pieces).enumerated()), id: \.offset) { _, pair in
                        SplitFillView(fill: palette.fill(for: pair.0.split))
                            .clipShape(DayCutShape(polygon: pair.1))
                    }
                } else {
                    BP.Color.well
                }

                if day.workouts.count > 1 {
                    multiLabel
                } else {
                    singleLabel
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .overlay(
                RoundedRectangle(cornerRadius: BP.Radius.control)
                    .strokeBorder(borderColor, lineWidth: isSelected ? 2 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// One session: the day number and the split's token, straight on the
    /// fill — exactly what a cell always showed.
    private var singleLabel: some View {
        VStack(spacing: 0) {
            Text("\(dayNumber)")
                .font(BP.Font.label)
                .foregroundStyle(numberColor)

            if let split = day.split {
                Text(palette.token(for: split))
                    .font(BP.Font.micro)
                    .foregroundStyle(palette.onTrace.opacity(0.75))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .padding(.horizontal, 1)
        .traceKnockout(day.split.map { palette.fill(for: $0) })
    }

    /// Two or more sessions: the count replaces the token (there's room for
    /// one, and it would only name the first split). Every cut meets in the
    /// centre, so the text sits on a chip of the ground colour rather than on
    /// whichever wedges happen to be behind it.
    private var multiLabel: some View {
        VStack(spacing: 0) {
            Text("\(dayNumber)")
                .font(BP.Font.label)
            Text("\(day.workouts.count)×")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
        }
        .foregroundStyle(BP.Color.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .padding(BP.Space.xs / 2)
        .background(BP.Color.base, in: RoundedRectangle(cornerRadius: BP.Radius.control))
    }

    private var dayNumber: Int {
        Calendar.current.component(.day, from: day.date)
    }

    private var numberColor: Color {
        day.isTrained ? palette.onTrace : BP.Color.textTertiary
    }

    /// Selection outranks today, and both outrank the default — otherwise
    /// selecting today would look like nothing happened.
    private var borderColor: Color {
        if isSelected { return BP.Color.textPrimary }
        if isToday    { return BP.Color.accent }
        return day.isTrained ? .clear : BP.Color.hairlineFaint
    }
}

// MARK: - Day readback

/// What you did on the selected day: the muscle map, then the exercises.
private struct DayPanel: View {

    let day: TrainingDay
    let palette: SplitPalette
    /// The session in progress, if it's one of this day's.
    let liveID: UUID?
    @Binding var expanded: Set<UUID>

    var body: some View {
        VStack(spacing: BP.Space.md) {
            heading

            if day.isTrained {
                DayMuscleMap(day: day)

                ForEach(day.workouts) { workout in
                    ForEach(workout.entries) { entry in
                        exercise(entry, in: workout)
                    }
                }
            }
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack(spacing: BP.Space.sm) {
                Text(day.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                    .font(BP.Font.heading)
                    .textCase(.uppercase)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer(minLength: 0)

                // Every split trained that day, each with its own swatch — the
                // same swatch as the Split Mix rows, so it needs no legend.
                ForEach(day.workouts) { workout in
                    SplitSwatch(split: workout.split, palette: palette)
                }
            }

            BPRule(faint: true)

            Text(summary)
                .bpLabel(BP.Color.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    private var summary: String {
        guard day.isTrained else { return "Rest day" }

        let entries = day.workouts.flatMap(\.entries)
        var parts = [day.workouts.map(\.split.name).joined(separator: " + "),
                     "\(entries.count) ex",
                     entries.liftSetsText].compactMap { $0 }
        if entries.volume > 0 {
            parts.append("\(entries.volume.abbreviatedVolume) lb")
        }
        if let time = entries.cardioTime {
            parts.append(time)
        }
        // Otherwise a half-done session reads like a short finished one.
        if day.workouts.contains(where: { $0.id == liveID }) {
            parts.append("live")
        }
        return parts.joined(separator: " · ")
    }

    /// Same component and same collapse behaviour as `WorkoutDetailView` — an
    /// exercise and its sets read the same way wherever you meet them.
    private func exercise(_ entry: ExerciseEntry, in workout: Workout) -> some View {
        let isExpanded = expanded.contains(entry.id)

        return VStack(alignment: .leading, spacing: BP.Space.sm) {
            ExerciseHeader(name: entry.exercise.name,
                           detail: entry.sets.summaryLine,
                           isExpanded: isExpanded,
                           toggle: {
                withAnimation(.snappy(duration: 0.2)) {
                    if isExpanded { expanded.remove(entry.id) } else { expanded.insert(entry.id) }
                }
            }, isDeload: entry.isDeload) {
                // An entry with no sets isn't in the history fold, so there'd
                // be nothing on the other side of the link.
                if !entry.sets.isEmpty {
                    ExerciseHistoryLink(variantID: entry.exercise.id,
                                        title: entry.exercise.name,
                                        // The live session isn't in history
                                        // yet, so there's no day to land on.
                                        workoutID: workout.id == liveID ? nil : workout.id)
                }
            }

            if isExpanded {
                BPRule(faint: true)
                ForEach(Array(entry.sets.enumerated()), id: \.element.id) { index, set in
                    SetReadout(number: index + 1, set: set)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
        .bpCornerMarks(isExpanded ? BP.Color.accent : BP.Color.accent.opacity(0.4))
    }
}

/// The day's training drawn on the body: every muscle the day's sets reached,
/// coloured by how many hard sets it got (see `MuscleLoad`), with a key and
/// the exact counts underneath.
///
/// The counts aren't decoration — they're what keeps the map readable without
/// colour, and they answer "why is that orange" without a tap.
private struct DayMuscleMap: View {

    let day: TrainingDay

    var body: some View {
        let sets = day.workouts.flatMap(\.entries).setsByMuscle

        VStack(spacing: BP.Space.sm) {
            HStack {
                Text("Muscle map").bpLabel()
                Spacer(minLength: BP.Space.sm)
                Text("Sets / muscle")
                    .bpLabel(BP.Color.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            MuscleMap(tint: tint(sets))
                .frame(height: 240)

            MuscleKey(items: MuscleLoad.allCases.reversed().map { ($0.range, $0.colour) })

            Text(readout(sets))
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(4)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .bpPanel()
    }

    private func tint(_ sets: [MuscleGroup: Double]) -> [MuscleGroup: Color] {
        sets.compactMapValues { MuscleLoad(sets: $0)?.colour }
    }

    /// `Quads 8 · Glutes 5½ · Hamstrings 2½`, heaviest first. Muscles under
    /// half a set can't occur — the smallest contribution is a secondary's ½.
    private func readout(_ sets: [MuscleGroup: Double]) -> String {
        let rows = sets
            .sorted { $0.value != $1.value ? $0.value > $1.value
                                           : $0.key.displayName < $1.key.displayName }
            .map { "\($0.key.displayName) \($0.value.setCountText)" }
        return rows.isEmpty ? "No sets logged" : rows.joined(separator: " · ")
    }
}

#Preview {
    NavigationStack {
        CalendarView()
            .environment(WorkoutViewModel())
    }
}
