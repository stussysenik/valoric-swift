import XCTest
@testable import ValoricKernel
@testable import ValoricIR

/// IR-level tests that don't require SwiftUI — wire format, emitter, design ingest.
final class IrLogicTests: XCTestCase {

    // ── Wire format round-trip ─────────────────────────────────────────

    func testWireEncodeDecode() throws {
        let json = """
        {"id":"root","k":"stack","dir":"v","gap":"group-pad","kids":[{"id":"n1","k":"text","content":"Hello"}]}
        """
        let data = json.data(using: .utf8)!
        let decoded = try decode(data)
        XCTAssertEqual(decoded.id, "root")
        XCTAssertEqual(decoded.k, "stack")
        XCTAssertEqual(decoded.kids?.first?.content, "Hello")

        // Round-trip
        let reencoded = try encode(decoded)
        let redecoded = try decode(reencoded)
        XCTAssertEqual(redecoded.id, "root")
    }

    // ── Emitter: all node kinds ────────────────────────────────────────

    func testEmitAllNodeKinds() {
        let kinds: [NodeKind] = [
            .stack(dir: .v, gap: .groupPad, kids: []),
            .text(content: "Hi"),
            .button(label: "Go", act: .set(cell: "x", to: .bool(true))),
            .input(cell: "f", placeholder: "Name"),
            .img(src: "a.png", alt: "A"),
            .grid(cols: .three, gap: .groupPad, kids: []),
            .screen(at: "route", kids: []),
            .checkout(label: "Buy", list: "cart"),
            .each(src: "items", kids: []),
        ]
        for kind in kinds {
            let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: kind))
            let code = emit(app, config: .default)
            XCTAssertFalse(code.isEmpty)
            XCTAssertTrue(code.contains("import SwiftUI"))
        }
    }

    func testEmitWithCells() {
        let cells = [
            Cell(id: "count", ty: .int, initial: .int(0)),
            Cell(id: "name", ty: .str, initial: .str("")),
        ]
        let app = IrApp(v: 1, cells: cells, edges: [], root: Node(id: "r", k: .text(content: "Hi")))
        let code = emit(app, config: EmitConfig(target: .swiftUI, includePreview: false))
        XCTAssertTrue(code.contains("import SwiftUI"))
        XCTAssertFalse(code.contains("#Preview"))
        XCTAssertTrue(code.contains("@State private var count: Int = 0"))
        XCTAssertTrue(code.contains("@State private var name: String = \"\""))
    }

    // ── Design ingest: edge cases ─────────────────────────────────────

    func testParseSpecOnlyTokens() {
        let input = """
        ```tokens
        color:accent = #FF0000
        ```
        """
        let spec = try! parseSpec(input)
        XCTAssertEqual(spec.tokens["color:accent"], "#FF0000")
        XCTAssertTrue(spec.sections.isEmpty)
    }

    func testParseSpecEmptySections() {
        let input = """
        # App Empty
        ## Section
        """
        let spec = try! parseSpec(input)
        XCTAssertEqual(spec.sections.count, 1)
        XCTAssertTrue(spec.sections[0].items.isEmpty)
    }

    func testSpecToIrMultipleSections() {
        let input = """
        # App Multi
        ## A
        - Text: one
        ## B
        - Text: two
        ## C
        - Text: three
        """
        let spec = try! parseSpec(input)
        let ir = try! specToIr(spec)
        if case .stack(_, _, let kids) = ir.root.k {
            XCTAssertEqual(kids.count, 3)
        } else {
            XCTFail("Root should be a stack")
        }
    }

    // ── Spec → cells/edges generation ─────────────────────────────────

    func testSpecToIrGeneratesCellsForInput() {
        let input = """
        # App Form
        ## Fields
        - Input: your@email.com
        """
        let spec = try! parseSpec(input)
        let ir = try! specToIr(spec)
        XCTAssertFalse(ir.cells.isEmpty, "Input should generate a cell")
        XCTAssertEqual(ir.cells.first?.ty, .str)
        XCTAssertFalse(ir.edges.isEmpty, "Input should generate an edge")
    }

    func testSpecToIrGeneratesCellsForButton() {
        let input = """
        # App Counter
        ## Actions
        - Button: +1
        """
        let spec = try! parseSpec(input)
        let ir = try! specToIr(spec)
        XCTAssertFalse(ir.cells.isEmpty, "Button should generate a cell")
        XCTAssertEqual(ir.cells.first?.ty, .int)
        // Button action should be incr
        if case .button(_, let act) = ir.root.k {
            if case .incr = act {
                // pass
            } else {
                XCTFail("Button should have incr action")
            }
        }
    }

    func testSpecToIrStaticTextHasNoCells() {
        let input = """
        # App Static
        ## Header
        - Text: Hello World
        """
        let spec = try! parseSpec(input)
        let ir = try! specToIr(spec)
        XCTAssertTrue(ir.cells.isEmpty, "Static text should not generate cells")
    }

    // ── Golem: edge cases ─────────────────────────────────────────────

    func testGolemEmptyBrief() {
        let golem = Golem()
        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .page, kids: [])))
        let (_, result) = golem.generate(brief: "", current: empty)
        // Empty brief → default component stack, should pass gate
        XCTAssertTrue(result.passed)
    }

    func testGolemProposalCeiling() {
        let golem = Golem()
        // Create an app with 63 kids + root = 64 nodes (at ceiling)
        let kids: [ChildEntry] = (0..<63).map { i in
            ChildEntry(id: "n\(i)", pos: "", k: .text(content: "item \(i)"))
        }
        let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .page, kids: kids)))
        let p = Proposal(brief: "test", additions: [
            Node(id: "a", k: .text(content: "A")),
        ])
        let result = golem.gate(p, current: app)
        // Should refuse — would exceed 64-node ceiling (64 + 1 > 64)
        XCTAssertFalse(result.passed)
    }

    // ── Expr evaluation ───────────────────────────────────────────────

    func testEvalLiteral() throws {
        let result = try eval(.lit(42), state: [:], cells: [:], contextPath: "a")
        XCTAssertEqual(result, 42)
    }

    func testEvalBinary() throws {
        let result = try eval(.bin(.add, .lit(3), .lit(4)), state: [:], cells: [:], contextPath: "a")
        XCTAssertEqual(result, 7)
    }

    func testEvalCell() throws {
        let result = try eval(.cell("count"), state: [:], cells: ["count": 99], contextPath: "a")
        XCTAssertEqual(result, 99)
    }

    func testEvalDivByZero() throws {
        XCTAssertThrowsError(try eval(.bin(.div, .lit(1), .lit(0)), state: [:], cells: [:], contextPath: "a"))
    }

    // ── Analysis ──────────────────────────────────────────────────────

    func testAnalysis() {
        let events = [
            Event(seq: 1, t: 1, w: .human, kind: .set, payload: Payload(path: "a", fields: ["x": 1])),
            Event(seq: 2, t: 2, w: .golem, kind: .set, payload: Payload(path: "b", fields: ["y": 2])),
            Event(seq: 3, t: 3, w: .human, kind: .remove, payload: Payload(path: "a", fields: ["x": nil])),
        ]
        let state = fold(events)
        let analysis = Analysis(events: events, state: state)
        XCTAssertEqual(analysis.opStats.total, 3)
        XCTAssertEqual(analysis.writerStats.human, 2)
        XCTAssertEqual(analysis.writerStats.golem, 1)
    }

    // ── Full pipeline: spec → parse → propose → gate → apply → emit ────

    func testFullPipeline() {
        let spec = try! parseSpec("""
        # App Counter
        ## Display
        - Text: 0
        - Button: +1
        """)
        let ir = try! specToIr(spec)

        let golem = Golem()
        let (proposal, result) = golem.generate(brief: "a counter with one button", current: ir)
        XCTAssertTrue(result.passed)
        XCTAssertFalse(proposal.additions.isEmpty)

        // Apply the proposal — IR should grow
        let before = countNodes(ir.root)
        let applied = golem.apply(proposal, to: ir)
        let after = countNodes(applied.root)
        XCTAssertGreaterThan(after, before, "apply() should add nodes to the IR tree")

        // Emit the applied IR — should contain golem's additions
        let code = emit(applied, config: .default)
        XCTAssertTrue(code.contains("import SwiftUI"))
        // The golem's counter component adds a Text and a Button
        XCTAssertTrue(code.contains("Text("))
        XCTAssertTrue(code.contains("Button("))
    }

    // ── React: all 9 node kinds produce valid output ────────────────────

    func testEmitReactAllKinds() {
        let kinds: [(NodeKind, String)] = [
            (.stack(dir: .v, gap: .groupPad, kids: []), "'flex'"),
            (.text(content: "Hi"), "<p>Hi</p>"),
            (.button(label: "Go", act: .set(cell: "x", to: .bool(true))), "<button>Go</button>"),
            (.input(cell: "f", placeholder: "Name"), "<input placeholder=\"Name\" />"),
            (.img(src: "a.png", alt: "A"), "<img src=\"a.png\" alt=\"A\" />"),
            (.grid(cols: .three, gap: .groupPad, kids: []), "'grid'"),
            (.screen(at: "route", kids: []), "className=\"screen\""),
            (.checkout(label: "Buy", list: "cart"), "className=\"checkout\""),
            (.each(src: "items", kids: []), "items.map"),
        ]
        for (kind, expected) in kinds {
            let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: kind))
            let code = emit(app, config: EmitConfig(target: .react))
            XCTAssertTrue(code.contains(expected), "React output for \(kind) should contain '\(expected)'")
        }
    }

    // ── Flutter: all 9 node kinds produce valid output ──────────────────

    func testEmitFlutterAllKinds() {
        let kinds: [(NodeKind, String)] = [
            (.stack(dir: .v, gap: .groupPad, kids: []), "Column(children: [])"),
            (.text(content: "Hi"), "Text('Hi')"),
            (.button(label: "Go", act: .set(cell: "x", to: .bool(true))), "ElevatedButton"),
            (.input(cell: "f", placeholder: "Name"), "TextField"),
            (.img(src: "a.png", alt: "A"), "Image.network"),
            (.grid(cols: .three, gap: .groupPad, kids: []), "GridView"),
            (.screen(at: "route", kids: []), "Scaffold()"),
            (.checkout(label: "Buy", list: "cart"), "ElevatedButton"),
            (.each(src: "items", kids: []), "ListView"),
        ]
        for (kind, expected) in kinds {
            let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: kind))
            let code = emit(app, config: EmitConfig(target: .flutter))
            XCTAssertTrue(code.contains(expected), "Flutter output for \(kind) should contain '\(expected)'")
        }
    }

    // ── Document blocks: all 9 kinds emit valid output per target ──────

    func testEmitDocBlocksSwiftUI() {
        let kinds: [(NodeKind, String)] = [
            (.doc(kids: []), "VStack"),
            (.heading(level: 1, text: "T"), "Text"),
            (.paragraph(text: "P"), "Text"),
            (.todo(checked: false, text: "D"), "Image"),
            (.bullet(text: "B"), "•"),
            (.toggle(collapsed: false, text: "G", kids: []), "DisclosureGroup"),
            (.divider, "Divider"),
            (.callout(icon: "i", text: "C"), "padding"),
            (.code(language: "s", text: "X"), "monospaced"),
            (.quote(text: "Q"), "italic"),
        ]
        for (kind, expected) in kinds {
            let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: kind))
            let code = emit(app, config: .default)
            XCTAssertTrue(code.contains(expected), "SwiftUI doc block \(kind) should contain '\(expected)'")
        }
    }

    func testEmitDocBlocksReact() {
        let kinds: [(NodeKind, String)] = [
            (.doc(kids: []), "className=\"doc\""),
            (.heading(level: 1, text: "T"), "<h2>"),
            (.paragraph(text: "P"), "<p>"),
            (.todo(checked: false, text: "D"), "checkbox"),
            (.bullet(text: "B"), "<ul>"),
            (.toggle(collapsed: false, text: "G", kids: []), "<details>"),
            (.divider, "<hr"),
            (.callout(icon: "i", text: "C"), "callout"),
            (.code(language: "s", text: "X"), "<pre>"),
            (.quote(text: "Q"), "<blockquote>"),
        ]
        for (kind, expected) in kinds {
            let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: kind))
            let code = emit(app, config: EmitConfig(target: .react))
            XCTAssertTrue(code.contains(expected), "React doc block \(kind) should contain '\(expected)'")
        }
    }

    func testEmitDocBlocksFlutter() {
        let kinds: [(NodeKind, String)] = [
            (.doc(kids: []), "Column"),
            (.heading(level: 1, text: "T"), "headlineSmall"),
            (.paragraph(text: "P"), "Text"),
            (.todo(checked: false, text: "D"), "Checkbox"),
            (.bullet(text: "B"), "•"),
            (.toggle(collapsed: false, text: "G", kids: []), "ExpansionTile"),
            (.divider, "Divider"),
            (.callout(icon: "i", text: "C"), "Container"),
            (.code(language: "s", text: "X"), "monospace"),
            (.quote(text: "Q"), "italic"),
        ]
        for (kind, expected) in kinds {
            let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: kind))
            let code = emit(app, config: EmitConfig(target: .flutter))
            XCTAssertTrue(code.contains(expected), "Flutter doc block \(kind) should contain '\(expected)'")
        }
    }

    func testEmitDocBlocksMetal() {
        let kinds: [(NodeKind, String)] = [
            (.doc(kids: []), "VStack"),
            (.heading(level: 1, text: "T"), "title2"),
            (.paragraph(text: "P"), "Text"),
            (.todo(checked: false, text: "D"), "Image"),
            (.bullet(text: "B"), "•"),
            (.toggle(collapsed: false, text: "G", kids: []), "DisclosureGroup"),
            (.divider, "Divider"),
            (.callout(icon: "i", text: "C"), "padding"),
            (.code(language: "s", text: "X"), "monospaced"),
            (.quote(text: "Q"), "italic"),
        ]
        for (kind, expected) in kinds {
            let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: kind))
            let code = emit(app, config: EmitConfig(target: .metal))
            XCTAssertTrue(code.contains(expected), "Metal doc block \(kind) should contain '\(expected)'")
        }
    }
}
