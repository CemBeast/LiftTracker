//
//  BPReorderTests.swift
//  WorkoutTrackerTests
//

import CoreGraphics
import Testing
@testable import WorkoutTracker

/// The gesture itself needs a finger, but the state it drives doesn't. These
/// pin that ending a drag — however the gesture finished — always lets go:
/// a card left "lifted" keeps the screen's scrolling disabled.
@MainActor
struct BPReorderTests {

    @Test func endDragDropsTheLiftedCard() {
        let reorder = BPReorder()
        reorder.lift("chest")
        #expect(reorder.isDragging)

        reorder.endDrag()
        #expect(!reorder.isDragging)
    }

    // MARK: - Auto-scroll

    private let top: CGFloat = 100
    private let bottom: CGFloat = 700
    private var band: CGFloat { BPReorder.autoScrollBand }
    private var maxStep: CGFloat { BPReorder.autoScrollMaxStep }

    private func step(_ y: CGFloat) -> CGFloat {
        BPReorder.autoScrollStep(fingerY: y, visibleTop: top, visibleBottom: bottom)
    }

    @Test func noAutoScrollAwayFromTheEdges() {
        #expect(step(400) == 0)
        #expect(step(top + band) == 0)
        #expect(step(bottom - band) == 0)
    }

    @Test func autoScrollSpeedsUpTowardEachEdge() {
        #expect(step(top) == -maxStep)
        #expect(step(top + band / 2) == -maxStep / 2)
        #expect(step(bottom) == maxStep)
        #expect(step(bottom - band / 2) == maxStep / 2)
    }

    /// Dragged up over the header or down over the tab bar: full speed, not more.
    @Test func autoScrollIsCappedPastTheEdge() {
        #expect(step(top - 300) == -maxStep)
        #expect(step(bottom + 300) == maxStep)
    }

    @Test func endDragIsSafeWhenNothingIsLifted() {
        let reorder = BPReorder()
        reorder.endDrag()
        #expect(!reorder.isDragging)
    }
}
