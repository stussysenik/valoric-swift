/// ValoricMCP tests — protocol parsing, tool dispatch, end-to-end tool calls.
/// Gates the MCP server: every tool must parse, execute, and return valid JSON.

import XCTest
@testable import ValoricMCP
import ValoricKernel
import ValoricIR
import ValoricTemplates

final class MCPTests: XCTestCase {

    // ── JSON-RPC parsing ─────────────────────────────────────────────────

    func testParseValidRequest() {
        let line = #"{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}"#
        let req = RPCReq.parse(line)
        XCTAssertNotNil(req)
        XCTAssertEqual(req?.id, 1)
        XCTAssertEqual(req?.method, "tools/list")
    }

    func testParseInvalidJSON() {
        let req = RPCReq.parse("not json")
        XCTAssertNil(req)
    }

    func testParseMissingMethod() {
        let req = RPCReq.parse(#"{"jsonrpc":"2.0","id":1}"#)
        XCTAssertNil(req)
    }

    // ── Initialize ───────────────────────────────────────────────────────

    func testInitializeReturnsServerInfo() {
        let req = RPCReq(id: 1, method: "initialize", params: [:])
        let resp = handle(req)!
        XCTAssertEqual(resp.id, 1)
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any] else {
            XCTFail("Expected result dict"); return
        }
        XCTAssertEqual(result["protocolVersion"] as? String, "2024-11-05")
        guard let info = result["serverInfo"] as? [String: Any] else {
            XCTFail("Expected serverInfo"); return
        }
        XCTAssertEqual(info["name"] as? String, "valoric-mcp")
    }

    // ── Tools list ───────────────────────────────────────────────────────

    func testToolsListReturnsAllTools() {
        let req = RPCReq(id: 2, method: "tools/list", params: [:])
        let resp = handle(req)!
        XCTAssertEqual(resp.id, 2)
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let tools = result["tools"] as? [[String: Any]] else {
            XCTFail("Expected tools array"); return
        }
        XCTAssertEqual(tools.count, 8)
        let names = tools.compactMap { $0["name"] as? String }
        XCTAssertTrue(names.contains("list_templates"))
        XCTAssertTrue(names.contains("get_template"))
        XCTAssertTrue(names.contains("generate_ir"))
        XCTAssertTrue(names.contains("emit_code"))
        XCTAssertTrue(names.contains("validate_spec"))
        XCTAssertTrue(names.contains("emit_intents"))
        XCTAssertTrue(names.contains("emit_store"))
        XCTAssertTrue(names.contains("fold_events"))
    }

    // ── Tool: list_templates ─────────────────────────────────────────────

    func testListTemplates() {
        let req = toolCall("list_templates", [:])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let content = result["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            XCTFail("Expected content text"); return
        }
        XCTAssertTrue(text.contains("store"))
        XCTAssertTrue(text.contains("portfolio"))
    }

    // ── Tool: get_template ───────────────────────────────────────────────

    func testGetTemplateValid() {
        let req = toolCall("get_template", ["id": "store"])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let content = result["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            XCTFail("Expected content text"); return
        }
        // Should be valid JSON containing IR
        XCTAssertTrue(text.contains("cells") || text.contains("root"))
    }

    func testGetTemplateUnknown() {
        let req = toolCall("get_template", ["id": "nonexistent"])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let isError = result["isError"] as? Bool else {
            XCTFail("Expected isError field"); return
        }
        XCTAssertTrue(isError)
    }

    // ── Tool: generate_ir ────────────────────────────────────────────────

    func testGenerateIR() {
        let req = toolCall("generate_ir", ["brief": "a counter with one button"])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let content = result["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            XCTFail("Expected content text"); return
        }
        XCTAssertTrue(text.contains("root"))
    }

    func testGenerateIRMissingBrief() {
        let req = toolCall("generate_ir", [:])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let isError = result["isError"] as? Bool else {
            XCTFail("Expected isError field"); return
        }
        XCTAssertTrue(isError)
    }

