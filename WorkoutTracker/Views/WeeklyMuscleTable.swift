//
//  WeeklyMuscleTable.swift
//  WorkoutTracker
//

import SwiftUI

// The table layout shared by Weekly Sets and Weekly Goals: a muscle name on
// the left, fixed-share number columns on the right. Both screens list the
// same muscles, so they have to line up identically (UI rule 7) — each screen
// supplies only its own cells.
//
// Each muscle is its own well rather than a row in one `Grid`, because the
// rows reorder and a lifted row needs a body of its own. Columns still line
// up: every number cell takes the same share of the screen's width.

/// The number columns. Each is a sixth of the scroll view's width rather than
/// a fixed width, so they line up row to row, widen on a big phone, and leave
/// the name the rest. In the stacked layout (accessibility type sizes) they
/// spread across the row instead.
struct WeeklyColumns<Content: View>: View {
    let isStacked: Bool
    @ViewBuilder let content: Content

    var body: some View {
        if isStacked {
            HStack(spacing: BP.Space.sm) {
                content.frame(maxWidth: .infinity, alignment: .trailing)
            }
        } else {
            HStack(spacing: BP.Space.sm) {
                content
                    .containerRelativeFrame(.horizontal, count: 6, span: 1, spacing: 0,
                                            alignment: .trailing)
            }
        }
    }
}

/// A column caption above the rows.
struct WeeklyCaption: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .bpLabel(BP.Color.textTertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// One muscle's well. Side by side normally; at accessibility type sizes the
/// name takes a line of its own, as on Rep Records — four columns can't share
/// an SE there.
struct WeeklyMuscleRow<Numbers: View>: View {
    let name: String
    let isStacked: Bool
    @ViewBuilder let numbers: Numbers

    var body: some View {
        let label = Text(name.uppercased())
            .font(BP.Font.body)
            .foregroundStyle(BP.Color.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, alignment: .leading)

        Group {
            if isStacked {
                VStack(alignment: .leading, spacing: BP.Space.xs) { label; numbers }
            } else {
                HStack(spacing: BP.Space.sm) { label; numbers }
            }
        }
        .bpWell()
        // So the whole row, not just its text, picks up a reorder hold.
        .contentShape(.rect)
    }
}
