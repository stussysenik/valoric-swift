import XCTest
@testable import ValoricKernel
@testable import ValoricIR
@testable import ValoricTemplates

/// Property tests — proofs over tests where a spec exists.
/// CLAUDE.md: "Property tests for every convergence and replay claim:
///   replay(shuffle(events)) == replay(events)"
final class PropertyTests: XCTestCase {

    // ── Convergence: fold is order-independent ─────────────────────────

    func testFoldIsConvergent() {
        let events = (0..<100).map { i in
            Event(seq: i + 1, t: i, w: .human, kind: .set,
                   payload: Payload(path: "n\(i % 10)", fields: ["v": i]))
        }
        let ordered = fold(events)
        let shuffled = fold(events.shuffled())
        // Same event multiset → same state regardless of order
        XCTAssertEqual(ordered, shuffled)
    }

    func testFoldShuffleInvariant() {
        // Run 50 random shuffles — must all converge
        let events = (0..<200).map { i in
            Event(seq: i + 1, t: i, w: [.human, .golem, .import].randomElement()!,
                   kind: .set,
                   payload: Payload(path: "p\(i % 20)", fields: ["a": i, "b": i * 2]))
        }
        let reference = fold(events)
        for _ in 0..<50 {
            XCTAssertEqual(fold(events.shuffled()), reference)
        }
    }

    func testFoldConcurrentEditsConverge() {
        // Two writers, interleaved — must converge
        let a = (0..<50).map { i in
            Event(seq: i * 2 + 1, t: i, w: .human, kind: .set,
                   payload: Payload(path: "x", fields: ["v": i]))
        }
        let b = (0..<50).map { i in
            Event(seq: i * 2 + 2, t: i, w: .golem, kind: .set,
                   payload: Payload(path: "y", fields: ["v": i]))
        }
        let merged = a + b
        XCTAssertEqual(fold(merged), fold(merged.shuffled()))
    }

    // ── Determinism ───────────────────────────────────────────────────

