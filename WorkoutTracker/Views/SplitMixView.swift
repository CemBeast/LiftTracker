//
//  SplitMixView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/5/26.
//

import SwiftUI

/// Pushed from the "Split Mix" tile: every split you've trained, ranked.
///
/// The hero used to be a donut in shades of the accent. Both halves of that
/// were wrong — see `SplitScaleBar` for the chart, `BP.Color.traces` for the
/// colour — and it's a scale bar in trace hues now.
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
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            HStack {
                Text("Sessions").bpLabel()
                Spacer(minLength: BP.Space.sm)
                Text("\(vm.workouts.count) total")
                    .bpLabel(BP.Color.textTertiary)
            }

            SplitScaleBar(shares: shares, palette: palette, height: 34)
            SplitScaleRule()
        }
        .bpPanel()
    }

    private var breakdown: some View {
        VStack(spacing: 0) {
            ForEach(Array(shares.enumerated()), id: \.element.id) { index, share in
                if index > 0 { BPRule(faint: true) }
                row(for: share)
            }
        }
        .bpPanel(padding: 0)
    }

    private func row(for share: SplitShare) -> some View {
        HStack(spacing: BP.Space.md) {
            // The swatch carries the token as well as the colour, so this row
            // is the legend for both the bar above and the calendar's cells.
            Text(palette.token(for: share.split))
                .font(BP.Font.micro)
                .foregroundStyle(palette.onTrace)
                .padding(.horizontal, BP.Space.xs)
                .padding(.vertical, 2)
                .background(palette.color(for: share.split))
                .fixedSize()

            Text(share.split.name)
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

    private var shares: [SplitShare] { vm.workouts.splitShares }

    private var palette: SplitPalette { SplitPalette(vm.workouts) }
}
