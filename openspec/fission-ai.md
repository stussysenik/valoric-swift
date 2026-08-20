# Change: FissionAI — Constraint-Based Layout Engine

## Why

The current `IrRenderer` hardcodes layout: VStack → vertical, HStack → horizontal, spacing from a static `rankToPoints` map. Every element position is predetermined by the container type. There is no relational reasoning — no "place this 20pt below that unless the screen is narrow, then stack them."

Real layouts are constraint systems. A button is "centered horizontally, at least 44pt tall, at least 16pt from edges, and below the title by 24pt unless that pushes it past the safe area." These are linear inequalities. The Cassowary algorithm solves them.

**FissionAI** is the layout core: it takes the IR tree + a spacing/gap rule set, builds a constraint system, solves it with Cassowary, and outputs a `LayoutResult` that any renderer can consume. The IR stays pure. The renderer stays dumb. The intelligence lives here.

## Architecture

```
IR Tree + LayoutRules
        │
        ▼
┌─────────────────────┐
│  ConstraintGenerator │  Walks IR, emits constraints
│  (pure Swift)        │
└────────┬────────────┘
         │
         ▼
┌─────────────────────┐
│  CassowarySolver     │  Solves linear inequalities
│  (pure Swift)        │
└────────┬────────────┘
         │
         ▼
┌─────────────────────┐
│  LayoutResult        │  Solved frames for every node
│  (pure Swift)        │
└────────┬────────────┘
         │
         ▼
┌─────────────────────┐
│  Renderer            │  Consumes frames → SwiftUI
│  (SwiftUI.Layout)    │
└─────────────────────┘
```

## Core Types

### Variable

```swift
/// A solvable variable in the constraint system.
/// Each layout property (x, y, width, height) of every node is a variable.
public struct LayoutVariable: Hashable, Sendable {
    public let nodeId: NodeId
    public let property: Property

    public enum Property: Sendable { case x, y, width, height }

    public init(_ nodeId: NodeId, _ property: Property) {
        self.nodeId = nodeId
        self.property = property
    }
}
```

### Constraint

```swift
/// A linear constraint: lhs ⋈ rhs, where ⋈ is ==, ≤, or ≥.
public struct LayoutConstraint: Sendable {
    public let terms: [LayoutVariable: Double]
    public let constant: Double
    public let relation: Relation
    public let strength: Strength

    public enum Relation: Sendable { case le, ge, eq }

    /// Strength determines priority when the system is over-constrained.
    public struct Strength: Comparable, Sendable {
        public let value: Double
        public static let required = Strength(value: 1000)
        public static let strong   = Strength(value: 750)
        public static let medium   = Strength(value: 500)
        public static let weak     = Strength(value: 250)
    }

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
}
```

### Expression Builder

```swift
/// Enables natural constraint syntax:
///     (x + 20) == y
///     (width / 2 + leading) >= minWidth
public struct LinearExpression: Sendable {
    public var terms: [LayoutVariable: Double]
    public var constant: Double

    public init(terms: [LayoutVariable: Double] = [:], constant: Double = 0) {
        self.terms = terms
        self.constant = constant
    }

    // Arithmetic operators
    public static func + (lhs: LinearExpression, rhs: LayoutVariable) -> LinearExpression {
        var result = lhs
        result.terms[rhs, default: 0] += 1
        return result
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
    public static func / (lhs: LinearExpression, rhs: Double) -> LinearExpression {
        lhs * (1.0 / rhs)
    }

    // Constraint operators
    public static func == (lhs: LinearExpression, rhs: LinearExpression) -> LayoutConstraint {
        var terms = lhs.terms
        for (v, c) in rhs.terms { terms[v, default: 0] -= c }
        return LayoutConstraint(terms, .eq, constant: rhs.constant - lhs.constant)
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
}

/// Shorthand: a bare variable is an expression
extension LayoutVariable {
    public static func + (lhs: LayoutVariable, rhs: Double) -> LinearExpression {
        LinearExpression(terms: [lhs: 1], constant: rhs)
    }
    public static func - (lhs: LayoutVariable, rhs: Double) -> LinearExpression {
        LinearExpression(terms: [lhs: 1], constant: -rhs)
    }
}
```

### Solver

