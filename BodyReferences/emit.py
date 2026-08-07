"""Emit BodyOutline.swift from the traced reference halves."""
import numpy as np, sys, datetime

S = ("/private/tmp/claude-501/-Users-cem-Documents-Personal-Stuff-Personal-Coding-"
     "WorkoutTracker/b8fa698d-21dc-40d8-b199-ec9f45565799/scratchpad")
sys.path.insert(0, S)
import trace as T

OUT = ("/Users/cem/Documents/Personal Stuff/Personal Coding/WorkoutTracker/"
       "WorkoutTracker/Design/BodyOutline.swift")

# index -> physique axis. Chest is absent on purpose: between the armpits the
# torso is behind the arms in a front view, so the chest never reaches the
# silhouette. It drives the definition layer instead.
A, B, C, D = T.SEG_N
FINGER, ARMPIT, TOE = A, A + B, A + B + C
LAST = A + B + C + D

REGION = ([("shoulders", 0, 11)] +               # head, neck, traps, delt
          [("arms", 11, ARMPIT)] +               # arm, hand, inner arm
          [("back", ARMPIT, ARMPIT + 2)] +       # armpit / lat
          [("core", ARMPIT + 2, ARMPIT + 4)] +   # waist
          [("legs", ARMPIT + 4, LAST + 1)])      # hip, thigh, knee, calf, foot


def axis_of(i):
    for name, a, b in REGION:
        if a <= i < b:
            return name
    return "legs"


# Magnitude adjustment, applied to x about the centreline so the traced *shape*
# is preserved exactly and only its scale changes.
#
# The untrained reference is an ecorche — a skinned figure of a normal adult,
# not a soft untrained one — so its shoulders and arms are pulled in and its
# midsection let out. The developed end is pushed past the reference, which is
# a muscular anatomical model rather than a mass monster.
SCALE_UNTRAINED = dict(shoulders=0.88, arms=0.93, back=0.94, core=1.08, legs=0.94)
SCALE_DEVELOPED = dict(shoulders=1.15, arms=1.15, back=1.10, core=1.00, legs=1.15)
HEAD_END = 4          # indices 0..HEAD_END keep their traced size
HEAD_RAMP = 7         # ...blending to the full factor by here


def scaled(pts, table):
    out = pts.copy()
    for i in range(len(pts)):
        f = table[axis_of(i)]
        if i <= HEAD_END:
            f = 1.0
        elif i < HEAD_RAMP:
            t = (i - HEAD_END) / (HEAD_RAMP - HEAD_END)
            f = 1.0 + (f - 1.0) * t
        out[i, 0] = pts[i, 0] * f
    return out


def swift_points(pts):
    rows = []
    for i in range(0, len(pts), 3):
        chunk = pts[i:i + 3]
        rows.append("        " + " ".join(
            "CGPoint(x: %7.2f, y: %6.2f)," % (p[0], p[1]) for p in chunk))
    return "\n".join(rows)


u, _, _ = T.half_profile("BodyReferences/Untrained.jpeg", 4)
j, _, _ = T.half_profile("BodyReferences/Jacked.png", 1)
assert len(u) == len(j), (len(u), len(j))
U, J = scaled(u, SCALE_UNTRAINED), scaled(j, SCALE_DEVELOPED)
# Pin the crown to the centreline. It traces a pixel or two off centre, and the
# mirrored half meets it there — an off-centre crown puts a notch in the skull.
U[0, 0] = 0.0
J[0, 0] = 0.0

axes = "\n".join("        .%s," % axis_of(i) for i in range(len(U)))
band = [i for i in range(FINGER) if 80 <= U[i, 1] <= 125]
DELT = max(band, key=lambda i: J[i, 0])

src = f'''//
//  BodyOutline.swift
//  WorkoutTracker
//
//  GENERATED — do not hand-edit.
//
//  Traced from BodyReferences/Untrained.jpeg and BodyReferences/Jacked.png by
//  scratchpad/trace.py: the body silhouette is extracted from each image, its
//  outline walked from the crown down to the crotch, and that half resampled to
//  a fixed number of points per anatomical segment (crown->fingertip,
//  fingertip->armpit, armpit->toe, toe->crotch). Matching segment counts make
//  the two lists correspond index-for-index, so the figure is a morph between
//  two real bodies rather than a parametric guess at one.
//

import SwiftUI

enum BodyOutline {{

    /// Right half of the silhouette, crown (index 0) to crotch (last), in the
    /// 400-unit canonical space with the centreline at x = 0.
    static let untrained: [CGPoint] = [
{swift_points(U)}
    ]

    static let developed: [CGPoint] = [
{swift_points(J)}
    ]

    /// Which axis of `Physique` moves each point.
    static let axis: [PhysiqueAxis] = [
{axes}    ]

    // Landmark indices into the arrays above.
    static let deltIndex = {DELT}
    static let armOuter = {DELT}...{FINGER - 1}          // delt down to the wrist
    static let armInner = {FINGER}...{ARMPIT}         // fingertip back up to the armpit
    static let armpitIndex = {ARMPIT}
    static let torso = {ARMPIT}...{TOE}            // armpit down to the toe
    static let innerLeg = {TOE}...{LAST}         // toe back up to the crotch

    /// True cusps — everywhere else the outline is smooth.
    static let corners: Set<Int> = [{FINGER}, {TOE}, {LAST}]

    static func half(for physique: Physique) -> [CGPoint] {{
        zip(zip(untrained, developed), axis).map {{ pair, axis in
            let (a, b) = pair
            let t = CGFloat(physique[axis])
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }}
    }}
}}
'''
open(OUT, "w").write(src)
print("wrote", OUT, len(U), "points")
for i in (0, 9, 18, 26, 28, 32, 36, 44, 50):
    print("  %2d %-10s untrained x=%6.1f  developed x=%6.1f  y=%.0f"
          % (i, axis_of(i), U[i, 0], J[i, 0], U[i, 1]))
