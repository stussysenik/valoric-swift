/// Model Context Protocol — JSON-RPC types and server contract.
/// Minimal, spec-faithful: initialize, tools/list, tools/call.
/// No dependencies beyond Foundation. Cross-platform.

import Foundation

// ── JSON-RPC 2.0 envelope ──────────────────────────────────────────────

struct RPCReq {
    let id: Int?
    let method: String
    let params: [String: Any]

    static func parse(_ line: String) -> RPCReq? {
        guard let data = line.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let method = json["method"] as? String else { return nil }
        let id = json["id"] as? Int
        let params = (json["params"] as? [String: Any]) ?? [:]
        return RPCReq(id: id, method: method, params: params)
    }
}

struct RPCResp {
    let id: Int?
    let result: Any?
    let err: RPCErr?

    func toJSON() -> [String: Any] {
        var d: [String: Any] = ["jsonrpc": "2.0"]
        if let id { d["id"] = id }
        if let result { d["result"] = result }
        if let err { d["error"] = err.toJSON() }
        return d
    }
}

struct RPCErr {
    let code: Int
    let msg: String

    func toJSON() -> [String: Any] { ["code": code, "message": msg] }

    static func parse(_ m: String) -> RPCErr { RPCErr(code: -32700, msg: m) }
    static func badParams(_ m: String) -> RPCErr { RPCErr(code: -32602, msg: m) }
    static func noMethod(_ m: String) -> RPCErr { RPCErr(code: -32601, msg: m) }
    static func inner(_ m: String) -> RPCErr { RPCErr(code: -32603, msg: m) }
}

// ── MCP content ────────────────────────────────────────────────────────

struct MCPContent: Encodable {
    let type: String
    let text: String
}

struct MCPToolResult: Encodable {
    let content: [MCPContent]
    let isError: Bool?

    static func ok(_ text: String) -> MCPToolResult {
        MCPToolResult(content: [MCPContent(type: "text", text: text)], isError: nil)
    }
    static func err(_ text: String) -> MCPToolResult {
        MCPToolResult(content: [MCPContent(type: "text", text: text)], isError: true)
    }
}

// ── MCP tool definition ────────────────────────────────────────────────

struct MCPTool {
    let name: String
    let description: String
    let inputSchema: [String: Any]

    func toJSON() -> [String: Any] {
        ["name": name, "description": description, "inputSchema": inputSchema]
    }
}

// ── JSON helpers ───────────────────────────────────────────────────────

func jsonEncode(_ value: Any) -> String? {
    guard let data = try? JSONSerialization.data(withJSONObject: value) else { return nil }
    return String(data: data, encoding: .utf8)
}

func jsonEncodePretty(_ value: Encodable) -> String? {
    let enc = JSONEncoder()
    enc.outputFormatting = [.sortedKeys, .prettyPrinted]
    guard let data = try? enc.encode(value) else { return nil }
    return String(data: data, encoding: .utf8)
}
