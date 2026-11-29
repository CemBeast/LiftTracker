//
//  DayCut.swift
//  WorkoutTracker
//

import SwiftUI

/// How a calendar square is shared between a day's sessions.
///
/// Every cut runs to the centre, so the layouts read as one family and the
/// day number always sits on the junction (where `DayCell` gives it a chip):
///
/// ```
///  1      2         3          4
/// ┌──┐   ┌──┐     ┌──┐       ┌──┐
/// │  │   │ ╱│     │╲╱│       │╲╱│
/// │  │   │╱ │     │ │ │      │╱╲│
/// └──┘   └──┘     └──┘       └──┘
/// ```
///
/// Pure geometry in a unit square (y down), so the shapes are testable
/// without a view; `DayCutShape` scales one to the cell.
enum DayCut {

    /// One polygon per piece, in session order (the day's first session is
    /// piece 0). Past four sessions the square can't usefully cut finer, so
    /// it keeps the four-way cut and the cell's `N×` label carries the count.
    static func pieces(count: Int) -> [[CGPoint]] {
        let tl = CGPoint(x: 0, y: 0), tr = CGPoint(x: 1, y: 0)
        let br = CGPoint(x: 1, y: 1), bl = CGPoint(x: 0, y: 1)
        let c  = CGPoint(x: 0.5, y: 0.5), bm = CGPoint(x: 0.5, y: 1)

        switch count {
        case ...1:
            return [[tl, tr, br, bl]]
        case 2:
            return [[tl, tr, br],               // upper-right
                    [tl, br, bl]]               // lower-left
        case 3:
            return [[tl, tr, c],                // top
                    [tl, c, bm, bl],            // left
                    [tr, br, bm, c]]            // right
        default:
            return [[tl, tr, c],                // top
                    [tr, br, c],                // right
                    [br, bl, c],                // bottom
                    [bl, tl, c]]                // left
        }
    }
}

/// One `DayCut` piece, stretched to whatever rect it's laid out in.
struct DayCutShape: Shape {
    let polygon: [CGPoint]

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addLines(polygon.map {
                CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height)
            })
            path.closeSubpath()
        }
    }
}
