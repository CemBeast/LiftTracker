//
//  ExerciseIndexRow.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/24/26.
//

import SwiftUI

/// One line of a By Exercise list: a label on the left, how long ago on the
/// right, and a `›` because it opens something.
///
/// Shared by the index and the variant list, which are the same list at two
/// depths — movements, then the variants of one. The session list at the bottom
/// of the drill-down doesn't use it: those rows expand in place rather than
/// pushing, so they wear `ExerciseHeader`'s `[+]` instead of a `›`.
struct ExerciseIndexRow: View {

    let label: String
    let date: Date

    var body: some View {
        HStack(spacing: BP.Space.sm) {
            Text(label)
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)

            Spacer(minLength: BP.Space.sm)

            Text(date.bpDaysAgo)
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.accent.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text("›")
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
        }
        .padding(.horizontal, BP.Space.md)
        .padding(.vertical, BP.Space.sm + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)   // the whole row is the target, not just the text
    }
}

/// A run of rows as one panel, divided by faint rules — a table rather than a
/// stack of loose cards, matching how the exercise picker draws a muscle group.
struct ExerciseIndexPanel<Item: Identifiable, Row: View>: View {

    let items: [Item]
    @ViewBuilder var row: (Item) -> Row

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { BPRule(faint: true) }
                row(item)
            }
        }
        .bpPanel(padding: 0)
    }
}
