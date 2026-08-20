import Testing
import FissionAI
import ValoricIR

struct DebugTests {
    @Test
    func debugMinTapTarget() {
        let btn = Node(id: "btn", k: .button(label: "Tap", act: .set(cell: "x", to: .bool(true))))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: [
            ChildEntry(id: "btn", pos: "0", k: btn.k, role: btn.role),
        ]))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let constraints = generateConstraints(for: app, in: ctx)
        print("Total constraints: \(constraints.count)")
        for (i, c) in constraints.enumerated() {
            print("  [\(i)] \(c.relation) terms=\(c.terms) const=\(c.constant)")
        }

        var solver = CassowarySolver()
        solver.add(constraints)
        let solution = solver.solve()

        print("Solution:")
        for (v, val) in solution.sorted(by: { $0.key.nodeId < $1.key.nodeId }) {
            print("  \(v.nodeId).\(v.property) = \(val)")
        }
    }

    @Test
    func debugStack() {
        let a = Node(id: "a", k: .text(content: "Hello"))
        let b = Node(id: "b", k: .text(content: "World"))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: [
            ChildEntry(id: "a", pos: "0", k: a.k, role: a.role),
            ChildEntry(id: "b", pos: "1", k: b.k, role: b.role),
        ]))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let constraints = generateConstraints(for: app, in: ctx)
        print("Total constraints: \(constraints.count)")
        for (i, c) in constraints.enumerated() {
            print("  [\(i)] \(c.relation) terms=\(c.terms) const=\(c.constant)")
        }

        var solver = CassowarySolver()
        solver.add(constraints)
        let solution = solver.solve()

        print("Solution:")
        for (v, val) in solution.sorted(by: { $0.key.nodeId < $1.key.nodeId }) {
            print("  \(v.nodeId).\(v.property) = \(val)")
        }
    }
}
