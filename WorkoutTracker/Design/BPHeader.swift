//
//  BPHeader.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/5/26.
//

import SwiftUI

/// The title block at the top of every screen.
///
/// Replaces `navigationTitle` outright — the system large title is SF Pro and
/// can't be made to sit in this theme. Pin it with
/// `.safeAreaInset(edge: .top)` so it stays put while content scrolls under.
struct BPHeader<Trailing: View>: View {

    let title: String
    var subtitle: String?
    /// Draws a `[<]` before the title. Required on any pushed screen, since the
    /// system navigation bar is hidden app-wide and takes its back button with it.
    var onBack: (() -> Void)?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack(alignment: .firstTextBaseline, spacing: BP.Space.sm) {
                if let onBack {
                    Button(action: onBack) {
                        Text("[<]")
                            .font(BP.Font.title)
                            .foregroundStyle(BP.Color.accent)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }

                Text(title)
                    .font(BP.Font.display)
                    .textCase(.uppercase)
                    .tracking(0.5)
                    // A long title on an SE at large type has to shrink rather
                    // than push the trailing readout off screen.
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)

                Spacer(minLength: 0)

                trailing
            }

            if let subtitle {
                Text(subtitle)
                    .bpLabel(BP.Color.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            BPRule()
        }
        .padding(.horizontal, BP.Space.lg)
        .padding(.bottom, BP.Space.sm)
        // Opaque so scrolled content passes behind the header, not through it.
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .top))
    }
}

extension BPHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, onBack: (() -> Void)? = nil) {
        self.init(title: title, subtitle: subtitle, onBack: onBack) { EmptyView() }
    }
}

/// Small cyan readout for the top-right of a header.
struct BPStamp: View {

    let text: String

    var body: some View {
        Text(text)
            .font(BP.Font.micro)
            .foregroundStyle(BP.Color.accent.opacity(0.8))
            .lineLimit(1)
    }
}

extension Date {
    /// `08.05.26` — the datestamp used across the app's headers.
    var bpStamp: String {
        formatted(.dateTime.month(.twoDigits).day(.twoDigits).year(.twoDigits)
            .locale(Locale(identifier: "en_US_POSIX")))
            .replacingOccurrences(of: "/", with: ".")
    }
}
