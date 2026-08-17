import XCTest
@testable import ValoricIR
@testable import ValoricIntents
@testable import ValoricStore
@testable import ValoricTemplates

final class TemplateTests: XCTestCase {

    func testTemplateCount() {
        XCTAssertEqual(templates.count, 10)
    }

    func testTemplateIds() {
        XCTAssertEqual(templates.map { $0.id }, ["store", "storeNav", "portfolio", "restaurant", "saas", "blog", "dashboard", "chat", "fitness", "doc"])
    }

    func testFindTemplate() {
        XCTAssertNotNil(template(id: "store"))
        XCTAssertNil(template(id: "nope"))
    }

    func testStoreTemplateHasProducts() {
        let ir = storeTemplate()
        XCTAssertTrue(ir.cells.contains { $0.id == "products" })
        XCTAssertTrue(ir.cells.contains { $0.id == "cart" })
        XCTAssertTrue(ir.cells.contains { $0.id == "cartSeq" })
    }

    func testStoreTemplateHasCheckout() {
        var hasCheckout = false
        walkNodes(storeTemplate().root) { if case .checkout = $0.k { hasCheckout = true } }
        XCTAssertTrue(hasCheckout)
    }

    func testStoreTemplateHasEach() {
        var hasEach = false
        walkNodes(storeTemplate().root) { if case .each = $0.k { hasEach = true } }
        XCTAssertTrue(hasEach)
    }

    func testStoreTemplateHasAppendAction() {
        var hasAppend = false
        walkNodes(storeTemplate().root) { if case .button(_, let act) = $0.k { if case .append = act { hasAppend = true } } }
        XCTAssertTrue(hasAppend)
    }

    func testPortfolioTemplateHasGrid() {
        var hasGrid = false
        walkNodes(portfolioTemplate().root) { if case .grid = $0.k { hasGrid = true } }
        XCTAssertTrue(hasGrid)
    }

    func testAllTemplatesProduceValidIr() {
        for t in templates {
            let ir = t.build()
            XCTAssertEqual(ir.v, 1)
        }
    }

    func testBlogTemplateHasPosts() {
        XCTAssertTrue(blogTemplate().cells.contains { $0.id == "posts" })
    }

    func testSaasTemplateHasBoolCell() {
        XCTAssertTrue(saasTemplate().cells.contains { $0.id == "signedUp" })
    }

    func testStoreEmitsSwiftUI() {
        let code = emit(storeTemplate(), config: .default)
        XCTAssertTrue(code.contains("import SwiftUI"))
        XCTAssertTrue(code.contains("@main"))
        XCTAssertTrue(code.contains("ForEach"))
    }

    func testStoreEmitsReact() {
        let code = emit(storeTemplate(), config: EmitConfig(target: .react))
        XCTAssertTrue(code.contains("export default function App"))
    }

    func testStoreEmitsVaporReact() {
        let code = emitReactVapor(storeTemplate(), config: .default)
        XCTAssertTrue(code.contains("const API = 'http://127.0.0.1:4640'"))
        XCTAssertTrue(code.contains("async function pull"))
    }

    func testStoreGeneratesIntents() {
        let code = emitIntents(storeTemplate())
        XCTAssertTrue(code.contains("import AppIntents"))
    }

    func testStoreGeneratesStoreConfig() {
        let code = emitStore(storeTemplate())
        XCTAssertTrue(code.contains("import StoreKit"))
    }

    func testStoreProductsInitialData() {
        let products = storeTemplate().cells.first { $0.id == "products" }
        guard case .list(_, let items) = products?.initial else {
            return XCTFail("products should have list initial data")
        }
        XCTAssertEqual(items.count, 4)
    }

    // ── Dashboard (parametric metrics) ─────────────────────────────────

    func testDashboardHasMetricsCell() {
        let ir = dashboardTemplate()
        XCTAssertTrue(ir.cells.contains { $0.id == "metrics" })
    }

    func testDashboardHasEachNode() {
        var hasEach = false
        walkNodes(dashboardTemplate().root) { if case .each = $0.k { hasEach = true } }
        XCTAssertTrue(hasEach)
    }

