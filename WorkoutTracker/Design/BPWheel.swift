//
//  BPWheel.swift
//  WorkoutTracker
//

import SwiftUI

/// A labelled button that opens a spinning wheel beneath itself — for picking
/// one of a list too long for `BPSegmented`.
struct BPWheelField<Value: Hashable>: View {

    let label: String
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    @State private var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { isOpen.toggle() }
            } label: {
                HStack(spacing: BP.Space.sm) {
                    Text(label).bpLabel()
                    Spacer(minLength: BP.Space.sm)
                    Text(options.first { $0.value == selection }?.title ?? "")
                        .bpLabel(BP.Color.accent)
                        .minimumScaleFactor(0.7)
                    Image(systemName: "chevron.down")
                        .font(BP.Font.micro)
                        .foregroundStyle(BP.Color.accent)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .lineLimit(1)
                .padding(BP.Space.md)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Closes the wheel" : "Opens a wheel to choose from")

            if isOpen {
                BPRule(faint: true)
                BPWheel(label: label, options: options, selection: $selection)
                    .transition(.opacity)
            }
        }
        .clipped()
        .bpPanel(padding: 0)
    }
}

/// The wheel itself: five rows, the middle one chosen, snapping row by row.
///
/// Hand-built because the system wheel draws its own grey selection pill and
/// proportional type, and neither can be restyled.
struct BPWheel<Value: Hashable>: View {

    let label: String
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    /// The row under the middle band right now. Kept apart from `selection` so
    /// a spin ticks through rows without the screen recomputing at each one;
    /// `selection` is written once the wheel comes to rest.
    @State private var centered: Value?

    /// Grows with Dynamic Type so the text never outgrows its row.
    @ScaledMetric(relativeTo: .subheadline) private var rowHeight = BP.Wheel.rowHeight

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(options, id: \.value) { option in
                    row(option)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        // Lets the first and last rows reach the middle.
        .contentMargins(.vertical, rowHeight * CGFloat(BP.Wheel.rowsAbove), for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $centered, anchor: .center)
        .onScrollPhaseChange { _, phase in
            if phase == .idle { commit() }
        }
        // Opens on the current choice. Set here rather than as the state's
        // starting value, which the scroll view ignores: it hasn't laid out
        // its rows yet, so it would always open on the first one.
        .task { centered = selection }
        // Closed mid-spin: keep the row it was on.
        .onDisappear(perform: commit)
        .frame(height: rowHeight * CGFloat(BP.Wheel.rowsAbove * 2 + 1))
        .background(band)
        .sensoryFeedback(.selection, trigger: centered)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(options.first { $0.value == selection }?.title ?? "")
        .accessibilityAdjustableAction(step)
    }

    private func row(_ option: (value: Value, title: String)) -> some View {
        let isCentered = option.value == centered

        return Text(option.title)
            .font(BP.Font.readout)
            .textCase(.uppercase)
            .foregroundStyle(isCentered ? BP.Color.accent : BP.Color.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, BP.Space.md)
            .frame(maxWidth: .infinity)
            .frame(height: rowHeight)
            .contentShape(.rect)
            .onTapGesture {
                withAnimation(.easeOut(duration: 0.2)) { centered = option.value }
            }
            // Rows tip away from the middle, which is what makes it a drum
            // rather than a list.
            .visualEffect { content, proxy in
                let distance = Self.rowsFromMiddle(proxy)
                return content
                    .opacity(1 - min(abs(distance) * 0.3, 0.8))
                    .rotation3DEffect(.degrees(distance * -20), axis: (x: 1, y: 0, z: 0))
            }
    }

    /// How many rows above (−) or below (+) the middle this row sits.
    nonisolated private static func rowsFromMiddle(_ proxy: GeometryProxy) -> Double {
        guard let visible = proxy.bounds(of: .scrollView), proxy.size.height > 0 else { return 0 }
        return (proxy.size.height / 2 - visible.midY) / proxy.size.height
    }

    private var band: some View {
        Rectangle()
            .fill(BP.Color.accent.opacity(0.12))
            .overlay(alignment: .top) { BPRule() }
            .overlay(alignment: .bottom) { BPRule() }
            .frame(height: rowHeight)
    }

    private func commit() {
        if let centered, centered != selection { selection = centered }
    }

    private func step(_ direction: AccessibilityAdjustmentDirection) {
        guard let index = options.firstIndex(where: { $0.value == selection }) else { return }
        let next = direction == .increment ? index + 1 : index - 1
        guard options.indices.contains(next) else { return }
        selection = options[next].value
        centered = selection
    }
}
