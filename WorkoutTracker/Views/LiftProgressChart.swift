//
//  LiftProgressChart.swift
//  WorkoutTracker
//

import SwiftUI
import Charts

/// One exercise's history, a window at a time: the hardest set each session
/// (line) over how many sets you did (blocks), paged a month or six at a time.
///
/// One chart with two bands rather than two charts stacked. Two charts would
/// each need to scroll and be kept in step with the other — one swipe, two
/// scroll views, and any lag shows as points sliding off their blocks. One
/// chart has one scroll position, so the bands can't drift apart.
///
/// It is still not a dual-axis chart: only the line band has a scale. The
/// blocks are counted, never read off an axis, so the two bands' heights are
/// never compared against each other.
struct LiftProgressChart: View {

    let progress: LiftProgress

    @State private var range: ProgressRange = .month
    /// The leading edge of what's on screen, live while you drag.
    @State private var position: Date
    /// `position` once it has stopped moving. The scale and the readout follow
    /// this, so the line re-fits once per page instead of wobbling mid-swipe.
    @State private var settled: Date
    /// Where the drag was when your finger lifted — see `DayLock`.
    @State private var release = ReleasePoint()

    init(progress: LiftProgress) {
        self.progress = progress
        let start = ProgressRange.month.latestStart()
        _position = State(initialValue: start)
        _settled = State(initialValue: start)
    }

    private var metric: ProgressMetric { progress.metric }

