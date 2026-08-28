"""Emit BodyOutline.swift — the avatar's chassis and its developed endpoint.

Both endpoints come from **one** traced body. An earlier build morphed between
two different photographs, which meant the figure changed skeleton as it grew
(crotch at 61% of height in one reference, 58% in the other) and, because the
resampler matched a foot against a shin, grew its ankles +177% — faster than any
muscle. One source removes that whole class of bug by construction.

So the trace supplies *shape* and this file supplies *change*:

  chassis    the traced half, with the torso re-profiled onto a real waist.
             The ecorche reference has a slab torso — its outer edge sits
             between 33 and 38 units the whole way from armpit to crotch — and
             a body with no waist can never read as trained.
  developed  the chassis with an anatomical growth profile applied.

Every table below is keyed on *position along the body*, never on point index,
and the anatomical heights are read back off the trace rather than written down
here. Both rules exist because the alternative already failed: the axis map used
index blocks, four of which sat above the crotch, so squats widened the waist.
"""
import numpy as np, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import trace as T

OUT = os.path.join(HERE, "..", "WorkoutTracker", "Design", "BodyOutline.swift")
REF = os.path.join(HERE, "Untrained.jpeg")

A, B, C, D = T.SEG_N
FINGER, ARMPIT, TOE = A, A + B, A + B + C
LAST = A + B + C + D

# ------------------------------------------------------------------ profiles
#
# Fractions, resolved against the traced landmarks further down. Torso tables
# run 0 at the armpit to 1 at the crotch; leg tables 0 at the crotch to 1 at the
# sole; arm tables 0 at the armpit to 1 at the fingertip.

# Target torso half-width. The traced edge is flat, so it is replaced outright
# rather than scaled, keeping a little of its residual so the line still wobbles
# like something drawn from life. Untrained is not straight-sided either — an
# ordinary body still narrows at the navel and flares at the hip.
TORSO_W_F  = [(0.00, 37.0), (0.14, 36.6), (0.68, 35.0), (0.92, 37.4), (1.00, 38.1)]
DETAIL     = 0.30        # how much of the traced residual survives the re-profile

# Multipliers at the developed end. Real hypertrophy moves a limb girth 10-25%;
# an earlier table ran 54-65% and past the midpoint the figure read as swollen
# rather than muscular. The waist entry is the load-bearing number: holding it
# near 1.0 while the lat flares *is* the V-taper.
#
# The lat's widest point is below the armpit, not at it — the armpit is a crease
# where arm meets torso, so its gain has to match whatever the inner arm is
# doing or the outline spikes outward for a single point.
GAIN_TORSO_F = [(0.00, 1.14), (0.14, 1.26), (0.30, 1.24), (0.68, 0.98),
                (0.92, 1.10), (1.00, 1.10)]
GAIN_LEG_F   = [(0.00, 1.10), (0.11, 1.16), (0.29, 1.18), (0.47, 1.06),
                (0.64, 1.18), (0.81, 1.10), (0.95, 1.02), (1.00, 1.00)]

# The arm is grown about its own centreline rather than by scaling x. Scaling
# pulls the inner edge toward the body and closes the arm-to-torso gap into a
# slit — and the reference leaves only ~4 units of gap to begin with, so any lat
# growth at all overruns the arm and the silhouette self-intersects.
#
# In a real developed body the lats push the whole arm *outward* while the
# muscle thickens about its axis. So the outward offset is not a tuned constant:
# it is solved for, as the smallest shift that preserves the traced gap against
# the grown lat. Tuning it by hand only ever trades a merged armpit for a notch
# at the delt.
ARM_THICK_F = [(0.00, 1.26), (0.30, 1.24), (0.60, 1.18), (0.90, 1.06)]
ARM_TAPER_F = [(0.00, 1.00), (0.60, 0.75), (1.00, 0.55)]   # hand travels least
ARM_OFFSET_MIN = 4.0

# Fusing the splayed fingers into a mitten (trace.body_mask) leaves a hand wider
# than a relaxed one, so it is drawn back toward the arm's own centreline. Same
# for the foot, which the front view sees mostly end-on. Chassis-stage, so the
# hand keeps its proportion at every level rather than only looking right at one.
HAND_NARROW_F = [(0.70, 1.00), (0.82, 0.88), (1.00, 0.84)]
FOOT_NARROW   = 0.88          # about the ankle's centre, over the last 12% of leg

# Shoulder growth is likewise derived, not chosen: the delt has to land just
# proud of the arm hanging below it. These are only its *shape* up the chain —
# where the trap ends and the delt caps — as a fraction of the delt's height.
SHOULDER_SHAPE_F = [(0.00, 0.), (0.52, 0.), (0.65, 0.42), (0.83, 0.80), (1.00, 1.00)]
DELT_PROUD = 1.02

# Inner leg is held fixed: growing it inward closes the thigh gap into a slit.
GAIN_INNER_LEG = 1.00


def at(table, x):
    """Interpolate a (position, value) table, held flat outside its ends."""
    xs, vs = zip(*table)
    return float(np.interp(x, xs, vs))