    // ── Tool: emit_code ──────────────────────────────────────────────────

    func testEmitCodeFromBrief() {
        let req = toolCall("emit_code", ["brief": "a counter", "target": "swiftUI"])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let content = result["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            XCTFail("Expected content text"); return
        }
        XCTAssertTrue(text.contains("import SwiftUI"))
    }

    func testEmitCodeFromTemplate() {
        let req = toolCall("emit_code", ["template_id": "store", "target": "react"])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let content = result["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            XCTFail("Expected content text"); return
        }
        XCTAssertTrue(text.contains("export default"))
    }

    func testEmitCodeUnknownTarget() {
        let req = toolCall("emit_code", ["brief": "test", "target": "cobol"])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let isError = result["isError"] as? Bool else {
            XCTFail("Expected isError field"); return
        }
        XCTAssertTrue(isError)
    }

    // ── Tool: validate_spec ──────────────────────────────────────────────

    func testValidateSpecValid() {
        let spec = "# App Test\n## Main\n- Text: Hello"
        let req = toolCall("validate_spec", ["spec": spec])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let content = result["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            XCTFail("Expected content text"); return
        }
        XCTAssertTrue(text.contains("Valid"))
    }

    // ── Tool: emit_intents ───────────────────────────────────────────────

    func testEmitIntents() {
        let req = toolCall("emit_intents", ["template_id": "store"])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
    }

    // ── Tool: emit_store ─────────────────────────────────────────────────

    func testEmitStore() {
        let req = toolCall("emit_store", ["template_id": "store"])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
    }

    // ── Tool: fold_events ────────────────────────────────────────────────

    func testFoldEvents() {
        let eventsJSON = #"[{"seq":1,"t":0,"w":"human","kind":"set","payload":{"path":"n1","fields":{"v":42}}}]"#
        let req = toolCall("fold_events", ["events": eventsJSON])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let content = result["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            XCTFail("Expected content text"); return
        }
        XCTAssertTrue(text.contains("n1"))
        XCTAssertTrue(text.contains("42"))
    }

    func testFoldEventsInvalidJSON() {
        let req = toolCall("fold_events", ["events": "not json"])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let isError = result["isError"] as? Bool else {
            XCTFail("Expected isError field"); return
        }
        XCTAssertTrue(isError)
    }

    // ── Unknown tool ─────────────────────────────────────────────────────

    func testUnknownTool() {
        let req = toolCall("fly_to_moon", [:])
        let resp = handle(req)!
        XCTAssertNil(resp.err)
        guard let result = resp.result as? [String: Any],
              let isError = result["isError"] as? Bool else {
            XCTFail("Expected isError field"); return
        }
        XCTAssertTrue(isError)
    }

    // ── Unknown method ───────────────────────────────────────────────────

    func testUnknownMethod() {
        let req = RPCReq(id: 99, method: "warp_drive", params: [:])
        let resp = handle(req)!
        XCTAssertNotNil(resp.err)
        XCTAssertEqual(resp.err?.code, -32601)
    }

    // ── Notification (no response) ───────────────────────────────────────

    func testNotificationReturnsNil() {
        let req = RPCReq(id: nil, method: "initialized", params: [:])
        let resp = handle(req)
        XCTAssertNil(resp)
    }

    // ── JSON-RPC response encoding ────────────────────────────────────────

    func testResponseEncoding() {
        let resp = RPCResp(id: 1, result: ["ok": true], err: nil)
        let json = jsonEncode(resp.toJSON())
        XCTAssertNotNil(json)
        XCTAssertTrue(json!.contains("\"jsonrpc\":\"2.0\""))
        XCTAssertTrue(json!.contains("\"id\":1"))
    }

    // ── Helpers ──────────────────────────────────────────────────────────

    func toolCall(_ name: String, _ args: [String: Any]) -> RPCReq {
        RPCReq(id: 1, method: "tools/call", params: ["name": name, "arguments": args])
    }
}
