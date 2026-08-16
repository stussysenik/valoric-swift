import XCTest
@testable import ValoricIR
@testable import ValoricIntents
@testable import ValoricStore
@testable import ValoricTemplates

final class TemplateTests: XCTestCase {

    func testTemplateCount() {
        XCTAssertEqual(templates.count, 6)
    }

    func testTemplateIds() {
        XCTAssertEqual(templates.map { $0.id }, ["store", "storeNav", "portfolio", "restaurant", "saas", "blog"])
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
            XCTAssertGreaterThan(ir.cells.count, 0, "\(t.id) should have cells")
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

    // ── Helpers ─────────────────────────────────────────────────────────

    func walkNodes(_ node: Node, _ visit: (Node) -> Void) {
        visit(node)
        switch node.k {
        case .stack(_, _, let kids), .grid(_, _, let kids), .screen(_, let kids), .each(_, let kids):
            kids.forEach { walkNodes(Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role), visit) }
        default:
            break
        }
    }
}
