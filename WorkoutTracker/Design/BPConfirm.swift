//
//  BPConfirm.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/6/26.
//

import SwiftUI

// MARK: - Confirmation

extension View {

    /// Blueprint replacement for `.confirmationDialog` / `.alert`.
    ///
    /// The system versions are the one piece of chrome that can't be restyled at
    /// all — SF Pro, rounded corners, iOS-blue tint — so they broke the theme
    /// every time something asked "are you sure?". This puts a `.bpPanel()` in
    /// the middle of a dimmed screen instead, with the destructive choice as a
    /// solid red button.
    ///
    /// `action` runs *after* the dialog dismisses, so it must not read state
    /// that presenting the dialog set — dismissal has already cleared it. Put
    /// what the action needs in a capture list; see `RecentWorkoutsView`.
    func bpConfirm(_ title: String,
                   message: String? = nil,
                   confirm: String,
                   cancel: String = "Cancel",
                   destructive: Bool = true,
                   isPresented: Binding<Bool>,
                   action: @escaping () -> Void) -> some View {
        // A `fullScreenCover` rather than an `.overlay`: the overlay would be
        // clipped to whatever region the calling screen occupies, so the custom
        // tab bar (a sibling of the TabView in `Main`) would stay lit up beside
        // the scrim. The cover is presented by the window, so the dim really
        // does cover everything.
        fullScreenCover(isPresented: isPresented.withoutAnimation) {
            BPConfirmDialog(title: title,
                            message: message,
                            confirmTitle: confirm,
                            cancelTitle: cancel,
                            destructive: destructive,
                            action: action)
                // Without this the cover paints an opaque black page and the
                // scrim underneath it is pointless.
                .presentationBackground(.clear)
        }
    }
}

private extension Binding where Value == Bool {
    /// Suppresses the cover's stock slide-up. The dialog fades and scales itself
    /// in instead, which is what a centered box should do. Scoped to the binding
    /// so it can't leak into the presenting screen's own animations.
    var withoutAnimation: Binding<Bool> {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        return self.transaction(transaction)
    }
}

/// The dialog itself. Not used directly — go through `.bpConfirm(…)`.
private struct BPConfirmDialog: View {

    let title: String
    let message: String?
    let confirmTitle: String
    let cancelTitle: String
    /// Red when the confirm loses something; accent when it's a commitment
    /// that isn't a deletion (switching diet). Red is for danger only.
    let destructive: Bool
    let action: () -> Void

    @Environment(\.dismiss) private var dismiss

    /// Flipped in `onAppear` to animate the entrance; the cover itself arrives
    /// with animations disabled, so this is the only thing driving motion.
    @State private var presented = false

    var body: some View {
        ZStack {
            BP.Color.base.opacity(0.86)
                .ignoresSafeArea()
                .onTapGesture { dismiss() }

            panel
                .scaleEffect(presented ? 1 : 0.94)
                .padding(.horizontal, BP.Space.xl)
        }
        .opacity(presented ? 1 : 0)
        .onAppear {
            withAnimation(.snappy(duration: 0.18)) { presented = true }
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: BP.Space.md) {

            Text("Confirm").bpLabel(tint)

            Text(title)
                .font(BP.Font.title)
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(BP.Color.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if let message {
                Text(message)
                    .font(BP.Font.body)
                    .foregroundStyle(BP.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            BPRule(faint: true)

            // Side by side, cancel first: the safe option sits under the thumb
            // that just tapped a trash icon. Labels shrink rather than wrap so
            // the two buttons stay the same height at large Dynamic Type.
            HStack(spacing: BP.Space.md) {
                Button {
                    dismiss()
                } label: {
                    Text(cancelTitle).lineLimit(1).minimumScaleFactor(0.6)
                }
                .buttonStyle(.bp)

                Button {
                    dismiss()
                    action()
                } label: {
                    Text(confirmTitle).lineLimit(1).minimumScaleFactor(0.6)
                }
                .buttonStyle(destructive ? .bpDestructiveFilled : .bpFilled)
            }
        }
        .frame(maxWidth: 360, alignment: .leading)
        .bpPanel(padding: BP.Space.lg)
        // The panel fill is translucent by design, which would let the dimmed
        // screen show through the dialog; base underneath makes it solid.
        .background(BP.Color.base)
        .bpCornerMarks(tint)
    }

    private var tint: Color { destructive ? BP.Color.danger : BP.Color.accent }
}

#Preview {
    Text("Screen")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .bpScreen()
        .bpConfirm("Discard this workout?",
                   message: "Everything you've logged in this session will be lost.",
                   confirm: "Discard",
                   cancel: "Keep Logging",
                   isPresented: .constant(true)) { }
}
