//
//  BodyFigure.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/6/26.
//

import SwiftUI

// MARK: - Body figure
//
// The avatar: an orthographic front elevation of a human figure, drawn in
// cyan line-work on the blueprint grid.
//
// The silhouette's *shape* is traced, not parametric — see `BodyOutline`. A
// figure built out of hand-guessed half-widths reads as a mannequin no matter
// how carefully the numbers are tuned; a real outline carries dozens of small
// inflections (the delt cap, the bicep peak, the sweep of the quad, the calf)
// that nobody reproduces from memory.
//
// Its *growth* is parametric, applied to that one traced body. An earlier build
// morphed between two different photographs and the figure changed skeleton as
// it grew — and, worse, scaled every part by roughly the same amount, so the
// waist widened as fast as the shoulders. Shoulder-to-waist came out at 1.45 at
// both ends: the figure inflated instead of developing. One body plus an
// anatomical growth profile fixes both, and the V-taper is the whole point.
//
// Training then shows up two ways, and the second matters more than the first:
//
//   1. The silhouette morphs from the untrained body toward the developed one,
//      per muscle group — train legs and only the legs move.
//   2. Interior line-work *appears*. An untrained figure is a bare outline with
//      nothing inside it, which is exactly how a soft body reads in a line
//      drawing. As development climbs, the pec seam, the ab grid, the delt
//      heads and the quad sweep fade in; near the top, veins.

/// The figure, composed from its three layers.
struct BodyFigure: View {

    var physique: Physique

    var body: some View {
        ZStack {
            // Filled first so the interior lines have a surface to sit on and
            // the drafting grid doesn't show through the body.
            BodySilhouette(physique: physique)
                .fill(BP.Color.panel)

            BodySilhouette(physique: physique)
                .stroke(BP.Color.accent.opacity(0.85), lineWidth: 1.6)

            // Both interior layers are clipped to the silhouette. Their curves
            // are positioned by control points that can fall outside the body
            // as landmarks move. Clipping fixes the whole class of that bug —
            // every line added later included — rather than requiring each
            // curve to be re-checked against the outline at every level.
            ZStack {
                BodyDefinition(physique: physique)
                    .stroke(BP.Color.accent.opacity(0.55), lineWidth: 1.0)
                    .opacity(Ramp.definition(physique.overall))

                BodyVeins(physique: physique)
                    .stroke(BP.Color.accent.opacity(0.4), lineWidth: 0.7)
                    .opacity(Ramp.veins(physique.arms))
            }
            .clipShape(BodySilhouette(physique: physique))
        }
        .animation(.smooth(duration: 0.6), value: physique)
    }
}

/// When each layer starts and finishes appearing.
///
/// Kept as an eased ramp rather than a hard cutoff so nothing ever pops in —
/// definition creeps up from the middle of the range, veins only near the top.
private enum Ramp {

    static func definition(_ level: Double) -> Double { smoothstep(0.22, 0.85, level) }
    static func veins(_ level: Double)      -> Double { smoothstep(0.70, 1.00, level) }

    static func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (x - edge0) / (edge1 - edge0)))
        return t * t * (3 - 2 * t)
    }
}

// MARK: - Geometry
//
// The figure is authored in a fixed 240 × 400 space with the centreline at
// x = 0, then scaled to whatever rect the shape is handed — resolution
// independent, and identical from an SE to a Pro Max.

struct BodyGeometry {

    static let canvas = CGSize(width: 240, height: 400)

    let physique: Physique
    /// The morphed right half of the outline, in canonical coordinates.
    let half: [CGPoint]

    private let scale: CGFloat
    private let originX: CGFloat
    private let originY: CGFloat

    init(_ physique: Physique, in rect: CGRect) {
        self.physique = physique
        half = BodyOutline.half(for: physique)
        scale = min(rect.width / Self.canvas.width, rect.height / Self.canvas.height)
        originX = rect.midX
        originY = rect.midY - Self.canvas.height / 2 * scale
    }

