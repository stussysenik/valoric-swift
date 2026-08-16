import XCTest
@testable import ValoricIR
@testable import ValoricStore

final class StoreTests: XCTestCase {

    func testEmitStoreEmptyApp() {
        let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [])))
        let code = emitStore(app)
        XCTAssertEqual(code, "")
    }

    func testEmitStoreSingleCheckout() {
        let checkout = Node(id: "buyPro", k: .checkout(label: "Buy Pro", list: "items"))
        let app = IrApp(v: 1, cells: [], edges: [], root: checkout)
        let code = emitStore(app)
        XCTAssertTrue(code.contains("import StoreKit"))
        XCTAssertTrue(code.contains("struct ValoricStore"))
        XCTAssertTrue(code.contains("Product(id: \"buyPro\""))
        XCTAssertTrue(code.contains("title: \"Buy Pro\""))
    }

    func testEmitStoreMultipleCheckouts() {
        let c1 = ChildEntry(id: "buyPro", pos: "0", k: .checkout(label: "Buy Pro", list: "items"))
        let c2 = ChildEntry(id: "buyTeam", pos: "1", k: .checkout(label: "Buy Team", list: "items"))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: [c1, c2]))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let code = emitStore(app)
        XCTAssertTrue(code.contains("\"buyPro\""))
        XCTAssertTrue(code.contains("\"buyTeam\""))
        XCTAssertTrue(code.contains("Buy Pro"))
        XCTAssertTrue(code.contains("Buy Team"))
    }

    func testEmitStoreNestedCheckout() {
        let inner = ChildEntry(id: "buy", pos: "0", k: .checkout(label: "Buy", list: "cart"))
        let stack = ChildEntry(id: "group", pos: "0", k: .stack(dir: .h, gap: .inline, kids: [inner]))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [stack]))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let code = emitStore(app)
        XCTAssertTrue(code.contains("\"buy\""))
        XCTAssertTrue(code.contains("Buy"))
    }

    func testB2BConfigEmpty() {
        let app = IrApp(v: 1, cells: [], edges: [], root: Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [])))
        let json = emitB2BConfig(app)
        XCTAssertEqual(json, "{}")
    }

    func testB2BConfigSingleCheckout() {
        let checkout = Node(id: "buyPro", k: .checkout(label: "Buy Pro", list: "items"))
        let app = IrApp(v: 1, cells: [], edges: [], root: checkout)
        let json = emitB2BConfig(app)
        XCTAssertTrue(json.contains("\"buyPro\""))
        XCTAssertTrue(json.contains("\"productType\": \"B2B\""))
        XCTAssertTrue(json.contains("\"businessTrader\": true"))
        XCTAssertTrue(json.contains("\"bundleId\": \"ai.valoric.buyPro\""))
        XCTAssertTrue(json.contains("\"Buy Pro\""))
    }

    func testB2BConfigMultipleCheckouts() {
        let c1 = ChildEntry(id: "buyPro", pos: "0", k: .checkout(label: "Buy Pro", list: "items"))
        let c2 = ChildEntry(id: "buyTeam", pos: "1", k: .checkout(label: "Buy Team", list: "items"))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: [c1, c2]))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let json = emitB2BConfig(app)
        XCTAssertTrue(json.contains("buyPro"))
        XCTAssertTrue(json.contains("buyTeam"))
    }
}
