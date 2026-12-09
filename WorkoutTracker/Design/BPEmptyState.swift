//
//  BPEmptyState.swift
//  WorkoutTracker
//

import SwiftUI

/// What a screen shows before there's anything to show: a title and one line
/// of what will appear here.
///
/// Pinned to the top under the header, never centered. A screen that hands
/// this straight to its body (no `ScrollView` around it) would otherwise have
/// SwiftUI center it in the leftover space, so the same message sat in the
/// middle of Recent but at the top of Split Mix. The frame here makes every
/// screen agree, wherever it's placed.
struct BPEmptyState: View {

    let title: String
    let message: String

    var body: some View {
        VStack(spacing: BP.Space.md) {
            Text(title)
                .font(BP.Font.title)
                .textCase(.uppercase)
                .foregroundStyle(BP.Color.textSecondary)
                .multilineTextAlignment(.center)

            Text(message)
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(BP.Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
