//
//  BPSearchField.swift
//  WorkoutTracker
//

import SwiftUI

/// A search box in a well: magnifier, field, and a clear button once there's
/// something to clear. Used by the exercise picker and the Exercises library.
struct BPSearchField: View {

    @Binding var text: String
    var prompt = "Search"

    var body: some View {
        HStack(spacing: BP.Space.sm) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(BP.Color.textTertiary)

            TextField(prompt, text: $text)
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(BP.Color.textTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .bpWell(padding: BP.Space.sm)
    }
}
