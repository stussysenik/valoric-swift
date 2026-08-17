/// Valoric MCP tools — the server's capability surface.
/// Each tool wraps a Valoric operation: templates, generate, emit, intents, store.
/// Pure string-in, string-out. No side effects beyond what Valoric already does.

import Foundation
import ValoricKernel
import ValoricIR
import ValoricIntents
import ValoricStore
import ValoricTemplates

/// The tool registry. One tool per capability, each with a JSON Schema.
struct ToolRegistry {
    let tools: [MCPTool] = [
        MCPTool(
            name: "list_templates",
            description: "List all available Valoric app templates (store, portfolio, restaurant, saas, blog, storeNav).",
            inputSchema: ["type": "object", "properties": [:], "required": []]
        ),
        MCPTool(
            name: "get_template",
            description: "Get the IR for a template by ID.",
            inputSchema: [
                "type": "object",
                "properties": ["id": ["type": "string", "description": "Template id (store, portfolio, restaurant, saas, blog, storeNav)"]],
                "required": ["id"]
            ]
        ),
        MCPTool(
            name: "generate_ir",
            description: "Generate IR from a text brief using the Golem proposal engine.",
            inputSchema: [
                "type": "object",
                "properties": ["brief": ["type": "string", "description": "e.g. \"a counter with one button that adds one\""]],
                "required": ["brief"]
            ]
        ),
        MCPTool(
            name: "emit_code",
            description: "Emit source code for a target platform. Provide brief OR template_id.",
            inputSchema: [
                "type": "object",
                "properties": [
                    "brief": ["type": "string", "description": "Brief to generate from (optional if template_id given)"],
                    "template_id": ["type": "string", "description": "Template id to emit from (optional if brief given)"],
                    "target": ["type": "string", "description": "swiftUI, react, flutter, metal", "default": "swiftUI"]
                ],
                "required": []
            ]
        ),
        MCPTool(
            name: "validate_spec",
            description: "Validate a DESIGN.md spec string. Returns pass/fail with named refusals.",
            inputSchema: [
                "type": "object",
                "properties": ["spec": ["type": "string", "description": "A DESIGN.md formatted spec"]],
                "required": ["spec"]
            ]
        ),
        MCPTool(
            name: "emit_intents",
            description: "Emit App Intents (Siri Shortcuts) code from a template.",
            inputSchema: [
                "type": "object",
                "properties": ["template_id": ["type": "string", "description": "Template id"]],
                "required": ["template_id"]
            ]
        ),
        MCPTool(
            name: "emit_store",
            description: "Emit StoreKit B2B configuration from a template.",
            inputSchema: [
                "type": "object",
                "properties": ["template_id": ["type": "string", "description": "Template id"]],
                "required": ["template_id"]
            ]
        ),
        MCPTool(
            name: "fold_events",
            description: "Fold an event log (JSON array of events) to current state.",
            inputSchema: [
                "type": "object",
                "properties": ["events": ["type": "string", "description": "JSON array of event objects"]],
                "required": ["events"]
            ]
        ),
    ]

    /// Dispatch a tool call by name.
    func call(_ name: String, _ args: [String: Any]) -> MCPToolResult {
        switch name {
        case "list_templates": return listTemplates()
        case "get_template": return getTemplate(args)
        case "generate_ir": return generateIR(args)
        case "emit_code": return emitCode(args)
        case "validate_spec": return validateSpec(args)
        case "emit_intents": return emitIntents(args)
        case "emit_store": return emitStore(args)
        case "fold_events": return foldEvents(args)
        default: return .err("Unknown tool: \(name)")
        }
    }
}

// ── Tool implementations ───────────────────────────────────────────────

func listTemplates() -> MCPToolResult {
    var lines: [String] = []
    for t in templates {
        lines.append("- \(t.id): \(t.name) — \(t.description) [\(t.category)]")
    }
    return .ok(lines.joined(separator: "\n"))
}

func getTemplate(_ args: [String: Any]) -> MCPToolResult {
    guard let id = args["id"] as? String else { return .err("Missing required: id") }
    guard let t = template(id: id) else { return .err("Unknown template: \(id)") }
    let ir = t.build()
    guard let data = try? JSONEncoder().encode(ir),
          let json = String(data: data, encoding: .utf8) else {
        return .err("Failed to encode IR")
    }
    return .ok(json)
}

func generateIR(_ args: [String: Any]) -> MCPToolResult {
    guard let brief = args["brief"] as? String else { return .err("Missing required: brief") }
    let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [])))
    let golem = Golem()
    let (proposal, result) = golem.generate(brief: brief, current: empty)
    if result.passed {
        let ir = golem.apply(proposal, to: empty)
        guard let data = try? JSONEncoder().encode(ir),
              let json = String(data: data, encoding: .utf8) else {
            return .err("Failed to encode IR")
        }
        return .ok(json)
    } else {
        return .err("Golem refused: \(result.refusals.map { $0.render }.joined(separator: ", "))")
    }
}

func emitCode(_ args: [String: Any]) -> MCPToolResult {
    let targetStr = args["target"] as? String ?? "swiftUI"
    let target: Target
    switch targetStr.lowercased() {
    case "swiftui", "swift": target = .swiftUI
    case "react": target = .react
    case "flutter": target = .flutter
    case "metal": target = .metal
    default: return .err("Unknown target: \(targetStr). Use: swiftUI, react, flutter, metal")
    }

    var ir: IrApp?
    if let brief = args["brief"] as? String {
        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [])))
        let golem = Golem()
        let (proposal, result) = golem.generate(brief: brief, current: empty)
        if result.passed { ir = golem.apply(proposal, to: empty) }
    } else if let id = args["template_id"] as? String {
        guard let t = template(id: id) else { return .err("Unknown template: \(id)") }
        ir = t.build()
    }

    guard let app = ir else { return .err("Provide brief or template_id") }
    let code = emit(app, config: EmitConfig(target: target))
    return .ok(code)
}

func validateSpec(_ args: [String: Any]) -> MCPToolResult {
    guard let spec = args["spec"] as? String else { return .err("Missing required: spec") }
    do {
        let parsed = try parseSpec(spec)
        try validateSpec(parsed)
        return .ok("Valid: \(parsed.sections.count) sections, \(parsed.appName)")
    } catch let r as Refusal {
        return .err("Refusal: \(r.render)")
    } catch {
        return .err("Error: \(error)")
    }
}

func emitIntents(_ args: [String: Any]) -> MCPToolResult {
    guard let id = args["template_id"] as? String else { return .err("Missing required: template_id") }
    guard let t = template(id: id) else { return .err("Unknown template: \(id)") }
    let ir = t.build()
    let code = emitIntents(ir)
    return code.isEmpty ? .ok("No actionable nodes.") : .ok(code)
}

func emitStore(_ args: [String: Any]) -> MCPToolResult {
    guard let id = args["template_id"] as? String else { return .err("Missing required: template_id") }
    guard let t = template(id: id) else { return .err("Unknown template: \(id)") }
    let ir = t.build()
    let code = emitStore(ir)
    return code.isEmpty ? .ok("No checkout nodes.") : .ok(code)
}

func foldEvents(_ args: [String: Any]) -> MCPToolResult {
    guard let eventsJSON = args["events"] as? String,
          let data = eventsJSON.data(using: .utf8),
      let events = try? JSONDecoder().decode([Event].self, from: data) else {
        return .err("Invalid events JSON")
    }
    let state = fold(events)
    let json = stateToJson(state)
    return .ok(serialize(json))
}