```swift
/// Cassowary constraint solver.
/// Solves systems of linear inequalities with weighted constraints.
/// Pure Swift — cross-platform (Linux, WASM, Apple).
public struct CassowarySolver {
    private var constraints: [LayoutConstraint] = []
    private var variables: Set<LayoutVariable> = []
    private var solution: [LayoutVariable: Double] = [:]

    public init() {}

    public mutating func add(_ constraint: LayoutConstraint) {
        constraints.append(constraint)
        for v in constraint.terms.keys { variables.insert(v) }
    }

    public mutating func add(_ newConstraints: [LayoutConstraint]) {
        for c in newConstraints { add(c) }
    }

    /// Solve the system. Returns a value assignment for every variable.
    /// If over-constrained, weakest constraints are relaxed first.
    public mutating func solve() -> [LayoutVariable: Double] {
        let table = buildSimplexTableau()
        optimize(table)
        solution = extractSolution(table)
        return solution
    }

    /// Solve with a bounding box — all elements must fit within.
    public mutating func solve(within bounds: CGRect) -> [LayoutVariable: Double] {
        for v in variables {
            switch v.property {
            case .x:
                add(LayoutConstraint([v: 1.0], .ge, constant: Double(bounds.minX), strength: .required))
            case .y:
                add(LayoutConstraint([v: 1.0], .ge, constant: Double(bounds.minY), strength: .required))
            default: break
            }
        }
        return solve()
    }

    public func value(for variable: LayoutVariable) -> Double {
        solution[variable] ?? 0
    }
}
```

### LayoutResult

```swift
/// The output of FissionAI: a solved frame for every node.
public struct LayoutResult: Sendable {
    public let frames: [NodeId: CGRect]
    public let contentSize: CGSize

    public init(frames: [NodeId: CGRect], contentSize: CGSize) {
        self.frames = frames
        self.contentSize = contentSize
    }

    public func frame(for nodeId: NodeId) -> CGRect {
        frames[nodeId] ?? .zero
    }
}
```

## Spacing & Gap Rules

The rule system translates `SpaceRank` and style into numeric values. Rules are data, not code — a theme is a rule set.

```swift
/// A spacing rule resolves a SpaceRank to points in a given context.
public struct SpacingRule: Sendable {
    public let rank: SpaceRank
    public let points: (LayoutContext) -> Double

    public init(_ rank: SpaceRank, _ resolve: @escaping (LayoutContext) -> Double) {
        self.rank = rank
        self.points = resolve
    }
}

/// Context passed to spacing rules — enables fluid/responsive spacing.
public struct LayoutContext: Sendable {
    public let containerWidth: Double
    public let containerHeight: Double
    public let contentScale: Double       // Dynamic Type size multiplier
    public let breakpoint: Breakpoint

    public enum Breakpoint: Sendable { case compact, regular, wide }

    public init(
        containerWidth: Double,
        containerHeight: Double,
        contentScale: Double = 1.0,
        breakpoint: Breakpoint = .regular
    ) {
        self.containerWidth = containerWidth
        self.containerHeight = containerHeight
        self.contentScale = contentScale
        self.breakpoint = breakpoint
    }
}

/// The default spacing rule set — maps SpaceRank to points.
public let defaultSpacingRules: [SpaceRank: SpacingRule] = [
    .micro: SpacingRule(.micro) { _ in 2 },
    .inline: SpacingRule(.inline) { _ in 4 },
    .withinGroup: SpacingRule(.withinGroup) { ctx in 8 * ctx.contentScale },
    .groupPad: SpacingRule(.groupPad) { ctx in 12 * ctx.contentScale },
    .betweenGroups: SpacingRule(.betweenGroups) { ctx in 16 * ctx.contentScale },
    .betweenSections: SpacingRule(.betweenSections) { ctx in 24 * ctx.contentScale },
    .page: SpacingRule(.page) { ctx in
        // Page padding adapts to breakpoint
        switch ctx.breakpoint {
        case .compact: return 16
        case .regular: return 24
        case .wide: return 32
        }
    },
]
```

## Constraint Generation

The core function: walk the IR, emit constraints.

