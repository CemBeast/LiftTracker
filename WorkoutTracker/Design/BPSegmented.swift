//
//  BPSegmented.swift
//  WorkoutTracker
//

import SwiftUI

/// A row of equal-width segments in one hairline frame, exactly one active —
/// the blueprint stand-in for a segmented `Picker`, whose system look would
/// leak through the theme. Used for scoping the exercise picker and library.
struct BPSegmented<Value: Hashable>: View {

    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { i in
                segment(options[i])
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: BP.Radius.control)
                .strokeBorder(BP.Color.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
    }

    private func segment(_ option: (value: Value, title: String)) -> some View {
        let isActive = option.value == selection

        return Button { selection = option.value } label: {
            Text(option.title)
                .bpLabel(isActive ? BP.Color.accent : BP.Color.textTertiary)
                .lineLimit(1)
                // Three equal segments on an SE leave a long split name
                // ("Arms & Shoulders") about a third of the width, so it may
                // shrink further than usual — and the inset keeps the shrunk
                // text off the hairline.
                .minimumScaleFactor(0.6)
                .padding(.horizontal, BP.Space.xs)
                .frame(maxWidth: .infinity)
                .padding(.vertical, BP.Space.sm)
                .background(isActive ? BP.Color.accent.opacity(0.12) : .clear)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
