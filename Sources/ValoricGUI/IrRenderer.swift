/// IR Renderer — live SwiftUI views from IR nodes.
/// This is the canvas: it takes the IR tree and renders it as interactive SwiftUI.
/// No code generation needed — the IR IS the running app.

import SwiftUI
import ValoricIR

/// Renders an IR app as a live SwiftUI view tree.
public struct IrView: View {
    public let app: IrApp
    public let t: Token

    public init(app: IrApp, t: Token) {
        self.app = app
        self.t = t
    }

    public var body: some View {
        ScrollView {
            renderNode(app.root)
                .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    func renderNode(_ node: Node) -> AnyView {
        AnyView(
            Group {
                switch node.k {
                case .stack(let dir, let gap, let kids):
                    if dir == .v {
                        VStack(alignment: .leading, spacing: rankToPoints(gap)) {
                            ForEach(kids, id: \.id) { kid in renderChild(kid) }
                        }
                    } else {
                        HStack(spacing: rankToPoints(gap)) {
                            ForEach(kids, id: \.id) { kid in renderChild(kid) }
                        }
                    }
                case .text(let content):
                    Text(content)
                        .font(.system(size: t.body))
                        .foregroundColor(t.text)
                case .textExpr(_):
                    Text("…")
                        .font(.system(size: t.body))
                        .foregroundColor(t.textDim)
                case .button(let label, _):
                    Text(label)
                        .font(.system(size: t.label, weight: .medium))
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(t.accent).foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: t.radius("pill")))
                case .input(_, let placeholder):
                    TextField(placeholder, text: .constant(""))
                        .textFieldStyle(.roundedBorder).frame(height: 36)
                case .img(src: _, alt: let alt):
                    RoundedRectangle(cornerRadius: t.radius("card"))
                        .fill(t.surface2).frame(height: 120)
                        .overlay(Text(alt).font(.system(size: t.caption)).foregroundColor(t.textFaint))
                case .grid(_, let gap, let kids):
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: rankToPoints(gap)), count: 3), spacing: rankToPoints(gap)) {
                        ForEach(kids, id: \.id) { kid in renderChild(kid) }
                    }
                case .screen(_, let kids):
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(kids, id: \.id) { kid in renderChild(kid) }
                    }
                case .checkout(let label, _):
                    Text(label)
                        .font(.system(size: t.label, weight: .semibold))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(t.accent).foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: t.radius("pill")))
                case .each(_, let kids):
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(kids, id: \.id) { kid in renderChild(kid) }
                    }
                // ── Document blocks ─────────────────────────────────────
                case .doc(let kids):
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(kids, id: \.id) { kid in renderChild(kid) }
                    }
                case .heading(_, let content):
                    Text(content)
                        .font(.system(size: t.heading, weight: .bold))
                        .foregroundColor(t.text)
                case .paragraph(let content):
                    Text(content)
                        .font(.system(size: t.body))
                        .foregroundColor(t.text)
                case .todo(_, let content):
                    HStack(spacing: 8) {
                        Image(systemName: "square")
                            .font(.system(size: t.body))
                            .foregroundColor(t.textDim)
                        Text(content)
                            .font(.system(size: t.body))
                            .foregroundColor(t.text)
                    }
                case .bullet(let content):
                    HStack(spacing: 8) {
                        Text("•")
                            .font(.system(size: t.body))
                            .foregroundColor(t.textDim)
                        Text(content)
                            .font(.system(size: t.body))
                            .foregroundColor(t.text)
                    }
                case .toggle(_, let content, let kids):
                    DisclosureGroup(content) {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(kids, id: \.id) { kid in renderChild(kid) }
                        }
                    }
                    .foregroundColor(t.text)
                case .divider:
                    Divider()
                        .background(t.border)
                case .callout(_, let content):
                    HStack(spacing: 8) {
                        Text("💡")
                        Text(content)
                            .font(.system(size: t.body))
                            .foregroundColor(t.text)
                    }
                    .padding(12)
                    .background(t.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: t.radius("panel")))
                case .code(_, let content):
                    Text(content)
                        .font(.system(size: t.body, design: .monospaced))
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(t.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: t.radius("control")))
                case .quote(let content):
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(t.border)
                            .frame(width: 3)
                        Text(content)
                            .font(.system(size: t.body))
                            .foregroundColor(t.textDim)
                            .italic()
                    }
                    .padding(.vertical, 4)
                case .shader:
                    RoundedRectangle(cornerRadius: t.radius("card"))
                        .fill(LinearGradient(colors: [t.accent, t.surface2], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(height: 160)
                        .overlay(Text("Shader Surface").font(.system(size: t.caption)).foregroundColor(.white))
                }
            }
        )
    }

    @ViewBuilder
    func renderChild(_ entry: ChildEntry) -> some View {
        renderNode(Node(id: entry.id, k: entry.k, style: entry.style, role: entry.role))
    }

    func rankToPoints(_ rank: SpaceRank) -> CGFloat {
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
}

/// A preview card showing the IR rendered at a small scale.
public struct IrPreview: View {
    public let app: IrApp
    public let t: Token

    public init(app: IrApp, t: Token) {
        self.app = app
        self.t = t
    }

    public var body: some View {
        IrView(app: app, t: t)
            .background(t.bg)
            .clipShape(RoundedRectangle(cornerRadius: t.radius("card")))
            .overlay(
                RoundedRectangle(cornerRadius: t.radius("card"))
                    .stroke(t.border, lineWidth: 1)
            )
    }
}