# ------------------------------------------------------------------- landmarks
u, _, _ = T.half_profile(REF, 4)

AP     = float(u[ARMPIT, 1])          # armpit
CROTCH = float(u[-1, 1])
TIP    = float(u[FINGER, 1])          # fingertip
TORSO_H, LEG_H, ARM_H = CROTCH - AP, T.CANVAS_H - CROTCH, TIP - AP

CHIN, DELT, SEAM = AP * 0.43, AP * 0.82, AP * 0.86
LAT  = AP + TORSO_H * 0.45
HIP  = AP + TORSO_H * 0.92

torso_f = lambda y: (y - AP) / TORSO_H
leg_f   = lambda y: (y - CROTCH) / LEG_H
arm_f   = lambda y: (y - AP) / ARM_H

# Delt: widest point of the outer chain at shoulder height, before the arm.
DELTI = max((i for i in range(FINGER) if AP * 0.6 <= u[i, 1] <= SEAM),
            key=lambda i: u[i, 0])


def axis_of(i, y):
    """Which Physique field moves a point — by the anatomy at its height.

    Chest is deliberately absent: between the armpits the torso is behind the
    arms in a front view, so it never reaches the silhouette and drives the
    definition layer instead.
    """
    if i < FINGER:                       # crown -> fingertip, down the outside
        return "shoulders" if y <= SEAM else "arms"
    if i < ARMPIT:                       # fingertip -> armpit, up the inside
        return "arms"
    if i < TOE:                          # armpit -> toe, down the outside
        if y <= LAT:    return "back"    # armpit and lat
        if y <= HIP:    return "core"    # waist
        return "legs"
    return "legs"                        # toe -> crotch, up the inside


def build(half):
    """Trace half -> (chassis, developed)."""
    ch = half.copy()

    # Re-profile the torso: swap the flat traced trend for a real one.
    torso = [i for i in range(ARMPIT, TOE) if half[i, 1] <= CROTCH]
    trend = half[torso, 0].mean()
    for i in torso:
        ch[i, 0] = at(TORSO_W_F, torso_f(half[i, 1])) + (half[i, 0] - trend) * DETAIL

    ax = [axis_of(i, ch[i, 1]) for i in range(len(ch))]

    # Narrow the hand about the arm's centreline, and the foot about the ankle's.
    arm0 = [i for i in range(len(ch)) if ax[i] == "arms"]
    o0 = np.array(sorted((ch[i, 1], ch[i, 0]) for i in arm0 if i < FINGER)).T
    i0 = np.array(sorted((ch[i, 1], ch[i, 0]) for i in arm0 if i >= FINGER)).T
    for i in arm0:
        f = arm_f(ch[i, 1])
        if f > HAND_NARROW_F[0][0]:
            m = (np.interp(ch[i, 1], *o0) + np.interp(ch[i, 1], *i0)) / 2
            ch[i, 0] = m + (ch[i, 0] - m) * at(HAND_NARROW_F, f)

    foot = [i for i in range(ARMPIT, len(ch)) if leg_f(ch[i, 1]) > 0.88]
    if foot:
        c = (max(ch[foot, 0]) + min(ch[foot, 0])) / 2
        for i in foot:
            ch[i, 0] = c + (ch[i, 0] - c) * FOOT_NARROW

    dev = ch.copy()

    # 1. Torso and legs first — the arm is positioned against them.
    for i in range(ARMPIT, len(ch)):
        y = ch[i, 1]
        if i >= TOE:        dev[i, 0] = ch[i, 0] * GAIN_INNER_LEG
        elif y <= CROTCH:   dev[i, 0] = ch[i, 0] * at(GAIN_TORSO_F, torso_f(y))
        else:               dev[i, 0] = ch[i, 0] * at(GAIN_LEG_F, leg_f(y))

    tY = ch[torso, 1]
    torso_ch  = lambda y: float(np.interp(y, tY, ch[torso, 0]))
    torso_dev = lambda y: float(np.interp(y, tY, dev[torso, 0]))

    # 2. Arm: thicken about its centreline, then shift out as one piece.
    arm   = [i for i in range(len(ch)) if ax[i] == "arms"]
    outer = np.array(sorted((ch[i, 1], ch[i, 0]) for i in arm if i < FINGER)).T
    inner = np.array(sorted((ch[i, 1], ch[i, 0]) for i in arm if i >= FINGER)).T
    mid   = lambda y: (np.interp(y, *outer) + np.interp(y, *inner)) / 2

    base = {}
    for i in arm:
        m = mid(ch[i, 1])
        base[i] = m + (ch[i, 0] - m) * at(ARM_THICK_F, arm_f(ch[i, 1]))

    # Smallest shift that keeps the traced arm-to-torso gap against the new lat.
    need = ARM_OFFSET_MIN
    for i in arm:
        y = ch[i, 1]
        if i < FINGER or y > CROTCH:
            continue                                   # inner edge only
        need = max(need, torso_dev(y) + (ch[i, 0] - torso_ch(y)) - base[i])

    for i in arm:
        dev[i, 0] = base[i] + need * at(ARM_TAPER_F, arm_f(ch[i, 1]))

    # 3. Shoulders: solve the delt so it lands just proud of that arm.
    top  = min((i for i in arm if i < FINGER), key=lambda i: ch[i, 1])
    gain = (dev[top, 0] * DELT_PROUD) / max(1e-6, ch[DELTI, 0])
    for i in range(len(ch)):
        if ax[i] == "shoulders":
            shape = at(SHOULDER_SHAPE_F, ch[i, 1] / DELT)
            dev[i, 0] = ch[i, 0] * (1 + (gain - 1) * shape)

    # The crown traces a pixel or two off centre; the mirrored half meets it
    # there, so an off-centre crown puts a notch in the skull.
    ch[0, 0] = dev[0, 0] = 0.0
    return ch, dev


