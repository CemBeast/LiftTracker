//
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

enum BodyOutline {

    /// Right half of the silhouette, crown (index 0) to crotch (last), in the
    /// 400-unit canonical space with the centreline at x = 0.
    static let chassis: [CGPoint] = [
        CGPoint(x:    0.00, y:   0.00), CGPoint(x:    8.68, y:   1.65), CGPoint(x:   16.36, y:   7.03),
        CGPoint(x:   19.16, y:  13.38), CGPoint(x:   20.45, y:  25.23), CGPoint(x:   18.89, y:  37.00),
        CGPoint(x:   14.78, y:  47.02), CGPoint(x:   14.76, y:  58.98), CGPoint(x:   18.51, y:  64.37),
        CGPoint(x:   25.66, y:  67.21), CGPoint(x:   33.88, y:  71.37), CGPoint(x:   41.68, y:  73.75),
        CGPoint(x:   48.14, y:  78.69), CGPoint(x:   52.23, y:  87.81), CGPoint(x:   54.38, y: 100.49),
        CGPoint(x:   55.38, y: 116.21), CGPoint(x:   57.31, y: 129.21), CGPoint(x:   58.41, y: 145.61),
        CGPoint(x:   60.55, y: 155.37), CGPoint(x:   61.79, y: 173.86), CGPoint(x:   63.08, y: 192.90),
        CGPoint(x:   65.00, y: 201.83), CGPoint(x:   71.06, y: 210.69), CGPoint(x:   73.61, y: 220.03),
        CGPoint(x:   73.05, y: 226.17), CGPoint(x:   71.07, y: 226.17), CGPoint(x:   68.33, y: 226.17),
        CGPoint(x:   66.17, y: 226.17), CGPoint(x:   64.12, y: 230.07), CGPoint(x:   62.54, y: 237.90),
        CGPoint(x:   58.77, y: 240.61), CGPoint(x:   55.97, y: 239.83), CGPoint(x:   52.54, y: 236.55),
        CGPoint(x:   50.63, y: 232.09), CGPoint(x:   49.11, y: 225.52), CGPoint(x:   48.37, y: 220.22),
        CGPoint(x:   47.18, y: 215.06), CGPoint(x:   47.37, y: 209.45), CGPoint(x:   48.80, y: 203.07),
        CGPoint(x:   49.28, y: 197.93), CGPoint(x:   47.83, y: 192.20), CGPoint(x:   45.87, y: 186.62),
        CGPoint(x:   43.49, y: 180.46), CGPoint(x:   41.59, y: 175.26), CGPoint(x:   39.45, y: 168.18),
        CGPoint(x:   38.06, y: 159.17), CGPoint(x:   38.47, y: 148.58), CGPoint(x:   37.80, y: 145.40),
        CGPoint(x:   37.39, y: 144.53), CGPoint(x:   36.80, y: 146.09), CGPoint(x:   36.27, y: 152.49),
        CGPoint(x:   35.57, y: 165.31), CGPoint(x:   35.17, y: 176.16), CGPoint(x:   35.37, y: 183.11),
        CGPoint(x:   35.53, y: 191.45), CGPoint(x:   36.67, y: 205.17), CGPoint(x:   38.69, y: 218.69),
        CGPoint(x:   37.93, y: 227.77), CGPoint(x:   38.15, y: 238.04), CGPoint(x:   37.58, y: 248.18),
        CGPoint(x:   36.35, y: 257.84), CGPoint(x:   34.08, y: 268.39), CGPoint(x:   31.82, y: 276.36),
        CGPoint(x:   30.72, y: 284.09), CGPoint(x:   28.94, y: 293.79), CGPoint(x:   28.02, y: 305.90),
        CGPoint(x:   28.57, y: 326.02), CGPoint(x:   27.32, y: 338.47), CGPoint(x:   25.11, y: 346.70),
        CGPoint(x:   22.57, y: 354.63), CGPoint(x:   20.82, y: 361.36), CGPoint(x:   19.48, y: 368.69),
        CGPoint(x:   19.58, y: 375.69), CGPoint(x:   20.13, y: 381.40), CGPoint(x:   24.37, y: 388.03),
        CGPoint(x:   28.36, y: 393.09), CGPoint(x:   28.82, y: 396.34), CGPoint(x:   27.45, y: 398.73),
        CGPoint(x:   22.95, y: 400.00), CGPoint(x:    8.21, y: 399.22), CGPoint(x:   10.55, y: 395.35),
        CGPoint(x:   19.54, y: 389.58), CGPoint(x:   16.77, y: 381.45), CGPoint(x:    6.15, y: 381.45),
        CGPoint(x:    5.97, y: 357.84), CGPoint(x:    4.49, y: 325.25), CGPoint(x:    4.64, y: 289.02),
        CGPoint(x:    4.76, y: 249.30), CGPoint(x:    0.00, y: 220.00),
    ]

