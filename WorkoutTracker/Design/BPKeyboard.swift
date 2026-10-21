//
//  BPKeyboard.swift
//  WorkoutTracker
//

import SwiftUI
import UIKit

extension View {

    /// Keeps `isVisible` in step with the software keyboard.
    ///
    /// Driven by the keyboard's own notifications rather than `@FocusState`:
    /// a screen like the active workout has its fields buried in `SetRow`s,
    /// and threading focus up through every row just to learn "is a keyboard
    /// up" would couple each field to a parent that only cares about the
    /// answer. Uses the *will* notifications so dependent chrome moves with
    /// the keyboard instead of after it.
    func trackingKeyboard(_ isVisible: Binding<Bool>) -> some View {
        self
            .onReceive(NotificationCenter.default.publisher(
                for: UIResponder.keyboardWillShowNotification)) { _ in
                withAnimation(.snappy(duration: 0.2)) { isVisible.wrappedValue = true }
            }
            .onReceive(NotificationCenter.default.publisher(
                for: UIResponder.keyboardWillHideNotification)) { _ in
                withAnimation(.snappy(duration: 0.2)) { isVisible.wrappedValue = false }
            }
    }
}
