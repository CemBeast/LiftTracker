//
//  BPReorderTests.swift
//  WorkoutTrackerTests
//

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

    @Test func endDragIsSafeWhenNothingIsLifted() {
        let reorder = BPReorder()
        reorder.endDrag()
        #expect(!reorder.isDragging)
    }
}
