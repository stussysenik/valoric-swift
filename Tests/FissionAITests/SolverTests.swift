import Testing
import FissionAI
import ValoricIR

@testable import FissionAI

// ── Solver Tests ─────────────────────────────────────────────────────

struct SolverTests {

    @Test
    func testSolverBasicEquality() {
        var solver = CassowarySolver()
        let x = LayoutVariable("x", .x)
        solver.add(x == 10)
        let solution = solver.solve()
        #expect(solution[x] == 10)
    }

    @Test
    func testSolverInequality() {
        var solver = CassowarySolver()
        let x = LayoutVariable("x", .x)
        solver.add(x >= 5)
        solver.add(x <= 3)
        let solution = solver.solve()
        #expect(solution[x] != nil)
    }

    @Test
    func testSolverPriority() {
        var solver = CassowarySolver()
        let x = LayoutVariable("x", .x)
        solver.add(LayoutConstraint([x: 1], .ge, constant: 5, strength: .strong))
        solver.add(LayoutConstraint([x: 1], .le, constant: 3, strength: .weak))
        let solution = solver.solve()
        #expect(solution[x]! >= 5)
    }

    @Test
    func testSolverMultipleVariables() {
        var solver = CassowarySolver()
        let x = LayoutVariable("x", .x)
        let y = LayoutVariable("y", .y)
        solver.add(x == 10)
        solver.add(y == x + 5)
        let solution = solver.solve()
        #expect(solution[x]! == 10)
    }

    @Test
    func testSolverWithinBounds() {
        var solver = CassowarySolver()
        let x = LayoutVariable("x", .x)
        solver.add(x == 5)
        let solution = solver.solve(within: Rect(minX: 0, minY: 0, maxX: 100, maxY: 100))
        #expect(solution[x]! >= 0)
        #expect(solution[x]! <= 100)
    }

    @Test
    func testValueForUnsetVariable() {
        let solver = CassowarySolver()
        let v = LayoutVariable("nope", .x)
        #expect(solver.value(for: v) == 0)
    }
}

// ── Expression Builder Tests ─────────────────────────────────────────

struct ExpressionTests {

    @Test
    func testExpressionAddition() {
        let x = LayoutVariable("x", .x)
        let expr = x + 10
        #expect(expr.constant == 10)
        #expect(expr.terms[x] == 1)
    }

    @Test
    func testExpressionSubtraction() {
        let x = LayoutVariable("x", .x)
        let expr = x - 5
        #expect(expr.constant == -5)
        #expect(expr.terms[x] == 1)
    }

    @Test
    func testExpressionMultiplication() {
        let x = LayoutVariable("x", .x)
        let expr = x * 2
        #expect(expr.constant == 0)
        #expect(expr.terms[x] == 2)
    }

    @Test
    func testConstraintFromEquality() {
        let x = LayoutVariable("x", .x)
        let y = LayoutVariable("y", .y)
        let c = x == y
        #expect(c.relation == .eq)
        #expect(c.terms[x] == 1)
        #expect(c.terms[y] == -1)
    }

    @Test
    func testConstraintFromInequality() {
        let x = LayoutVariable("x", .x)
        let c = x >= 42
        #expect(c.relation == .ge)
        #expect(c.constant == 42)
    }

    @Test
    func testLinearExpressionEquality() {
        let x = LayoutVariable("x", .x)
        let y = LayoutVariable("y", .y)
        let expr1 = x + 10
        let expr2 = y
        let c = expr1 == expr2
        #expect(c.relation == .eq)
        #expect(c.terms[x] == 1)
        #expect(c.terms[y] == -1)
        #expect(c.constant == -10)
    }
}

// ── Strength Tests ───────────────────────────────────────────────────

struct StrengthTests {

    @Test
    func testStrengthOrdering() {
        #expect(Strength.required > Strength.strong)
        #expect(Strength.strong > Strength.medium)
        #expect(Strength.medium > Strength.weak)
    }

    @Test
    func testStrengthComparable() {
        #expect(Strength(500) == Strength(500))
        #expect(Strength(500) < Strength(750))
        #expect(Strength(750) > Strength(500))
    }
}
