//
//  DayCutTests.swift
//  WorkoutTrackerTests
//

import CoreGraphics
import Testing
@testable import WorkoutTracker

/// The calendar square's cuts. Exact vertices, because the shapes *are* the
/// spec — "lines from the top corners and the bottom middle meet in the
/// centre" either holds or it doesn't.
struct DayCutTests {

    private let c = CGPoint(x: 0.5, y: 0.5)
    private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    @Test func oneIsFullSquare() {
        let square = [[p(0, 0), p(1, 0), p(1, 1), p(0, 1)]]
        #expect(DayCut.pieces(count: 0) == square)
        #expect(DayCut.pieces(count: 1) == square)
    }

    @Test func twoIsDiagonal() {
        #expect(DayCut.pieces(count: 2) == [
            [p(0, 0), p(1, 0), p(1, 1)],        // A upper-right
            [p(0, 0), p(1, 1), p(0, 1)],        // B lower-left
        ])
    }

    @Test func threeMeetsInCentre() {
        #expect(DayCut.pieces(count: 3) == [
            [p(0, 0), p(1, 0), c],                       // top
            [p(0, 0), c, p(0.5, 1), p(0, 1)],            // left
            [p(1, 0), p(1, 1), p(0.5, 1), c],            // right
        ])
    }

    @Test func fourIsX() {
        #expect(DayCut.pieces(count: 4) == [
            [p(0, 0), p(1, 0), c],              // top
            [p(1, 0), p(1, 1), c],              // right
            [p(1, 1), p(0, 1), c],              // bottom
            [p(0, 1), p(0, 0), c],              // left
        ])
    }

    @Test func fivePlusUsesFourCut() {
        #expect(DayCut.pieces(count: 5) == DayCut.pieces(count: 4))
        #expect(DayCut.pieces(count: 7) == DayCut.pieces(count: 4))
    }

    /// No gap, no overlap: the pieces' areas add up to the whole square.
    @Test(arguments: 1...4) func piecesTileSquare(count: Int) {
        let total = DayCut.pieces(count: count).map(area).reduce(0, +)
        #expect(abs(total - 1) < 1e-9)
    }

    private func area(_ polygon: [CGPoint]) -> CGFloat {
        let pairs = zip(polygon, polygon.dropFirst() + [polygon[0]])
        return abs(pairs.reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y }) / 2
    }
}
