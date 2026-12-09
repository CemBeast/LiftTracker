//
//  ExerciseHeader.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/5/26.
//

import SwiftUI

/// Tappable row that names an exercise and expands/collapses whatever is
/// listed under it.
///
/// Shared deliberately: the active workout and the history detail screen show
/// the same thing (an exercise and its sets) and so use the same component. The
/// only difference is `trailing` — a delete button while logging, nothing when
/// reading back an old session.
struct ExerciseHeader<Trailing: View>: View {

    let name: String
    var detail: String?
    let isExpanded: Bool
    let toggle: () -> Void
    /// Holding the name instead of tapping it. Only the active workout sets
    /// this (jump to the lift's history); everywhere else the header is a
    /// plain button.
    var onLongPress: (() -> Void)? = nil
    /// Stamps the row `DELOAD`. On the header rather than in a footer so it
    /// survives collapsing — a folded deload still reads as one.
    var isDeload = false
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: BP.Space.md) {
            // One target covering marker + name, so the whole left side is
            // tappable and `trailing` stays independently tappable.
            if let onLongPress {
                // Not a `Button`: a Button still fires its tap when you lift
                // after a long hold, so the panel would toggle as well as
                // navigate. Two gestures on a plain view are exclusive.
                //
                // Order matters: the gesture attached first wins ties. With
                // the tap first, the hold had to wait for the tap to give up
                // (~0.5s) whatever `minimumDuration` said. Hold first means a
                // tap only waits until you lift — which is when it fires anyway.
                label
                    .onLongPressGesture(minimumDuration: 0.3, perform: onLongPress)
                    .onTapGesture(perform: toggle)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(named: "History", onLongPress)
            } else {
                Button(action: toggle) { label }
                    .buttonStyle(.plain)
            }

            trailing
        }
    }

    private var label: some View {
        HStack(alignment: .top, spacing: BP.Space.md) {
            // A bracketed +/- rather than a chevron: it's typographic,
            // so it sits on the mono baseline with everything else.
            Text(isExpanded ? "[-]" : "[+]")
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.accent)

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(BP.Font.heading)
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(BP.Color.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)

                if isDeload {
                    Text("Deload").bpLabel(BP.Color.textSecondary)
                }

                if let detail {
                    Text(detail)
                        .font(BP.Font.micro)
                        .foregroundStyle(BP.Color.textTertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }
}

extension ExerciseHeader where Trailing == EmptyView {
    init(name: String, detail: String? = nil, isExpanded: Bool,
         toggle: @escaping () -> Void, onLongPress: (() -> Void)? = nil,
         isDeload: Bool = false) {
        self.init(name: name, detail: detail, isExpanded: isExpanded,
                  toggle: toggle, onLongPress: onLongPress, isDeload: isDeload) {
            EmptyView()
        }
    }
}
