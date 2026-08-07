//
//  AvatarView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/6/26.
//

import SwiftUI

/// The avatar tab — a front elevation of the lifter, drawn on the blueprint
/// grid and revised as they train.
///
/// The figure is not wired to workout history yet: `level` drives every region
/// uniformly through the scaffold control at the bottom, which exists so the
/// art can be judged across its whole range before any scoring exists. Both go
/// away when `Physique` is computed from `vm.workouts`.
struct AvatarView: View {

    @State private var level = 0.35

    private var physique: Physique { Physique(uniform: level) }

    var body: some View {
        NavigationStack {
            // Header as a VStack sibling rather than a safeAreaInset, so the
            // GeometryReader measures exactly the space the figure gets and the
            // drawing scales to it — the same reason WorkoutHistoryView does it.
            VStack(spacing: 0) {
                BPHeader(title: "Avatar", subtitle: "Front elevation · 1:8") {
                    BPStamp(text: physique.mark)
                }

                // No explicit frame on the figure: the shapes already expand to
                // fill, and pinning them to `proxy.size` before padding pushed
                // the feet outside the reader and over the panel below.
                BodyFigure(physique: physique)
                    .padding(.vertical, BP.Space.md)

                scaffold
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: - Temporary

    /// Scaffolding. Delete once development is derived from logged workouts.
    private var scaffold: some View {
        VStack(alignment: .leading, spacing: BP.Space.xs) {
            HStack {
                Text("Sim · development").bpLabel()
                Spacer(minLength: BP.Space.sm)
                Text(level.formatted(.number.precision(.fractionLength(2))))
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.accent)
            }

            Slider(value: $level, in: 0...1)
                .tint(BP.Color.accent)
        }
        .bpPanel()
        .padding(.horizontal, BP.Space.lg)
        .padding(.bottom, BP.Space.sm)
    }
}

#Preview {
    AvatarView()
        .environment(WorkoutViewModel())
}
