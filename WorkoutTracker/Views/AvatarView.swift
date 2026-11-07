//
//  AvatarView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/6/26.
//

import SwiftUI

/// The avatar tab — the lifter's anatomy chart, front and back.
///
/// Static for now: every muscle sits at its resting grey. Muscles will light up
/// as they're trained and fade back as they recover.
struct AvatarView: View {

    var body: some View {
        NavigationStack {
            // Header as a VStack sibling rather than a safeAreaInset, so the
            // chart gets exactly the space left under it and scales to fill —
            // the same reason WorkoutHistoryView does it.
            VStack(spacing: 0) {
                BPHeader(title: "Avatar", subtitle: "Anterior · posterior") {
                    BPStamp(text: Date.now.bpStamp)
                }

                MuscleMap()
                    .padding(.horizontal, BP.Space.lg)
                    .padding(.vertical, BP.Space.md)
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

#Preview {
    AvatarView()
        .environment(WorkoutViewModel())
}