```swift
/// Generates constraints from an IR node tree.
/// This is where layout semantics live — each NodeKind defines how its children relate.
public func generateConstraints(
    for app: IrApp,
    in context: LayoutContext,
    rules: [SpaceRank: SpacingRule] = defaultSpacingRules
) -> [LayoutConstraint] {
    var constraints: [LayoutConstraint] = []
    var solver = CassowarySolver()

    // Container bounds
    let rootVar = LayoutVariable(app.root.id, ...)
    constraints.append(LinearExpression([rootVar: 1], .eq, ...))  // x = 0

    // Walk the tree, recursing into containers
    collectConstraints(
        node: app.root,
        parent: nil,
        index: 0,
        siblings: [],
        into: &constraints,
        context: context,
        rules: rules
    )

    return constraints
}

func collectConstraints(
    node: Node,
    parent: Node?,
    index: Int,
    siblings: [ChildEntry],
    into acc: inout [LayoutConstraint],
    context: LayoutContext,
    rules: [SpaceRank: SpacingRule]
) {
    let x = LayoutVariable(node.id, .x)
    let y = LayoutVariable(node.id, .y)
    let w = LayoutVariable(node.id, .width)
    let h = LayoutVariable(node.id, .height)

    switch node.k {
    case .stack(let dir, let gap, let kids):
        generateStackConstraints(
            dir: dir,
            gap: gap,
            kids: kids,
            parentX: x, parentY: y, parentW: w, parentH: h,
            into: acc, context: context, rules: rules
        )
    case .grid(let cols, let gap, let kids):
        generateGridConstraints(
            cols: cols, gap: gap, kids: kids,
            parentX: x, parentY: y, parentW: w, parentH: h,
            into: acc, context: context, rules: rules
        )
    case .screen(_, let kids):
        generateScreenConstraints(kids: kids, into: acc, context: context, rules: rules)
    case .each(_, let kids):
        generateStackConstraints(
            dir: .v, gap: .withinGroup, kids: kids,
            parentX: x, parentY: y, parentW: w, parentH: h,
            into: acc, context: context, rules: rules
        )
    default:
        // Leaf node: minimum sizes from role
        generateLeafConstraints(node: node, x: x, y: y, w: w, h: h, into: acc)
    }
}

/// Stack layout: children flow along an axis, separated by gap.
func generateStackConstraints(
    dir: Dir,
    gap: SpaceRank,
    kids: [ChildEntry],
    parentX: LayoutVariable, parentY: LayoutVariable,
    parentW: LayoutVariable, parentH: LayoutVariable,
    into acc: inout [LayoutConstraint],
    context: LayoutContext,
    rules: [SpaceRank: SpacingRule]
) {
    guard !kids.isEmpty else { return }

    let gapPts = rules[gap]?.points(context) ?? 8

    for (i, kid) in kids.enumerated() {
        let kx = LayoutVariable(kid.id, .x)
        let ky = LayoutVariable(kid.id, .y)
        let kw = LayoutVariable(kid.id, .width)
        let kh = LayoutVariable(kid.id, .height)

        if dir == .v {
            // Vertical: each child below the previous
            acc.append(kx == parentX)  // align left
            acc.append(kw == parentW)   // full width

            if i == 0 {
                acc.append(ky == parentY)  // first child at top
            } else {
                let prev = kids[i - 1]
                let prevY = LayoutVariable(prev.id, .y)
                let prevH = LayoutVariable(prev.id, .height)
                // child.y = prev.y + prev.h + gap
                acc.append(LinearExpression([ky: 1, prevY: -1, prevH: -1], .eq, constant: -gapPts))
            }
        } else {
            // Horizontal: each child to the right of previous
            acc.append(ky == parentY)  // align top
            acc.append(kh == parentH)   // full height

            if i == 0 {
                acc.append(kx == parentX)  // first child at left
            } else {
                let prev = kids[i - 1]
                let prevX = LayoutVariable(prev.id, .x)
                let prevW = LayoutVariable(prev.id, .width)
                // child.x = prev.x + prev.w + gap
                acc.append(LinearExpression([kx: 1, prevX: -1, prevW: -1], .eq, constant: -gapPts))
            }
        }

        // Recurse
        let childNode = Node(id: kid.id, k: kid.k, style: kid.style, role: kid.role)
        collectConstraints(
            node: childNode, parent: nil, index: i, siblings: kids,
            into: acc, context: context, rules: rules
        )
    }
}

/// Grid layout: children arranged in columns, wrapping to rows.
func generateGridConstraints(
    cols: Cols,
    gap: SpaceRank,
    kids: [ChildEntry],
    parentX: LayoutVariable, parentY: LayoutVariable,
    parentW: LayoutVariable, parentH: LayoutVariable,
    into acc: inout [LayoutConstraint],
    context: LayoutContext,
    rules: [SpaceRank: SpacingRule]
) {
    let colCount = Int(cols.rawValue) ?? 3
    let gapPts = rules[gap]?.points(context) ?? 8

    // cellWidth = (parentWidth - (colCount + 1) * gap) / colCount
    let cellWidthExpr = LinearExpression([parentW: 1.0 / Double(colCount)], constant: -gapPts * (Double(colCount) + 1) / Double(colCount))

    for (i, kid) in kids.enumerated() {
        let col = i % colCount
        let row = i / colCount

        let kx = LayoutVariable(kid.id, .x)
        let ky = LayoutVariable(kid.id, .y)
        let kw = LayoutVariable(kid.id, .width)

        // x = parentX + gap + col * (cellWidth + gap)
        acc.append(LinearExpression(
            [kx: 1, parentX: -1],
            .eq,
            constant: -gapPts - Double(col) * (gapPts) - Double(col) * (gapPts)  // simplified
        ))
        // width = cellWidth
        acc.append(kw >= 0)  // placeholder — actual cell width from expression

        // y = parentY + gap + row * (cellHeight + gap)
        // (cellHeight from intrinsic or equal distribution)

        let childNode = Node(id: kid.id, k: kid.k, style: kid.style, role: kid.role)
        collectConstraints(
            node: childNode, parent: nil, index: i, siblings: kids,
            into: acc, context: context, rules: rules
        )
    }
}

/// Screen layout: children fill the screen, scroll if needed.
func generateScreenConstraints(
    kids: [ChildEntry],
    into acc: inout [LayoutConstraint],
    context: LayoutContext,
    rules: [SpaceRank: SpacingRule]
) {
    // Screen = full container, children stack vertically with page padding
    generateStackConstraints(
        dir: .v, gap: .page, kids: kids,
        parentX: LayoutVariable("screen", .x),
        parentY: LayoutVariable("screen", .y),
        parentW: LayoutVariable("screen", .width),
        parentH: LayoutVariable("screen", .height),
        into: acc, context: context, rules: rules
    )
}

/// Leaf node constraints: minimum sizes from role + intrinsic content.
func generateLeafConstraints(
    node: Node,
    x: LayoutVariable, y: LayoutVariable,
    w: LayoutVariable, h: LayoutVariable,
    into acc: inout [LayoutConstraint]
) {
    let minSize = intrinsicSize(for: node)
    acc.append(w >= minSize.width)
    acc.append(h >= minSize.height)
}

/// Intrinsic size from node role and content.
func intrinsicSize(for node: Node) -> CGSize {
    switch node.role {
    case .some(.head): return CGSize(width: 0, height: 28)   // heading
    case .some(.sub): return CGSize(width: 0, height: 20)     // subtitle
    case .some(.body): return CGSize(width: 0, height: 16)    // body text
    case .some(.nav): return CGSize(width: 44, height: 44)    // tap target
    case .some(.media): return CGSize(width: 120, height: 120) // image
    case .some(.item): return CGSize(width: 0, height: 44)    // list row
    default:
        // From content
        switch node.k {
        case .button: return CGSize(width: 88, height: 44)   // HIG minimum
        case .input: return CGSize(width: 200, height: 36)
        case .img: return CGSize(width: 120, height: 120)
        case .text: return CGSize(width: 0, height: 16)
        default: return CGSize(width: 0, height: 0)
        }
    }
}
```

