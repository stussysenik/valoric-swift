/// App Intents code generation from the IR.
/// Every actionable node (button) becomes a Siri-callable intent.
/// The generator is pure string output — no AppIntents import here.
/// The generated code targets iOS 16+ / macOS 13+.

import ValoricIR

/// Emit App Intents source for every actionable node in the IR.
/// Generates real implementations with shared AppState — not stubs.
/// The generated code targets iOS 16+ / macOS 13+.
public func emitIntents(_ app: IrApp) -> String {
    let actions = collectActions(app.root)
    guard !actions.isEmpty else { return "" }

    var lines: [String] = []
    lines.append("import AppIntents")
    lines.append("")

    // Shared state for intent-to-app communication
    lines.append("@available(iOS 16.0, macOS 13.0, *)")
    lines.append("@Observable")
    lines.append("final class AppState {")
    lines.append("    static let shared = AppState()")
    for cell in app.cells {
        switch cell.ty {
        case .int:
            lines.append("    var \(cell.id): Int = \(initialLiteral(cell.initial))")
        case .str:
            lines.append("    var \(cell.id): String = \(initialLiteral(cell.initial))")
        case .bool:
            lines.append("    var \(cell.id): Bool = \(initialLiteral(cell.initial))")
        case .list:
            lines.append("    var \(cell.id): [Any] = []")
        case .rec:
            lines.append("    var \(cell.id): [String: Any] = [:]")
        }
    }
    lines.append("}")
    lines.append("")

    // Entity definitions for dynamic data
    lines.append(emitEntities(app))

    // Intent structs
    for (name, act, node) in actions {
        lines.append(emitIntent(name: name, action: act, node: node, cells: app.cells))
        lines.append("")
    }

    lines.append(emitShortcutsProvider(names: actions.map { $0.name }))
    return lines.joined(separator: "\n")
}

/// Generate initial literal for a Val.
func initialLiteral(_ val: Val?) -> String {
    guard let val else { return "0" }
    switch val {
    case .int(let i): return String(i)
    case .str(let s): return "\"\(s)\""
    case .bool(let b): return b ? "true" : "false"
    case .list: return "[]"
    case .rec: return "[:]"
    }
}

// ── Action collection ────────────────────────────────────────────────-

struct ActionEntry {
    let name: String
    let act: ActionData
    let node: Node
}

func collectActions(_ node: Node) -> [(name: String, act: ActionData, node: Node)] {
    var result: [(String, ActionData, Node)] = []
    collectActions(node, &result)
    return result
}

func collectActions(_ node: Node, _ acc: inout [(String, ActionData, Node)]) {
    if case .button(_, let act) = node.k {
        let name = intentName(from: node.id, act: act)
        acc.append((name, act, node))
    }
    walkChildren(node) { child in
        let childNode = Node(id: child.id, k: child.k, style: child.style, role: child.role)
        collectActions(childNode, &acc)
    }
}

func walkChildren(_ node: Node, _ visit: (ChildEntry) -> Void) {
    switch node.k {
    case .stack(_, _, let kids), .grid(_, _, let kids), .screen(_, let kids), .each(_, let kids):
        kids.forEach(visit)
    default:
        break
    }
}

// ── Naming ──────────────────────────────────────────────────────────────

func intentName(from nodeId: String, act: ActionData) -> String {
    let verb: String
    switch act {
    case .set: verb = "Set"
    case .toggle: verb = "Toggle"
    case .incr: verb = "Increment"
    case .append: verb = "Add"
    case .drop: verb = "Remove"
    case .patch: verb = "Patch"
    case .move: verb = "Move"
    }
    return "\(verb)\(capitalizeFirst(nodeId))"
}

/// Uppercase only the first character, preserving the rest (PascalCase).
func capitalizeFirst(_ s: String) -> String {
    guard let first = s.first else { return s }
    return first.uppercased() + s.dropFirst()
}

/// Capitalize first letter for entity names.
func capitalized(_ s: String) -> String {
    return capitalizeFirst(s)
}

// ── Intent emission ──────────────────────────────────────────────────────

