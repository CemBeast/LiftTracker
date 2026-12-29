//
//  MuscleMap.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 11/6/26.
//

import SwiftUI

/// Which anatomy chart to draw. Male only for now; a female body is a second
/// pair of plates cut from the same reference, so it lands as a new case here
/// rather than a change to `MuscleMap`.
enum BodyChart {
    case male

    var front: String {
        switch self {
        case .male: "BodyMaleFront"
        }
    }

    var back: String {
        switch self {
        case .male: "BodyMaleBack"
        }
    }
}

/// The anatomy chart — front and back of the body, side by side.
///
/// Shared by the Avatar tab and the calendar's day readback, so the figure you
/// see after a session is the same figure the avatar shows.
///
/// The plates are raster cut-outs of `BodyReferences/Muscle Anatomy Male and
/// Female.JPG` with the white ground knocked out, so they sit directly on the
/// blueprint field. Their grey is the resting state: muscles will be tinted
/// over it as they're trained, never repainted underneath it.
struct MuscleMap: View {

    var chart: BodyChart = .male
    /// The colour to paint each muscle group. Groups left out stay at the
    /// plate's resting grey — the caller decides what "lit" means (recovery on
    /// the avatar, hit-that-day on the calendar), this view only paints it.
    var tint: [MuscleGroup: Color] = [:]

    var body: some View {
        HStack(alignment: .top, spacing: BP.Space.md) {
            plate(chart.front, label: "Anterior")
            plate(chart.back, label: "Posterior")
        }
        // Centred in whatever room it's given, with each caption hugging its
        // figure — stretching the image instead parks the captions at the
        // bottom of a tall screen, far from what they name.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func plate(_ asset: String, label: String) -> some View {
        VStack(spacing: BP.Space.xs) {
            ZStack {
                layer(asset)

                // Each mask is the same size as its plate, so stacking them
                // registers exactly. Only groups this plate actually has a
                // mask for are drawn — there's no back-view chest to ask for.
                ForEach(MuscleMasks.groups[asset] ?? [], id: \.self) { group in
                    if let colour = tint[group] {
                        layer("\(asset)-\(group.rawValue)")
                            .foregroundStyle(colour)
                    }
                }
            }
            .accessibilityHidden(true)

            Text(label)
                .bpLabel(BP.Color.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func layer(_ asset: String) -> some View {
        Image(asset)
            .resizable()
            // Plates were upsampled 4× when cut, but the reference itself is
            // small; high-quality filtering keeps the lines soft.
            .interpolation(.high)
            .scaledToFit()
    }
}

/// The muscle map's legend: a row of chips with the label printed *on* the
/// colour — the same chip as the Split Mix swatches — so it still reads in
/// greyscale. Hottest first, the order you'd read the colours in.
struct MuscleKey: View {

    let items: [(label: String, colour: Color)]

    var body: some View {
        HStack(spacing: BP.Space.sm) {
            ForEach(items, id: \.label) { item in
                Text(item.label)
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.base)
                    .lineLimit(1)
                    .padding(.horizontal, BP.Space.xs)
                    .padding(.vertical, 2)
                    .background(item.colour)
                    .fixedSize()
            }
        }
    }
}

/// Training drawn on the body: every muscle the sets reached, coloured by how
/// many hard sets it got (see `MuscleLoad`), with a key and the exact counts
/// underneath. One day on the calendar, one session on Workout Complete.
///
/// The counts aren't decoration — they're what keeps the map readable without
/// colour, and they answer "why is that orange" without a tap.
struct HardSetsMap: View {

    let sets: [MuscleGroup: Double]
    var mapHeight: CGFloat = 240

    var body: some View {
        VStack(spacing: BP.Space.sm) {
            HStack {
                Text("Muscle map").bpLabel()
                Spacer(minLength: BP.Space.sm)
                Text("Sets / muscle")
                    .bpLabel(BP.Color.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            MuscleMap(tint: sets.compactMapValues { MuscleLoad(sets: $0)?.colour })
                .frame(height: mapHeight)

            MuscleKey(items: MuscleLoad.allCases.reversed().map { ($0.range, $0.colour) })

            Text(readout)
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(4)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    /// `Quads 8 · Glutes 5½ · Hamstrings 2½`, heaviest first. Muscles under
    /// half a set can't occur — the smallest contribution is a secondary's ½.
    private var readout: String {
        let rows = sets
            .sorted { $0.value != $1.value ? $0.value > $1.value
                                           : $0.key.displayName < $1.key.displayName }
            .map { "\($0.key.displayName) \($0.value.setCountText)" }
        return rows.isEmpty ? "No sets logged" : rows.joined(separator: " · ")
    }
}

extension MuscleLoad {

    /// The calendar's colour for the band — the recovery ramp read as "how
    /// hard", so a day's map and the avatar speak the same three colours.
    var colour: Color {
        switch self {
        case .heavy:    BP.Color.recoveryHit
        case .moderate: BP.Color.recoveryMid
        case .light:    BP.Color.recoveryLate
        }
    }
}

#Preview {
    MuscleMap(tint: [.chest: BP.Color.recoveryHit, .triceps: BP.Color.recoveryHit,
                     .sideDeltoids: BP.Color.recoveryMid, .quads: BP.Color.recoveryMid,
                     .lowerBack: BP.Color.recoveryLate, .hamstrings: BP.Color.recoveryLate])
        .padding(BP.Space.lg)
        .bpScreen()
}