    /// Canonical space → view space.
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: originX + x * scale, y: originY + y * scale)
    }

    // MARK: Reading the outline
    //
    // The definition layer needs to know where the body's edge is at a given
    // height. Rather than keep a parallel set of hand-tuned half-widths — which
    // would drift out of agreement with the silhouette the moment either
    // changed — those are measured off the outline itself.

    var armpit: CGPoint { half[BodyOutline.armpitIndex] }
    var deltX: CGFloat  { half[BodyOutline.deltIndex].x }

    /// Torso's outer edge, from the armpit down to the foot.
    func torsoX(at y: CGFloat) -> CGFloat { edge(BodyOutline.torso, y) }
    /// Outer edge of the arm, delt down to wrist.
    func armOuterX(at y: CGFloat) -> CGFloat { edge(BodyOutline.armOuter, y) }
    /// Inner edge of the arm — only exists below the armpit.
    func armInnerX(at y: CGFloat) -> CGFloat { edge(BodyOutline.armInner, y) }

    /// Centreline of the arm at a height.
    func armMidX(at y: CGFloat) -> CGFloat {
        (armOuterX(at: y) + armInnerX(at: y)) / 2
    }

    func armThickness(at y: CGFloat) -> CGFloat {
        max(4, armOuterX(at: y) - armInnerX(at: y))
    }

    /// The chest never reaches the silhouette — between the armpits the torso
    /// is behind the arms in a front view — so it stays parametric. It shows up
    /// in the definition layer instead, which is where a pec reads anyway.
    var chestW: CGFloat {
        38 + (52 - 38) * CGFloat(physique.chest)
    }

    /// Linear interpolation along a stretch of the outline that is monotone in
    /// y, clamped at both ends.
    private func edge(_ range: ClosedRange<Int>, _ y: CGFloat) -> CGFloat {
        for i in range.lowerBound..<range.upperBound {
            let a = half[i], b = half[i + 1]
            if y >= min(a.y, b.y) && y <= max(a.y, b.y) {
                let span = b.y - a.y
                let t = abs(span) < 0.001 ? 0 : (y - a.y) / span
                return a.x + (b.x - a.x) * t
            }
        }
        let first = half[range.lowerBound], last = half[range.upperBound]
        return abs(y - first.y) < abs(y - last.y) ? first.x : last.x
    }
}

// MARK: - Silhouette

struct BodySilhouette: Shape {

    var physique: Physique

    var animatableData: Physique {
        get { physique }
        set { physique = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let g = BodyGeometry(physique, in: rect)
        let half = g.half

        // Mirror everything except the crotch, which sits on the centreline and
        // would otherwise be duplicated, and the crown, which closes the loop.
        var points = half.map { g.p($0.x, $0.y) }
        var corners = BodyOutline.corners

        for i in stride(from: half.count - 1, through: 1, by: -1) {
            if BodyOutline.corners.contains(i) { corners.insert(points.count) }
            points.append(g.p(-half[i].x, half[i].y))
        }

        return Path.smoothClosed(points, corners: corners)
    }
}

// MARK: - Definition

/// The interior line-work: muscle separations that appear as the figure
/// develops. This layer is the difference between "bigger" and "leaner".
///
/// Every landmark is read off the silhouette, so these lines follow the body
/// as it morphs instead of needing to be re-tuned per level.
struct BodyDefinition: Shape {

    var physique: Physique

    var animatableData: Physique {
        get { physique }
        set { physique = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let g = BodyGeometry(physique, in: rect)
        var path = Path()

        // Sternum, down the middle of the chest.
        path.move(to: g.p(0, 92))
        path.addLine(to: g.p(0, 132))

        // Linea alba, continuing down through the abdomen.
        path.move(to: g.p(0, 136))
        path.addLine(to: g.p(0, 196))

        // Tendinous crossbars, tracking the torso so the ab block widens with
        // the body rather than staying a fixed strip.
        for (y, k) in [(CGFloat(148), CGFloat(0.60)), (164, 0.55), (180, 0.48)] {
            let w = g.torsoX(at: y) * k
            path.move(to: g.p(-w, y))
            path.addQuadCurve(to: g.p(w, y), control: g.p(0, y + 3))
        }

        for side in [CGFloat(1), -1] {

            // Lower border of the pec. Bowed slightly upward and stopped short
            // of the midline: two mirrored arcs sagging into the sternum read
            // unmistakably as breasts, while a near-straight line from sternum
            // up to armpit reads as a pec. Clipped inboard of the deltoid so
            // its outer end doesn't run underneath the shoulder.
            let pec = min(g.chestW, g.deltX - g.armThickness(at: 150) * 0.55)
            path.move(to: g.p(6 * side, 130))
            path.addQuadCurve(to: g.p(pec * side, 106),
                              control: g.p(pec * 0.52 * side, 116))

            // Clavicle above it.
            path.move(to: g.p(11 * side, 96))
            path.addQuadCurve(to: g.p(g.deltX * 0.70 * side, 92),
                              control: g.p(g.chestW * 0.62 * side, 84))

            // Oblique running from the ribs down to the hip.
            path.move(to: g.p((g.torsoX(at: 170) - 2) * side, 170))
            path.addQuadCurve(to: g.p(12 * side, 200),
                              control: g.p(24 * side, 192))

            // Deltoid: the seam against the pec, and the cap's lower border
            // where it meets the arm.
            path.move(to: g.p((g.armpit.x + 3) * side, 128))
            path.addQuadCurve(to: g.p((g.deltX - 8) * side, 102),
                              control: g.p((g.armpit.x + 16) * side, 106))

            path.move(to: g.p((g.deltX - 3) * side, 110))
            path.addQuadCurve(to: g.p((g.armMidX(at: 152) + 5) * side, 152),
                              control: g.p((g.armOuterX(at: 130) - 4) * side, 130))

            // Bicep / tricep separation, then the forearm's long muscle line.
            path.move(to: g.p((g.armMidX(at: 146) + 2) * side, 146))
            path.addQuadCurve(to: g.p((g.armMidX(at: 174) + 1) * side, 174),
                              control: g.p((g.armMidX(at: 160) + 5) * side, 160))

            path.move(to: g.p(g.armMidX(at: 186) * side, 186))
            path.addQuadCurve(to: g.p(g.armMidX(at: 216) * side, 216),
                              control: g.p((g.armMidX(at: 202) + 4) * side, 202))

            // Serratus ticks along the ribs, just under the armpit.
            for i in 0..<3 {
                let y = g.armpit.y + 10 + CGFloat(i) * 11
                path.move(to: g.p((g.torsoX(at: y) - 3) * side, y))
                path.addLine(to: g.p((g.torsoX(at: y) - 12) * side, y + 6))
            }

            // Quads: the outer sweep and the rectus down the middle.
            path.move(to: g.p((g.torsoX(at: 238) - 4) * side, 238))
            path.addQuadCurve(to: g.p((g.torsoX(at: 290) + 2) * side, 290),
                              control: g.p((g.torsoX(at: 264) - 7) * side, 264))

            path.move(to: g.p(g.torsoX(at: 232) * 0.42 * side, 232))
            path.addQuadCurve(to: g.p(g.torsoX(at: 286) * 0.55 * side, 286),
                              control: g.p(g.torsoX(at: 260) * 0.40 * side, 260))

            // Calf split.
            path.move(to: g.p((g.torsoX(at: 314) - 5) * side, 314))
            path.addQuadCurve(to: g.p(11 * side, 348),
                              control: g.p((g.torsoX(at: 332) - 8) * side, 332))
        }

        return path
    }
}

// MARK: - Vascularity

/// Veins on the forearms and biceps. The last thing to appear and deliberately
/// the faintest — it should read as a detail you notice, not a tattoo.
struct BodyVeins: Shape {

