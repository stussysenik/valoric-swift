/// IR Emitter — the compiler backend.
/// Transforms the validated IR tree into SwiftUI source code.
/// This is where the IR becomes a running application.

import Foundation

/// Emission target platform.
public enum Target: Sendable {
    case swiftUI
    case react
    case flutter
    case metal
}

/// Configuration for code emission.
public struct EmitConfig: Sendable {
    let target: Target
    let indent: String
    let includePreview: Bool

    public init(target: Target = .swiftUI, indent: String = "    ", includePreview: Bool = true) {
        self.target = target
        self.indent = indent
        self.includePreview = includePreview
    }

    public static let `default` = EmitConfig()
}

/// Emit SwiftUI source code from an IR app.
public func emit(_ app: IrApp, config: EmitConfig = .default) -> String {
    switch config.target {
    case .swiftUI:
        return emitSwiftUI(app, config: config)
    case .react:
        return emitReact(app, config: config)
    case .flutter:
        return emitFlutter(app, config: config)
    case .metal:
        return emitMetal(app, config: config)
    }
}

// ── SwiftUI emission ─────────────────────────────────────────────────

func emitSwiftUI(_ app: IrApp, config: EmitConfig) -> String {
    var lines: [String] = []

    lines.append("import SwiftUI")
    lines.append("")

    // Entry point
    lines.append("@main")
    lines.append("struct GeneratedApp: App {")
    lines.append("\tvar body: some Scene {")
    lines.append("\t\tWindowGroup {")
    lines.append("\t\t\tContentView()")
    lines.append("\t\t}")
    lines.append("\t}")
    lines.append("}")
    lines.append("")

    // Type definitions for record types
    let typeDefs = emitTypeDefinitions(app)
    if !typeDefs.isEmpty {
        lines.append(typeDefs)
        lines.append("")
    }

    // State variables for cells
    lines.append("struct ContentView: View {")
    for cell in app.cells {
        switch cell.ty {
        case .int:
            lines.append("\t@State private var \(cell.id): Int = \(initialLiteral(cell.initial))")
        case .str:
            lines.append("\t@State private var \(cell.id): String = \(initialLiteral(cell.initial))")
        case .bool:
            lines.append("\t@State private var \(cell.id): Bool = \(initialLiteral(cell.initial))")
        case .list(let elemTy):
            let typeName = swiftTypeName(elemTy)
            lines.append("\t@State private var \(cell.id): [\(typeName)] = \(emitListInitial(cell.initial))")
        case .rec:
            lines.append("\t@State private var \(cell.id): [String: Any] = [:]")
        }
    }
    if !app.cells.isEmpty {
        lines.append("")
    }
    lines.append("\tvar body: some View {")
    if isMultiScreen(app) {
        lines.append("\t\(emitSwiftUIRouter(app, config: config))")
    } else {
        lines.append("\t\tNavigationStack {")
        lines.append("\t\t\tScrollView {")
        lines.append("\t\t\t\t\(emitNode(app.root, config: config, depth: 4))")
        lines.append("\t\t\t\t\t.padding(.page)")
        lines.append("\t\t\t}")
        lines.append("\t\t\t.navigationTitle(\"\(appTitle(app))\")")
        lines.append("\t\t\t.navigationBarTitleDisplayMode(.large)")
        lines.append("\t\t}")
    }
    lines.append("\t}")
    lines.append("}")
    lines.append("")

    // Color hex helper
    lines.append("extension Color {")
    lines.append("\tinit(hex: UInt32) {")
    lines.append("\t\tlet r = Double((hex >> 16) & 0xFF) / 255.0")
    lines.append("\t\tlet g = Double((hex >> 8) & 0xFF) / 255.0")
    lines.append("\t\tlet b = Double(hex & 0xFF) / 255.0")
    lines.append("\t\tself.init(red: r, green: g, blue: b)")
    lines.append("\t}")
    lines.append("}")

    if config.includePreview {
        lines.append("")
        lines.append("#Preview {")
        lines.append("\tContentView()")
        lines.append("}")
    }

    return lines.joined(separator: "\n")
}

public func initialLiteral(_ val: Val?) -> String {
    guard let val else { return "0" }
    switch val {
    case .int(let i): return String(i)
    case .str(let s): return "\"\(s)\""
    case .bool(let b): return b ? "true" : "false"
    case .list: return "[]"
    case .rec: return "[:]"
    }
}

