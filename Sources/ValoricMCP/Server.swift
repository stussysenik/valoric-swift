/// MCP server loop — reads JSON-RPC from stdin, writes responses to stdout.
/// Handles initialize, tools/list, tools/call. Everything else returns method-not-found.

import Foundation

let protocolVersion = "2024-11-05"
let serverName = "valoric-mcp"
let serverVersion = "1.0.0"

let registry = ToolRegistry()

/// Run one request, return one response (or nil for notifications).
func handle(_ req: RPCReq) -> RPCResp? {
    switch req.method {
    case "initialize":
        return handleInitialize(req)
    case "initialized":
        // Notification — no response.
        return nil
    case "tools/list":
        return handleToolsList(req)
    case "tools/call":
        return handleToolsCall(req)
    case "resources/list":
        return RPCResp(id: req.id, result: ["resources": []], err: nil)
    case "prompts/list":
        return RPCResp(id: req.id, result: ["prompts": []], err: nil)
    default:
        return RPCResp(id: req.id, result: nil, err: RPCErr.noMethod(req.method))
    }
}

func handleInitialize(_ req: RPCReq) -> RPCResp {
    let result: [String: Any] = [
        "protocolVersion": protocolVersion,
        "capabilities": ["tools": ["listChanged": false]],
        "serverInfo": ["name": serverName, "version": serverVersion]
    ]
    return RPCResp(id: req.id, result: result, err: nil)
}

func handleToolsList(_ req: RPCReq) -> RPCResp {
    let toolJSONs = registry.tools.map { $0.toJSON() }
    return RPCResp(id: req.id, result: ["tools": toolJSONs], err: nil)
}

func handleToolsCall(_ req: RPCReq) -> RPCResp {
    guard let name = req.params["name"] as? String else {
        return RPCResp(id: req.id, result: nil, err: RPCErr.badParams("Missing tool name"))
    }
    let args = (req.params["arguments"] as? [String: Any]) ?? [:]
    let result = registry.call(name, args)

    // Encode the MCPToolResult to a dict for JSON-RPC.
    guard let data = try? JSONEncoder().encode(result),
          let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        return RPCResp(id: req.id, result: nil, err: RPCErr.inner("Failed to encode result"))
    }
    return RPCResp(id: req.id, result: dict, err: nil)
}

/// Main server loop. Reads lines from stdin until EOF.
public func runMCPServer() {
    let stdout = FileHandle.standardOutput
    for line in standardInputByLine() {
        guard !line.isEmpty else { continue }
        guard let req = RPCReq.parse(line) else {
            let resp = RPCResp(id: nil, result: nil, err: RPCErr.parse("Invalid JSON-RPC"))
            writeResponse(resp, to: stdout)
            continue
        }
        if let resp = handle(req) {
            writeResponse(resp, to: stdout)
        }
    }
}

func writeResponse(_ resp: RPCResp, to handle: FileHandle) {
    guard let json = jsonEncode(resp.toJSON()),
          let data = (json + "\n").data(using: .utf8) else { return }
    handle.write(data)
}

/// Lazy line-by-line stdin reader. Uses Swift's readLine for pipe safety.
func standardInputByLine() -> AnySequence<String> {
    AnySequence { AnyIterator { readLine() } }
}