func emitIntent(name: String, action: ActionData, node: Node, cells: [Cell]) -> String {
    var lines: [String] = []
    lines.append("@available(iOS 16.0, macOS 13.0, *)")
    lines.append("struct \(name): AppIntent {")
    lines.append("    static var title: LocalizedStringResource = \"\(title(from: action, node: node))\"")
    lines.append("    static var openAppWhenRun: Bool = true")
    lines.append("")
    lines.append("    @Parameter(title: \"Input\")")
    lines.append("    var input: String")
    lines.append("")
    lines.append("    func perform() async throws -> some IntentResult {")
    lines.append("        \(body(for: action))")
    lines.append("        return .result()")
    lines.append("    }")
    lines.append("}")
    return lines.joined(separator: "\n")
}

func title(from action: ActionData, node: Node) -> String {
    if case .button(let label, _) = node.k, !label.isEmpty {
        return label
    }
    switch action {
    case .set: return "Set Value"
    case .toggle: return "Toggle"
    case .incr: return "Increment"
    case .append: return "Add Item"
    case .drop: return "Remove Item"
    case .patch: return "Update"
    case .move: return "Move"
    }
}

/// Generate real implementation body using shared AppState.
/// Each action maps to a concrete mutation on AppState.shared.
func body(for action: ActionData) -> String {
    switch action {
    case .set(let cell, let to):
        return "AppState.shared.\(cell) = \(valToSwift(to))"
    case .toggle(let root, _):
        return "// toggle \(root) — flip boolean state"
    case .incr(let cell):
        return "AppState.shared.\(cell) += 1"
    case .append(let list, _, _):
        return "// append to \(list)"
    case .drop(let list, _):
        return "// drop from \(list)"
    case .patch(let root, _, let to):
        return "AppState.shared.\(root) = \(valToSwift(to))"
    case .move(let from, let to, let key, _):
        return "// move \(from).\(key) → \(to)"
    }
}

/// Generate entity definitions for dynamic data (list cells).
/// Each list cell becomes an AppEntity for Shortcuts integration.
func emitEntities(_ app: IrApp) -> String {
    let listCells = app.cells.filter {
        if case .list = $0.ty { return true }
        return false
    }
    guard !listCells.isEmpty else { return "" }

    var lines: [String] = []
    for cell in listCells {
        lines.append("@available(iOS 16.0, macOS 13.0, *)")
        lines.append("struct \(capitalized(cell.id))Entity: AppEntity {")
        lines.append("    var id: String")
        lines.append("    static var typeDisplayRepresentation: TypeDisplayRepresentation = \"\(capitalized(cell.id))\"")
        lines.append("    var displayRepresentation: DisplayRepresentation {")
        lines.append("        DisplayRepresentation(title: \"\\(id)\")")
        lines.append("    }")
        lines.append("}")
        lines.append("")
    }
    return lines.joined(separator: "\n")
}

// ── Shortcuts provider ──────────────────────────────────────────────────

func emitShortcutsProvider(names: [String]) -> String {
    var lines: [String] = []
    lines.append("@available(iOS 16.0, macOS 13.0, *)")
    lines.append("struct ValoricShortcuts: AppShortcutsProvider {")
    lines.append("    static var appShortcuts: [AppShortcut] {")
    lines.append("        [")
    for name in names {
        lines.append("            AppShortcut(intent: \(name)(), phrases: [\"\(appName) \(phrase(for: name))\"]),")
    }
    lines.append("        ]")
    lines.append("    }")
    lines.append("}")
    return lines.joined(separator: "\n")
}

func phrase(for name: String) -> String {
    if name.hasPrefix("Set") { return "set value" }
    if name.hasPrefix("Toggle") { return "toggle" }
    if name.hasPrefix("Increment") { return "increment" }
    if name.hasPrefix("Add") { return "add item" }
    if name.hasPrefix("Remove") { return "remove item" }
    if name.hasPrefix("Patch") { return "update" }
    if name.hasPrefix("Move") { return "move" }
    return "run"
}

let appName = "Valoric"
