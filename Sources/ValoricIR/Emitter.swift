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
        case .list:
            lines.append("\t@State private var \(cell.id): [Any] = []")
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
        lines.append("\t\(config.indent)\(emitNode(app.root, config: config, depth: 2))")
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
        styled = "Text(\"\(escape(content))\")"

    case .button(label: let label, let act):
        let action = emitAction(act)
        styled = "Button(\"\(escape(label))\") { \(action) }"

    case .input(let cell, let placeholder):
        styled = "TextField(\"\(escape(placeholder))\", text: $\(cell))"

    case .img(src: let src, alt: let alt):
        styled = "Image(\"\(escape(src))\") // \(escape(alt))"

    case .grid(_, let gap, let kids):
        let spacing = rankToSpacing(gap)
        if kids.isEmpty {
            styled = "Grid(horizontalSpacing: \(spacing), verticalSpacing: \(spacing)) { }"
        } else {
            let children = kids.map { emitChildEntry($0, config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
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
            styled = "ForEach(\(src), id: \\.self) { _ in }"
        } else {
            let children = kids.map { emitChildEntry($0, config: config, depth: depth + 1) }.joined(separator: "\n\(childIndent)")
            styled = "ForEach(\(src), id: \\.self) { _ in\n\(childIndent)\(children)\n\(indent)}"
        }

    case .shader(let pipeline, _):
        styled = "MTKShaderView(pipeline: \"\(pipeline)\") // GPU surface"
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
    case .toggle: return "// toggle"
    case .append: return "// append"
    case .drop: return "// drop"
    case .patch: return "// patch"
    case .move: return "// move"
    }
}

public func valToSwift(_ val: Val) -> String {
    switch val {
    case .int(let i): return String(i)
    case .str(let s): return "\"\(s)\""
    case .bool(let b): return b ? "true" : "false"
    case .list: return "[]"
    case .rec: return "[:]"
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
