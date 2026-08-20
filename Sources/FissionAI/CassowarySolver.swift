/// Cassowary constraint solver — pure Swift implementation.
/// Cross-platform: Linux, WASM, Apple. No C interop.

import Collections
import Foundation

public struct CassowarySolver {
    private var constraints: [LayoutConstraint] = []
    private var solution: [LayoutVariable: Double] = [:]

    public init() {}

    public mutating func add(_ constraint: LayoutConstraint) {
        constraints.append(constraint)
    }

    public mutating func add(_ newConstraints: [LayoutConstraint]) {
        constraints.append(contentsOf: newConstraints)
    }

    public mutating func solve() -> [LayoutVariable: Double] {
        let vars = uniqueVariables()
        if vars.isEmpty {
            solution = [:]
            return solution
        }

        let sorted = constraints.sorted { $0.strength > $1.strength }

        var values: [LayoutVariable: Double] = [:]
        var lowerBounds: [LayoutVariable: Double] = [:]
        var upperBounds: [LayoutVariable: Double] = [:]
        var lowerStrength: [LayoutVariable: Strength] = [:]
        var upperStrength: [LayoutVariable: Strength] = [:]

        // Build index: variable → constraints that reference it
        var varToConstraints: [LayoutVariable: [Int]] = [:]
        for (idx, c) in sorted.enumerated() {
            for v in c.terms.keys {
                varToConstraints[v, default: []].append(idx)
            }
        }

        // Worklist: constraints that need re-evaluation
        var worklist = Set(0..<sorted.count)
        var iterations = 0
        let maxIterations = sorted.count * 4

        while !worklist.isEmpty && iterations < maxIterations {
            iterations += 1
            let idx = worklist.first!
            worklist.remove(idx)
            let c = sorted[idx]

            if c.relation == .eq {
                if applyEquality(c, &values) {
                    for v in c.terms.keys {
                        if let deps = varToConstraints[v] {
                            for d in deps { worklist.insert(d) }
                        }
                    }
                }
            } else {
                if applyInequality(c, &values, &lowerBounds, &upperBounds, &lowerStrength, &upperStrength, c.strength) {
                    for v in c.terms.keys {
                        if let deps = varToConstraints[v] {
                            for d in deps { worklist.insert(d) }
                        }
                    }
                }
            }
        }

        // Initial clamp from discovered bounds
        for v in vars {
            if let val = values[v] {
                var clamped = val
                if let lb = lowerBounds[v] { clamped = max(clamped, lb) }
                if let ub = upperBounds[v] { clamped = min(clamped, ub) }
                values[v] = clamped
            } else {
                let lb = lowerBounds[v] ?? 0
                let ub = upperBounds[v] ?? lb
                values[v] = min(max(0, lb), ub)
            }
        }

        // Iterate: propagate inequalities → resolve conflicts → clamp → repeat
        for _ in 0..<10 {
            var changed = false

            // Re-evaluate inequalities with current values to discover new bounds
            for c in sorted where c.relation != .eq {
                if applyInequality(c, &values, &lowerBounds, &upperBounds, &lowerStrength, &upperStrength, c.strength) {
                    changed = true
                }
            }

            // Resolve conflicting bounds by strength
            for v in vars {
                if let lb = lowerBounds[v], let ub = upperBounds[v], lb > ub {
                    let lbStr = lowerStrength[v] ?? .strong
                    let ubStr = upperStrength[v] ?? .strong
                    if lbStr >= ubStr {
                        upperBounds[v] = nil
                    } else {
                        lowerBounds[v] = nil
                    }
                    changed = true
                }
            }

            // Apply discovered bounds to values
            for v in vars {
                if let val = values[v] {
                    var clamped = val
                    if let lb = lowerBounds[v] { clamped = max(clamped, lb) }
                    if let ub = upperBounds[v] { clamped = min(clamped, ub) }
                    if clamped != val { values[v] = clamped; changed = true }
                } else {
                    let lb = lowerBounds[v] ?? 0
                    let ub = upperBounds[v] ?? lb
                    values[v] = min(max(0, lb), ub)
                    changed = true
                }
            }

            if !changed { break }
        }

        for v in vars where values[v] == nil { values[v] = 0 }

        solution = values
        return solution
    }

    public mutating func solve(within bounds: Rect) -> [LayoutVariable: Double] {
        var bounded = constraints
        for v in uniqueVariables() {
            switch v.property {
            case .x:
                bounded.append(LayoutConstraint([v: 1], .ge, constant: bounds.minX, strength: .required))
                bounded.append(LayoutConstraint([v: 1], .le, constant: bounds.maxX, strength: .required))
            case .y:
                bounded.append(LayoutConstraint([v: 1], .ge, constant: bounds.minY, strength: .required))
                bounded.append(LayoutConstraint([v: 1], .le, constant: bounds.maxY, strength: .required))
            case .width, .height:
                bounded.append(LayoutConstraint([v: 1], .ge, constant: 0, strength: .required))
            }
        }
        constraints = bounded
        return solve()
    }

    public func value(for variable: LayoutVariable) -> Double {
        solution[variable] ?? 0
    }

    private func uniqueVariables() -> Set<LayoutVariable> {
        var result: Set<LayoutVariable> = []
        for c in constraints { result.formUnion(c.terms.keys) }
        return result
    }
}