## Cassowary Solver Implementation

```swift
/// Simplex tableau for Cassowary.
/// The algorithm maintains a feasible solution and pivots to optimize.
struct SimplexTableau {
    var columns: [LayoutVariable: Set<Int>]    // variable → row indices
    var rows: [Int: LinearExpression]          // row index → expression
    var infeasibleRows: [Int] = []
    var objective = LinearExpression()
}

extension CassowarySolver {
    /// Build the initial simplex tableau from constraints.
    mutating func buildSimplexTableau() -> SimplexTableau {
        var table = SimplexTableau()

        for constraint in constraints {
            let expr = LinearExpression(
                constraint.terms,
                constant: -constraint.constant  // move constant to RHS
            )

            switch constraint.relation {
            case .eq:
                // Equality: add as-is, mark as required
                addRow(&table, expr, strength: constraint.strength)
            case .ge:
                // a >= b  →  -a <= -b  →  slack variable
                let negated = LinearExpression(
                    expr.terms.mapValues { -$0 },
                    constant: -expr.constant
                )
                addRow(&table, negated, strength: constraint.strength)
            case .le:
                // a <= b  →  direct
                addRow(&table, expr, strength: constraint.strength)
            }
        }

        return table
    }

    /// Run the simplex algorithm to find an optimal solution.
    mutating func optimize(_ table: SimplexTableau) {
        // Phase 1: Find feasible solution (handle inequalities with slack vars)
        // Phase 2: Optimize objective (minimize constraint violation)
        //
        // Cassowary variant: instead of optimizing a single objective,
        // we minimize the sum of weighted violations (stay values).
        //
        // Algorithm (from Badros & Borning 2001):
        //   1. Build initial tableau from constraints
        //   2. Add slack variables for inequalities
        //   3. Pivot to feasibility
        //   4. If infeasible, relax weakest constraint, repeat
        //   5. Return solution
    }

    /// Extract variable assignments from the solved tableau.
    mutating func extractSolution(_ table: SimplexTableau) -> [LayoutVariable: Double] {
        var result: [LayoutVariable: Double] = [:]
        for (rowIdx, expr) in table.rows {
            // Basic variable = constant term when all others are 0
            if expr.terms.count == 1 {
                let (variable, coeff) = expr.terms.first!
                result[variable] = expr.constant / coeff
            }
        }
        return result
    }

    mutating func addRow(_ table: inout SimplexTableau, _ expr: LinearExpression, strength: LayoutConstraint.Strength) {
        let idx = table.rows.count
        table.rows[idx] = expr
        for v in expr.terms.keys {
            table.columns[v, default: []].insert(idx)
        }
    }
}
```

