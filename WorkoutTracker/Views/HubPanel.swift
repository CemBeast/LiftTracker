//
//  HubPanel.swift
//  WorkoutTracker
//

import SwiftUI

/// One entry on a hub screen (Advanced Metrics, Goals): icon, title and one
/// line of what it opens. An unbuilt entry is the same panel in tertiary grey
/// with a SOON tag — the hub doubles as the to-do list. The caller decides
/// whether to wrap it in a link; this only draws it.
struct HubPanel: View {
    let glyph: String
    let title: String
    let subtitle: String
    let isAvailable: Bool

    var body: some View {
        let tint = isAvailable ? BP.Color.accent.opacity(0.85) : BP.Color.textTertiary

        HStack(spacing: BP.Space.md) {
            Image(systemName: glyph)
                .font(BP.Font.title)
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: BP.Space.xs) {
                HStack(spacing: BP.Space.sm) {
                    Text(title.uppercased())
                        .font(BP.Font.heading)
                        .foregroundStyle(isAvailable ? BP.Color.textPrimary
                                                     : BP.Color.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)

                    if !isAvailable {
                        Text("Soon").bpLabel(BP.Color.textTertiary)
                    }
                }

                Text(subtitle)
                    .font(BP.Font.micro)
                    .foregroundStyle(isAvailable ? BP.Color.textSecondary
                                                 : BP.Color.textTertiary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)
        }
        .bpPanel()
        .contentShape(.rect)
    }
}
