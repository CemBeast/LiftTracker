//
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

enum BodyOutline {

    /// Right half of the silhouette, crown (index 0) to crotch (last), in the
    /// 400-unit canonical space with the centreline at x = 0.
    static let untrained: [CGPoint] = [
        CGPoint(x:    0.00, y:   0.00), CGPoint(x:   16.92, y:  10.11), CGPoint(x:   18.41, y:  22.83),
        CGPoint(x:   18.77, y:  32.26), CGPoint(x:   16.46, y:  44.92), CGPoint(x:   17.10, y:  57.50),
        CGPoint(x:   25.34, y:  65.56), CGPoint(x:   34.75, y:  70.34), CGPoint(x:   43.79, y:  77.99),
        CGPoint(x:   48.58, y:  89.55), CGPoint(x:   50.18, y: 102.29), CGPoint(x:   54.09, y: 115.13),
        CGPoint(x:   55.55, y: 127.92), CGPoint(x:   56.62, y: 140.75), CGPoint(x:   58.31, y: 153.51),
        CGPoint(x:   59.76, y: 166.30), CGPoint(x:   60.32, y: 179.17), CGPoint(x:   60.95, y: 192.04),
        CGPoint(x:   55.64, y: 202.80), CGPoint(x:   52.42, y: 212.76), CGPoint(x:   46.50, y: 223.33),
        CGPoint(x:   46.36, y: 214.83), CGPoint(x:   47.07, y: 206.33), CGPoint(x:   46.79, y: 197.81),
        CGPoint(x:   44.96, y: 189.52), CGPoint(x:   42.32, y: 181.47), CGPoint(x:   39.89, y: 173.34),
        CGPoint(x:   38.16, y: 165.02), CGPoint(x:   37.52, y: 156.51), CGPoint(x:   37.25, y: 147.98),
        CGPoint(x:   36.97, y: 139.46), CGPoint(x:   34.75, y: 140.00), CGPoint(x:   33.48, y: 153.64),
        CGPoint(x:   37.45, y: 167.31), CGPoint(x:   37.84, y: 180.93), CGPoint(x:   35.74, y: 194.29),
        CGPoint(x:   36.47, y: 207.98), CGPoint(x:   36.88, y: 221.68), CGPoint(x:   37.42, y: 235.36),
        CGPoint(x:   37.04, y: 249.04), CGPoint(x:   35.77, y: 262.67), CGPoint(x:   32.98, y: 276.04),
        CGPoint(x:   29.77, y: 289.29), CGPoint(x:   28.54, y: 302.92), CGPoint(x:   27.91, y: 316.61),
        CGPoint(x:   28.17, y: 330.32), CGPoint(x:   27.27, y: 343.98), CGPoint(x:   23.80, y: 357.14),
        CGPoint(x:   20.30, y: 370.29), CGPoint(x:   19.13, y: 383.91), CGPoint(x:   17.28, y: 395.90),
        CGPoint(x:    5.40, y: 400.00), CGPoint(x:    6.09, y: 377.54), CGPoint(x:    7.09, y: 354.47),
        CGPoint(x:    5.77, y: 331.38), CGPoint(x:    7.40, y: 308.32), CGPoint(x:    5.59, y: 285.33),
        CGPoint(x:    2.48, y: 262.44), CGPoint(x:   -0.00, y: 245.24),
    ]

    static let developed: [CGPoint] = [
        CGPoint(x:    0.00, y:   0.00), CGPoint(x:   12.42, y:   4.77), CGPoint(x:   19.06, y:  16.57),
        CGPoint(x:   19.81, y:  30.24), CGPoint(x:   16.01, y:  43.53), CGPoint(x:   21.66, y:  56.04),
        CGPoint(x:   35.37, y:  63.65), CGPoint(x:   50.69, y:  70.66), CGPoint(x:   64.61, y:  77.34),
        CGPoint(x:   74.80, y:  87.78), CGPoint(x:   78.81, y: 101.11), CGPoint(x:   83.47, y: 114.33),
        CGPoint(x:   86.79, y: 127.79), CGPoint(x:   90.68, y: 141.16), CGPoint(x:   96.25, y: 154.11),
        CGPoint(x:  100.17, y: 167.52), CGPoint(x:  101.80, y: 181.27), CGPoint(x:  101.79, y: 195.11),
        CGPoint(x:  100.98, y: 208.93), CGPoint(x:   96.43, y: 222.07), CGPoint(x:   83.77, y: 229.71),
        CGPoint(x:   76.80, y: 221.88), CGPoint(x:   78.00, y: 210.87), CGPoint(x:   83.75, y: 200.95),
        CGPoint(x:   93.96, y: 194.56), CGPoint(x:   88.91, y: 188.45), CGPoint(x:   79.64, y: 181.35),
        CGPoint(x:   73.68, y: 171.56), CGPoint(x:   70.70, y: 160.73), CGPoint(x:   66.15, y: 150.41),
        CGPoint(x:   60.19, y: 140.57), CGPoint(x:   49.21, y: 133.17), CGPoint(x:   39.16, y: 143.19),
        CGPoint(x:   36.01, y: 157.24), CGPoint(x:   36.88, y: 171.45), CGPoint(x:   45.94, y: 185.34),
        CGPoint(x:   49.89, y: 199.16), CGPoint(x:   54.41, y: 212.85), CGPoint(x:   57.62, y: 226.81),
        CGPoint(x:   59.40, y: 240.96), CGPoint(x:   58.73, y: 255.17), CGPoint(x:   54.61, y: 268.92),
        CGPoint(x:   49.54, y: 282.46), CGPoint(x:   49.19, y: 296.48), CGPoint(x:   56.04, y: 309.39),
        CGPoint(x:   58.89, y: 323.35), CGPoint(x:   57.05, y: 337.48), CGPoint(x:   53.64, y: 351.41),
        CGPoint(x:   50.09, y: 365.30), CGPoint(x:   52.90, y: 379.05), CGPoint(x:   61.92, y: 390.91),
        CGPoint(x:   54.99, y: 400.00), CGPoint(x:   33.91, y: 383.06), CGPoint(x:   38.03, y: 356.11),
        CGPoint(x:   22.23, y: 330.96), CGPoint(x:   23.34, y: 302.32), CGPoint(x:   15.60, y: 274.20),
        CGPoint(x:    6.29, y: 246.44), CGPoint(x:   -0.00, y: 232.49),
    ]

    /// Which axis of `Physique` moves each point.
    static let axis: [PhysiqueAxis] = [
        .shoulders,
        .shoulders,
        .shoulders,
        .shoulders,
        .shoulders,
        .shoulders,
        .shoulders,
        .shoulders,
        .shoulders,
        .shoulders,
        .shoulders,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .arms,
        .back,
        .back,
        .core,
        .core,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,
        .legs,    ]

    // Landmark indices into the arrays above.
    static let deltIndex = 11
    static let armOuter = 11...19          // delt down to the wrist
    static let armInner = 20...31         // fingertip back up to the armpit
    static let armpitIndex = 31
    static let torso = 31...51            // armpit down to the toe
    static let innerLeg = 51...58         // toe back up to the crotch

    /// True cusps — everywhere else the outline is smooth.
    static let corners: Set<Int> = [20, 51, 58]

    static func half(for physique: Physique) -> [CGPoint] {
        zip(zip(untrained, developed), axis).map { pair, axis in
            let (a, b) = pair
            let t = CGFloat(physique[axis])
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
    }
}