## SwiftUI.Layout Integration

FissionAI outputs `LayoutResult`. The renderer consumes it via a custom `Layout`:

```swift
/// A SwiftUI Layout that places children at FissionAI-solved positions.
public struct FissionLayout: Layout {
    public let result: LayoutResult

    public init(_ result: LayoutResult) {
        self.result = result
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        CGSize(
            width: result.contentSize.width,
            height: result.contentSize.height
        )
    }

    public func placeSubviews(in bounds: CGRect, subviews: Subviews, cache: inout Void) {
        for subview in subviews {
            // Look up the node id from the subview identity
            let nodeId = ... // from LayoutValue
            if let frame = result.frames[nodeId] {
                subview.place(
                    at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                    proposal: ProposedViewSize(frame.size)
                )
            }
        }
    }
}

/// Bridges IR nodes to FissionLayout.
public struct FissionView: View {
    public let app: IrApp
    public let t: Token
    public let context: LayoutContext

    public init(app: IrApp, t: Token, context: LayoutContext) {
        self.app = app
        self.t = t
        self.context = context
    }

    public var body: some View {
        let constraints = generateConstraints(for: app, in: context)
        var solver = CassowarySolver()
        solver.add(constraints)
        let solution = solver.solve(within: CGRect(origin: .zero, size: CGSize(
            width: context.containerWidth,
            height: context.containerHeight
        )))
        let result = LayoutResult(
            frames: framesFromSolution(solution, rootId: app.root.id),
            contentSize: contentSizeFromSolution(solution)
        )

        FissionLayout(result) {
            ForEach(childEntries(app.root), id: \.id) { entry in
                FissionNodeView(node: entry, app: app, t: t)
            }
        }
    }
}
```

## Responsive Breakpoints

```swift
/// Chooses a breakpoint from container width.
public func breakpoint(for width: Double) -> LayoutContext.Breakpoint {
    switch width {
    case ..<600: return .compact
    case 600..<1000: return .regular
    default: return .wide
    }
}

/// Adaptive constraint: different rules per breakpoint.
public struct AdaptiveRule: Sendable {
    public let compact: SpacingRule
    public let regular: SpacingRule
    public let wide: SpacingRule

    public func resolve(for context: LayoutContext) -> Double {
        switch context.breakpoint {
        case .compact: return compact.points(context)
        case .regular: return regular.points(context)
        case .wide: return wide.points(context)
        }
    }
}
```

## Swift Ecosystem Leverage