func emitNode(_ node: Node, config: EmitConfig, depth: Int) -> String {
    let indent = String(repeating: config.indent, count: depth)
    let childIndent = String(repeating: config.indent, count: depth + 1)

    let styled: String
    switch node.k {
    case .stack(let dir, let gap, let kids):
        let axis = dir == .v ? "VStack" : "HStack"
        let spacing = rankToSpacing(gap)
        if kids.isEmpty {
            styled = "\(axis)(spacing: \(spacing)) { }"
        } else {
            let children = kids.map { emitChildEntry($0, config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
            styled = "\(axis)(spacing: \(spacing)) {\n\(childIndent)\(children)\n\(indent)}"
        }

    case .text(let content):
        styled = "Text(\"\(escape(content))\")\(textFont(node.style))"

    case .textExpr(let expr):
        styled = "Text(\(exprToSwift(expr)))\(textFont(node.style))"

    case .button(label: let label, let act):
        let action = emitAction(act)
        styled = "Button(\"\(escape(label))\") { \(action) }\(buttonStyle(node.style))"

    case .input(let cell, let placeholder):
        styled = "TextField(\"\(escape(placeholder))\", text: $\(cell))"

    case .img(src: let src, alt: let alt):
        styled = "Image(\"\(escape(src))\") // \(escape(alt))"

    case .grid(_, let gap, let kids):
        let spacing = rankToSpacing(gap)
        if kids.isEmpty {
            styled = "Grid(horizontalSpacing: \(spacing), verticalSpacing: \(spacing)) { }"
        } else {
            let children = kids.map { emitCard($0, config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
            styled = "Grid(horizontalSpacing: \(spacing), verticalSpacing: \(spacing)) {\n\(childIndent)\(children)\n\(indent)}"
        }

    case .screen(_, let kids):
        if kids.isEmpty {
            styled = "NavigationStack { }"
        } else {
            let children = kids.map { emitChildEntry($0, config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
            styled = "NavigationStack {\n\(childIndent)\(children)\n\(indent)}"
        }

    case .checkout(label: let label, _):
        styled = "Button(\"\(escape(label))\") { }"

    case .each(let src, let kids):
        if kids.isEmpty {
            styled = "ForEach(\(src), id: \\.id) { item in }"
        } else {
            let children = kids.map { emitChildEntry($0, config: config, depth: depth + 2) }.joined(separator: "\n\(childIndent)")
            styled = "ForEach(\(src), id: \\.id) { item in\n\(childIndent)VStack {\n\(childIndent)\(children)\n\(childIndent)}\n\(childIndent).padding(12)\n\(childIndent).background(Color.gray.opacity(0.1))\n\(childIndent).clipShape(RoundedRectangle(cornerRadius: 12))\n\(indent)}"
        }

    case .shader(let pipeline, _):
        styled = "MTKShaderView(pipeline: \"\(pipeline)\") // GPU surface"

    // ── Document blocks ─────────────────────────────────────────────
    case .doc(let kids):
        if kids.isEmpty {
            styled = "VStack(spacing: 4) { }"
        } else {
            let children = kids.map { emitChildEntry($0, config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
            styled = "VStack(alignment: .leading, spacing: 4) {\n\(childIndent)\(children)\n\(indent)}"
        }
    case .heading(_, let content):
        styled = "Text(\"\(escape(content))\")\(headingFont(node.style))"
    case .paragraph(let content):
        styled = "Text(\"\(escape(content))\")\(textFont(node.style))"
    case .todo(_, let content):
        styled = "HStack(spacing: 8) {\n\(childIndent)Image(systemName: \"square\")\n\(childIndent)Text(\"\(escape(content))\")\n\(indent)}"
    case .bullet(let content):
        styled = "HStack(spacing: 8) {\n\(childIndent)Text(\"•\")\n\(childIndent)Text(\"\(escape(content))\")\n\(indent)}"
    case .toggle(_, let content, let kids):
        if kids.isEmpty {
            styled = "DisclosureGroup(\"\(escape(content))\") { }"
        } else {
            let children = kids.map { emitChildEntry($0, config: config, depth: depth + 2) }.joined(separator: "\n\(childIndent)\t")
            styled = "DisclosureGroup(\"\(escape(content))\") {\n\(childIndent)VStack(alignment: .leading, spacing: 4) {\n\(childIndent)\t\(children)\n\(childIndent)}\n\(indent)}"
        }
    case .divider:
        styled = "Divider()"
    case .callout(_, let content):
        styled = "HStack(spacing: 8) {\n\(childIndent)Text(\"💡\")\n\(childIndent)Text(\"\(escape(content))\")\n\(indent)}.padding(12).background(Color.gray.opacity(0.1)).clipShape(RoundedRectangle(cornerRadius: 6))"
    case .code(_, let content):
        styled = "Text(\"\(escape(content))\").font(.system(.body, design: .monospaced)).padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color.gray.opacity(0.1)).clipShape(RoundedRectangle(cornerRadius: 2))"
    case .quote(let content):
        styled = "HStack(spacing: 8) {\n\(childIndent)Rectangle().fill(Color.gray).frame(width: 3)\n\(childIndent)Text(\"\(escape(content))\").italic()\n\(indent)}"
    }

    // Apply style modifiers
    if let style = node.style {
        return styled + emitStyle(style)
    }
    return styled
}

func emitAction(_ act: ActionData?) -> String {
    guard let act else { return "" }
    switch act {
    case .set(let cell, let to): return "\(cell) = \(valToSwift(to))"
    case .incr(let cell): return "\(cell) += 1"
    case .toggle(let root, _): return "\(root).toggle()"
    case .append(let list, _, let fields):
        let sorted = fields.sorted { $0.name < $1.name }
        let typeName = sorted.map { $0.name.capitalized }.joined()
        let name = typeName.isEmpty ? "Item" : typeName
        let args = sorted.map { "\($0.name): \(exprToSwift($0.from))" }.joined(separator: ", ")
        return "\(list).append(\(name)(\(args)))"
    case .drop(let list, let key): return "\(list) = \(list).filter { \(exprToSwift(key)) != nil }"
    case .patch: return "// patch"
    case .move: return "// move"
    }
}

// ── Type generation ─────────────────────────────────────────────────

/// Generate Swift struct definitions for all record types used in the app.
func emitTypeDefinitions(_ app: IrApp) -> String {
    var structs: [String: [Field]] = [:]
    for cell in app.cells {
        if case .list(let elemTy) = cell.ty {
            if case .rec(let fields) = elemTy {
                structs[swiftTypeName(elemTy)] = fields
            }
        }
    }
    guard !structs.isEmpty else { return "" }

    var lines: [String] = []
    for (name, fields) in structs.sorted(by: { $0.key < $1.key }) {
        lines.append("struct \(name): Identifiable, Codable {")
        lines.append("    var id: UUID = UUID()")
        for field in fields {
            lines.append("    var \(field.name): \(swiftTypeName(field.ty))")
        }
        lines.append("}")
        lines.append("")
    }
    return lines.joined(separator: "\n")
}

/// Map a Val Ty to a Swift type name.
func swiftTypeName(_ ty: Ty) -> String {
    switch ty {
    case .int: return "Int"
    case .str: return "String"
    case .bool: return "Bool"
    case .list(let elem): return "[\(swiftTypeName(elem))]"
    case .rec(let fields):
        // Generate a name from sorted field names for consistency
        let key = fields.sorted { $0.name < $1.name }.map { $0.name.capitalized }.joined()
        return key.isEmpty ? "Item" : key
    }
}

/// Generate a typed list initializer with proper struct calls.
func emitListInitial(_ val: Val?) -> String {
    guard case .list(_, let items) = val else { return "[]" }
    guard !items.isEmpty else { return "[]" }
    let elements = items.map { emitRecordInit($0) }.joined(separator: ", ")
    return "[\(elements)]"
}

/// Generate a struct call initializer for a record value.
func emitRecordInit(_ val: Val) -> String {
    guard case .rec(let fields) = val else { return valToSwift(val) }
    let sorted = fields.sorted { $0.key < $1.key }
    let typeName = sorted.map { $0.key.capitalized }.joined()
    let name = typeName.isEmpty ? "Item" : typeName
    let args = sorted.map { "\($0.key): \(valToSwift($0.value))" }.joined(separator: ", ")
    return "\(name)(\(args))"
}

/// Convert an Expr to Swift source.
func exprToSwift(_ expr: Expr) -> String {
    switch expr {
    case .lit(let val): return valToSwift(val)
    case .cell(let id): return id
    case .field(let name): return "item.\(name)"
    case .bin(let op, let l, let r): return "\(exprToSwift(l)) \(op.rawValue) \(exprToSwift(r))"
    case .fn(let name, let arg): return "\(swiftFnName(name))(\(exprToSwift(arg)))"
    }
}

/// Map IR function names to valid Swift.
func swiftFnName(_ name: FnName) -> String {
    switch name {
    case .idStr: return "String"
    case .upper: return "uppercased"
    case .showInt: return "String"
    case .showBool: return "String"
    case .readInt: return "Int"
    case .count: return "count"
    }
}

public func valToSwift(_ val: Val) -> String {
    switch val {
    case .int(let i): return String(i)
    case .str(let s): return "\"\(s)\""
    case .bool(let b): return b ? "true" : "false"
    case .list: return "[]"
    case .rec(let fields):
        let args = fields.map { "\($0.key): \(valToSwift($0.value))" }.joined(separator: ", ")
        return "(\(args))"
    }
}

func emitStyle(_ style: IrStyle) -> String {
    var mods: [String] = []
    if let fg = style.fg {
        mods.append(".foregroundColor(\(colorName(fg)))")
    }
    if let bg = style.bg {
        mods.append(".background(\(colorName(bg)))")
    }
    if let pad = style.pad {
        mods.append(".padding(\(rankToSpacing(pad)))")
    }
    if let radius = style.radius {
        mods.append(".clipShape(RoundedRectangle(cornerRadius: \(radius)))")
    }
    return mods.isEmpty ? "" : mods.joined(separator: "\n")
}

func colorName(_ hex: String) -> String {
    switch hex.lowercased() {
    case "accent": return ".blue"
    case "danger": return ".red"
    case "text": return ".primary"
    case "text-dim", "text-faint": return ".secondary"
    case "surface", "surface-2": return ".gray.opacity(0.1)"
    case "bg": return ".clear"
    default: return ".primary"
    }
}

func rankToSpacing(_ rank: SpaceRank) -> CGFloat {
    switch rank {
    case .micro: return 2
    case .inline: return 4
    case .withinGroup: return 8
    case .groupPad: return 12
    case .betweenGroups: return 16
    case .betweenSections: return 24
    case .page: return 32
    }
}

/// Derive a navigation title from the root node's first text child.
func appTitle(_ app: IrApp) -> String {
    if case .stack(_, _, let kids) = app.root.k {
        for kid in kids {
            if case .text(let content) = kid.k {
                return content
            }
        }
    }
    return "App"
}

/// Map style to a SwiftUI font modifier.
func textFont(_ style: IrStyle?) -> String {
    guard let style else { return "" }
    if style.fg == "accent" { return ".font(.title2).bold()" }
    return ".font(.body)"
}

/// Map style to a SwiftUI heading font modifier.
func headingFont(_ style: IrStyle?) -> String {
    guard let style else { return ".font(.title2).bold()" }
    if style.fg == "accent" { return ".font(.title).bold()" }
    return ".font(.title2).bold()"
}

/// Map style to a SwiftUI button style modifier.
func buttonStyle(_ style: IrStyle?) -> String {
    guard let style else { return "" }
    if style.fg == "accent" { return ".buttonStyle(.borderedProminent)" }
    return ".buttonStyle(.bordered)"
}

func emitChildEntry(_ entry: ChildEntry, config: EmitConfig, depth: Int) -> String {
    let node = Node(id: entry.id, k: entry.k, style: entry.style, role: entry.role)
    return emitNode(node, config: config, depth: depth)
}

/// Emit a grid item wrapped in a card container.
func emitCard(_ entry: ChildEntry, config: EmitConfig, depth: Int) -> String {
    let node = Node(id: entry.id, k: entry.k, style: entry.style, role: entry.role)
    let inner = emitNode(node, config: config, depth: depth)
    return "VStack {\n\t\t\(inner)\n\t}\n\t.padding(12)\n\t.background(Color.gray.opacity(0.1))\n\t.clipShape(RoundedRectangle(cornerRadius: 12))"
}

func escape(_ s: String) -> String {
    s.replacingOccurrences(of: "\"", with: "\\\"")
        .replacingOccurrences(of: "\n", with: "\\n")
}

// ── React emission ───────────────────────────────────────────────────

func emitReact(_ app: IrApp, config: EmitConfig) -> String {
    var lines: [String] = []
    lines.append("export default function App() {")
    lines.append("\treturn (")
    lines.append("\t\t<div>")
    if isMultiScreen(app) {
        lines.append("\t\t\t\(emitReactRouter(app, config: config))")
    } else {
        lines.append(emitReactNode(app.root, config: config, depth: 2))
    }
    lines.append("\t\t</div>")
    lines.append("\t)")
    lines.append("}")
    return lines.joined(separator: "\n")
}

// ── Vapor-styled React emission ──────────────────────────────────────
/// Emits a React app with a typed sync client bound to the Vapor relay.
/// Local-first: mutations append to a local log; the relay converges.

func emitReactVapor(_ app: IrApp, config: EmitConfig) -> String {
    var lines: [String] = []
    if app.cells.isEmpty {
        lines.append("import { useCallback } from 'react'")
    } else {
        lines.append("import { useState, useCallback } from 'react'")
    }
    lines.append("")
    lines.append("const API = 'http://127.0.0.1:4640'")
    lines.append("")

    // Typed sync client
    lines.append("async function pull(project, since) {")
    lines.append("\tconst r = await fetch(`${API}/v0/pull/${project}?since=${since}`)")
    lines.append("\treturn r.json()")
    lines.append("}")
    lines.append("")
    lines.append("async function push(project, events) {")
    lines.append("\tawait fetch(`${API}/v0/push/${project}`, {")
    lines.append("\t\tmethod: 'POST',")
    lines.append("\t\theaders: { 'Content-Type': 'application/json' },")
    lines.append("\t\tbody: JSON.stringify({ projectId: project, sinceSeq: 0, events }),")
    lines.append("\t})")
    lines.append("}")
    lines.append("")
    lines.append("async function checkout(project) {")
    lines.append("\tconst r = await fetch(`${API}/v0/checkout/${project}`)")
    lines.append("\treturn r.json()")
    lines.append("}")
    lines.append("")

    // State bindings for each cell
    lines.append("export default function App() {")
    for cell in app.cells {
        switch cell.ty {
        case .int:
            lines.append("\tconst [\(cell.id), set\(cell.id.capitalized)] = useState(\(initialLiteral(cell.initial)))")
        case .str:
            lines.append("\tconst [\(cell.id), set\(cell.id.capitalized)] = useState(\(initialLiteral(cell.initial)))")
        case .bool:
            lines.append("\tconst [\(cell.id), set\(cell.id.capitalized)] = useState(\(initialLiteral(cell.initial)))")
        default:
            lines.append("\tconst [\(cell.id), set\(cell.id.capitalized)] = useState(null)")
        }
    }
    lines.append("")
    lines.append("\tconst sync = useCallback(async (project, events) => {")
    lines.append("\t\tawait push(project, events)")
    lines.append("\t\tconst res = await pull(project, 0)")
    lines.append("\t\treturn res")
    lines.append("\t}, [])")
    lines.append("")
    lines.append("\treturn (")
    lines.append("\t\t<div>")
    lines.append(emitReactNode(app.root, config: config, depth: 3))
    lines.append("\t\t</div>")
    lines.append("\t)")
    lines.append("}")
    return lines.joined(separator: "\n")
}

func emitReactNode(_ node: Node, config: EmitConfig, depth: Int) -> String {
    let indent = String(repeating: "\t", count: depth)
    switch node.k {
    case .stack(let dir, _, let kids):
        let flexDir = dir == .v ? "column" : "row"
        if kids.isEmpty { return "\(indent)<div style={{display:'flex', flexDirection:'\(flexDir)'}} />" }
        let children = kids.map { emitReactChild($0, config: config, depth: depth + 1) }.joined(separator: "\n")
        return "\(indent)<div style={{display:'flex', flexDirection:'\(flexDir)'}}>\n\(children)\n\(indent)</div>"
    case .text(let content):
        return "\(indent)<p>\(content)</p>"
    case .textExpr(let expr):
        return "\(indent)<p>{(\(exprToSwift(expr)))}</p>"
    case .button(label: let label, _):
        return "\(indent)<button>\(label)</button>"
    case .input(_, let placeholder):
        return "\(indent)<input placeholder=\"\(placeholder)\" />"
    case .img(src: let src, alt: let alt):
        return "\(indent)<img src=\"\(src)\" alt=\"\(alt)\" />"
    case .each(let src, let kids):
        if kids.isEmpty { return "\(indent){\(src).map(() => <div />)}" }
        let children = kids.map { emitReactChild($0, config: config, depth: depth + 1) }.joined(separator: "\n")
        return "\(indent){\(src).map((\\(src)) =>\n\(children)\n\(indent))}"
    case .grid(_, _, let kids):
        if kids.isEmpty { return "\(indent)<div style={{display:'grid'}} />" }
        let children = kids.map { emitReactChild($0, config: config, depth: depth + 1) }.joined(separator: "\n")
        return "\(indent)<div style={{display:'grid'}}>\n\(children)\n\(indent)</div>"
    case .screen(_, let kids):
        if kids.isEmpty { return "\(indent)<div className=\"screen\" />" }
        let children = kids.map { emitReactChild($0, config: config, depth: depth + 1) }.joined(separator: "\n")
        return "\(indent)<div className=\"screen\">\n\(children)\n\(indent)</div>"
    case .checkout(label: let label, _):
        return "\(indent)<button className=\"checkout\">\(label)</button>"
    case .shader(let pipeline, _):
        return "\(indent)<canvas data-pipeline=\"\(pipeline)\" /> // GPU surface"
    // ── Document blocks ─────────────────────────────────────────────
    case .doc(let kids):
        if kids.isEmpty { return "\(indent)<div className=\"doc\" />" }
        let children = kids.map { emitReactChild($0, config: config, depth: depth + 1) }.joined(separator: "\n")
        return "\(indent)<div className=\"doc\">\n\(children)\n\(indent)</div>"
    case .heading(_, let content):
        return "\(indent)<h2>\(content)</h2>"
    case .paragraph(let content):
        return "\(indent)<p>\(content)</p>"
    case .todo(_, let content):
        return "\(indent)<label><input type=\"checkbox\" /> \(content)</label>"
    case .bullet(let content):
        return "\(indent)<ul><li>\(content)</li></ul>"
    case .toggle(_, let content, let kids):
        if kids.isEmpty { return "\(indent)<details><summary>\(content)</summary></details>" }
        let children = kids.map { emitReactChild($0, config: config, depth: depth + 1) }.joined(separator: "\n")
        return "\(indent)<details>\n\(indent)<summary>\(content)</summary>\n\(children)\n\(indent)</details>"
    case .divider:
        return "\(indent)<hr />"
    case .callout(_, let content):
        return "\(indent)<div className=\"callout\">💡 \(content)</div>"
    case .code(_, let content):
        return "\(indent)<pre><code>\(content)</code></pre>"
    case .quote(let content):
        return "\(indent)<blockquote>\(content)</blockquote>"
    }
}

func emitReactChild(_ entry: ChildEntry, config: EmitConfig, depth: Int) -> String {
    emitReactNode(Node(id: entry.id, k: entry.k), config: config, depth: depth)
}

// ── Flutter emission ─────────────────────────────────────────────────

func emitFlutter(_ app: IrApp, config: EmitConfig) -> String {
    var lines: [String] = []
    lines.append("import 'package:flutter/material.dart';")
    lines.append("")
    lines.append("class App extends StatelessWidget {")
    lines.append("\t@override")
    lines.append("\tWidget build(BuildContext context) {")
    lines.append("\t\treturn Scaffold(")
    lines.append("\t\t\tbody: \(emitFlutterNode(app.root, config: config, depth: 2))")
    lines.append("\t\t);")
    lines.append("\t}")
    lines.append("}")
    return lines.joined(separator: "\n")
}

func emitFlutterNode(_ node: Node, config: EmitConfig, depth: Int) -> String {
    let indent = String(repeating: "\t", count: depth)
    switch node.k {
    case .stack(let dir, _, let kids):
        let axis = dir == .v ? "Column" : "Row"
        if kids.isEmpty { return "\(axis)(children: [])" }
        let children = kids.map { emitFlutterChild($0, config: config, depth: depth + 1) }.joined(separator: ",\n\(indent)\t")
        return "\(axis)(children: [\(indent)\t\(children)\(indent)])"
    case .text(let content):
        return "Text('\(content)')"
    case .textExpr(let expr):
        return "Text(\(exprToSwift(expr)))"
    case .button(label: let label, _):
        return "ElevatedButton(onPressed: () {}, child: Text('\(label)'))"
    case .input(_, let placeholder):
        return "TextField(decoration: InputDecoration(hintText: '\(placeholder)'))"
    case .img(src: let src, alt: _):
        return "Image.network('\(src)')"
    case .each(_, let kids):
        if kids.isEmpty { return "ListView(children: [])" }
        let children = kids.map { emitFlutterChild($0, config: config, depth: depth + 1) }.joined(separator: ",\n\(indent)\t")
        return "ListView(children: [\(indent)\t\(children)\(indent)])"
    case .grid(_, _, let kids):
        if kids.isEmpty { return "GridView(children: [])" }
        let children = kids.map { emitFlutterChild($0, config: config, depth: depth + 1) }.joined(separator: ",\n\(indent)\t")
        return "GridView(children: [\(indent)\t\(children)\(indent)])"
    case .screen(_, let kids):
        if kids.isEmpty { return "Scaffold()" }
        let children = kids.map { emitFlutterChild($0, config: config, depth: depth + 1) }.joined(separator: ",\n\(indent)\t")
        return "Scaffold(body: Column(children: [\(indent)\t\(children)\(indent)]))"
    case .checkout(label: let label, _):
        return "ElevatedButton(onPressed: () {}, child: Text('\(label)'))"
    case .shader(let pipeline, _):
        return "ShaderSurface(pipeline: '\(pipeline)') // GPU surface"
    // ── Document blocks ─────────────────────────────────────────────
    case .doc(let kids):
        if kids.isEmpty { return "Column(children: [])" }
        let children = kids.map { emitFlutterChild($0, config: config, depth: depth + 1) }.joined(separator: ",\n\(indent)\t")
        return "Column(crossAxisAlignment: CrossAxisAlignment.start, children: [\(indent)\t\(children)\(indent)])"
    case .heading(_, let content):
        return "Text('\(content)', style: Theme.of(context).textTheme.headlineSmall)"
    case .paragraph(let content):
        return "Text('\(content)')"
    case .todo(_, let content):
        return "Row(children: [Checkbox(value: false, onChanged: (_) {}), Text('\(content)')])"
    case .bullet(let content):
        return "Row(children: [Text('•'), SizedBox(width: 8), Text('\(content)')])"
    case .toggle(_, let content, let kids):
        if kids.isEmpty { return "ExpansionTile(title: Text('\(content)'), children: [])" }
        let children = kids.map { emitFlutterChild($0, config: config, depth: depth + 1) }.joined(separator: ",\n\(indent)\t")
        return "ExpansionTile(title: Text('\(content)'), children: [\(indent)\t\(children)\(indent)])"
    case .divider:
        return "Divider()"
    case .callout(_, let content):
        return "Container(padding: EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(6)), child: Row(children: [Text('💡'), SizedBox(width: 8), Text('\(content)')]))"
    case .code(_, let content):
        return "Container(padding: EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(2)), child: Text('\(content)', style: TextStyle(fontFamily: 'monospace')))"
    case .quote(let content):
        return "Row(children: [Container(width: 3, color: Colors.grey), SizedBox(width: 8), Text('\(content)', style: TextStyle(fontStyle: FontStyle.italic))])"
    }
}

func emitFlutterChild(_ entry: ChildEntry, config: EmitConfig, depth: Int) -> String {
    emitFlutterNode(Node(id: entry.id, k: entry.k), config: config, depth: depth)
}

// ── Metal emission ─────────────────────────────────────────────────────
/// Emits a Metal 4 GPU-accelerated SwiftUI app.
/// Generates: SwiftUI host + MTKView + Metal shader source + renderer.
/// Targets Metal 4 (macOS 14+, iOS 17+): unified compute encoder, attachment mapping.

func emitMetal(_ app: IrApp, config: EmitConfig) -> String {
    var lines: [String] = []

    lines.append("import SwiftUI")
    lines.append("import MetalKit")
    lines.append("import Metal")
    lines.append("")

    // Entry point
    lines.append("@main")
    lines.append("struct GeneratedApp: App {")
    lines.append("    var body: some Scene {")
    lines.append("        WindowGroup {")
    lines.append("            ContentView()")
    lines.append("        }")
    lines.append("    }")
    lines.append("}")
    lines.append("")

    // State variables for cells
    lines.append("struct ContentView: View {")
    for cell in app.cells {
        switch cell.ty {
        case .int:
            lines.append("    @State private var \(cell.id): Int = \(initialLiteral(cell.initial))")
        case .str:
            lines.append("    @State private var \(cell.id): String = \(initialLiteral(cell.initial))")
        case .bool:
            lines.append("    @State private var \(cell.id): Bool = \(initialLiteral(cell.initial))")
        case .list:
            lines.append("    @State private var \(cell.id): [Any] = []")
        case .rec:
            lines.append("    @State private var \(cell.id): [String: Any] = [:]")
        }
    }
    if !app.cells.isEmpty {
        lines.append("")
    }
    lines.append("    var body: some View {")
    lines.append("        \(emitMetalNode(app.root, config: config, depth: 1))")
    lines.append("    }")
    lines.append("}")
    lines.append("")

    // MTKView wrapper for Metal surfaces
    lines.append("struct MTKShaderView: UIViewRepresentable {")
    lines.append("    let pipeline: String")
    lines.append("    func makeUIView(context: Context) -> MTKView {")
    lines.append("        let view = MTKView()")
    lines.append("        view.device = MTLCreateSystemDefaultDevice()")
    lines.append("        view.delegate = context.coordinator")
    lines.append("        view.colorPixelFormat = .bgra8Unorm")
    lines.append("        view.framebufferOnly = false")
    lines.append("        return view")
    lines.append("    }")
    lines.append("    func updateUIView(_ uiView: MTKView, context: Context) {}")
    lines.append("    func makeCoordinator() -> Coordinator { Coordinator() }")
    lines.append("    class Coordinator: NSObject, MTKViewDelegate {")
    lines.append("        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}")
    lines.append("        func draw(in view: MTKView) {")
    lines.append("            guard let drawable = view.currentDrawable,")
    lines.append("                  let descriptor = view.currentRenderPassDescriptor else { return }")
    lines.append("            let device = view.device!")
    lines.append("            let commandQueue = device.makeCommandQueue()!")
    lines.append("            let commandBuffer = commandQueue.makeCommandBuffer()!")
    lines.append("            // Metal 4 unified render encoder with attachment mapping")
    lines.append("            let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor)!")
    lines.append("            encoder.endEncoding()")
    lines.append("            commandBuffer.present(drawable)")
    lines.append("            commandBuffer.commit()")
    lines.append("        }")
    lines.append("    }")
    lines.append("}")

    if config.includePreview {
        lines.append("")
        lines.append("#Preview {")
        lines.append("    ContentView()")
        lines.append("}")
    }

    return lines.joined(separator: "\n")
}

func emitMetalNode(_ node: Node, config: EmitConfig, depth: Int) -> String {
    let indent = String(repeating: config.indent, count: depth)
    switch node.k {
    case .shader(let pipeline, _):
        return "MTKShaderView(pipeline: \"\(pipeline)\")"
    case .text(let content):
        return "Text(\"\(escape(content))\")"
    case .textExpr(let expr):
        return "Text(\(exprToSwift(expr)))"
    case .button(label: let label, let act):
        let action = emitAction(act)
        return "Button(\"\(escape(label))\") { \(action) }"
    case .input(let cell, let placeholder):
        return "TextField(\"\(escape(placeholder))\", text: $\(cell))"
    case .img(src: let src, alt: _):
        return "Image(\"\(escape(src))\")"
    case .stack(let dir, let gap, let kids):
        let axis = dir == .v ? "VStack" : "HStack"
        let spacing = rankToSpacing(gap)
        if kids.isEmpty { return "\(axis)(spacing: \(spacing)) { }" }
        let childIndent = String(repeating: config.indent, count: depth + 1)
        let children = kids.map { emitMetalNode(Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role), config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
        return "\(axis)(spacing: \(spacing)) {\n\(childIndent)\(children)\n\(indent)}"
    case .grid(let cols, let gap, let kids):
        let spacing = rankToSpacing(gap)
        if kids.isEmpty { return "Grid(horizontalSpacing: \(spacing), verticalSpacing: \(spacing)) { }" }
        let childIndent = String(repeating: config.indent, count: depth + 1)
        let children = kids.map { emitMetalNode(Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role), config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
        return "Grid(horizontalSpacing: \(spacing), verticalSpacing: \(spacing)) {\n\(childIndent)\(children)\n\(indent)}"
    case .screen(_, let kids):
        if kids.isEmpty { return "NavigationStack { }" }
        let childIndent = String(repeating: config.indent, count: depth + 1)
        let children = kids.map { emitMetalNode(Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role), config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
        return "NavigationStack {\n\(childIndent)\(children)\n\(indent)}"
    case .each(let src, let kids):
        if kids.isEmpty { return "ForEach(\(src), id: \\.self) { _ in }" }
        let childIndent = String(repeating: config.indent, count: depth + 1)
        let children = kids.map { emitMetalNode(Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role), config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
        return "ForEach(\(src), id: \\.self) { _ in\n\(childIndent)\(children)\n\(indent)}"
    case .checkout(label: let label, _):
        return "Button(\"\(escape(label))\") { }"
    // ── Document blocks ─────────────────────────────────────────────
    case .doc(let kids):
        if kids.isEmpty { return "VStack(spacing: 4) { }" }
        let childIndent = String(repeating: config.indent, count: depth + 1)
        let children = kids.map { emitMetalNode(Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role), config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
        return "VStack(alignment: .leading, spacing: 4) {\n\(childIndent)\(children)\n\(indent)}"
    case .heading(_, let content):
        return "Text(\"\(escape(content))\").font(.title2).bold()"
    case .paragraph(let content):
        return "Text(\"\(escape(content))\")"
    case .todo(_, let content):
        return "HStack { Image(systemName: \"square\"); Text(\"\(escape(content))\") }"
    case .bullet(let content):
        return "HStack { Text(\"•\"); Text(\"\(escape(content))\") }"
    case .toggle(_, let content, let kids):
        if kids.isEmpty { return "DisclosureGroup(\"\(escape(content))\") { }" }
        let childIndent = String(repeating: config.indent, count: depth + 1)
        let children = kids.map { emitMetalNode(Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role), config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
        return "DisclosureGroup(\"\(escape(content))\") {\n\(childIndent)VStack(alignment: .leading) {\n\(childIndent)\(children)\n\(childIndent)}\n\(indent)}"
    case .divider:
        return "Divider()"
    case .callout(_, let content):
        return "HStack { Text(\"💡\"); Text(\"\(escape(content))\") }.padding(12)"
    case .code(_, let content):
        return "Text(\"\(escape(content))\").font(.system(.body, design: .monospaced)).padding(12)"
    case .quote(let content):
        return "HStack { Rectangle().frame(width: 3); Text(\"\(escape(content))\").italic() }"
    }
}

/// Emit Metal shader source (.metal file content) for a shader node.
public func emitMetalShader(_ node: Node) -> String {
    var lines: [String] = []
    lines.append("#include <metal_stdlib>")
    lines.append("using namespace metal;")
    lines.append("")
    lines.append("struct VertexOut {")
    lines.append("    float4 position [[position]];")
    lines.append("    float4 color;")
    lines.append("};")
    lines.append("")
    lines.append("vertex VertexOut vertexMain(uint vid [[vertex_id]]) {")
    lines.append("    VertexOut out;")
    lines.append("    out.position = float4(0.0, 0.0, 0.0, 1.0);")
    lines.append("    out.color = float4(0.36, 0.49, 1.0, 1.0); // accent")
    lines.append("    return out;")
    lines.append("}")
    lines.append("")
    lines.append("fragment float4 fragmentMain(VertexOut in [[stage_in]]) {")
    lines.append("    return in.color;")
    lines.append("}")
    return lines.joined(separator: "\n")
}
