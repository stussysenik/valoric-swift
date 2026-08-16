/// StoreKit 2 B2B configuration generation from the IR.
/// The `checkout` node becomes a business-offerable product.
/// Pure string output — generated code targets StoreKit 2 (iOS 16+, macOS 13+).

import ValoricIR

/// Emit StoreKit 2 B2B product configuration from IR checkout nodes.
public func emitStore(_ app: IrApp) -> String {
    let checkouts = collectCheckouts(app.root)
    guard !checkouts.isEmpty else { return "" }

    var lines: [String] = []
    lines.append("import StoreKit")
    lines.append("")

    lines.append("@available(iOS 16.0, macOS 13.0, *)")
    lines.append("struct ValoricStore {")
    lines.append("\tlet products: [Product] = [")
    for (id, label) in checkouts {
        lines.append("\t\tProduct(id: \"\(id)\", title: \"\(label)\"),")
    }
    lines.append("\t]")
    lines.append("}")

    return lines.joined(separator: "\n")
}

/// Emit App Store Connect B2B configuration (JSON for Custom Apps).
public func emitB2BConfig(_ app: IrApp) -> String {
    let checkouts = collectCheckouts(app.root)
    guard !checkouts.isEmpty else { return "{}" }

    var entries: [String] = []
    for (id, label) in checkouts {
        entries.append("""
    "\(id)": {
      "productType": "B2B",
      "businessTrader": true,
      "customApp": {
        "bundleId": "ai.valoric.\(id)",
        "description": "\(label)"
      }
    }
    """)
    }
    return "{\n" + entries.joined(separator: ",\n") + "\n}"
}

// ── Checkout collection ────────────────────────────────────────────────

func collectCheckouts(_ node: Node) -> [(id: String, label: String)] {
    var result: [(String, String)] = []
    collectCheckouts(node, &result)
    return result
}

func collectCheckouts(_ node: Node, _ acc: inout [(String, String)]) {
    if case .checkout(let label, _) = node.k {
        acc.append((node.id, label))
    }
    walkChildren(node) { child in
        let childNode = Node(id: child.id, k: child.k, style: child.style, role: child.role)
        collectCheckouts(childNode, &acc)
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
