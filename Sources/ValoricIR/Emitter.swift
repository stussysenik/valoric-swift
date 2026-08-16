/// IR Emitter — the compiler backend.
/// Transforms the validated IR tree into SwiftUI source code.
/// This is where the IR becomes a running application.

import Foundation

/// Emission target platform.
public enum Target: Sendable {
    case swiftUI
    case react
    case flutter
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
    }
}

// ── SwiftUI emission ─────────────────────────────────────────────────

func emitSwiftUI(_ app: IrApp, config: EmitConfig) -> String {
    var lines: [String] = []

    // Header
    lines.append("import SwiftUI")
    lines.append("")
    lines.append("struct ContentView: View {")
    lines.append("\tvar body: some View {")
    lines.append("\t\(config.indent)\(emitNode(app.root, config: config, depth: 2))")
    lines.append("\t}")
    lines.append("}")

    // Preview
    if config.includePreview {
        lines.append("")
        lines.append("#Preview {")
        lines.append("\tContentView()")
        lines.append("}")
    }

    return lines.joined(separator: "\n")
}

func emitNode(_ node: Node, config: EmitConfig, depth: Int) -> String {
    let indent = String(repeating: config.indent, count: depth)
    let childIndent = String(repeating: config.indent, count: depth + 1)

    switch node.k {
    case .stack(let dir, _, let kids):
        let axis = dir == .v ? "VStack" : "HStack"
        if kids.isEmpty {
            return "\(axis) { }"
        }
        let children = kids.map { emitChildEntry($0, config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
        return "\(axis) {\n\(childIndent)\(children)\n\(indent)}"

    case .text(let content):
        return "Text(\"\(escape(content))\")"

    case .button(label: let label, _):
        return "Button(\"\(escape(label))\") { }"

    case .input(let cell, let placeholder):
        return "TextField(\"\(escape(placeholder))\", text: .constant(\"\"))"

    case .img(src: let src, alt: let alt):
        return "Image(\"\(escape(src))\") // \(escape(alt))"

    case .grid(_, _, let kids):
        if kids.isEmpty {
            return "Grid { }"
        }
        let children = kids.map { emitChildEntry($0, config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
        return "Grid {\n\(childIndent)\(children)\n\(indent)}"

    case .screen(_, let kids):
        if kids.isEmpty {
            return "NavigationStack { }"
        }
        let children = kids.map { emitChildEntry($0, config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
        return "NavigationStack {\n\(childIndent)\(children)\n\(indent)}"

    case .checkout(label: let label, _):
        return "Button(\"\(escape(label))\") { }"

    case .each(let src, let kids):
        if kids.isEmpty {
            return "ForEach(\(src)) { }"
        }
        let children = kids.map { emitChildEntry($0, config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
        return "ForEach(\(src)) {\n\(childIndent)\(children)\n\(indent)}"
    }
}

func emitChildEntry(_ entry: ChildEntry, config: EmitConfig, depth: Int) -> String {
    let node = Node(id: entry.id, k: entry.k, style: entry.style, role: entry.role)
    return emitNode(node, config: config, depth: depth)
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
    lines.append(emitReactNode(app.root, config: config, depth: 2))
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
    case .button(label: let label, _):
        return "ElevatedButton(onPressed: () {}, child: Text('\(label)'))"
    case .input(_, let placeholder):
        return "TextField(decoration: InputDecoration(hintText: '\(placeholder)'))"
    case .img(src: let src, alt: _):
        return "Image.network('\(src)')"
    case .each(let src, let kids):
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
    }
}

func emitFlutterChild(_ entry: ChildEntry, config: EmitConfig, depth: Int) -> String {
    emitFlutterNode(Node(id: entry.id, k: entry.k), config: config, depth: depth)
}
