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
// Training shows up two ways, and the second matters more than the first:
//
//   1. The silhouette widens — shoulders and lats flare, the waist narrows, so
//      the taper goes from roughly 1.5:1 to 2.4:1.
//   2. Interior line-work *appears*. An untrained figure is a bare outline with
//      nothing inside it, which is exactly how a soft body reads in a line
//      drawing. As development climbs, the pec seam, the ab grid, the delt
//      heads and the quad sweep fade in; near the top, veins.
//
// Definition is the whole trick. Silhouette growth alone reads as "inflated";
// line density is what reads as *lean and strong*.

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

            BodyDefinition(physique: physique)
                .stroke(BP.Color.accent.opacity(0.55), lineWidth: 1.0)
                .opacity(Ramp.definition(physique.overall))

            BodyVeins(physique: physique)
                .stroke(BP.Color.accent.opacity(0.4), lineWidth: 0.7)
                .opacity(Ramp.veins(physique.arms))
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
// Every landmark is authored in a fixed 200 × 400 space with the centreline at
// x = 0, then scaled to whatever rect the shape is handed. That keeps the
// figure resolution-independent and identical from an SE to a Pro Max — the
// only thing that changes is the scale factor.

struct BodyGeometry {

    static let canvas = CGSize(width: 200, height: 400)

    let physique: Physique
    private let scale: CGFloat
    private let originX: CGFloat
    private let originY: CGFloat

    init(_ physique: Physique, in rect: CGRect) {
        self.physique = physique
        scale = min(rect.width / Self.canvas.width, rect.height / Self.canvas.height)
        originX = rect.midX
        originY = rect.midY - Self.canvas.height / 2 * scale
    }

    /// Canonical space → view space.
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: originX + x * scale, y: originY + y * scale)
    }

    // MARK: Landmarks
    //
    // Each is `untrained → developed`. The waist is the only one that shrinks;
    // that inversion is what produces the V-taper rather than a uniform
    // inflation of the whole figure.

    var neckW: CGFloat       { mix(11, 14,  physique.shoulders) }
    var shoulderW: CGFloat   { mix(46, 62,  physique.shoulders) }
    var upperArmW: CGFloat   { mix(19, 29,  physique.arms) }
    var forearmW: CGFloat    { mix(16, 22,  physique.arms) }
    /// Roughly 1.3× the wrist. Wider than that and the hand reads as a mitten.
    var handW: CGFloat       { forearmW * 0.62 }
    var chestW: CGFloat      { mix(36, 43,  physique.chest) }
    var latW: CGFloat        { mix(34, 46,  physique.back) }
    var waistW: CGFloat      { mix(30, 26,  physique.core) }

    // The hips and thighs barely move. Widening them alongside the waist
    // narrowing produced an hourglass — on a male figure the taper has to come
    // from the shoulders and lats growing, not the middle pinching.
    var hipW: CGFloat        { mix(32, 34,  physique.legs) }
    var thighW: CGFloat      { mix(31, 38,  physique.legs) }
    var kneeW: CGFloat       { mix(17, 19,  physique.legs) }
    var calfW: CGFloat       { mix(19, 24,  physique.legs) }
    var ankleW: CGFloat      { mix(10, 11,  physique.legs) }

    // Arm centreline. The arms hang slightly abducted — the anatomical-position
    // pose every muscle chart uses. Held flat against the body they'd overlap
    // the lats and the silhouette would self-intersect there. Kept shallow: too
    // much and the forearm swings wider than the delt, kinking the outline.
    var shoulderJointX: CGFloat { shoulderW - upperArmW * 0.5 }
    var elbowX: CGFloat         { shoulderJointX + 8 }
    var wristX: CGFloat         { shoulderJointX + 14 }
    var handX: CGFloat          { shoulderJointX + 17 }

    /// Arm centreline x at any height between shoulder and wrist.
    func armX(at y: CGFloat) -> CGFloat {
        if y <= 168 {
            return mix(shoulderJointX, elbowX, Double((y - 106) / 62))
        }
        return mix(elbowX, wristX, Double((y - 168) / 64))
    }

    private func mix(_ a: CGFloat, _ b: CGFloat, _ t: Double) -> CGFloat {
        a + (b - a) * CGFloat(min(1, max(0, t)))
    }
}

// MARK: - Outline

/// A vertex of the silhouette. `corner` zeroes the curve tangent so the outline
/// breaks sharply there — fingertips, feet, the crotch — instead of rounding
/// every feature into a blob.
struct BodyNode {
    let x: CGFloat
    let y: CGFloat
    var corner = false
}

struct BodySilhouette: Shape {

    var physique: Physique

