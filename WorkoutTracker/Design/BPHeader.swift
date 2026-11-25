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
    /// (The edge swipe-back it also takes is restored in `BPSwipeBack.swift`.)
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

/// `[EDIT]` ⇄ `[DONE]`, for the header's trailing slot.
///
/// Same bracketed-token idiom as `[<]` and `[X]`, so it reads as existing
/// vocabulary rather than a new kind of control.
struct BPEditToggle: View {

    @Binding var isEditing: Bool

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { isEditing.toggle() }
        } label: {
            Text(isEditing ? "[DONE]" : "[EDIT]")
                .font(BP.Font.readout)
                .foregroundStyle(isEditing ? BP.Color.accent : BP.Color.textSecondary)
                .lineLimit(1)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

extension Date {
    /// `08.05.26` — the datestamp used across the app's headers.
    var bpStamp: String {
        formatted(.dateTime.month(.twoDigits).day(.twoDigits).year(.twoDigits)
            .locale(Locale(identifier: "en_US_POSIX")))
            .replacingOccurrences(of: "/", with: ".")
    }

    /// `TODAY` · `1D AGO` · `47D AGO` — how long since this date, in whole
    /// calendar days.
    ///
    /// Counts day boundaries rather than 24-hour spans, so a session logged
    /// last night reads "1D AGO" this morning instead of "TODAY".
    var bpDaysAgo: String {
        let days = Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: self),
            to: Calendar.current.startOfDay(for: .now)
        ).day ?? 0

        return days <= 0 ? "TODAY" : "\(days)D AGO"
    }

    /// `TODAY` · `3D` · `2W` · `4MO` · `1Y` — how long ago, in one unit
    /// rounded to the nearest, so a column of them stays short and aligned.
    ///
    /// Weeks start at 7 days, months at 30, and years once the months would
    /// round to 12 — "12MO" would just be a longer way of writing "1Y".
    func bpAge(now: Date = .now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: self),
            to: calendar.startOfDay(for: now)
        ).day ?? 0

        func nearest(_ value: Double) -> Int {
            max(1, Int(value.rounded(.toNearestOrAwayFromZero)))
        }

        let d = Double(days)
        if days <= 0 { return "TODAY" }
        if days < 7  { return "\(days)D" }
        if days < 30 { return "\(min(4, nearest(d / 7)))W" }

        let months = nearest(d / 30.44)
        if months < 12 { return "\(months)MO" }
        return "\(nearest(d / 365.25))Y"
    }
}
