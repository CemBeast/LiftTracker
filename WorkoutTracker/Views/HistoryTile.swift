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
        // tile. minHeight sets how tall a tile gets when its content is short,
        // which is what actually drives the height of the whole grid.
        .frame(maxWidth: .infinity, minHeight: 158, maxHeight: .infinity, alignment: .topLeading)
        .bpPanel()
        .contentShape(.rect)
    }
}

/// Big number + unit, used by the stat tiles.
struct TileValue: View {

    let value: String
    var unit: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(value)
                .font(BP.Font.figure)
                .foregroundStyle(BP.Color.textPrimary)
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