    var animatableData: Physique {
        get { physique }
        set { physique = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let g = BodyGeometry(physique, in: rect)

        // The right half only, top of the head clockwise down to the crotch;
        // the left half is this mirrored, so the figure can never come out
        // lopsided as the landmarks move.
        let half: [BodyNode] = [
            // Not a corner: the tangent here is derived from this node's mirror
            // image and its neighbour, which is horizontal, so the crown comes
            // out domed rather than peaked.
            BodyNode(x: 0, y: 2),

            // Head and neck
            BodyNode(x: 13, y: 7),
            BodyNode(x: 19, y: 24),
            BodyNode(x: 17, y: 42),
            BodyNode(x: 10, y: 55),
            BodyNode(x: g.neckW, y: 66),

            // Trap slope into the shoulder
            BodyNode(x: g.neckW + (g.shoulderW - g.neckW) * 0.5, y: 82),
            BodyNode(x: g.shoulderW, y: 104),

            // Down the outer arm
            BodyNode(x: g.armX(at: 142) + g.upperArmW * 0.46, y: 142),
            BodyNode(x: g.elbowX + g.upperArmW * 0.34, y: 168),
            BodyNode(x: g.armX(at: 190) + g.forearmW * 0.44, y: 190),
            BodyNode(x: g.wristX + g.forearmW * 0.26, y: 232),

            // The hand: knuckle, then a narrower fingertip. Tapering the
            // forearm straight to a point read as a blade; a rectangle read as
            // a mitten. It needs to swell at the knuckle and taper again.
            BodyNode(x: g.handX + g.handW * 0.55, y: 244),
            BodyNode(x: g.handX + g.handW * 0.34, y: 262, corner: true),

            // Around the fingertips and back up the inner arm
            BodyNode(x: g.handX - g.handW * 0.36, y: 259, corner: true),
            BodyNode(x: g.handX - g.handW * 0.55, y: 243),
            BodyNode(x: g.wristX - g.forearmW * 0.26, y: 232),
            BodyNode(x: g.armX(at: 190) - g.forearmW * 0.44, y: 190),
            BodyNode(x: g.elbowX - g.upperArmW * 0.34, y: 168),
            BodyNode(x: g.armX(at: 146) - g.upperArmW * 0.42, y: 146),

            // Torso
            BodyNode(x: g.chestW, y: 120, corner: true),   // armpit
            BodyNode(x: g.latW, y: 140),
            BodyNode(x: g.waistW, y: 174),
            BodyNode(x: g.hipW, y: 202),

            // Down the outer leg
            BodyNode(x: g.thighW, y: 234),
            BodyNode(x: g.kneeW, y: 294),
            BodyNode(x: g.calfW, y: 322),
            BodyNode(x: g.ankleW, y: 372),
            BodyNode(x: g.ankleW + 6, y: 386),
            BodyNode(x: g.ankleW + 4, y: 394, corner: true),

            // Around the foot and back up the inner leg
            BodyNode(x: 3, y: 396, corner: true),
            BodyNode(x: 3, y: 384),
            BodyNode(x: 5, y: 372),
            BodyNode(x: 8, y: 324),
            BodyNode(x: 10, y: 294),
            BodyNode(x: 8, y: 244),
            BodyNode(x: 3, y: 210, corner: true),          // crotch
        ]

        // Mirror everything except the last node, which would land back on the
        // start point and leave a zero-length segment.
        let mirrored = half.reversed().dropLast().map {
            BodyNode(x: -$0.x, y: $0.y, corner: $0.corner)
        }

        return Path.smoothClosed(half + mirrored, using: g)
    }
}

// MARK: - Definition

/// The interior line-work: muscle separations that appear as the figure
/// develops. This layer is the difference between "bigger" and "leaner".
struct BodyDefinition: Shape {

    var physique: Physique

