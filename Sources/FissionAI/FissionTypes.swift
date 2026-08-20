/// Core types for the FissionAI constraint layout engine.
/// Pure Swift — cross-platform (Linux, WASM, Apple). No Apple frameworks.

import Foundation
import ValoricIR

// ── Layout Variable ─────────────────────────────────────────────────

public struct LayoutVariable: Hashable, Sendable {
    public let nodeId: NodeId
    public let property: Property

    public enum Property: String, Sendable { case x, y, width, height }

    public init(_ nodeId: NodeId, _ property: Property) {
        self.nodeId = nodeId
        self.property = property
    }
}

// ── Strength ─────────────────────────────────────────────────────────

public struct Strength: Comparable, Sendable {
    public let value: Double

    public init(_ value: Double) { self.value = value }

    public static let required = Strength(1000)
    public static let strong = Strength(750)
    public static let medium = Strength(500)
    public static let weak = Strength(250)

    public static func < (lhs: Strength, rhs: Strength) -> Bool { lhs.value < rhs.value }
}

// ── Constraint ───────────────────────────────────────────────────────
/// Represents: sum(coeff_i * var_i) (relation) constant

public struct LayoutConstraint: Sendable {
    public let terms: [LayoutVariable: Double]
    public let relation: Relation
    public let constant: Double
    public let strength: Strength

    public enum Relation: Sendable { case le, ge, eq }

    public init(
        _ terms: [LayoutVariable: Double],
        _ relation: Relation,
        constant: Double = 0,
        strength: Strength = .strong
    ) {
        self.terms = terms
        self.relation = relation
        self.constant = constant
        self.strength = strength
    }

    public init(
        _ variable: LayoutVariable,
        _ relation: Relation,
        _ rhs: LayoutVariable,
        constant: Double = 0,
        strength: Strength = .strong
    ) {
        self.terms = [variable: 1, rhs: -1]
        self.relation = relation
        self.constant = constant
        self.strength = strength
    }
}

// ── Linear Expression ────────────────────────────────────────────────

public struct LinearExpression: Sendable {
    public var terms: [LayoutVariable: Double]
    public var constant: Double

    public init(terms: [LayoutVariable: Double] = [:], constant: Double = 0) {
        self.terms = terms
        self.constant = constant
    }

    public static func + (lhs: LinearExpression, rhs: LayoutVariable) -> LinearExpression {
        var r = lhs
        r.terms[rhs, default: 0] += 1
        return r
    }

    public static func - (lhs: LinearExpression, rhs: LayoutVariable) -> LinearExpression {
        var r = lhs
        r.terms[rhs, default: 0] -= 1
        return r
    }

    public static func + (lhs: LinearExpression, rhs: LinearExpression) -> LinearExpression {
        var terms = lhs.terms
        for (v, c) in rhs.terms { terms[v, default: 0] += c }
        return LinearExpression(terms: terms, constant: lhs.constant + rhs.constant)
    }

    public static func + (lhs: LinearExpression, rhs: Double) -> LinearExpression {
        LinearExpression(terms: lhs.terms, constant: lhs.constant + rhs)
    }

    public static func - (lhs: LinearExpression, rhs: Double) -> LinearExpression {
        LinearExpression(terms: lhs.terms, constant: lhs.constant - rhs)
    }

    public static func * (lhs: LinearExpression, rhs: Double) -> LinearExpression {
        LinearExpression(terms: lhs.terms.mapValues { $0 * rhs }, constant: lhs.constant * rhs)
    }

    public static func / (lhs: LinearExpression, rhs: Double) -> LinearExpression { lhs * (1.0 / rhs) }

    // expr == expr → sum(lhs.terms - rhs.terms) == rhs.constant - lhs.constant
    public static func == (lhs: LinearExpression, rhs: LinearExpression) -> LayoutConstraint {
        var terms = lhs.terms
        for (v, c) in rhs.terms { terms[v, default: 0] -= c }
        return LayoutConstraint(terms, .eq, constant: rhs.constant - lhs.constant)
    }