def swift_points(pts):
    rows = []
    for i in range(0, len(pts), 3):
        rows.append("        " + " ".join(
            "CGPoint(x: %7.2f, y: %6.2f)," % (p[0], p[1]) for p in pts[i:i + 3]))
    return "\n".join(rows)


CH, DEV = build(u)
axes = "\n".join("        .%s," % axis_of(i, CH[i, 1]) for i in range(len(CH)))

src = f'''//
//  BodyOutline.swift
//  WorkoutTracker
//
//  GENERATED — do not hand-edit. Run `python3 BodyReferences/emit.py`.
//
//  One traced body, two endpoints. `chassis` is the silhouette of
//  BodyReferences/Untrained.jpeg, walked crown -> crotch and resampled with a
//  curvature bias so the hands and feet keep their shape, then re-profiled onto
//  a real waist. `developed` is that same outline with an anatomical growth
//  profile applied — so the figure keeps one skeleton as it grows instead of
//  turning into a differently-built person.
//

import SwiftUI

enum BodyOutline {{

    /// Right half of the silhouette, crown (index 0) to crotch (last), in the
    /// 400-unit canonical space with the centreline at x = 0.
    static let chassis: [CGPoint] = [
{swift_points(CH)}
    ]

    /// The same outline, fully developed.
    static let developed: [CGPoint] = [
{swift_points(DEV)}
    ]

    /// Which axis of `Physique` moves each point.
    static let axis: [PhysiqueAxis] = [
{axes}    ]

    // Landmark indices into the arrays above.
    static let deltIndex = {DELTI}
    static let armOuter = {DELTI}...{FINGER - 1}          // delt down to the wrist
    static let armInner = {FINGER}...{ARMPIT}         // fingertip back up to the armpit
    static let armpitIndex = {ARMPIT}
    static let torso = {ARMPIT}...{TOE}            // armpit down to the toe
    static let innerLeg = {TOE}...{LAST}         // toe back up to the crotch

    /// True cusps — everywhere else the outline is smooth. The armpit is one:
    /// the path reverses there, from climbing the inner arm to descending the
    /// torso, and a smooth tangent across that bulges the arm into the ribs.
    static let corners: Set<Int> = [{FINGER}, {ARMPIT}, {TOE}, {LAST}]

    static func half(for physique: Physique) -> [CGPoint] {{
        zip(zip(chassis, developed), axis).map {{ pair, axis in
            let (a, b) = pair
            let t = CGFloat(physique[axis])
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }}
    }}
}}
'''
open(os.path.normpath(OUT), "w").write(src)

wx = lambda P, y: float(np.interp(
    y, P[[i for i in range(ARMPIT, TOE) if P[i, 1] <= CROTCH], 1],
    P[[i for i in range(ARMPIT, TOE) if P[i, 1] <= CROTCH], 0]))

print("wrote %s  %d points  delt idx %d" % (os.path.normpath(OUT), len(CH), DELTI))
print("  armpit %.0f  crotch %.0f (%.0f%%)  fingertip %.0f (%.0f%%)"
      % (AP, CROTCH, 100 * CROTCH / T.CANVAS_H, TIP, 100 * TIP / T.CANVAS_H))
print("            chassis  developed   growth")
for nm, y in [("lat", AP + TORSO_H * 0.14), ("waist", AP + TORSO_H * 0.68), ("hip", HIP)]:
    a, b = wx(CH, y), wx(DEV, y)
    print("  %-9s %7.1f %9.1f  %+6.1f%%" % (nm, a, b, 100 * (b / a - 1)))
for nm, i in [("delt", DELTI), ("bicep", DELTI + 4), ("ankle", TOE - 3)]:
    a, b = CH[i, 0], DEV[i, 0]
    print("  %-9s %7.1f %9.1f  %+6.1f%%" % (nm, a, b, 100 * (b / a - 1)))
print("  shoulder:waist  %.2f -> %.2f"
      % (CH[DELTI, 0] / wx(CH, AP + TORSO_H * 0.68),
         DEV[DELTI, 0] / wx(DEV, AP + TORSO_H * 0.68)))
