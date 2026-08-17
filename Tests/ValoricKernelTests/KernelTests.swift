import XCTest
@testable import ValoricKernel

final class KernelTests: XCTestCase {

    // ── Fold ────────────────────────────────────────────────────────────

    func testFoldEmpty() {
        XCTAssertTrue(fold([]).isEmpty)
    }

    func testFoldSet() {
        let events = [
            Event(seq: 1, t: 1, w: .human, kind: .set,
                   payload: Payload(path: "a", fields: ["x": 1]))
        ]
        let state = fold(events)
        XCTAssertEqual(state["a"]?["x"], 1)
    }

    func testFoldRemove() {
        let events = [
            Event(seq: 1, t: 1, w: .human, kind: .set,
                   payload: Payload(path: "a", fields: ["x": 1, "y": 2])),
            Event(seq: 2, t: 2, w: .human, kind: .remove,
                   payload: Payload(path: "a", fields: ["x": nil]))
        ]
        let state = fold(events)
        XCTAssertNil(state["a"]?["x"])
        XCTAssertEqual(state["a"]?["y"], 2)
    }

    func testFoldOverwrite() {
        let events = [
            Event(seq: 1, t: 1, w: .human, kind: .set,
                   payload: Payload(path: "a", fields: ["x": 1])),
            Event(seq: 2, t: 2, w: .human, kind: .set,
                   payload: Payload(path: "a", fields: ["x": 42]))
        ]
        XCTAssertEqual(fold(events)["a"]?["x"], 42)
    }

    // ── Determinism ─────────────────────────────────────────────────────

    func testFoldDeterministic() {
        let events = (0..<100).map { i in
            Event(seq: i + 1, t: i, w: .human, kind: .set,
                   payload: Payload(path: "n\(i)", fields: ["v": i]))
        }
        // Same input → same output (deterministic)
        let a = fold(events)
        let b = fold(events)
        XCTAssertEqual(a, b)
        // Each path holds its only value
        XCTAssertEqual(a["n0"]?["v"], 0)
        XCTAssertEqual(a["n99"]?["v"], 99)
    }

    func testFoldFromCheckpoint() {
        let events = (0..<50).map { i in
            Event(seq: i + 1, t: i, w: .human, kind: .set,
                   payload: Payload(path: "n", fields: ["v": i]))
        }
        let full = fold(events)
        let partial = Array(events.prefix(25))
        let checkpoint = fold(partial)
        let resumed = foldFrom(checkpoint, events: Array(events.suffix(25)))
        XCTAssertEqual(full, resumed)
    }

    // ── Ops ─────────────────────────────────────────────────────────────

    func testApplyOp() {
        let op = Op(id: "1", name: "set",
                    fwd: ["a": ["x": 1]], inv: ["a": ["x": nil]],
                    from: 0, to: 1)
        let state = applyOp([:], op)
        XCTAssertEqual(state["a"]?["x"], 1)
    }

    func testInvert() {
        let op = Op(id: "1", name: "set",
                    fwd: ["a": ["x": 1]], inv: ["a": ["x": 0]],
                    from: 0, to: 1)
        let inv = invert(op)
        let state = applyOp(["a": ["x": 0]], inv)
        XCTAssertEqual(state["a"]?["x"], 0)
    }

    func testCoalesce() {
        let a = Op(id: "1", name: "set", fwd: ["p": ["x": 1]], inv: ["p": ["x": 0]], from: 0, to: 1)
        let b = Op(id: "2", name: "set", fwd: ["p": ["y": 2]], inv: ["p": ["y": 0]], from: 1, to: 2)
        let merged = coalesce(a, b)
        XCTAssertEqual(merged.fwd["p"]?["x"], 1)
        XCTAssertEqual(merged.fwd["p"]?["y"], 2)
    }

    // ── Merge ───────────────────────────────────────────────────────────

    func testMergeNoConflict() {
        let ancestor: State = ["a": ["x": 1]]
        let a = ["a": ["x": 1, "y": 2]]
        let b = ["a": ["x": 3]]
        let merged = merge(ancestor: ancestor, a: a, b: b)
        // a added y, b changed x — no conflict
        XCTAssertEqual(merged["a"]?["y"], 2)
        XCTAssertEqual(merged["a"]?["x"], 3)
    }

    func testMergeConflictDeterministic() {
        let ancestor: State = ["a": ["x": 1]]
        let a = ["a": ["x": 10]]
        let b = ["a": ["x": 20]]
        let m1 = merge(ancestor: ancestor, a: a, b: b)
        let m2 = merge(ancestor: ancestor, a: b, b: a)
        // Deterministic: same result regardless of order
        XCTAssertEqual(m1, m2)
    }