    // expr == var → expr - var == 0
    public static func == (lhs: LinearExpression, rhs: LayoutVariable) -> LayoutConstraint {
        var terms = lhs.terms
        terms[rhs, default: 0] -= 1
        return LayoutConstraint(terms, .eq, constant: -lhs.constant)
    }

    public static func >= (lhs: LinearExpression, rhs: LinearExpression) -> LayoutConstraint {
        var terms = lhs.terms
        for (v, c) in rhs.terms { terms[v, default: 0] -= c }
        return LayoutConstraint(terms, .ge, constant: rhs.constant - lhs.constant)
    }

    public static func <= (lhs: LinearExpression, rhs: LinearExpression) -> LayoutConstraint {
        var terms = lhs.terms
        for (v, c) in rhs.terms { terms[v, default: 0] -= c }
        return LayoutConstraint(terms, .le, constant: rhs.constant - lhs.constant)
    }

    // expr == value → sum(terms) == value - lhs.constant
    public static func == (lhs: LinearExpression, rhs: Double) -> LayoutConstraint {
        LayoutConstraint(lhs.terms, .eq, constant: rhs - lhs.constant)
    }

    public static func >= (lhs: LinearExpression, rhs: Double) -> LayoutConstraint {
        LayoutConstraint(lhs.terms, .ge, constant: rhs - lhs.constant)
    }

    public static func <= (lhs: LinearExpression, rhs: Double) -> LayoutConstraint {
        LayoutConstraint(lhs.terms, .le, constant: rhs - lhs.constant)
    }
}

extension LayoutVariable {
    public static func + (lhs: LayoutVariable, rhs: Double) -> LinearExpression {
        LinearExpression(terms: [lhs: 1], constant: rhs)
    }

    public static func - (lhs: LayoutVariable, rhs: Double) -> LinearExpression {
        LinearExpression(terms: [lhs: 1], constant: -rhs)
    }

    public static func * (lhs: LayoutVariable, rhs: Double) -> LinearExpression {
        LinearExpression(terms: [lhs: rhs], constant: 0)
    }

    public static func == (lhs: LayoutVariable, rhs: LayoutVariable) -> LayoutConstraint {
        LayoutConstraint([lhs: 1, rhs: -1], .eq)
    }

    // x == value → 1*x == value
    public static func == (lhs: LayoutVariable, rhs: Double) -> LayoutConstraint {
        LayoutConstraint([lhs: 1], .eq, constant: rhs)
    }

    public static func >= (lhs: LayoutVariable, rhs: Double) -> LayoutConstraint {
        LayoutConstraint([lhs: 1], .ge, constant: rhs)
    }

    public static func <= (lhs: LayoutVariable, rhs: Double) -> LayoutConstraint {
        LayoutConstraint([lhs: 1], .le, constant: rhs)
    }

    // x == expr → x - expr == 0 → 1*x + sum(-coeff_i*var_i) == expr.constant
    public static func == (lhs: LayoutVariable, rhs: LinearExpression) -> LayoutConstraint {
        var terms = rhs.terms.mapValues { -$0 }
        terms[lhs, default: 0] += 1
        return LayoutConstraint(terms, .eq, constant: rhs.constant)
    }

    public static func >= (lhs: LayoutVariable, rhs: LinearExpression) -> LayoutConstraint {
        var terms = rhs.terms.mapValues { -$0 }
        terms[lhs, default: 0] += 1
        return LayoutConstraint(terms, .ge, constant: rhs.constant)
    }

    public static func <= (lhs: LayoutVariable, rhs: LinearExpression) -> LayoutConstraint {
        var terms = rhs.terms.mapValues { -$0 }
        terms[lhs, default: 0] += 1
        return LayoutConstraint(terms, .le, constant: rhs.constant)
    }

    public var expr: LinearExpression { LinearExpression(terms: [self: 1]) }
}