    var physique: Physique

    var animatableData: Physique {
        get { physique }
        set { physique = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let g = BodyGeometry(physique, in: rect)
        var path = Path()

        for side in [CGFloat(1), -1] {
            // Forearm trunk with two branches — a single straight line reads as
            // a scratch, a fork reads as a vein.
            let top = g.p((g.armMidX(at: 182) + 5) * side, 182)
            let fork = g.p((g.armMidX(at: 208) + 2) * side, 208)

            path.move(to: top)
            path.addQuadCurve(to: fork,
                              control: g.p((g.armMidX(at: 195) + 6) * side, 195))

            path.move(to: fork)
            path.addQuadCurve(to: g.p((g.armMidX(at: 226) + 4) * side, 226),
                              control: g.p((g.armMidX(at: 218) + 5) * side, 218))

            path.move(to: fork)
            path.addQuadCurve(to: g.p((g.armMidX(at: 224) - 4) * side, 224),
                              control: g.p((g.armMidX(at: 216) - 3) * side, 216))

            // Bicep vein, shorter and shallower.
            path.move(to: g.p((g.armMidX(at: 142) + 5) * side, 142))
            path.addQuadCurve(to: g.p((g.armMidX(at: 170) + 2) * side, 170),
                              control: g.p((g.armMidX(at: 156) + 7) * side, 156))
        }

        return path
    }
}

// MARK: - Curve fitting

private extension Path {

    /// A closed Catmull-Rom curve through the points, converted to cubic
    /// Béziers. Indices in `corners` get a zero tangent, breaking the curve
    /// sharply there — fingertips, feet, the crotch.
    ///
    /// Deriving control points rather than authoring them is what lets the
    /// outline morph: hand-placed controls would need re-tuning at every level.
    static func smoothClosed(_ points: [CGPoint], corners: Set<Int>) -> Path {
        guard points.count > 2 else { return Path() }
        let count = points.count

        let tangents: [CGPoint] = (0..<count).map { i in
            guard !corners.contains(i) else { return .zero }
            let previous = points[(i - 1 + count) % count]
            let next = points[(i + 1) % count]
            return CGPoint(x: (next.x - previous.x) * 0.5, y: (next.y - previous.y) * 0.5)
        }

        var path = Path()
        path.move(to: points[0])
        for i in 0..<count {
            let j = (i + 1) % count
            path.addCurve(
                to: points[j],
                control1: CGPoint(x: points[i].x + tangents[i].x / 3,
                                  y: points[i].y + tangents[i].y / 3),
                control2: CGPoint(x: points[j].x - tangents[j].x / 3,
                                  y: points[j].y - tangents[j].y / 3)
            )
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Preview

#Preview("Range") {
    HStack(spacing: 0) {
        ForEach([0.0, 0.35, 0.7, 1.0], id: \.self) { level in
            BodyFigure(physique: Physique(uniform: level))
        }
    }
    .padding()
    .bpScreen()
}