    func testDashboardMetricsInitialData() {
        let metrics = dashboardTemplate().cells.first { $0.id == "metrics" }
        guard case .list(_, let items) = metrics?.initial else {
            return XCTFail("metrics should have list initial data")
        }
        XCTAssertEqual(items.count, 4)
    }

    // ── Chat (input cell) ──────────────────────────────────────────────

    func testChatHasInputCell() {
        XCTAssertTrue(chatTemplate().cells.contains { $0.id == "msgInput" })
    }

    func testChatHasInputNode() {
        var hasInput = false
        walkNodes(chatTemplate().root) { if case .input = $0.k { hasInput = true } }
        XCTAssertTrue(hasInput)
    }

    // ── Fitness (parametric workouts) ─────────────────────────────────

    func testFitnessHasWorkoutsCell() {
        XCTAssertTrue(fitnessTemplate().cells.contains { $0.id == "workouts" })
    }

    func testFitnessHasEachNode() {
        var hasEach = false
        walkNodes(fitnessTemplate().root) { if case .each = $0.k { hasEach = true } }
        XCTAssertTrue(hasEach)
    }

    func testFitnessWorkoutsInitialData() {
        let workouts = fitnessTemplate().cells.first { $0.id == "workouts" }
        guard case .list(_, let items) = workouts?.initial else {
            return XCTFail("workouts should have list initial data")
        }
        XCTAssertEqual(items.count, 3)
    }

    // ── Document template ─────────────────────────────────────────────

    func testDocTemplateIsDocRoot() {
        let ir = docTemplate()
        if case .doc = ir.root.k {
            // pass
        } else {
            XCTFail("Doc template root should be .doc")
        }
    }

    func testDocTemplateHasAllBlockTypes() {
        let ir = docTemplate()
        var kinds: Set<String> = []
        walkNodes(ir.root) { node in
            switch node.k {
            case .heading: kinds.insert("heading")
            case .paragraph: kinds.insert("paragraph")
            case .todo: kinds.insert("todo")
            case .bullet: kinds.insert("bullet")
            case .toggle: kinds.insert("toggle")
            case .divider: kinds.insert("divider")
            case .callout: kinds.insert("callout")
            case .code: kinds.insert("code")
            case .quote: kinds.insert("quote")
            default: break
            }
        }
        XCTAssertEqual(kinds.count, 9, "Doc template should contain all 9 block types")
    }

    func testDocTemplateEmitsSwiftUI() {
        let code = emit(docTemplate(), config: .default)
        XCTAssertTrue(code.contains("import SwiftUI"))
        XCTAssertTrue(code.contains("VStack"))
    }

    func testDocTemplateEmitsReact() {
        let code = emit(docTemplate(), config: EmitConfig(target: .react))
        XCTAssertTrue(code.contains("export default function App"))
        XCTAssertTrue(code.contains("className=\"doc\""))
    }

    func testDocTemplateEmitsFlutter() {
        let code = emit(docTemplate(), config: EmitConfig(target: .flutter))
        XCTAssertTrue(code.contains("Column"))
    }

    // ── Multi-target emission (all templates × all targets) ────────────

    func testAllTemplatesEmitAllTargets() {
        let targets: [Target] = [.swiftUI, .react, .flutter, .metal]
        for t in templates {
            for target in targets {
                let code = emit(t.build(), config: EmitConfig(target: target))
                XCTAssertFalse(code.isEmpty, "\(t.id) should emit non-empty \(target) code")
            }
        }
    }

    // ── Helpers ─────────────────────────────────────────────────────────

    func walkNodes(_ node: Node, _ visit: (Node) -> Void) {
        visit(node)
        switch node.k {
        case .stack(_, _, let kids), .grid(_, _, let kids), .screen(_, let kids), .each(_, let kids), .doc(let kids):
            kids.forEach { walkNodes(Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role), visit) }
        case .toggle(_, _, let kids):
            kids.forEach { walkNodes(Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role), visit) }
        default:
            break
        }
    }
}
