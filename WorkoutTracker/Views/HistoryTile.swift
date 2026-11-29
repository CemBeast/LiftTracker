//
//  HistoryTile.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// One card in the History grid.
///
/// `action` is optional: pass one and the tile behaves as a button, leave it
/// nil and it's a read-only stat card. Only the tappable ones get corner marks,
/// so the decoration means something — it marks what you can open.
struct HistoryTile<Content: View>: View {

    let title: String
    var index: Int?
    /// How tall the whole tile gets when its content is short — panel inset
    /// included, so a caller dividing up a screen can work in the units it
    /// actually sees. The grid works this out from the space it has, so tiles
    /// fill a Pro Max and fall back to this floor (and scroll) on an SE.
    var minHeight: CGFloat = 182
    var action: (() -> Void)?
    @ViewBuilder var content: Content

    var body: some View {
        if let action {
            Button(action: action) { card.bpCornerMarks() }
                .buttonStyle(.plain)
        } else {
            card
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack(spacing: BP.Space.xs) {
                if let index {
                    Text(String(format: "%02d", index))
                        .font(BP.Font.micro)
                        .foregroundStyle(BP.Color.accent.opacity(0.75))
                        // Reordering mutates the grid under your finger, so this
                        // is the running position, not a snapshot.
                        .contentTransition(.numericText())
                }
                Text(title)
                    .bpLabel(BP.Color.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }

            Spacer(minLength: BP.Space.sm)

            content

            Spacer(minLength: 0)
        }
        // Fills whatever the grid hands it — the grid decides the size, not the
        // tile. `bpPanel` adds its own inset *outside* this frame, so that has
        // to come off here: otherwise every tile lands 24pt taller than the
        // height its caller asked for, which across three rows is enough to
        // push the last one off the screen.
        .frame(maxWidth: .infinity, minHeight: max(0, minHeight - BP.Space.md * 2),
               maxHeight: .infinity, alignment: .topLeading)
        .bpPanel()
        .contentShape(.rect)
    }
}

/// Big number + unit, used by the stat tiles.
struct TileValue: View {

    let value: String
    var unit: String?
    /// Only ever `textPrimary` or a `GoalProgress` color — the number is
    /// data, and goal progress is the one hue a figure may take (rule 3).
    var color: Color = BP.Color.textPrimary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(value)
                .font(BP.Font.figure)
                .foregroundStyle(color)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            if let unit {
                Text(unit)
                    .bpLabel(BP.Color.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }
}