    var body: some View {
        let points = progress.points(for: range)
        let window = range.interval(from: settled)
        let visible = points.filter { window.contains($0.date) }
        let scale = ValueScale(values: Self.framing(points, in: window).map(\.top), metric: metric)
        let bands = Bands(line: scale.domain, tallest: points.map(\.sets).max() ?? 1)

        VStack(alignment: .leading, spacing: BP.Space.md) {
            BPSegmented(options: ProgressRange.allCases.map { ($0, $0.title) },
                        selection: $range)
            navigator(points)
            readout(visible)
            chart(points, scale: scale, bands: bands, visible: visible)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
        // Keep the end of the window where it was: zooming out from November
        // shows June–November, not November–April.
        .onChange(of: range) { old, new in
            let end = old.interval(from: Calendar.current.startOfDay(for: position)).end
            let start = Calendar.current.date(byAdding: .month, value: -new.months, to: end)!
            position = clamp(start, range: new, points: progress.points(for: new))
            settled = position
        }
        .onChange(of: position) { _, new in release.date = new }
        // A debounce: each move cancels the last wait, so this only lands once
        // the chart has been still for a moment.
        .task(id: position) {
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            withAnimation(.snappy(duration: 0.25)) { settled = position }
        }
    }

    // MARK: - Navigator

    /// `[<]  NOV 2026  [>]`. Follows the drag live, so the name changes as a
    /// month boundary passes under your finger rather than after you let go.
    private func navigator(_ points: [ProgressPoint]) -> some View {
        let start = position
        let earliest = range.earliestStart(first: points.first?.date)
        let latest = range.latestStart()

        return HStack(spacing: BP.Space.sm) {
            pageButton("[<]", label: "Earlier", enabled: start > earliest) { page(-1, points) }
            Spacer(minLength: 0)
            Text(windowTitle(range.interval(from: start)))
                .font(BP.Font.heading)
                .textCase(.uppercase)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
            Spacer(minLength: 0)
            pageButton("[>]", label: "Later", enabled: start < latest) { page(1, points) }
        }
    }

    private func pageButton(_ glyph: String, label: String, enabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(glyph)
                .font(BP.Font.readout)
                .foregroundStyle(enabled ? BP.Color.accent : BP.Color.textTertiary)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    /// A whole window per tap, from wherever the swipe left it — mid-month
    /// stays mid-month. Swiping is for browsing; the arrows are for jumping.
    private func page(_ direction: Int, _ points: [ProgressPoint]) {
        let start = Calendar.current.startOfDay(for: position)
        let next = Calendar.current.date(byAdding: .month, value: direction * range.months, to: start)!
        withAnimation(.snappy(duration: 0.3)) {
            position = clamp(next, range: range, points: points)
        }
    }

    private func clamp(_ start: Date, range: ProgressRange, points: [ProgressPoint]) -> Date {
        let earliest = range.earliestStart(first: points.first?.date)
        return min(max(start, earliest), range.latestStart())
    }

    /// `NOV 2026` · `SEP – OCT 2026` · `JUN – NOV 2026` · `DEC 2026 – JAN 2027`
    ///
    /// Names the first and last month the window touches, so a 1M window
    /// parked on the 15th reads as the two months it straddles.
    private func windowTitle(_ window: DateInterval) -> String {
        let last = window.end.addingTimeInterval(-1)
        let monthYear = Date.FormatStyle.dateTime.month(.abbreviated).year()
        if Calendar.current.isDate(window.start, equalTo: last, toGranularity: .month) {
            return window.start.formatted(monthYear)
        }

        let sameYear = Calendar.current.isDate(window.start, equalTo: last, toGranularity: .year)
        let first = sameYear
            ? window.start.formatted(.dateTime.month(.abbreviated))
            : window.start.formatted(monthYear)
        return "\(first) – \(last.formatted(monthYear))"
    }

    // MARK: - Readout

    /// The metric's name and the window's best set. The set count lives on the
    /// blocks' own label, next to what it's counting.
    private func readout(_ visible: [ProgressPoint]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
            Text(metric.title).bpLabel()
            Spacer(minLength: BP.Space.sm)
            Text(visible.max(by: { $0.rank < $1.rank }).map(bestText) ?? "—")
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    /// `76 lb` · `+25 lb × 5 reps` · `+25 lb · 1:30` — the same shapes the set
    /// rows use, so a belted best reads the way you logged it.
    private func bestText(_ point: ProgressPoint) -> String {
        let value = metric.readout(point.top)
        guard point.added != 0 else { return value }
        let joiner = metric == .seconds ? " · " : " × "
        return WorkoutSet.addedText(point.added) + joiner + value
    }

    // MARK: - Chart

    private func chart(_ points: [ProgressPoint], scale: ValueScale, bands: Bands,
                       visible: [ProgressPoint]) -> some View {
        let layout = LineLayout(points)
        let earliest = range.earliestStart(first: points.first?.date)
        let end = range.latestStart().addingTimeInterval(range.visibleLength)

        return Chart {
            ForEach(layout.marks) { mark in
                LineMark(x: .value("Date", mark.point.date),
                         y: .value(metric.title, mark.point.top),
                         series: .value("Run", mark.run))
                    .foregroundStyle(BP.Color.accent)
                    .lineStyle(StrokeStyle(lineWidth: BP.Chart.stroke))

                PointMark(x: .value("Date", mark.point.date),
                          y: .value(metric.title, mark.point.top))
                    .symbol(.square)
                    .symbolSize(BP.Chart.point)
                    .foregroundStyle(BP.Color.accent)
                    .annotation(position: .top, spacing: BP.Space.xs) {
                        if let load = mark.loadLabel {
                            Text(load)
                                .font(BP.Font.micro)
                                .foregroundStyle(BP.Color.textSecondary)
                                .lineLimit(1)
                        }
                    }
            }

            ForEach(layout.gaps) { gap in
                ForEach([gap.from, gap.to]) { point in
                    LineMark(x: .value("Date", point.date),
                             y: .value(metric.title, point.top),
                             series: .value("Run", gap.run))
                        .foregroundStyle(BP.Color.accent.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
            }

            RuleMark(y: .value("Sets", bands.barBottom))
                .foregroundStyle(BP.Color.hairline)
                .lineStyle(StrokeStyle(lineWidth: 1))

            ForEach(points) { point in
                blocks(for: point, bands: bands)
            }
        }
        .chartXScale(domain: earliest...end)
        .chartScrollableAxes(.horizontal)
        .chartXVisibleDomain(length: range.visibleLength)
        .chartScrollPosition(x: $position)
        .chartScrollTargetBehavior(DayLock(release: release))
        .chartXAxis { xAxis }
        .chartYScale(domain: bands.domain)
        // Labels in their own gutter on the right, outside the plot, so the
        // line never runs underneath them. Swift Charts pins this gutter while
        // the plot scrolls. Only the line band's ticks — the blocks are counted.
        .chartYAxis {
            AxisMarks(position: .trailing, values: scale.ticks) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(BP.Color.hairlineFaint)
                AxisValueLabel {
                    if let tick = value.as(Double.self) {
                        Text(metric.format(tick))
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.textTertiary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                if let frame = proxy.plotFrame {
                    overlay(proxy: proxy, plot: geo[frame], scale: scale, bands: bands,
                            visible: visible)
                }
            }
        }
        .frame(height: BP.Chart.lineHeight + BP.Chart.bandGap + BP.Chart.barHeight)
    }

    /// One block per set while they're few enough to count at a glance; past
    /// that (a heavy week on 6M) the blocks would shrink to slivers, so it
    /// becomes one bar and the label above carries the number.
    @ChartContentBuilder
    private func blocks(for point: ProgressPoint, bands: Bands) -> some ChartContent {
        let style = BP.Color.accent.opacity(0.6)

        if bands.countable {
            ForEach(0..<point.sets, id: \.self) { index in
                let (start, end) = bands.block(index)
                RectangleMark(x: .value("Date", point.date),
                              yStart: .value("Sets", start), yEnd: .value("Sets", end),
                              width: .fixed(BP.Chart.barWidth))
                    .foregroundStyle(style)
            }
        } else {
            RectangleMark(x: .value("Date", point.date),
                          yStart: .value("Sets", bands.barBottom),
                          yEnd: .value("Sets", bands.barBottom + Double(point.sets) * bands.perSet),
                          width: .fixed(BP.Chart.barWidth))
                .foregroundStyle(style)
        }
    }

    /// Short labels that start at their tick and run right, so the last one
    /// can't be squeezed into `NOV…` against the edge. Day numbers on 1M —
    /// the navigator already names the month — and month names on 6M.
    private var xAxis: some AxisContent {
        AxisMarks(values: .stride(by: range == .month ? .weekOfYear : .month)) { value in
            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                .foregroundStyle(BP.Color.hairlineFaint)
            AxisTick(length: BP.Space.xs, stroke: StrokeStyle(lineWidth: 1))
                .foregroundStyle(BP.Color.hairline)
            AxisValueLabel(anchor: .topLeading) {
                if let date = value.as(Date.self) {
                    Text(range == .month
                         ? date.formatted(.dateTime.day())
                         : date.formatted(.dateTime.month(.abbreviated)))
                        .font(BP.Font.micro)
                        .textCase(.uppercase)
                        .foregroundStyle(BP.Color.textTertiary)
                }
            }
        }
    }

    // MARK: - Overlay

    /// Everything that stays put while the marks scroll underneath: the
    /// blocks' caption and the empty-window notice.
    ///
    /// Each label hangs off a zero-size frame at its anchor point, aligned
    /// bottom-leading, so the text grows up and right from there whatever size
    /// Dynamic Type makes it. x is the overlay's own left edge, not the plot
    /// frame's — while scrolling, the plot frame is the whole scrolled
    /// content and its left edge is somewhere off screen.
    private func overlay(proxy: ChartProxy, plot: CGRect, scale: ValueScale, bands: Bands,
                         visible: [ProgressPoint]) -> some View {
        ZStack {
            // `position(forY:)` is measured from the plot's top, not the chart's.
            if let y = proxy.position(forY: bands.barTop) {
                let sets = visible.map(\.sets).reduce(0, +)
                caption(Text("Sets · \(sets)"), at: plot.minY + y - BP.Space.xs)
                    .bpLabel()
            }

            if visible.isEmpty {
                Text("No sessions")
                    .bpLabel(BP.Color.textTertiary)
                    .position(x: plot.width / 2, y: plot.minY + BP.Chart.lineHeight / 2)
            }
        }
        .allowsHitTesting(false)
    }

    private func caption(_ text: Text, at y: CGFloat) -> some View {
        text
            .lineLimit(1)
            .fixedSize()
            .padding(.bottom, 1)
            .frame(width: 0, height: 0, alignment: .bottomLeading)
            .position(x: 0, y: y)
    }

    // MARK: - Scale framing

    /// What the line's scale should fit: the window's points plus the nearest
    /// one either side. Those neighbours are where the line runs off the edges,
    /// and leaving them out would let it shoot out of its band — down into the
    /// blocks, or up into the readout. An empty window falls back to the whole
    /// history so it still shows a sensible scale.
    private static func framing(_ points: [ProgressPoint], in window: DateInterval) -> [ProgressPoint] {
        guard let first = points.firstIndex(where: { $0.date >= window.start }),
              let last = points.lastIndex(where: { $0.date < window.end }),
              first <= last
        else { return points }

        return Array(points[max(first - 1, 0)...min(last + 1, points.count - 1)])
    }
}

// MARK: - Day lock

/// The last scroll position the drag reported. A class so `DayLock` (a value
/// handed to Swift Charts once) reads the live value, and so writing it on
/// every scroll frame doesn't re-render the chart.
private final class ReleasePoint {
    var date: Date = .distantPast
}

/// Comes to rest on the day under your finger when it lifts — no glide.
///
/// Swift Charts calls this the moment you let go, with `target` already thrown
/// forward by the swipe's momentum. Throwing that away and aiming at the day
/// the drag was on instead is what kills the drift: the chart eases a few
/// points onto the nearest midnight and stops.
private struct DayLock: ChartScrollTargetBehavior {
    let release: ReleasePoint

    func updateTarget(_ target: inout ScrollTarget, context: ChartScrollTargetBehaviorContext) {
        guard release.date != .distantPast else { return }
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: release.date)
        let next = calendar.date(byAdding: .day, value: 1, to: day)!
        let nearest = release.date.timeIntervalSince(day) < next.timeIntervalSince(release.date)
            ? day : next

        guard let x = context.chartProxy.position(forX: nearest) else { return }
        let furthest = max(context.contentSize.width - context.containerSize.width, 0)
        target.rect.origin.x = min(max(x, 0), furthest)
    }
}

// MARK: - Bands

/// The chart's one y-scale, split into the line's band on top and the blocks'
/// band below.
///
/// The line keeps its real units; the blocks' band is laid out underneath in
/// those same units, sized so it comes out `BP.Chart.barHeight` points tall
/// whatever the line's scale. Only the line band gets gridlines and labels.
private struct Bands {
    let domain: ClosedRange<Double>
    let barBottom: Double
    let barTop: Double
    /// Height of one set, in line units.
    let perSet: Double
    /// Few enough sets to draw one block each.
    let countable: Bool

    init(line: ClosedRange<Double>, tallest: Int) {
        let perPoint = (line.upperBound - line.lowerBound) / BP.Chart.lineHeight
        barTop = line.lowerBound - BP.Chart.bandGap * perPoint
        barBottom = barTop - BP.Chart.barHeight * perPoint
        perSet = (barTop - barBottom) / Double(max(tallest, 1))
        countable = tallest <= 8
        domain = barBottom...line.upperBound
    }

    /// Set `index`'s block, inset so neighbours read as separate blocks.
    func block(_ index: Int) -> (Double, Double) {
        let gap = perSet * 0.12
        let start = barBottom + Double(index) * perSet
        return (start + gap, start + perSet - gap)
    }
}

// MARK: - Line runs

/// How the line is broken up.
///
/// A new run starts wherever the load changes — 12 bodyweight reps and 5 reps
/// with +25 on a belt aren't on one scale, so joining them would draw a crash
/// that isn't one — and the first point of each new run is labelled with its
/// load. A long layoff also breaks the line, but bridged with a dashed segment
/// so it doesn't look like you trained straight through it.
private struct LineLayout {

    struct Mark: Identifiable {
        let point: ProgressPoint
        let run: String
        let loadLabel: String?
        var id: Date { point.id }
    }

    struct Gap: Identifiable {
        let from: ProgressPoint
        let to: ProgressPoint
        var run: String { "gap-\(id.timeIntervalSince1970)" }
        var id: Date { from.id }
    }

    /// Two weeks off — longer than a missed session, short of a real break.
    static let layoff: TimeInterval = 15 * 86_400

    let marks: [Mark]
    let gaps: [Gap]

    init(_ points: [ProgressPoint]) {
        var marks: [Mark] = []
        var gaps: [Gap] = []
        var run = 0

        for (index, point) in points.enumerated() {
            guard index > 0 else {
                // Plain bodyweight needs no caption; an already-loaded start does.
                let label = point.added != 0 ? WorkoutSet.addedText(point.added) : nil
                marks.append(Mark(point: point, run: "run-0", loadLabel: label))
                continue
            }

            let previous = points[index - 1]
            let loadChanged = previous.added != point.added
            let layoff = point.date.timeIntervalSince(previous.date) > Self.layoff

            if loadChanged || layoff { run += 1 }
            if layoff && !loadChanged { gaps.append(Gap(from: previous, to: point)) }

            let label = loadChanged
                ? (point.added == 0 ? "BW" : WorkoutSet.addedText(point.added))
                : nil
            marks.append(Mark(point: point, run: "run-\(run)", loadLabel: label))
        }

        self.marks = marks
        self.gaps = gaps
    }
}

// MARK: - Scale

/// A y-domain snapped to round gridlines, padded so the extreme points sit
/// inside the plot rather than on its edge.
///
/// Not zero-based: a lift moving from 60 to 66 would be a flat line on a
/// 0…66 scale. The labels on the gridlines are what keep that honest.
private struct ValueScale {
    let domain: ClosedRange<Double>
    let ticks: [Double]

    init(values: [Double], metric: ProgressMetric) {
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        // A flat history still gets a visible band to sit in.
        let span = max(high - low, max(abs(high) * 0.1, 1))
        let step = Self.niceStep(span / 2, metric: metric)

        var bottom = ((low - span * 0.1) / step).rounded(.down) * step
        if low >= 0 { bottom = max(bottom, 0) }
        let top = ((high + span * 0.1) / step).rounded(.up) * step

        domain = bottom...top
        ticks = Array(stride(from: bottom, through: top, by: step))
    }

    /// The smallest round step at least `raw`. Time counts in clock units —
    /// a gridline every 50 seconds reads as noise — everything else in
    /// 1, 2 or 5 × 10ⁿ, never under 1 since reps are whole numbers.
    private static func niceStep(_ raw: Double, metric: ProgressMetric) -> Double {
        if metric == .seconds {
            let clock: [Double] = [5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600]
            return clock.first { $0 >= raw } ?? (raw / 3600).rounded(.up) * 3600
        }
        let magnitude = pow(10, (log10(max(raw, 1))).rounded(.down))
        let step = [1.0, 2, 5, 10].map { $0 * magnitude }.first { $0 >= raw } ?? magnitude * 10
        return max(step, 1)
    }
}

// MARK: - Metric text

extension ProgressMetric {

    var title: String {
        switch self {
        case .estimatedMax: "Est. 1RM"
        case .reps:         "Best set"
        case .seconds:      "Longest hold"
        }
    }

    /// A bare value, for gridlines.
    func format(_ value: Double) -> String {
        switch self {
        case .estimatedMax: value.formatted(.number.precision(.fractionLength(0...1)))
        case .reps:         "\(Int(value.rounded()))"
        case .seconds:      Duration.seconds(value).formatted(.time(pattern: .minuteSecond))
        }
    }

    /// A value with its unit, for the header.
    func readout(_ value: Double) -> String {
        switch self {
        case .estimatedMax: "\(format(value)) lb"
        case .reps:         "\(format(value)) reps"
        case .seconds:      format(value)
        }
    }
}