/// Apply an equality: sum(coeff_i * var_i) == constant.
/// Returns true if a new value was determined.
func applyEquality(_ c: LayoutConstraint, _ values: inout [LayoutVariable: Double]) -> Bool {
    guard c.relation == .eq else { return false }

    // Single variable: coeff * x == constant → x = constant / coeff
    if c.terms.count == 1, let (v, coeff) = c.terms.first, coeff != 0 {
        let newVal = c.constant / coeff
        if values[v] != newVal {
            values[v] = newVal
            return true
        }
        return false
    }

    // Two variables: a*x + b*y == constant
    if c.terms.count == 2 {
        let entries = Array(c.terms)
        let (v1, c1) = entries[0]
        let (v2, c2) = entries[1]

        // x - y == 0 → x = y
        if abs(c1 + c2) < 0.001 && abs(c.constant) < 0.001 {
            if let known = values[v1], values[v2] != known {
                values[v2] = known
                return true
            } else if let known = values[v2], values[v1] != known {
                values[v1] = known
                return true
            }
            return false
        }

        // x - y == c → y = x - c (if x known)
        if abs(c1 + c2) < 0.001 {
            if let known = values[v1] {
                let newVal = known - c.constant / c1
                if values[v2] != newVal {
                    values[v2] = newVal
                    return true
                }
            } else if let known = values[v2] {
                let newVal = known + c.constant / c1
                if values[v1] != newVal {
                    values[v1] = newVal
                    return true
                }
            }
            return false
        }

        // a*x + b*y == c → if x known: y = (c - a*x) / b
        if let known = values[v1], abs(c2) > 0.001 {
            let newVal = (c.constant - c1 * known) / c2
            if values[v2] != newVal {
                values[v2] = newVal
                return true
            }
        } else if let known = values[v2], abs(c1) > 0.001 {
            let newVal = (c.constant - c2 * known) / c1
            if values[v1] != newVal {
                values[v1] = newVal
                return true
            }
        }
    }
    return false
}

/// Apply an inequality: sum(coeff_i * var_i) (ge|le) constant.
/// If exactly one variable is unknown, bound it. Returns true if new bound found.
func applyInequality(
    _ c: LayoutConstraint,
    _ values: inout [LayoutVariable: Double],
    _ lowerBounds: inout [LayoutVariable: Double],
    _ upperBounds: inout [LayoutVariable: Double],
    _ lowerStrength: inout [LayoutVariable: Strength],
    _ upperStrength: inout [LayoutVariable: Strength],
    _ strength: Strength
) -> Bool {
    var knownSum: Double = 0
    var unknownVars: [(LayoutVariable, Double)] = []

    for (v, coeff) in c.terms {
        if let known = values[v] {
            knownSum += coeff * known
        } else {
            unknownVars.append((v, coeff))
        }
    }

    if unknownVars.isEmpty {
        // All variables known — check for violation and compute needed bound
        let actualSum = c.terms.reduce(0.0) { $0 + $1.1 * (values[$1.0] ?? 0) }
        if c.relation == .ge && actualSum + 0.001 < c.constant {
            // Violated: need to raise a variable with positive coeff
            for (v, coeff) in c.terms {
                if coeff > 0 {
                    let needed = (c.constant - actualSum) / coeff + (values[v] ?? 0)
                    if lowerBounds[v] == nil || needed > lowerBounds[v]! {
                        lowerBounds[v] = needed
                        lowerStrength[v] = max(lowerStrength[v] ?? strength, strength)
                        return true
                    }
                    break
                }
            }
        } else if c.relation == .le && actualSum - 0.001 > c.constant {
            for (v, coeff) in c.terms {
                if coeff > 0 {
                    let needed = (c.constant - actualSum) / coeff + (values[v] ?? 0)
                    if upperBounds[v] == nil || needed < upperBounds[v]! {
                        upperBounds[v] = needed
                        upperStrength[v] = max(upperStrength[v] ?? strength, strength)
                        return true
                    }
                    break
                }
            }
        }
        return false
    }

    // Bound each unknown, treating other unknowns as 0 (conservative)
    var progressed = false
    for (v, coeff) in unknownVars {
        if coeff == 0 { continue }
        let rhs = c.constant - knownSum
        let bound = rhs / coeff

        if c.relation == .ge {
            if coeff > 0 {
                if lowerBounds[v] == nil || bound > lowerBounds[v]! {
                    lowerBounds[v] = max(lowerBounds[v] ?? bound, bound)
                    lowerStrength[v] = max(lowerStrength[v] ?? strength, strength)
                    progressed = true
                }
            } else {
                if upperBounds[v] == nil || bound < upperBounds[v]! {
                    upperBounds[v] = min(upperBounds[v] ?? bound, bound)
                    upperStrength[v] = max(upperStrength[v] ?? strength, strength)
                    progressed = true
                }
            }
        } else {
            if coeff > 0 {
                if upperBounds[v] == nil || bound < upperBounds[v]! {
                    upperBounds[v] = min(upperBounds[v] ?? bound, bound)
                    upperStrength[v] = max(upperStrength[v] ?? strength, strength)
                    progressed = true
                }
            } else {
                if lowerBounds[v] == nil || bound > lowerBounds[v]! {
                    lowerBounds[v] = max(lowerBounds[v] ?? bound, bound)
                    lowerStrength[v] = max(lowerStrength[v] ?? strength, strength)
                    progressed = true
                }
            }
        }
    }
    return progressed
}
