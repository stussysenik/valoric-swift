import XCTest
@testable import ValoricKernel
@testable import ValoricIR

final class FactoryTests: XCTestCase {

    // ── DESIGN.md ingest ───────────────────────────────────────────────

    func testParseSpecEmpty() {
        let spec = try! parseSpec("")
        XCTAssertEqual(spec.appName, "Untitled")
        XCTAssertTrue(spec.sections.isEmpty)
    }

    func testParseSpecApp() {
        let spec = try! parseSpec("# App MyApp")
        XCTAssertEqual(spec.appName, "MyApp")
    }

    func testParseSpecSections() {
        let input = """
        # App Test
        ## Header
        - Text: Hello
        - Button: Tap
        ## Footer
        - Text: World
        """
        let spec = try! parseSpec(input)
        XCTAssertEqual(spec.sections.count, 2)
        XCTAssertEqual(spec.sections[0].name, "Header")
        XCTAssertEqual(spec.sections[0].items.count, 2)
        XCTAssertEqual(spec.sections[1].items.count, 1)
    }

    func testParseSpecTokens() {
        let input = """
        # App Test
        ## Section
        - Text: Hi
        ```tokens
        color:accent = #FF0000
        spacing:md = 16
        """
        let spec = try! parseSpec(input)
        XCTAssertEqual(spec.tokens["color:accent"], "#FF0000")
        XCTAssertEqual(spec.tokens["spacing:md"], "16")
    }

    func testSpecToIr() {
        let input = """
        # App Counter
        ## Display
        - Text: 0
        - Button: +1
        """
        let spec = try! parseSpec(input)
        let ir = try! specToIr(spec)
        // Root is a stack containing one section
        if case .stack(_, _, let kids) = ir.root.k {
            XCTAssertEqual(kids.count, 1) // One section
        } else {
            XCTFail("Root should be a stack")
        }
    }

    func testValidateSpecEmptyContent() {
        let input = """
        # App Test
        ## Section
        - Text:
        """
        let spec = try! parseSpec(input)
        XCTAssertThrowsError(try validateSpec(spec)) { error in
            XCTAssertEqual((error as? Refusal)?.rule, "empty_content")
        }
    }

    // ── Golem ─────────────────────────────────────────────────────────

    func testGolemPropose() {
        let golem = Golem()
        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .page, kids: [])))
        let p = golem.propose(brief: "a counter with a button", current: empty)
        XCTAssertFalse(p.additions.isEmpty)
    }

    func testGolemGate() {
        let golem = Golem()
        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .page, kids: [])))
        let p = Proposal(brief: "test", additions: [
            Node(id: "n1", k: .text(content: "Hello"))
        ])
        let result = golem.gate(p, current: empty)
        XCTAssertTrue(result.passed)
    }

    func testGolemGateRefusesEmpty() {
        let golem = Golem()
        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .page, kids: [])))
        let p = Proposal(brief: "test", additions: [
            Node(id: "n1", k: .text(content: ""))
        ])
        let result = golem.gate(p, current: empty)
        XCTAssertFalse(result.passed)
        XCTAssertEqual(result.refusals.first?.rule, "empty_content")
    }

    func testGolemRepair() {
        let golem = Golem()
        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .page, kids: [])))
        let p = Proposal(brief: "test", additions: [
            Node(id: "n1", k: .text(content: ""))
        ])
        let rejected = golem.gate(p, current: empty)
        let repaired = golem.repair(rejected)
        let recheck = golem.gate(repaired, current: empty)
        XCTAssertTrue(recheck.passed)
    }

    func testGolemFullLoop() {
        let golem = Golem()
        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .page, kids: [])))
        let (proposal, result) = golem.generate(brief: "a counter with one button", current: empty)
        XCTAssertTrue(result.passed)
        XCTAssertFalse(proposal.additions.isEmpty)
    }

    // ── Golem shader + shortcuts recognition ─────────────────────────

    func testGolemRecognizesShaderKeyword() {
        let golem = Golem()
        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .page, kids: [])))
        let p = golem.propose(brief: "a particle shader", current: empty)
        let hasShader = p.additions.contains { node in
            if case .shader = node.k { return true }
            return false
        }
        XCTAssertTrue(hasShader, "Golem should recognize 'shader' keyword")
    }

    func testGolemRecognizesMetalKeyword() {
        let golem = Golem()
        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .page, kids: [])))
        let p = golem.propose(brief: "metal effect", current: empty)
        let hasShader = p.additions.contains { node in
            if case .shader = node.k { return true }
            return false
        }
        XCTAssertTrue(hasShader, "Golem should recognize 'metal' keyword")
    }

    func testGolemRecognizesShortcutsKeyword() {
        let golem = Golem()
        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .page, kids: [])))
        let p = golem.propose(brief: "app with shortcuts", current: empty)
        let hasButton = p.additions.contains { node in
            if case .button = node.k { return true }
            return false
        }
        XCTAssertTrue(hasButton, "Golem should generate buttons for 'shortcuts' keyword")
    }

    // ── Emitter ───────────────────────────────────────────────────────

    func testEmitSwiftUI() {
        let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .text(content: "Hello")))
        let code = emit(app, config: EmitConfig(target: .swiftUI, includePreview: true))
        XCTAssertTrue(code.contains("import SwiftUI"))
        XCTAssertTrue(code.contains("Text(\"Hello\")"))
        XCTAssertTrue(code.contains("#Preview"))
    }

    func testEmitReact() {
        let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .text(content: "Hello")))
        let code = emit(app, config: EmitConfig(target: .react))
        XCTAssertTrue(code.contains("export default function App"))
        XCTAssertTrue(code.contains("Hello"))
    }

    func testEmitFlutter() {
        let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .text(content: "Hello")))
        let code = emit(app, config: EmitConfig(target: .flutter))
        XCTAssertTrue(code.contains("package:flutter/material.dart"))
        XCTAssertTrue(code.contains("Text('Hello')"))
    }

    func testEmitStack() {
        let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .stack(dir: .v, gap: .groupPad, kids: [
            ChildEntry(id: "n1", pos: "", k: .text(content: "A")),
            ChildEntry(id: "n2", pos: "", k: .text(content: "B"))
        ])))
        let code = emit(app, config: .default)
        XCTAssertTrue(code.contains("VStack"))
        XCTAssertTrue(code.contains("Text(\"A\")"))
        XCTAssertTrue(code.contains("Text(\"B\")"))
    }

    func testEmitButton() {
        let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "r", k: .button(label: "Tap me", act: .set(cell: "x", to: .bool(true)))))
        let code = emit(app, config: .default)
        XCTAssertTrue(code.contains("Button(\"Tap me\")"))
    }

    // ── End-to-end ────────────────────────────────────────────────────

    func testVerticalSlice() {
        // Parse spec
        let spec = try! parseSpec("""
        # App Counter
        ## Display
        - Text: 0
        - Button: +1
        """)
        let ir = try! specToIr(spec)

        // Golem proposes
        let golem = Golem()
        let (proposal, result) = golem.generate(brief: "a counter", current: ir)
        XCTAssertTrue(result.passed)

        // Emit
        let code = emit(ir, config: .default)
        XCTAssertFalse(code.isEmpty)
        XCTAssertTrue(code.contains("import SwiftUI"))
    }
}
