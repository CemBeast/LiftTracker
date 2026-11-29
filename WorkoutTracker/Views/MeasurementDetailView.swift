//
//  MeasurementDetailView.swift
//  WorkoutTracker
//

import Charts
import SwiftUI

/// One site over time: a chart, how to measure it, and every value logged.
///
/// A left/right pair is one screen with both sides on one axis — they share a
/// unit, and the gap between them is half the reason to measure both. Left is
/// the first trace (cyan, squares), right the second (amber, diamonds), and
/// the legend names them, so the sides never rely on hue alone.
struct MeasurementDetailView: View {

    /// The left site of a pair, or a single site.
    let site: MeasurementSite

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var range: MeasurementRange = .quarter
    @State private var editingEntry: MeasurementEntry?

    private var sites: [MeasurementSite] { [site] + (site.partner.map { [$0] } ?? []) }
    private var isPair: Bool { sites.count > 1 }
    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        let series = sites.enumerated().map { index, s in
            MeasurementSeries(site: s, index: index,
                              points: vm.measurements.points(s, profile: vm.profile))
        }

        ScrollView {
            VStack(alignment: .leading, spacing: BP.Space.lg) {
                if series.allSatisfy({ $0.points.isEmpty }) {
                    emptyPanel
                } else {
                    MeasurementChart(site: site, series: series, range: $range)
                }
                howTo
                if !series.allSatisfy({ $0.points.isEmpty }) { list(series) }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: site.pairTitle, subtitle: subtitle(series), onBack: { dismiss() })
        }
        .sheet(item: $editingEntry) { MeasurementLogView(editing: $0) }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func subtitle(_ series: [MeasurementSeries]) -> String {
        let count = Set(series.flatMap { $0.points.map(\.entry) }).count
        return "\(site.unit.label) · \(count) logged" + (isPair ? " · left & right" : "")
    }

