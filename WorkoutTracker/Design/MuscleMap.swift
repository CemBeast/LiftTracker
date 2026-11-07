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
            Image(asset)
                .resizable()
                // Plates were upsampled 4× when cut, but the reference itself
                // is small; high-quality filtering keeps the lines soft.
                .interpolation(.high)
                .scaledToFit()
                .accessibilityHidden(true)

            Text(label)
                .bpLabel(BP.Color.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

#Preview {
    MuscleMap()
        .padding(BP.Space.lg)
        .bpScreen()
}
