import Foundation
import Testing
import FissionAI
import ValoricIR

// ── Layout Engine Tests ──────────────────────────────────────────────

struct LayoutTests {

    @Test
    func testEndToEndStack() {
        let kids = [
            ChildEntry(id: "a", pos: "0", k: .text(content: "A"), role: .head),
            ChildEntry(id: "b", pos: "1", k: .text(content: "B"), role: .body),
            ChildEntry(id: "c", pos: "2", k: .button(label: "Go", act: .set(cell: "x", to: .bool(true)))),
        ]
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: kids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let engine = FissionEngine(context: ctx)
        let result = engine.layout(app)

        #expect(result.frames.count >= 4)

        let rootFrame = result.frame(for: "root")
        let aFrame = result.frame(for: "a")
        let bFrame = result.frame(for: "b")
        let cFrame = result.frame(for: "c")

        #expect(aFrame.width >= 0)
        #expect(aFrame.height >= 28)

        #expect(bFrame.y >= aFrame.y + aFrame.height)
        #expect(cFrame.y >= bFrame.y + bFrame.height)

        #expect(result.contentSize.height > 0)
    }

    @Test
    func testEndToEndGrid() {
        let kids = (0..<4).map { i in
            ChildEntry(id: "cell\(i)", pos: "\(i)", k: .text(content: "\(i)"), role: .item)
        }
        let root = Node(id: "root", k: .grid(cols: .two, gap: .groupPad, kids: kids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let engine = FissionEngine(context: ctx)
        let result = engine.layout(app)

        #expect(result.frames.count >= 5)
        #expect(result.contentSize.width > 0)
    }

    @Test
    func testMinimumTapTarget() {
        let btn = Node(id: "btn", k: .button(label: "Tap", act: .set(cell: "x", to: .bool(true))))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: [
            ChildEntry(id: "btn", pos: "0", k: btn.k, role: btn.role),
        ]))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let engine = FissionEngine(context: ctx)
        let result = engine.layout(app)

        let btnFrame = result.frame(for: "btn")
        #expect(btnFrame.height >= 44)
        #expect(btnFrame.width >= 44)
    }

    @Test
    func testNestedLayout() {
        let innerKids = [
            ChildEntry(id: "i1", pos: "0", k: .text(content: "Inner 1")),
            ChildEntry(id: "i2", pos: "1", k: .text(content: "Inner 2")),
        ]
        let innerStack = ChildEntry(id: "inner", pos: "0", k: .stack(dir: .v, gap: .inline, kids: innerKids))
        let outerKids = [
            innerStack,
            ChildEntry(id: "end", pos: "1", k: .text(content: "End")),
        ]
        let root = Node(id: "root", k: .stack(dir: .v, gap: .betweenGroups, kids: outerKids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let engine = FissionEngine(context: ctx)
        let result = engine.layout(app)

        #expect(result.frames["inner"] != nil)
        #expect(result.frames["i1"] != nil)
        #expect(result.frames["end"] != nil)
    }

    @Test
    func testEmptyStack() {
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: []))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let engine = FissionEngine(context: ctx)
        let result = engine.layout(app)

        #expect(result.frames["root"] != nil)
    }

    @Test
    func testDocLayout() {
        let kids = [
            ChildEntry(id: "h1", pos: "0", k: .heading(level: 1, text: "Title")),
            ChildEntry(id: "p1", pos: "1", k: .paragraph(text: "Paragraph")),
            ChildEntry(id: "b1", pos: "2", k: .bullet(text: "Point")),
        ]
        let root = Node(id: "root", k: .doc(kids: kids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let engine = FissionEngine(context: ctx)
        let result = engine.layout(app)

        #expect(result.frames.count >= 4)
    }

    @Test
    func testLayoutPerformance() {
        let kids = (0..<100).map { i in
            ChildEntry(id: "n\(i)", pos: "\(i)", k: .text(content: "Item \(i)"), role: .body)
        }
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: kids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let engine = FissionEngine(context: ctx)

        let start = DispatchTime.now()
        let result = engine.layout(app)
        let end = DispatchTime.now()

        let ms = Double(end.uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000

        #expect(ms < 100)
        #expect(result.frames.count >= 100)
    }

    @Test
    func testSingleNode() {
        let root = Node(id: "root", k: .text(content: "Hello"), role: .body)
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812)

        let engine = FissionEngine(context: ctx)
        let result = engine.layout(app)

        let frame = result.frame(for: "root")
        #expect(frame.height >= 15)
    }

    @Test
    func testScreenLayoutWithPadding() {
        let kids = [
            ChildEntry(id: "t", pos: "0", k: .heading(level: 1, text: "Welcome")),
            ChildEntry(id: "b", pos: "1", k: .paragraph(text: "This is a test screen.")),
        ]
        let root = Node(id: "root", k: .screen(at: "main", kids: kids))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let ctx = LayoutContext(containerWidth: 375, containerHeight: 812, breakpoint: .regular)

        let engine = FissionEngine(context: ctx)
        let result = engine.layout(app)

        let tFrame = result.frame(for: "t")
        let bFrame = result.frame(for: "b")

        #expect(bFrame.y > tFrame.y)
        #expect(result.contentSize.height > 0)
    }
}