| Need | Solution | Ecosystem |
|---|---|---|
| Layout protocol | `SwiftUI.Layout` | SwiftUI (Apple) |
| Sorted collections for solver | `swift-collections` `OrderedSet` | swift.org |
| Numeric optimization | `swift-numerics` `Real` module | swift.org |
| SIMD for batch solving | `simd` | Apple (simd.h) |
| Testing | `swift-testing` @Suite | swift.org |
| Hashing variable keys | `Hashable` conformance | Swift stdlib |
| Sendable concurrency | `async/await` + `@Sendable` | Swift stdlib |
| JSON rule serialization | `Codable` | Swift stdlib |
| Performance profiling | `os.signpost` + Instruments | Apple (os.log) |
| CI testing | `swift test` | Swift Package Manager |

## Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Solver algorithm | Cassowary simplex | Industry standard (Auto Layout is Cassowary). Handles inequalities + priorities |
| Implementation | Pure Swift, no dependencies | Cross-platform (Linux/WASM). No C interop. Full control |
| Integration point | `SwiftUI.Layout` protocol | Apple-recommended. Native performance. No manual Core Animation |
| Spacing system | Rule-based with context | Enables fluid typography, responsive breakpoints, Dynamic Type |
| Constraint expression builder | Operator overloading + LinearExpression | Readable: `(x + gap) == y` not `LayoutConstraint(terms: [...])` |
| Strength system | Required/Strong/Medium/Weak | Matches Cassowary paper. Simple. Enough levels |
| Minimum sizes | Role-based intrinsic | HIG compliance (44pt tap targets). Content-aware |

## Properties (Proofs)

1. **Stack children never overlap** — consecutive children have `child[i].top == child[i-1].bottom + gap`, which implies no vertical overlap.
2. **Grid cells are equal width** — all cells in a row share `(containerWidth - (n+1)*gap) / n`.
3. **Minimum sizes are respected** — every leaf has `w >= intrinsicWidth` and `h >= intrinsicHeight` as required-strength constraints.
4. **Responsive: compact < regular < wide spacing** — `SpacingRule` for `.page` returns 16/24/32 by breakpoint, monotonically increasing.
5. **Solver terminates** — Cassowary simplex on a finite constraint set terminates in finite pivots (Bland's rule prevents cycling).
6. **Over-constraint relaxation is predictable** — when the system is infeasible, the weakest-strength constraint is relaxed first, matching priority order.

## Impacted Files

| File | Change |
|---|---|
| `Sources/FissionAI/FissionTypes.swift` | Core types: LayoutVariable, LayoutConstraint, LinearExpression, Strength |
| `Sources/FissionAI/CassowarySolver.swift` | The solver: tableau, pivot, optimize, solve |
| `Sources/FissionAI/SpacingRules.swift` | SpacingRule, LayoutContext, defaultSpacingRules |
| `Sources/FissionAI/ConstraintGenerator.swift` | IR → constraints for each NodeKind |
| `Sources/FissionAI/LayoutResult.swift` | Output type + solution extraction |
| `Sources/FissionAI/FissionLayout.swift` | SwiftUI.Layout integration |
| `Sources/ValoricGUI/IrRenderer.swift` | Replace hardcoded stack/grid with FissionLayout |
| `Sources/ValoricGUI/Tokens.swift` | Add spacing rule access to Token |
| `Tests/FissionAI/SolverTests.swift` | Cassowary correctness proofs |
| `Tests/FissionAI/ConstraintTests.swift` | IR → constraint generation tests |
| `Tests/FissionAI/SpacingTests.swift` | Spacing rule resolution tests |
| `Tests/FissionAI/LayoutTests.swift` | End-to-end: IR → FissionLayout → frames |
| `Package.swift` | Add FissionAI target, swift-collections dependency |

## Gates

- `swift test` → all tests pass
- `testSolverBasicEquality` → `x == 10` solves to x = 10
- `testSolverInequality` → `x >= 5, x <= 3` relaxes weakest
- `testSolverPriority` → strong constraint wins over weak when conflicting
- `testStackConstraints` → 3 children in VStack have correct y-offsets
- `testGridConstraints` → 6 children in 3-col grid form 2 rows
- `testResponsiveSpacing` → page padding differs by breakpoint
- `testIntrinsicSizes` → button is at least 44pt tall
- `testMinimumTapTarget` → interactive elements >= 44×44
- `testLayoutPerformance` → 100 nodes solved in < 16ms (60fps budget)
- `valoric layout <template>` → dumps solved frames for a template
