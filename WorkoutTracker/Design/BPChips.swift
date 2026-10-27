//
//  BPChips.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/22/26.
//

import SwiftUI

/// One selectable option — the unit the variant configurator is built from.
///
/// Reads as a small-caps tag with a hairline border, active state carried by
/// the accent exactly as it is everywhere else. Deliberately not a `Picker` or
/// a segmented control: both bring their own system look, and there can be six
/// equipment options on a movement, which no segmented control handles.
struct BPChip: View {

    let label: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .bpLabel(isActive ? BP.Color.accent : BP.Color.textTertiary)
                .lineLimit(1)
                .padding(.horizontal, BP.Space.sm)
                .padding(.vertical, BP.Space.xs + 2)
                .background(isActive ? BP.Color.accent.opacity(0.12) : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: BP.Radius.control)
                        .strokeBorder(isActive ? BP.Color.hairline : BP.Color.hairlineFaint,
                                      lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// A grid cell that toggles: a name, and a check when it's on.
///
/// Bigger than a `BPChip` — it fills its grid column — because it's for
/// picking from a fixed list (muscle groups) rather than options inline in
/// a sentence of chips. Shared by the split and exercise editors so both
/// muscle grids read as the same control.
struct BPCheckTile: View {

    let label: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        // No animation on the caller's state — the tile's own fill/border
        // transition is the feedback, and animating the grid makes the whole
        // layout twitch when a longer name changes the row height.
        Button(action: action) {
            HStack(spacing: BP.Space.xs) {
                Text(label)
                    .font(BP.Font.body)
                    .foregroundStyle(isOn ? BP.Color.accent : BP.Color.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer(minLength: 0)

                // Same check the exercise picker uses for "already added".
                Text(isOn ? "✓" : "")
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.accent)
            }
            .padding(.horizontal, BP.Space.sm)
            .padding(.vertical, BP.Space.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isOn ? BP.Color.accent.opacity(0.14) : BP.Color.well)
            .overlay(
                RoundedRectangle(cornerRadius: BP.Radius.control)
                    .strokeBorder(isOn ? BP.Color.accent.opacity(0.8) : BP.Color.hairlineFaint,
                                  lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.12), value: isOn)
    }
}

/// Lays its subviews out left to right, wrapping to a new line when the next
/// one won't fit.
///
/// A horizontal `ScrollView` would have been less code, but it hides options
/// off the edge — and on a movement with six equipment choices you'd never know
/// the sixth was there. Wrapping keeps every option on screen from an SE up,
/// which is what rule 6 asks for.
struct BPFlow: Layout {

    var spacing: CGFloat = BP.Space.xs

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let rows = arrange(subviews, within: width)
        return CGSize(width: width, height: rows.last.map { $0.y + $0.height } ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize,
                       subviews: Subviews, cache: inout ()) {
        for row in arrange(subviews, within: bounds.width) {
            for item in row.items {
                subviews[item.index].place(
                    at: CGPoint(x: bounds.minX + item.x, y: bounds.minY + row.y),
                    proposal: .unspecified
                )
            }
        }
    }

    private struct Row {
        var y: CGFloat
        var height: CGFloat = 0
        var items: [(index: Int, x: CGFloat)] = []
    }

    private func arrange(_ subviews: Subviews, within width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row(y: 0)
        var x: CGFloat = 0

        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)

            // `x > 0` so a chip wider than the container still gets its own row
            // rather than looping forever on an empty one.
            if x > 0, x + size.width > width {
                rows.append(row)
                row = Row(y: row.y + row.height + spacing)
                x = 0
            }

            row.items.append((index, x))
            row.height = max(row.height, size.height)
            x += size.width + spacing
        }

        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}