    private var emptyPanel: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Nothing logged yet").bpLabel(BP.Color.accent)
            Text(site == .bodyFat
                 ? "Enter a figure when you log, or set your profile and log neck and waist to get an estimate."
                 : "Log it from Measurements and it charts here.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    private var howTo: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("How to measure").bpLabel()
            Text(site.howTo)
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if site.unit == .inch {
                Text(MeasurementSite.tapeHowTo)
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    // MARK: - List

    /// Newest first. A pair shows L and R side by side per entry; a single
    /// site shows its value and the change from the entry before. Tapping a
    /// row opens the whole entry to fix it.
    private func list(_ series: [MeasurementSeries]) -> some View {
        let entries = vm.measurements.reversed().filter { entry in
            series.contains { $0.points.contains { $0.entry == entry.id } }
        }

        return VStack(spacing: BP.Space.sm) {
            HStack(spacing: BP.Space.sm) {
                if !isStacked {
                    WeeklyCaption("Date").frame(maxWidth: .infinity, alignment: .leading)
                }
                WeeklyColumns(isStacked: isStacked) {
                    if isPair {
                        WeeklyCaption("L")
                        WeeklyCaption("R")
                        WeeklyCaption("R−L")
                    } else {
                        WeeklyCaption(site.unit.label)
                        WeeklyCaption("Chg")
                    }
                }
            }
            .padding(.horizontal, BP.Space.sm)

            ForEach(entries) { entry in
                Button { editingEntry = entry } label: {
                    WeeklyMuscleRow(name: entry.date.formatted(.dateTime.month(.abbreviated).day().year()),
                                    isStacked: isStacked) {
                        WeeklyColumns(isStacked: isStacked) {
                            if isPair {
                                pairCells(entry, series)
                            } else {
                                singleCells(entry, series[0])
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func pairCells(_ entry: MeasurementEntry, _ series: [MeasurementSeries]) -> some View {
        let left = entry.value(for: series[0].site)
        let right = entry.value(for: series[1].site)
        cell(left.map(site.format) ?? "—", color: left == nil ? BP.Color.textTertiary : BP.Color.textPrimary)
        cell(right.map(site.format) ?? "—", color: right == nil ? BP.Color.textTertiary : BP.Color.textPrimary)
        cell(left.flatMap { l in right.map { site.change($0 - l) } } ?? "—", color: BP.Color.textSecondary)
    }

    @ViewBuilder
    private func singleCells(_ entry: MeasurementEntry, _ series: MeasurementSeries) -> some View {
        let index = series.points.firstIndex { $0.entry == entry.id }
        let point = index.map { series.points[$0] }
        let previous = index.flatMap { $0 > 0 ? series.points[$0 - 1] : nil }
        // `~` marks an estimate in text, as the hollow point does on the chart.
        cell(point.map { ($0.isEstimate ? "~" : "") + site.format($0.value) } ?? "—",
             color: point?.isEstimate == true ? BP.Color.textSecondary : BP.Color.textPrimary)
        cell(point.flatMap { p in previous.map { site.change(p.value - $0.value) } } ?? "—",
             color: BP.Color.textSecondary)
    }

    private func cell(_ text: String, color: Color) -> some View {
        Text(text)
            .font(BP.Font.readout)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

// MARK: - Chart

/// One site's line.
struct MeasurementSeries: Identifiable {
    let site: MeasurementSite
    /// 0 for a single site or the left of a pair, 1 for the right.
    let index: Int
    let points: [MeasurementPoint]

    var id: MeasurementSite { site }

    /// Data, so a trace — and the literal cyan, never `accent`, so the line
    /// doesn't turn green mid-workout.
    var color: Color { BP.Color.trace(index) }
    var symbol: BasicChartSymbolShape { index == 0 ? .square : .diamond }
    var token: String {
        switch site.side {
        case .left:  "L"
        case .right: "R"
        case nil:    ""
        }
    }
}

/// How far back the chart looks. Not the scrolling 1M/6M windows of the lift
/// chart: measurements come weekly at most, so a month holds four points and
/// paging through windows of them would be mostly empty screens.
enum MeasurementRange: String, CaseIterable, Identifiable {
    case quarter, year, all
    var id: String { rawValue }

    var title: String {
        switch self {
        case .quarter: "3M"
        case .year:    "1Y"
        case .all:     "All"
        }
    }

    var months: Int? {
        switch self {
        case .quarter: 3
        case .year:    12
        case .all:     nil
        }
    }
}

struct MeasurementChart: View {

    let site: MeasurementSite
    let series: [MeasurementSeries]
    @Binding var range: MeasurementRange

    private var allPoints: [MeasurementPoint] { series.flatMap(\.points) }

    /// The x-axis span: the range back from today, or from the first entry
    /// for All. A single entry still gets a week either side to sit in.
    private var domain: ClosedRange<Date> {
        let end = Calendar.current.startOfDay(for: .now).addingTimeInterval(86_400)
        let start: Date
        if let months = range.months {
            start = Calendar.current.date(byAdding: .month, value: -months, to: end)!
        } else {
            let first = allPoints.map(\.date).min() ?? end
            start = Calendar.current.startOfDay(for: first).addingTimeInterval(-7 * 86_400)
        }
        return start...end
    }

    /// What's drawn per series: the points in range plus the one just before,
    /// so the line runs in from the left edge instead of starting mid-air.
    /// The plot is clipped, so that earlier point itself isn't shown.
    private func drawn(_ s: MeasurementSeries) -> [MeasurementPoint] {
        let inside = s.points.filter { domain.contains($0.date) }
        guard let before = s.points.last(where: { $0.date < domain.lowerBound }) else { return inside }
        return [before] + inside
    }

    private func visible(_ s: MeasurementSeries) -> [MeasurementPoint] {
        s.points.filter { domain.contains($0.date) }
    }

    var body: some View {
        let scale = MeasurementScale(values: series.flatMap(drawn).map(\.value))

        VStack(alignment: .leading, spacing: BP.Space.md) {
            BPSegmented(options: MeasurementRange.allCases.map { ($0, $0.title) },
                        selection: $range)
            readout
            if series.allSatisfy({ visible($0).isEmpty }) {
                Text("Nothing in this range — try All")
                    .bpLabel(BP.Color.textTertiary)
                    .frame(maxWidth: .infinity, minHeight: BP.Chart.lineHeight)
            } else {
                chart(scale)
            }
            if series.count > 1 || allPoints.contains(where: \.isEstimate) { legend }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    // MARK: Readout

    /// The latest value per side and its change across the range.
    private var readout: some View {
        VStack(alignment: .leading, spacing: BP.Space.xs) {
            ForEach(series) { s in
                if let last = s.points.last {
                    let first = visible(s).first
                    HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                        if !s.token.isEmpty {
                            Text(s.token).bpLabel(BP.Color.textSecondary)
                        }
                        Text(site.readout(last.value))
                            .font(BP.Font.title)
                            .foregroundStyle(BP.Color.accent)
                        if last.isEstimate { Text("Est").bpLabel(BP.Color.textSecondary) }
                        Spacer(minLength: BP.Space.sm)
                        if let first, first.entry != last.entry, domain.contains(last.date) {
                            // Range first: "−1.2 in 3M" would read as inches.
                            Text("\(range.title) \(site.change(last.value - first.value))")
                                .bpLabel(BP.Color.textSecondary)
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                }
            }
        }
    }

    // MARK: Plot

    private func chart(_ scale: MeasurementScale) -> some View {
        Chart {
            ForEach(series) { s in
                ForEach(drawn(s)) { point in
                    LineMark(x: .value("Date", point.date),
                             y: .value(site.title, point.value),
                             series: .value("Side", s.site.rawValue))
                        .foregroundStyle(s.color)
                        .lineStyle(StrokeStyle(lineWidth: BP.Chart.stroke))
                }
                ForEach(visible(s)) { point in
                    if point.isEstimate {
                        // Hollow: an estimate isn't a reading.
                        PointMark(x: .value("Date", point.date), y: .value(site.title, point.value))
                            .symbol {
                                Rectangle()
                                    .strokeBorder(s.color, lineWidth: 1.5)
                                    .background(BP.Color.base)
                                    .frame(width: BP.Chart.pointSide, height: BP.Chart.pointSide)
                            }
                    } else {
                        PointMark(x: .value("Date", point.date), y: .value(site.title, point.value))
                            .symbol(s.symbol)
                            .symbolSize(BP.Chart.point)
                            .foregroundStyle(s.color)
                    }
                }
            }
        }
        .chartXScale(domain: domain)
        .chartYScale(domain: scale.domain)
        .chartPlotStyle { $0.clipped() }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(BP.Color.hairlineFaint)
                AxisTick(length: BP.Space.xs, stroke: StrokeStyle(lineWidth: 1))
                    .foregroundStyle(BP.Color.hairline)
                AxisValueLabel(anchor: .topLeading) {
                    if let date = value.as(Date.self) {
                        Text(range == .quarter
                             ? date.formatted(.dateTime.month(.abbreviated).day())
                             : date.formatted(.dateTime.month(.abbreviated).year(.twoDigits)))
                            .font(BP.Font.micro)
                            .textCase(.uppercase)
                            .foregroundStyle(BP.Color.textTertiary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: scale.ticks) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(BP.Color.hairlineFaint)
                AxisValueLabel {
                    if let tick = value.as(Double.self) {
                        Text(site.format(tick))
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.textTertiary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .frame(height: BP.Chart.lineHeight)
    }

    // MARK: Legend

    private var legend: some View {
        HStack(spacing: BP.Space.md) {
            if series.count > 1 {
                ForEach(series) { s in
                    HStack(spacing: BP.Space.xs) {
                        Image(systemName: s.index == 0 ? "square.fill" : "diamond.fill")
                            .font(BP.Font.micro)
                            .foregroundStyle(s.color)
                        Text(s.token == "L" ? "Left" : "Right").bpLabel(BP.Color.textSecondary)
                    }
                }
            }
            if allPoints.contains(where: \.isEstimate) {
                HStack(spacing: BP.Space.xs) {
                    Image(systemName: "square")
                        .font(BP.Font.micro)
                        .foregroundStyle(series[0].color)
                    Text("Estimated").bpLabel(BP.Color.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

/// A y-axis fitted to the values in view, not zero-based: a waist moving from
/// 34 to 33 would be a flat line on 0…34. The gridline labels keep it honest.
/// Steps are 1, 2 or 5 × 10ⁿ down to a quarter, since tape is read in quarter
/// inches.
struct MeasurementScale {
    let domain: ClosedRange<Double>
    let ticks: [Double]

    init(values: [Double]) {
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        // A flat history still gets a band to sit in.
        let span = max(high - low, max(abs(high) * 0.02, 0.5))
        let step = Self.niceStep(span / 3)

        let bottom = max(((low - span * 0.15) / step).rounded(.down) * step, 0)
        let top = ((high + span * 0.15) / step).rounded(.up) * step

        domain = bottom...top
        ticks = Array(stride(from: bottom, through: top + step / 2, by: step))
    }

    static func niceStep(_ raw: Double) -> Double {
        let candidates: [Double] = [0.25, 0.5, 1, 2, 5, 10, 20, 50, 100, 200]
        return candidates.first { $0 >= raw } ?? 500
    }
}

#Preview {
    NavigationStack { MeasurementDetailView(site: .leftBicep) }
        .environment(WorkoutViewModel())
}
