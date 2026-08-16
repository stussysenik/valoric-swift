/// Multi-page router emission.
/// Reuses `screen` node + `set` action — no new algebra cases.
/// Convention: screen(at: routeCell, kids: []) where routeCell.str initial = route name.
/// Navigation: .set(cell: routeCell, to: .str("targetRoute"))

// ── Screen collection ─────────────────────────────────────────────────

func collectScreens(_ node: Node) -> [Node] {
    var result: [Node] = []
    walkScreens(node, &result)
    return result
}

func walkScreens(_ node: Node, _ acc: inout [Node]) {
    if case .screen = node.k { acc.append(node) }
    walkChildren(node) { child in
        walkScreens(Node(id: child.id, k: child.k, style: child.style, role: child.role), &acc)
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

// ── Route detection ───────────────────────────────────────────────────

func routeName(for screen: Node, cells: [Cell]) -> String {
    guard case .screen(let at, _) = screen.k else { return "unknown" }
    if let cell = cells.first(where: { $0.id == at }), case .str(let initial) = cell.initial {
        return initial
    }
    return at
}

func findNavCell(_ app: IrApp) -> CellId? {
    for screen in collectScreens(app.root) {
        if case .screen(let at, _) = screen.k,
           let cell = app.cells.first(where: { $0.id == at }),
           cell.ty == .str { return at }
    }
    return app.cells.first(where: { $0.ty == .str })?.id
}

public func isMultiScreen(_ app: IrApp) -> Bool {
    collectScreens(app.root).count > 1
}

// ── SwiftUI router ────────────────────────────────────────────────────

func emitSwiftUIRouter(_ app: IrApp, config: EmitConfig) -> String {
    let screens = collectScreens(app.root)
    let navCell = findNavCell(app) ?? "view"
    var lines: [String] = []
    lines.append("NavigationStack {")
    lines.append("\tswitch \(navCell) {")
    for screen in screens {
        let route = routeName(for: screen, cells: app.cells)
        let node = Node(id: screen.id, k: screen.k, style: screen.style, role: screen.role)
        lines.append("\tcase \"\(route)\":")
        lines.append("\t\t\(emitNode(node, config: config, depth: 2))")
    }
    if let defaultScreen = screens.first {
        let node = Node(id: defaultScreen.id, k: defaultScreen.k, style: defaultScreen.style, role: defaultScreen.role)
        lines.append("\tdefault:")
        lines.append("\t\t\(emitNode(node, config: config, depth: 2))")
    }
    lines.append("\t}")
    lines.append("}")
    return lines.joined(separator: "\n")
}

// ── React router ──────────────────────────────────────────────────────

func emitReactRouter(_ app: IrApp, config: EmitConfig) -> String {
    let screens = collectScreens(app.root)
    let navCell = findNavCell(app) ?? "view"
    var lines: [String] = []
    lines.append("switch (\(navCell)) {")
    for screen in screens {
        let route = routeName(for: screen, cells: app.cells)
        let node = Node(id: screen.id, k: screen.k, style: screen.style, role: screen.role)
        lines.append("\tcase \"\(route)\":")
        lines.append("\t\treturn (")
        lines.append("\t\t\t\(emitReactNode(node, config: config, depth: 2))")
        lines.append("\t\t)")
    }
    lines.append("\tdefault:")
    if let defaultScreen = screens.first {
        let node = Node(id: defaultScreen.id, k: defaultScreen.k, style: defaultScreen.style, role: defaultScreen.role)
        lines.append("\t\treturn (")
        lines.append("\t\t\t\(emitReactNode(node, config: config, depth: 2))")
        lines.append("\t\t)")
    }
    lines.append("}")
    return lines.joined(separator: "\n")
}
