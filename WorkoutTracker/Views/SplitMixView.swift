//
//  SplitMixView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/5/26.
//

import SwiftUI

/// Donut of split shares, in shades of the one accent.
///
/// Shared by the History tile and the Split Mix screen — same component at two
/// sizes, so the small preview and the full breakdown always agree.
struct SplitDonut: View {

    let shares: [SplitShare]
    var lineWidth: CGFloat = 9

    var body: some View {
        ZStack {
            ForEach(Array(shares.enumerated()), id: \.element.id) { index, share in
                Circle()
                    // A hairline gap between segments: adjacent shades of one
                    // colour are hard to tell apart without it.
                    .trim(from: share.start, to: max(share.start, share.end - gap))
                    .stroke(BP.Color.accentShade(index, of: shares.count),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                    .padding(lineWidth / 2)   // keep the stroke inside the frame
            }
        }
        .rotationEffect(.degrees(-90))   // start at 12 o'clock, not 3
        .aspectRatio(1, contentMode: .fit)
    }

    private var gap: CGFloat {
        shares.count > 1 ? 0.005 : 0
    }
}

/// Pushed from the "Split Mix" tile: every split you've trained, ranked.
struct SplitMixView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: BP.Space.xl) {
                if shares.isEmpty {
                    emptyState
                } else {
                    chart
                    breakdown
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.lg)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Split Mix",
                     subtitle: "\(vm.workouts.count) sessions · \(shares.count) splits",
                     onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private var chart: some View {
        SplitDonut(shares: shares, lineWidth: 26)
            // Caps the donut on a big phone while still shrinking on a small
            // one — aspectRatio(1) inside SplitDonut keeps it circular either way.
            .frame(maxWidth: 260)
            .overlay {
                VStack(spacing: 0) {
                    Text("\(vm.workouts.count)")
                        .font(BP.Font.figure)
                        .foregroundStyle(BP.Color.textPrimary)
                    Text("sessions")
                        .bpLabel(BP.Color.textTertiary)
                }
            }
            .padding(.top, BP.Space.sm)
    }

    private var breakdown: some View {
        VStack(spacing: 0) {
            ForEach(Array(shares.enumerated()), id: \.element.id) { index, share in
                if index > 0 { BPRule(faint: true) }
                row(for: share, index: index)
            }
        }
        .bpPanel(padding: 0)
    }

    private func row(for share: SplitShare, index: Int) -> some View {
        HStack(spacing: BP.Space.md) {
            // Swatch ties the row to its arc.
            Rectangle()
                .fill(BP.Color.accentShade(index, of: shares.count))
                .frame(width: 10, height: 10)

            Text(share.split.displayName)
                .font(BP.Font.body)
                .textCase(.uppercase)
                .foregroundStyle(BP.Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer(minLength: BP.Space.sm)

            Text("\(share.count) \(share.count == 1 ? "session" : "sessions")")
                .bpLabel(BP.Color.textTertiary)
                .lineLimit(1)

            Text(share.percentText)
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.textPrimary)
                .frame(width: 48, alignment: .trailing)
        }
        .padding(.horizontal, BP.Space.md)
        .padding(.vertical, BP.Space.sm + 2)
    }

    private var emptyState: some View {
        VStack(spacing: BP.Space.md) {
            Text("No Data Yet")
                .font(BP.Font.title)
                .textCase(.uppercase)
                .foregroundStyle(BP.Color.textSecondary)

            Text("Finish a workout and its split shows up here.")
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(BP.Space.xl)
    }

    private var shares: [SplitShare] {
        vm.workouts.splitShares
    }
}
