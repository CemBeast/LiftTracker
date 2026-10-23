//
//  BPSwipeBack.swift
//  WorkoutTracker
//

import SwiftUI
import UIKit

/// Restores the edge swipe-back on every pushed screen.
///
/// The system navigation bar is hidden app-wide so `BPHeader` can draw its own
/// `[<]`, and UIKit disables `interactivePopGestureRecognizer` whenever the bar
/// is hidden. Taking over the gesture's delegate turns it back on — the real
/// system pop, so the screen tracks your finger, the previous one parallaxes in
/// underneath, and letting go halfway cancels cleanly. A hand-rolled
/// `DragGesture` + `dismiss()` would only fire *after* the swipe and feel cheap.
///
/// Applies to every `NavigationStack` in the app, sheets included, with nothing
/// to add per screen.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {

    /// Screens currently vetoing the swipe, keyed by the navigation controller
    /// they sit in. Registered through `.bpSwipeBackGuard(…)`.
    ///
    /// Keyed per controller rather than one global switch: a sheet opened from
    /// a guarded screen (the exercise picker) has its own stack, and swiping
    /// back inside *that* must keep working.
    @MainActor static var swipeBackGuards: [ObjectIdentifier: () -> Void] = [:]

    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        // At the root there's nothing to pop to — starting the gesture there
        // wedges the stack and freezes the screen. And not mid-transition, or
        // a swipe during a push animation can pop a half-pushed screen.
        guard viewControllers.count > 1, transitionCoordinator == nil else { return false }

        // A guarded screen gets the swipe as a request instead of a pop: the
        // gesture never starts, and the screen decides (usually by asking).
        if let attempt = Self.swipeBackGuards[ObjectIdentifier(self)] {
            attempt()
            return false
        }
        return true
    }
}

extension View {

    /// While `isActive`, an edge swipe-back on this screen doesn't pop it —
    /// it calls `onAttempt` instead, so the screen can confirm first (unsaved
    /// edits). Pair it with the same check on the `[<]` button.
    ///
    /// The trade is that a guarded swipe can't be the interactive, follow-your-
    /// finger pop: the gesture has to be refused before it starts, because by
    /// the time it ends the screen is already gone.
    func bpSwipeBackGuard(isActive: Bool, onAttempt: @escaping () -> Void) -> some View {
        background(SwipeBackGuard(isActive: isActive, onAttempt: onAttempt))
    }
}

/// An invisible child view controller — the only way from SwiftUI to reach
/// the `UINavigationController` a screen was pushed onto.
private struct SwipeBackGuard: UIViewControllerRepresentable {

    let isActive: Bool
    let onAttempt: () -> Void

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.attempt = isActive ? onAttempt : nil
        controller.register()
    }

    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) {
        controller.attempt = nil
        controller.register()
    }

    final class Controller: UIViewController {

        var attempt: (() -> Void)?

        /// Where this guard is currently registered, so it can unregister from
        /// the right stack.
        private weak var stack: UINavigationController?

        // `navigationController` is nil until the screen is actually in a
        // stack, so registration is retried at each point it can appear.
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            register()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            register()
        }

        func register() {
            if let stack {
                UINavigationController.swipeBackGuards[ObjectIdentifier(stack)] = nil
            }
            stack = navigationController
            if let stack, let attempt {
                UINavigationController.swipeBackGuards[ObjectIdentifier(stack)] = attempt
            }
        }
    }
}
