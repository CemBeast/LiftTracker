//
//  Physique.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/6/26.
//

import SwiftUI

/// How developed each region of the figure is, 0…1.
///
/// This is the *drawing's* input, deliberately separate from `MuscleGroup`:
/// there are 14 muscle groups but only six things the silhouette can actually
/// express, and folding one into the other is a decision about training, not
/// about geometry. Nothing computes a `Physique` from history yet — that's the
/// scoring pass. Until then the figure is driven by hand.
///
/// 0 means untrained: soft, smooth, no interior line-work. 1 means the region
/// has as much size and definition as the drawing can show.
struct Physique: Equatable {

    var shoulders = 0.0
    var chest     = 0.0
    var arms      = 0.0
    var back      = 0.0
    var core      = 0.0
    var legs      = 0.0

    /// Every region at the same level — how the figure is driven before real
    /// per-muscle scoring exists.
    init(uniform level: Double) {
        shoulders = level; chest = level; arms = level
        back = level; core = level; legs = level
    }

    init() {}

    /// What the tier stamp reads from.
    var overall: Double {
        Self.axes.reduce(0) { $0 + self[keyPath: $1] } / Double(Self.axes.count)
    }

    /// Hardware-revision tiers — `MK I` through `MK VI`.
    var mark: String {
        let numerals = ["I", "II", "III", "IV", "V", "VI"]
        let step = min(numerals.count - 1, Int(overall * Double(numerals.count)))
        return "MK \(numerals[step])"
    }

    fileprivate static let axes: [WritableKeyPath<Physique, Double>] =
        [\.shoulders, \.chest, \.arms, \.back, \.core, \.legs]
}

/// Names one field of `Physique`, so the traced outline can say which muscle
/// group moves each of its points.
enum PhysiqueAxis {
    case shoulders, chest, arms, back, core, legs
}

extension Physique {
    subscript(axis: PhysiqueAxis) -> Double {
        switch axis {
        case .shoulders: shoulders
        case .chest:     chest
        case .arms:      arms
        case .back:      back
        case .core:      core
        case .legs:      legs
        }
    }
}

// MARK: - Animation

/// Makes the whole physique interpolable, so a `Shape` can list it as its
/// `animatableData` and every landmark morphs together in one pass rather than
/// each region being animated separately and drifting out of step.
extension Physique: VectorArithmetic {

    static let zero = Physique()

    static func + (lhs: Physique, rhs: Physique) -> Physique { combine(lhs, rhs, +) }
    static func - (lhs: Physique, rhs: Physique) -> Physique { combine(lhs, rhs, -) }

    mutating func scale(by rhs: Double) {
        for axis in Self.axes { self[keyPath: axis] *= rhs }
    }

    var magnitudeSquared: Double {
        Self.axes.reduce(0) { $0 + self[keyPath: $1] * self[keyPath: $1] }
    }

    private static func combine(_ lhs: Physique, _ rhs: Physique,
                                _ op: (Double, Double) -> Double) -> Physique {
        var out = lhs
        for axis in axes { out[keyPath: axis] = op(lhs[keyPath: axis], rhs[keyPath: axis]) }
        return out
    }
}
