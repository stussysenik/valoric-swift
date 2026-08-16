import XCTest
@testable import ValoricIR
@testable import ValoricIntents

final class IntentsTests: XCTestCase {

    func testEmitIntentsEmptyApp() {
        let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [])))
        let code = emitIntents(app)
        XCTAssertEqual(code, "")
    }

    func testEmitIntentsSingleButton() {
        let btn = Node(id: "inc", k: .button(label: "+1", act: .incr(cell: "count")))
        let app = IrApp(v: 1, cells: [], edges: [], root: btn)
        let code = emitIntents(app)
        XCTAssertTrue(code.contains("struct IncrementInc: AppIntent"))
        XCTAssertTrue(code.contains("static var title"))
        XCTAssertTrue(code.contains("func perform() async throws"))
        XCTAssertTrue(code.contains("return .result()"))
    }

    func testEmitIntentsMultipleButtons() {
        let btn1 = ChildEntry(id: "inc", pos: "0", k: .button(label: "+1", act: .incr(cell: "count")))
        let btn2 = ChildEntry(id: "reset", pos: "1", k: .button(label: "Reset", act: .set(cell: "count", to: .int(0))))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: [btn1, btn2]))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let code = emitIntents(app)
        XCTAssertTrue(code.contains("IncrementInc"))
        XCTAssertTrue(code.contains("SetReset"))
        XCTAssertTrue(code.contains("ValoricShortcuts"))
    }

    func testEmitIntentsNestedButtons() {
        let inner = ChildEntry(id: "buy", pos: "0", k: .button(label: "Buy", act: .set(cell: "cart", to: .int(1))))
        let stack = ChildEntry(id: "group", pos: "0", k: .stack(dir: .h, gap: .inline, kids: [inner]))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [stack]))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let code = emitIntents(app)
        XCTAssertTrue(code.contains("SetBuy"))
    }

    func testEmitIntentsSetActionBody() {
        let btn = Node(id: "reset", k: .button(label: "Reset", act: .set(cell: "count", to: .int(0))))
        let app = IrApp(v: 1, cells: [], edges: [], root: btn)
        let code = emitIntents(app)
        XCTAssertTrue(code.contains("AppState.shared.count = 0"))
    }

    func testEmitIntentsToggleAction() {
        let btn = Node(id: "dark", k: .button(label: "Dark Mode", act: .toggle(root: "theme", steps: [])))
        let app = IrApp(v: 1, cells: [], edges: [], root: btn)
        let code = emitIntents(app)
        XCTAssertTrue(code.contains("struct ToggleDark: AppIntent"))
        XCTAssertTrue(code.contains("toggle theme"))
    }

    func testShortcutsProvider() {
        let btn = Node(id: "inc", k: .button(label: "+1", act: .incr(cell: "count")))
        let app = IrApp(v: 1, cells: [], edges: [], root: btn)
        let code = emitIntents(app)
        XCTAssertTrue(code.contains("struct ValoricShortcuts: AppShortcutsProvider"))
        XCTAssertTrue(code.contains("AppShortcut"))
        XCTAssertTrue(code.contains("phrases"))
    }

    func testIntentNameFromAction() {
        let btn = Node(id: "addItem", k: .button(label: "Add", act: .append(list: "items", seq: "seq", fields: [])))
        let app = IrApp(v: 1, cells: [], edges: [], root: btn)
        let code = emitIntents(app)
        XCTAssertTrue(code.contains("struct AddAddItem: AppIntent"))
    }

    // ── Shared state tests ─────────────────────────────────────────────

    func testEmitIntentsGeneratesSharedState() {
        let btn = Node(id: "inc", k: .button(label: "+", act: .incr(cell: "count")))
        let app = IrApp(v: 1, cells: [Cell(id: "count", ty: .int, initial: .int(0))], edges: [], root: btn)
        let code = emitIntents(app)
        XCTAssertTrue(code.contains("@Observable"))
        XCTAssertTrue(code.contains("final class AppState"))
        XCTAssertTrue(code.contains("static let shared = AppState()"))
        XCTAssertTrue(code.contains("var count: Int = 0"))
    }

    func testEmitIntentsIncrementBodyUsesSharedState() {
        let btn = Node(id: "inc", k: .button(label: "+", act: .incr(cell: "count")))
        let app = IrApp(v: 1, cells: [Cell(id: "count", ty: .int, initial: .int(0))], edges: [], root: btn)
        let code = emitIntents(app)
        XCTAssertTrue(code.contains("AppState.shared.count += 1"))
    }

    func testEmitIntentsOpenAppWhenRun() {
        let btn = Node(id: "inc", k: .button(label: "+", act: .incr(cell: "count")))
        let app = IrApp(v: 1, cells: [], edges: [], root: btn)
        let code = emitIntents(app)
        XCTAssertTrue(code.contains("static var openAppWhenRun: Bool = true"))
    }
}
