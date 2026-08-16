/// DESIGN.md ingest — parse a structured design spec into the IR.
/// Inspired by Google Stitch's open-source DESIGN.md protocol.
/// Format:
///   # App <name>
///   ## Section <name>
///   - <Kind>: <label> [style tokens]
///   ```tokens
///   color:accent = #5C7CFF
///   spacing:md = 16
///   ```

import Foundation
import ValoricKernel

/// One parsed line item from a design spec.
public struct SpecItem: Sendable {
    public let kind: String
    public let label: String
    public let style: IrStyle?
    public init(kind: String, label: String, style: IrStyle? = nil) {
        self.kind = kind; self.label = label; self.style = style
    }
}

/// A parsed section (container) from a design spec.
public struct SpecSection: Sendable {
    public let name: String
    public let items: [SpecItem]
    public init(name: String, items: [SpecItem]) {
        self.name = name; self.items = items
    }
}

/// A fully parsed design spec.
public struct Spec: Sendable {
    public let appName: String
    public let sections: [SpecSection]
    public let tokens: [String: String]
    public init(appName: String, sections: [SpecSection], tokens: [String: String]) {
        self.appName = appName; self.sections = sections; self.tokens = tokens
    }
}

/// Parse a DESIGN.md string into a structured spec.
public func parseSpec(_ raw: String) throws -> Spec {
    var appName = "Untitled"
    var sections: [SpecSection] = []
    var tokens: [String: String] = [:]
    var currentSection: String?
    var currentItems: [SpecItem] = []
    var inTokenBlock = false

    let lines = raw.components(separatedBy: "\n")
    for line in lines {
        let trimmed = line.trimmingCharacters(in: .whitespaces)

        // Token block
        if trimmed == "```tokens" {
            inTokenBlock = true
            continue
        }
        if inTokenBlock {
            if trimmed == "```" { inTokenBlock = false; continue }
            if let eq = trimmed.firstIndex(of: "=") {
                let key = String(trimmed[..<eq]).trimmingCharacters(in: .whitespaces)
                let val = String(trimmed[trimmed.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                tokens[key] = val
            }
            continue
        }

        // App header
        if trimmed.hasPrefix("# App ") {
            appName = String(trimmed.dropFirst("# App ".count)).trimmingCharacters(in: .whitespaces)
            continue
        }

        // Section header
        if trimmed.hasPrefix("## ") {
            // Flush previous section
            if let sec = currentSection {
                sections.append(SpecSection(name: sec, items: currentItems))
            }
            currentSection = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            currentItems = []
            continue
        }

        // Item line
        if trimmed.hasPrefix("- ") {
            let body = String(trimmed.dropFirst(2))
            if let colon = body.firstIndex(of: ":") {
                let kind = String(body[..<colon]).trimmingCharacters(in: .whitespaces)
                let label = String(body[body.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                currentItems.append(SpecItem(kind: kind, label: label, style: nil))
            } else {
                currentItems.append(SpecItem(kind: body, label: "", style: nil))
            }
            continue
        }
    }

    // Flush last section
    if let sec = currentSection {
        sections.append(SpecSection(name: sec, items: currentItems))
    }

    return Spec(appName: appName, sections: sections, tokens: tokens)
}

/// Convert a parsed spec into an IR app tree.
public func specToIr(_ spec: Spec) throws -> IrApp {
    var allKids: [ChildEntry] = []
    var nodeId = 0
    var cells: [Cell] = []
    var edges: [EdgeData] = []
    var cellId = 0

    for section in spec.sections {
        var sectionKids: [ChildEntry] = []
        for item in section.items {
            let id = "n\(nodeId)"
            nodeId += 1
            var nodeKind = try parseItemKind(item)

            // Generate cells for interactive nodes
            switch nodeKind {
            case .input(let cell, let placeholder):
                let cid = "c\(cellId)"
                cellId += 1
                cells.append(Cell(id: cid, ty: .str, initial: .str("")))
                nodeKind = .input(cell: cid, placeholder: placeholder)
                edges.append(EdgeData(src: cid, fn: .idStr, dst: id, slot: .text))
            case .button(let label, _):
                let cid = "c\(cellId)"
                cellId += 1
                cells.append(Cell(id: cid, ty: .int, initial: .int(0)))
                nodeKind = .button(label: label, act: .incr(cell: cid))
            default:
                break
            }

            let entry = ChildEntry(
                id: id, pos: "", k: nodeKind,
                style: item.style, role: .none
            )
            sectionKids.append(entry)
        }

        let sectionId = "n\(nodeId)"
        nodeId += 1
        let sectionNode = ChildEntry(
            id: sectionId, pos: "",
            k: .stack(dir: .v, gap: .groupPad, kids: sectionKids),
            style: nil, role: .none
        )
        allKids.append(sectionNode)
    }

    let root = Node(
        id: "root",
        k: .stack(dir: .v, gap: .betweenSections, kids: allKids)
    )

    return IrApp(v: 1, cells: cells, edges: edges, root: root)
}

/// Parse a spec item kind string into a NodeKind.
func parseItemKind(_ item: SpecItem) throws -> NodeKind {
    switch item.kind.lowercased() {
    case "text", "txt", "heading", "title", "body":
        return .text(content: item.label)
    case "button", "btn":
        return .button(label: item.label, act: .set(cell: "tap", to: .bool(true)))
    case "input", "field":
        return .input(cell: "input\(item.label.hashValue)", placeholder: item.label)
    case "image", "img":
        return .img(src: item.label, alt: item.label)
    case "stack", "container":
        return .stack(dir: .v, gap: .groupPad, kids: [])
    case "grid":
        return .grid(cols: .three, gap: .groupPad, kids: [])
    case "screen":
        return .screen(at: "route", kids: [])
    case "checkout":
        return .checkout(label: item.label, list: "cart")
    case "shader":
        return .shader(pipeline: item.label.isEmpty ? "default" : item.label, threads: "16")
    default:
        return .text(content: item.label)
    }
}

/// Validate a spec through the IR grammar.
public func validateSpec(_ spec: Spec) throws {
    let ir = try specToIr(spec)
    // Validate the root node's tree structure
    try validateNodeTree(ir.root)
}

private func validateNodeTree(_ node: Node) throws {
    // Grammar: check node depth, valid kinds, etc.
    try validateNodeKind(node.k)
    switch node.k {
    case .stack(_, _, let kids), .grid(_, _, let kids), .screen(_, let kids):
        for kid in kids {
            try validateNodeTree(Node(id: kid.id, k: kid.k, style: kid.style, role: kid.role))
        }
    default:
        break
    }
}

private func validateNodeKind(_ kind: NodeKind) throws {
    switch kind {
    case .text(let content) where content.isEmpty:
        throw Refusal(rule: "empty_content", path: "text")
    case .button(let label, _) where label.isEmpty:
        throw Refusal(rule: "empty_label", path: "button")
    default:
        break
    }
}
