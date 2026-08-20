import Testing
import FissionAI
import ValoricIR

// ── Constraint Generator Tests ───────────────────────────────────────

struct ConstraintTests {

    @Test
    func testStackConstraints() {
        let kids = [
            ChildEntry(id: "a", pos: "0", k: .text(content: "A")),
            ChildEntry(id: "b", pos: "1", k: .text(content: "B")),
            ChildEntry(id: "c", pos: "2", k: .text(content: "C")),
        ]
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: kids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let constraints = generateConstraints(for: app, in: ctx)

        #expect(constraints.count > 0)

        var solver = CassowarySolver()
        solver.add(constraints)
        let solution = solver.solve()

        let aY = LayoutVariable("a", .y)
        let bY = LayoutVariable("b", .y)
        let cY = LayoutVariable("c", .y)

        #expect(solution[aY]! <= solution[bY]!)
        #expect(solution[bY]! <= solution[cY]!)
    }

    @Test
    func testGridConstraints() {
        let kids = (0..<6).map { i in
            ChildEntry(id: "cell\(i)", pos: "\(i)", k: .text(content: "\(i)"))
        }
        let root = Node(id: "root", k: .grid(cols: .three, gap: .withinGroup, kids: kids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let constraints = generateConstraints(for: app, in: ctx)

        #expect(constraints.count > 0)

        var solver = CassowarySolver()
        solver.add(constraints)
        let solution = solver.solve()

        let cell0X = LayoutVariable("cell0", .x)
        let cell1X = LayoutVariable("cell1", .x)
        let cell2X = LayoutVariable("cell2", .x)
        let cell3X = LayoutVariable("cell3", .x)

        #expect(solution[cell1X]! > solution[cell0X]!)
        #expect(solution[cell2X]! > solution[cell1X]!)
        #expect(solution[cell3X]! == solution[cell0X])
    }

    @Test
    func testScreenConstraints() {
        let kids = [
            ChildEntry(id: "title", pos: "0", k: .heading(level: 1, text: "Title")),
            ChildEntry(id: "body", pos: "1", k: .text(content: "Body")),
        ]
        let root = Node(id: "root", k: .screen(at: "page1", kids: kids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let constraints = generateConstraints(for: app, in: ctx)
        #expect(constraints.count > 0)
    }

    @Test
    func testEachConstraints() {
        let kids = [
            ChildEntry(id: "item0", pos: "0", k: .text(content: "Item 0")),
            ChildEntry(id: "item1", pos: "1", k: .text(content: "Item 1")),
        ]
        let root = Node(id: "root", k: .each(src: "list", kids: kids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let constraints = generateConstraints(for: app, in: ctx)

        var solver = CassowarySolver()
        solver.add(constraints)
        let solution = solver.solve()

        let item0H = LayoutVariable("item0", .height)
        #expect(solution[item0H]! > 0)
    }

    @Test
    func testHorizontalStackConstraints() {
        let kids = [
            ChildEntry(id: "l", pos: "0", k: .text(content: "Left")),
            ChildEntry(id: "r", pos: "1", k: .text(content: "Right")),
        ]
        let root = Node(id: "root", k: .stack(dir: .h, gap: .inline, kids: kids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let constraints = generateConstraints(for: app, in: ctx)
        #expect(constraints.count > 0)
    }
}