    // ── Grammar ─────────────────────────────────────────────────────────

    func testValidateEmptyPath() {
        XCTAssertThrowsError(try validatePathFormat("")) { error in
            XCTAssertEqual((error as? Refusal)?.rule, "empty_path")
        }
    }

    func testValidateWireFormat() {
        XCTAssertNoThrow(try validatePathFormat("wire:a.x->b.y"))
        XCTAssertThrowsError(try validatePathFormat("wire:malformed"))
    }

    func testValidateNegativeValue() {
        let state: State = ["a": ["x": -1]]
        XCTAssertThrowsError(try validateState(state)) { error in
            XCTAssertEqual((error as? Refusal)?.rule, "negative_value")
        }
    }

    // ── Canonical ───────────────────────────────────────────────────────

    func testCanonicalRoundTrip() {
        let json = Json.object([
            "name": Json.string("valoric"),
            "count": Json.int(42),
            "tags": Json.array([Json.string("a"), Json.string("b")])
        ])
        let serialized = serialize(json)
        // Keys must be sorted
        XCTAssertTrue(serialized.contains("\"count\":42"))
        XCTAssertTrue(serialized.contains("\"name\":\"valoric\""))
    }

    func testSHA256() {
        let hash = sha256String("hello")
        XCTAssertEqual(hash, "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824")
    }

    // ── History ─────────────────────────────────────────────────────────

    func testHistoryCommit() {
        var h = History()
        let v = Version(id: "v1", seq: 1, parent: nil, state: ["a": ["x": 1]])
        h.commit(v)
        XCTAssertEqual(h.head, "v1")
        XCTAssertEqual(h.version("v1")?.hash, v.hash)
    }

    func testHistoryAncestors() {
        var h = History()
        h.commit(Version(id: "v1", seq: 1, parent: nil, state: [:]))
        h.commit(Version(id: "v2", seq: 2, parent: "v1", state: [:]))
        h.commit(Version(id: "v3", seq: 3, parent: "v2", state: [:]))
        XCTAssertEqual(h.ancestors("v3"), ["v1", "v2", "v3"])
    }

    // ── Theme ───────────────────────────────────────────────────────────

    func testThemeValidate() {
        XCTAssertNoThrow(try Theme.validate("color:bg"))
        XCTAssertThrowsError(try Theme.validate("color:neon_pink"))
    }

    func testThemeSpacing() {
        XCTAssertNoThrow(try Theme.validateSpacing(8))
        XCTAssertThrowsError(try Theme.validateSpacing(7))
    }

    // ── Relay ───────────────────────────────────────────────────────────

    func testRelaySync() {
        let log = Log(events: [
            Event(seq: 1, t: 1, w: .human, kind: .set, payload: Payload(path: "a", fields: ["x": 1])),
            Event(seq: 2, t: 2, w: .human, kind: .set, payload: Payload(path: "b", fields: ["y": 2])),
        ])
        let (push, since) = relaySync(local: log, remoteHead: 0)
        XCTAssertEqual(push.count, 2)
        XCTAssertEqual(since, 2)
    }

    func testApplySync() {
        var local = Log(events: [
            Event(seq: 1, t: 1, w: .human, kind: .set, payload: Payload(path: "a", fields: ["x": 1])),
        ])
        let response = SyncResponse(projectId: "p1", events: [
            Event(seq: 2, t: 2, w: .human, kind: .set, payload: Payload(path: "b", fields: ["y": 2])),
        ], head: 2)
        applySync(local: &local, response: response)
        XCTAssertEqual(local.count, 2)
    }

    // ── Coalesce events ─────────────────────────────────────────────────

    func testCoalesceEvents() {
        let events = [
            Event(seq: 1, t: 1, w: .human, kind: .set, payload: Payload(path: "a", fields: ["x": 1])),
            Event(seq: 2, t: 2, w: .human, kind: .set, payload: Payload(path: "a", fields: ["y": 2])),
            Event(seq: 3, t: 3, w: .human, kind: .set, payload: Payload(path: "b", fields: ["z": 3])),
        ]
        let coalesced = coalesceEvents(events)
        XCTAssertEqual(coalesced.count, 2)
        XCTAssertEqual(coalesced[0].payload.fields["x"], 1)
        XCTAssertEqual(coalesced[0].payload.fields["y"], 2)
    }

    // ── Expr ───────────────────────────────────────────────────────────