    /// The same outline, fully developed.
    static let developed: [CGPoint] = [
        CGPoint(x:    0.00, y:   0.00), CGPoint(x:    8.68, y:   1.65), CGPoint(x:   16.36, y:   7.03),
        CGPoint(x:   19.16, y:  13.38), CGPoint(x:   20.45, y:  25.23), CGPoint(x:   18.89, y:  37.00),
        CGPoint(x:   14.78, y:  47.02), CGPoint(x:   14.76, y:  58.98), CGPoint(x:   18.95, y:  64.37),
        CGPoint(x:   26.88, y:  67.21), CGPoint(x:   36.68, y:  71.37), CGPoint(x:   45.97, y:  73.75),
        CGPoint(x:   54.88, y:  78.69), CGPoint(x:   62.18, y:  87.81), CGPoint(x:   68.28, y: 100.49),
        CGPoint(x:   72.22, y: 116.21), CGPoint(x:   71.19, y: 129.21), CGPoint(x:   72.38, y: 145.61),
        CGPoint(x:   74.19, y: 155.37), CGPoint(x:   74.16, y: 173.86), CGPoint(x:   73.55, y: 192.90),
        CGPoint(x:   74.99, y: 201.83), CGPoint(x:   80.79, y: 210.69), CGPoint(x:   82.41, y: 220.03),
        CGPoint(x:   81.10, y: 226.17), CGPoint(x:   78.96, y: 226.17), CGPoint(x:   76.00, y: 226.17),
        CGPoint(x:   73.67, y: 226.17), CGPoint(x:   71.43, y: 230.07), CGPoint(x:   69.20, y: 237.90),
        CGPoint(x:   64.90, y: 240.61), CGPoint(x:   62.06, y: 239.83), CGPoint(x:   58.71, y: 236.55),
        CGPoint(x:   56.99, y: 232.09), CGPoint(x:   55.51, y: 225.52), CGPoint(x:   54.51, y: 220.22),
        CGPoint(x:   53.35, y: 215.06), CGPoint(x:   53.75, y: 209.45), CGPoint(x:   55.75, y: 203.07),
        CGPoint(x:   56.59, y: 197.93), CGPoint(x:   55.31, y: 192.20), CGPoint(x:   53.37, y: 186.62),
        CGPoint(x:   50.96, y: 180.46), CGPoint(x:   49.03, y: 175.26), CGPoint(x:   46.96, y: 168.18),
        CGPoint(x:   45.85, y: 159.17), CGPoint(x:   46.97, y: 148.58), CGPoint(x:   46.43, y: 145.40),
        CGPoint(x:   42.63, y: 144.53), CGPoint(x:   42.60, y: 146.09), CGPoint(x:   44.63, y: 152.49),
        CGPoint(x:   44.22, y: 165.31), CGPoint(x:   40.75, y: 176.16), CGPoint(x:   38.75, y: 183.11),
        CGPoint(x:   36.23, y: 191.45), CGPoint(x:   38.20, y: 205.17), CGPoint(x:   42.56, y: 218.69),
        CGPoint(x:   42.62, y: 227.77), CGPoint(x:   44.05, y: 238.04), CGPoint(x:   43.78, y: 248.18),
        CGPoint(x:   42.58, y: 257.84), CGPoint(x:   40.14, y: 268.39), CGPoint(x:   37.06, y: 276.36),
        CGPoint(x:   34.89, y: 284.09), CGPoint(x:   31.83, y: 293.79), CGPoint(x:   29.84, y: 305.90),
        CGPoint(x:   32.69, y: 326.02), CGPoint(x:   32.01, y: 338.47), CGPoint(x:   28.88, y: 346.70),
        CGPoint(x:   25.49, y: 354.63), CGPoint(x:   23.14, y: 361.36), CGPoint(x:   21.25, y: 368.69),
        CGPoint(x:   20.92, y: 375.69), CGPoint(x:   21.14, y: 381.40), CGPoint(x:   25.09, y: 388.03),
        CGPoint(x:   28.79, y: 393.09), CGPoint(x:   29.06, y: 396.34), CGPoint(x:   27.52, y: 398.73),
        CGPoint(x:   22.95, y: 400.00), CGPoint(x:    8.21, y: 399.22), CGPoint(x:   10.55, y: 395.35),
        CGPoint(x:   19.54, y: 389.58), CGPoint(x:   16.77, y: 381.45), CGPoint(x:    6.15, y: 381.45),
        CGPoint(x:    5.97, y: 357.84), CGPoint(x:    4.49, y: 325.25), CGPoint(x:    4.64, y: 289.02),
        CGPoint(x:    4.76, y: 249.30), CGPoint(x:    0.00, y: 220.00),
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
        .back,
        .back,
        .back,
        .core,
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
    static let deltIndex = 15
    static let armOuter = 15...29          // delt down to the wrist
    static let armInner = 30...48         // fingertip back up to the armpit
    static let armpitIndex = 48
    static let torso = 48...78            // armpit down to the toe
    static let innerLeg = 78...88         // toe back up to the crotch

    /// True cusps — everywhere else the outline is smooth. The armpit is one:
    /// the path reverses there, from climbing the inner arm to descending the
    /// torso, and a smooth tangent across that bulges the arm into the ribs.
    static let corners: Set<Int> = [30, 48, 78, 88]

    static func half(for physique: Physique) -> [CGPoint] {
        zip(zip(chassis, developed), axis).map { pair, axis in
            let (a, b) = pair
            let t = CGFloat(physique[axis])
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
    }
}
