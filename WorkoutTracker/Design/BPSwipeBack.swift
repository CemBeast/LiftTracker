//
//  BPSwipeBack.swift
//  WorkoutTracker
//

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

    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        // At the root there's nothing to pop to — starting the gesture there
        // wedges the stack and freezes the screen. And not mid-transition, or
        // a swipe during a push animation can pop a half-pushed screen.
        viewControllers.count > 1 && transitionCoordinator == nil
    }
}