    var animatableData: Physique {
        get { physique }
        set { physique = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let g = BodyGeometry(physique, in: rect)
        var path = Path()

        // Sternum and the underline of each pec — the single most legible
        // "trained chest" cue in a line drawing.
        path.move(to: g.p(0, 96))
        path.addLine(to: g.p(0, 124))

        for side in [CGFloat(1), -1] {
            // Bowed slightly upward and stopped short of the midline. Two
            // mirrored arcs sagging into the sternum read unmistakably as
            // breasts; a near-straight line from sternum up to armpit reads as
            // the lower border of a pec.
            let pec = g.chestW - 3
            path.move(to: g.p(6 * side, 120))
            path.addQuadCurve(to: g.p(pec * side, 104),
                              control: g.p(pec * 0.52 * side, 110))

            // Clavicle line above the pec
            path.move(to: g.p(11 * side, 92))
            path.addQuadCurve(to: g.p((g.shoulderW - g.upperArmW * 0.75) * side, 90),
                              control: g.p(g.chestW * 0.7 * side, 84))
        }

        // Abdominals: the midline plus three tendinous crossbars, narrowing as
        // they descend, and the oblique running down to the hip.
        path.move(to: g.p(0, 128))
        path.addLine(to: g.p(0, 194))

        for (y, halfWidth) in [(CGFloat(144), CGFloat(19)), (160, 16), (176, 13)] {
            path.move(to: g.p(-halfWidth, y))
            path.addQuadCurve(to: g.p(halfWidth, y), control: g.p(0, y + 3))
        }

        for side in [CGFloat(1), -1] {
            path.move(to: g.p((g.waistW - 2) * side, 158))
            path.addQuadCurve(to: g.p(11 * side, 202),
                              control: g.p(23 * side, 190))

            // Delt heads — a seam separating front from side, and the arc where
            // the cap meets the arm.
            let joint = g.shoulderJointX
            path.move(to: g.p((joint - g.upperArmW * 0.30) * side, 100))
            path.addQuadCurve(to: g.p((joint + g.upperArmW * 0.28) * side, 132),
                              control: g.p((joint + g.upperArmW * 0.34) * side, 106))

            // Bicep / tricep separation, then the forearm's long muscle line.
            path.move(to: g.p((g.armX(at: 132) - g.upperArmW * 0.12) * side, 132))
            path.addQuadCurve(to: g.p((g.elbowX - g.upperArmW * 0.16) * side, 166),
                              control: g.p((g.armX(at: 150) - g.upperArmW * 0.22) * side, 150))

            path.move(to: g.p((g.elbowX + g.forearmW * 0.10) * side, 178))
            path.addQuadCurve(to: g.p((g.wristX + g.forearmW * 0.05) * side, 224),
                              control: g.p((g.armX(at: 200) + g.forearmW * 0.22) * side, 200))

            // Serratus ticks along the ribs
            for i in 0..<3 {
                let y = CGFloat(138 + i * 11)
                path.move(to: g.p((g.latW - 4 - CGFloat(i) * 2) * side, y))
                path.addLine(to: g.p((g.latW - 13 - CGFloat(i) * 2) * side, y + 6))
            }

            // Quads: the outer sweep and the rectus down the middle. A third
            // arc for the teardrop above the knee read as a stray tick mark
            // rather than muscle, so it's left out.
            path.move(to: g.p((g.thighW - 3) * side, 238))
            path.addQuadCurve(to: g.p((g.kneeW + 3) * side, 286),
                              control: g.p((g.thighW - 5) * side, 268))

            path.move(to: g.p(g.hipW * 0.45 * side, 228))
            path.addQuadCurve(to: g.p((g.kneeW * 0.55 + 3) * side, 282),
                              control: g.p(g.hipW * 0.42 * side, 258))

            // Calf split
            path.move(to: g.p((g.calfW - 4) * side, 312))
            path.addQuadCurve(to: g.p(10 * side, 346),
                              control: g.p((g.calfW - 6) * side, 334))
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
            // Forearm trunk, running wrist to elbow, with two branches — a
            // single straight line reads as a scratch, a fork reads as a vein.
            let trunkTop = g.p((g.elbowX + g.forearmW * 0.24) * side, 180)
            let trunkFork = g.p((g.armX(at: 208) + g.forearmW * 0.10) * side, 208)

            path.move(to: trunkTop)
            path.addQuadCurve(to: trunkFork,
                              control: g.p((g.armX(at: 194) + g.forearmW * 0.30) * side, 194))

            path.move(to: trunkFork)
            path.addQuadCurve(to: g.p((g.wristX + g.forearmW * 0.20) * side, 230),
                              control: g.p((g.armX(at: 220) + g.forearmW * 0.26) * side, 220))

            path.move(to: trunkFork)
            path.addQuadCurve(to: g.p((g.wristX - g.forearmW * 0.14) * side, 228),
                              control: g.p((g.armX(at: 218) - g.forearmW * 0.10) * side, 218))

            // Bicep vein, shorter and shallower
            path.move(to: g.p((g.armX(at: 126) + g.upperArmW * 0.22) * side, 126))
            path.addQuadCurve(to: g.p((g.elbowX + g.upperArmW * 0.12) * side, 160),
                              control: g.p((g.armX(at: 144) + g.upperArmW * 0.28) * side, 144))
        }

        return path
    }
}

// MARK: - Curve fitting

private extension Path {

    /// A closed Catmull-Rom curve through the nodes, converted to cubic Béziers.
    ///
    /// Authoring the outline as bare points and deriving the control points
    /// keeps the landmark table readable and — more importantly — means the
    /// curve stays smooth automatically as those points move with training.
    /// Hand-placed control points would have to be re-tuned at every level.
    static func smoothClosed(_ nodes: [BodyNode], using g: BodyGeometry) -> Path {
        guard nodes.count > 2 else { return Path() }

        let points = nodes.map { g.p($0.x, $0.y) }
        let count = points.count

        // Tangent at each node: half the vector between its neighbours, or zero
        // at a corner, which collapses that side of the curve into a straight
        // run and gives a sharp vertex.
        let tangents: [CGPoint] = (0..<count).map { i in
            guard !nodes[i].corner else { return .zero }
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