    func testFoldIsDeterministic() {
        let events = (0..<1000).map { i in
            Event(seq: i + 1, t: i, w: .human, kind: .set,
                   payload: Payload(path: "k\(i)", fields: ["v": i]))
        }
        let a = fold(events)
        let b = fold(events)
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.count, 1000)
    }

    // ── Merge properties ──────────────────────────────────────────────

    func testMergeCommutative() {
        let ancestor: State = ["a": ["x": 1]]
        let a = ["a": ["x": 10]]
        let b = ["a": ["x": 20]]
        XCTAssertEqual(
            merge(ancestor: ancestor, a: a, b: b),
            merge(ancestor: ancestor, a: b, b: a)
        )
    }

    func testMergeIdempotent() {
        let ancestor: State = ["a": ["x": 1]]
        let a = ["a": ["x": 10]]
        let merged = merge(ancestor: ancestor, a: a, b: ancestor)
        XCTAssertEqual(merged, a)
    }

    // ── Op properties ─────────────────────────────────────────────────

    func testApplyInvertRoundTrip() {
        let op = Op(id: "1", name: "set",
                    fwd: ["a": ["x": 42]], inv: ["a": ["x": 0]],
                    from: 0, to: 1)
        let original: State = ["a": ["x": 0]]
        let applied = applyOp(original, op)
        XCTAssertEqual(applied["a"]?["x"], 42)
        let reverted = applyOp(applied, invert(op))
        XCTAssertEqual(reverted, original)
    }

    func testCoalesceAssociative() {
        let a = Op(id: "1", name: "s", fwd: ["p": ["x": 1]], inv: ["p": ["x": 0]], from: 0, to: 1)
        let b = Op(id: "2", name: "s", fwd: ["p": ["y": 2]], inv: ["p": ["y": 0]], from: 1, to: 2)
        let c = Op(id: "3", name: "s", fwd: ["p": ["z": 3]], inv: ["p": ["z": 0]], from: 2, to: 3)
        let ab_c = coalesce(coalesce(a, b), c)
        let a_bc = coalesce(a, coalesce(b, c))
        XCTAssertEqual(ab_c.fwd, a_bc.fwd)
    }

    // ── Canonical properties ──────────────────────────────────────────

    func testCanonicalDeterministic() {
        let json = Json.object([
            "z": Json.int(1),
            "a": Json.int(2),
            "m": Json.object(["b": Json.int(1), "a": Json.int(2)])
        ])
        let a = serialize(json)
        let b = serialize(json)
        XCTAssertEqual(a, b)
        // Keys sorted
        XCTAssertTrue(a.hasPrefix("{\"a\":2,\"m\":{\"a\":2,\"b\":1},\"z\":1}"))
    }

    func testSHA256KnownVectors() {
        XCTAssertEqual(sha256String(""), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        XCTAssertEqual(sha256String("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    // ── Grammar properties ────────────────────────────────────────────

    func testValidateStateNoFalsePositives() {
        // Any state produced by fold with non-negative values must validate
        let events = (0..<50).map { i in
            Event(seq: i + 1, t: i, w: .human, kind: .set,
                   payload: Payload(path: "n\(i)", fields: ["v": i]))
        }
        let state = fold(events)
        XCTAssertNoThrow(try validateState(state))
    }

    // ── History properties ────────────────────────────────────────────

    func testVersionHashDeterministic() {
        let state: State = ["a": ["x": 1], "b": ["y": 2]]
        let v1 = Version(id: "v1", seq: 1, parent: nil, state: state)
        let v2 = Version(id: "v1", seq: 1, parent: nil, state: state)
        XCTAssertEqual(v1.hash, v2.hash)
    }

    // ── Relay properties ──────────────────────────────────────────────

    func testRelaySyncIdempotent() {
        var local = Log(events: [
            Event(seq: 1, t: 1, w: .human, kind: .set, payload: Payload(path: "a", fields: ["x": 1])),
            Event(seq: 2, t: 2, w: .human, kind: .set, payload: Payload(path: "b", fields: ["y": 2])),
        ])
        let response = SyncResponse(projectId: "p1", events: [
            Event(seq: 1, t: 1, w: .human, kind: .set, payload: Payload(path: "a", fields: ["x": 1])),
            Event(seq: 2, t: 2, w: .human, kind: .set, payload: Payload(path: "b", fields: ["y": 2])),
        ], head: 2)
        applySync(local: &local, response: response)
        // Same count — no duplicates added
        XCTAssertEqual(local.count, 2)
    }

    // ── Metal emission ──────────────────────────────────────────────────

    func testEmitMetalContainsShaderSurface() {
        let shader = ChildEntry(id: "shd", pos: "0", k: .shader(pipeline: "particle", threads: "16"))
        let inc = ChildEntry(id: "inc", pos: "1", k: .button(label: "+", act: .incr(cell: "count")))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: [shader, inc]))
        let app = IrApp(v: 1, cells: [Cell(id: "count", ty: .int, initial: .int(0))], edges: [], root: root)
        let code = emit(app, config: EmitConfig(target: .metal, includePreview: true))
        XCTAssertTrue(code.contains("MTKShaderView(pipeline: \"particle\")"))
        XCTAssertTrue(code.contains("MTKView"))
        XCTAssertTrue(code.contains("UIViewRepresentable"))
        XCTAssertTrue(code.contains("import MetalKit"))
        XCTAssertTrue(code.contains("import Metal"))
    }

    func testEmitMetalContainsShaderSource() {
        let shader = Node(id: "shd", k: .shader(pipeline: "default", threads: "16"))
        let app = IrApp(v: 1, cells: [], edges: [], root: shader)
        let shaderCode = emitMetalShader(shader)
        XCTAssertTrue(shaderCode.contains("#include <metal_stdlib>"))
        XCTAssertTrue(shaderCode.contains("vertex VertexOut vertexMain"))
        XCTAssertTrue(shaderCode.contains("fragment float4 fragmentMain"))
    }

    func testEmitMetalEmptyCellsNoState() {
        let shader = Node(id: "shd", k: .shader(pipeline: "default", threads: "16"))
        let app = IrApp(v: 1, cells: [], edges: [], root: shader)
        let code = emit(app, config: EmitConfig(target: .metal, includePreview: false))
        XCTAssertFalse(code.contains("@State"))
    }

    // ── Vapor-styled React emission ────────────────────────────────────

    func testEmitReactVaporContainsSyncClient() {
        let cell = Cell(id: "count", ty: .int, initial: .int(0))
        let btn = ChildEntry(id: "inc", pos: "0", k: .button(label: "+1", act: .incr(cell: "count")))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: [btn]))
        let app = IrApp(v: 1, cells: [cell], edges: [], root: root)
        let code = emitReactVapor(app, config: .default)
        XCTAssertTrue(code.contains("const API = 'http://127.0.0.1:4640'"))
        XCTAssertTrue(code.contains("async function pull"))
        XCTAssertTrue(code.contains("async function push"))
        XCTAssertTrue(code.contains("async function checkout"))
        XCTAssertTrue(code.contains("const [count, setCount] = useState(0)"))
    }

    func testEmitReactVaporEmptyCells() {
        let root = Node(id: "root", k: .stack(dir: .v, gap: .page, kids: []))
        let app = IrApp(v: 1, cells: [], edges: [], root: root)
        let code = emitReactVapor(app, config: .default)
        XCTAssertTrue(code.contains("const API = 'http://127.0.0.1:4640'"))
        XCTAssertFalse(code.contains("useState"))
    }

    // ── Multi-page navigation ─────────────────────────────────────────

    func testIsMultiScreenDetectsScreens() {
        let ir = ValoricTemplates.storeNavTemplate()
        XCTAssertTrue(isMultiScreen(ir))
    }

    func testIsMultiScreenSinglePage() {
        let ir = ValoricTemplates.storeTemplate()
        XCTAssertFalse(isMultiScreen(ir))
    }

    func testNavCellIsNotRouteCell() {
        let ir = ValoricTemplates.storeNavTemplate()
        let nav = findNavCell(ir)
        XCTAssertNotNil(nav)
        XCTAssertEqual(nav, "view")
    }

    func testMultiScreenEmitsRouter() {
        let ir = ValoricTemplates.storeNavTemplate()
        let code = emit(ir, config: .default)
        XCTAssertTrue(code.contains("switch view"))
        XCTAssertTrue(code.contains("case \"home\""))
        XCTAssertTrue(code.contains("case \"detail\""))
        XCTAssertTrue(code.contains("case \"cart\""))
    }

    func testMultiScreenEmitsNavigationButtons() {
        let ir = ValoricTemplates.storeNavTemplate()
        let code = emit(ir, config: .default)
        XCTAssertTrue(code.contains("view = \"detail\""))
        XCTAssertTrue(code.contains("view = \"cart\""))
        XCTAssertTrue(code.contains("view = \"home\""))
    }

    func testSinglePageNoRouter() {
        let ir = ValoricTemplates.storeTemplate()
        let code = emit(ir, config: .default)
        XCTAssertFalse(code.contains("switch view"))
    }

    func testReactMultiScreenEmitsRouter() {
        let ir = ValoricTemplates.storeNavTemplate()
        let code = emit(ir, config: EmitConfig(target: .react))
        XCTAssertTrue(code.contains("switch (view)"))
        XCTAssertTrue(code.contains("case \"home\""))
    }
}
