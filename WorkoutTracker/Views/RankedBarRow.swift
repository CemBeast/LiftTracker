//
//  RankedBarRow.swift
//  WorkoutTracker
//

import SwiftUI

/// One line of a ranking: place, name and value, over a bar and its percent.
/// Shared by Total Volume (lifts) and Split Mix (muscles).
///
/// Two lines so both numbers right-align in their own column without a
/// fixed-width frame: the value sits at the end of the name line, the share at
/// the end of the bar line.
struct RankedBarRow: View {

    let place: Int
    let name: String
    /// A small qualifier after the name, e.g. `+WT`.
    var tag: String?
    let value: String
    /// Printed as the percent, 0…1.
    let share: Double
    /// The bar's length, 0…1 of the width it has.
    let barFraction: Double

    var body: some View {
        VStack(alignment: .leading, spacing: BP.Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                Text(String(format: "%02d", place))
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textTertiary)

                Text(name)
                    .font(BP.Font.body)
                    .textCase(.uppercase)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)

                if let tag {
                    Text(tag).bpLabel(BP.Color.textTertiary)
                }

                Spacer(minLength: BP.Space.sm)

                Text(value)
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(1)
                    .layoutPriority(1)
            }

            HStack(spacing: BP.Space.sm) {
                bar

                Text(share.formatted(.percent.precision(.fractionLength(0))))
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, BP.Space.md)
        .padding(.vertical, BP.Space.sm + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }

    /// Accent, not a trace hue: the trace colours mean "which split"
    /// everywhere else, and these rows aren't splits.
    private var bar: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(BP.Color.accent.opacity(0.7))
                .frame(width: proxy.size.width * barFraction)
        }
        .frame(height: BP.Space.xs)
    }
}