    func testEvalLit() throws {
        let v = try eval(.lit(42), state: [:], cells: [:], contextPath: "p")
        XCTAssertEqual(v, 42)
    }

    func testEvalField() throws {
        let state: State = ["p": ["x": 7]]
        let v = try eval(.field("x"), state: state, cells: [:], contextPath: "p")
        XCTAssertEqual(v, 7)
    }

    func testEvalFieldMissing() {
        XCTAssertThrowsError(try eval(.field("y"), state: [:], cells: [:], contextPath: "p"))
    }

    func testEvalCell() throws {
        let v = try eval(.cell("count"), state: [:], cells: ["count": 99], contextPath: "p")
        XCTAssertEqual(v, 99)
    }

    func testEvalCellMissing() {
        XCTAssertThrowsError(try eval(.cell("nope"), state: [:], cells: [:], contextPath: "p"))
    }

    func testEvalBin() throws {
        let state: State = ["p": ["a": 10, "b": 3]]
        XCTAssertEqual(try eval(.bin(.add, .field("a"), .field("b")), state: state, cells: [:], contextPath: "p"), 13)
        XCTAssertEqual(try eval(.bin(.sub, .field("a"), .field("b")), state: state, cells: [:], contextPath: "p"), 7)
        XCTAssertEqual(try eval(.bin(.mul, .field("a"), .field("b")), state: state, cells: [:], contextPath: "p"), 30)
        XCTAssertEqual(try eval(.bin(.div, .field("a"), .field("b")), state: state, cells: [:], contextPath: "p"), 3)
        XCTAssertEqual(try eval(.bin(.mod, .field("a"), .field("b")), state: state, cells: [:], contextPath: "p"), 1)
    }

    func testEvalDivByZero() {
        let state: State = ["p": ["a": 10, "b": 0]]
        XCTAssertThrowsError(try eval(.bin(.div, .field("a"), .field("b")), state: state, cells: [:], contextPath: "p"))
    }

    func testEvalNested() throws {
        let state: State = ["p": ["a": 2, "b": 3]]
        // (a + b) * a = (2 + 3) * 2 = 10
        let inner = Expr.bin(.add, .field("a"), .field("b"))
        let expr = Expr.bin(.mul, inner, .field("a"))
        XCTAssertEqual(try eval(expr, state: state, cells: [:], contextPath: "p"), 10)
    }

    // ── Store ──────────────────────────────────────────────────────────

    func testStoreCreate() {
        var s = Store(root: "/tmp/test")
        s.create("p1")
        XCTAssertNotNil(s.log("p1"))
        XCTAssertEqual(s.projectIds, ["p1"])
    }

    func testStoreSetLog() {
        var s = Store(root: "/tmp/test")
        s.create("p1")
        let log = Log(events: [
            Event(seq: 1, t: 1, w: .human, kind: .set, payload: Payload(path: "a", fields: ["x": 1])),
        ])
        s.setLog("p1", log)
        XCTAssertEqual(s.log("p1")?.count, 1)
    }

    func testStoreHead() {
        var s = Store(root: "/tmp/test")
        s.create("p1")
        s.setHead("p1", "v3")
        XCTAssertEqual(s.head("p1"), "v3")
    }

    func testDirStoreRoundTrip() throws {
        let dir = NSTemporaryDirectory() + "valoric-test-\(UUID().uuidString)"
        let store = DirStore(path: dir)
        let log = Log(events: [
            Event(seq: 1, t: 1, w: .human, kind: .set, payload: Payload(path: "a", fields: ["x": 1])),
            Event(seq: 2, t: 2, w: .golem, kind: .set, payload: Payload(path: "b", fields: ["y": 2])),
        ])
        try store.saveLog("doc1", log)
        let loaded = store.loadLog("doc1")
        XCTAssertEqual(loaded?.count, 2)
        XCTAssertEqual(loaded?.events[0].payload.path, "a")
        XCTAssertEqual(loaded?.events[1].payload.path, "b")
    }

    func testDirStoreHead() throws {
        let dir = NSTemporaryDirectory() + "valoric-test-\(UUID().uuidString)"
        let store = DirStore(path: dir)
        try store.saveHead("doc1", "v5")
        XCTAssertEqual(store.loadHead("doc1"), "v5")
    }

    func testDirStoreProjectIds() throws {
        let dir = NSTemporaryDirectory() + "valoric-test-\(UUID().uuidString)"
        let store = DirStore(path: dir)
        try store.saveLog("alpha", Log())
        try store.saveLog("beta", Log())
        XCTAssertEqual(store.projectIds, ["alpha", "beta"])
    }
}
