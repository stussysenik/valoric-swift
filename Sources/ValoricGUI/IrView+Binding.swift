/// IrView+Binding — live SwiftUI views bound to a RuntimeStore.
/// Replaces the static .constant("") bindings with real two-way state.

import SwiftUI
import ValoricIR

/// A live, interactive IR view that binds to a RuntimeStore.
public struct LiveIrView: View {
    public let app: IrApp
    public let store: RuntimeStore
    public let t: Token

    public init(app: IrApp, store: RuntimeStore, t: Token) {
        self.app = app
        self.store = store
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
        switch node.k {
        case .stack(let dir, let gap, let kids):
            return AnyView(renderStack(dir: dir, gap: gap, kids: kids))
        case .text(let content):
            return AnyView(Text(content)
                .font(.system(size: t.body))
                .foregroundColor(t.text))
        case .textExpr(let expr):
            return AnyView(Text(evalExpr(expr))
                .font(.system(size: t.body))
                .foregroundColor(t.text))
        case .button(let label, let action):
            return AnyView(Button(action: { store.dispatch(action) }) {
                Text(label)
                    .font(.system(size: t.label, weight: .medium))
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(t.accent).foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: t.radius("pill")))
            })
        case .input(let cellId, let placeholder):
            return AnyView(TextField(placeholder, text: store.binding(cellId))
                .textFieldStyle(.roundedBorder).frame(height: 36))
        case .each(let src, _):
            let items = store.list(src)
            return AnyView(ForEach(Array(items.enumerated()), id: \.offset) { _, _ in
                Text("item")
            })
        case .img(_, let alt):
            return AnyView(RoundedRectangle(cornerRadius: t.radius("card"))
                .fill(t.surface2).frame(height: 120)
                .overlay(Text(alt).font(.system(size: t.caption)).foregroundColor(t.textFaint)))
        case .grid(_, let gap, let kids):
            return AnyView(LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: rankToPoints(gap)), count: 3), spacing: rankToPoints(gap)) {
                ForEach(kids, id: \.id) { kid in renderChild(kid) }
            })
        case .screen(_, let kids):
            return AnyView(VStack(alignment: .leading, spacing: 16) {
                ForEach(kids, id: \.id) { kid in renderChild(kid) }
            })
        case .checkout(let label, _):
            return AnyView(Text(label)
                .font(.system(size: t.label, weight: .semibold))
                .frame(maxWidth: .infinity).padding(.vertical, 12)
                .background(t.accent).foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: t.radius("pill"))))
        default:
            return AnyView(renderDocNode(node))
        }
    }

    func renderStack(dir: Dir, gap: SpaceRank, kids: [ChildEntry]) -> some View {
        Group {
            if dir == .v {
                VStack(alignment: .leading, spacing: rankToPoints(gap)) {
                    ForEach(kids, id: \.id) { kid in renderChild(kid) }
                }
            } else {
                HStack(spacing: rankToPoints(gap)) {
                    ForEach(kids, id: \.id) { kid in renderChild(kid) }
                }
            }
        }
    }

    func renderDocNode(_ node: Node) -> AnyView {
        switch node.k {
        case .doc(let kids):
            return AnyView(VStack(alignment: .leading, spacing: 4) {
                ForEach(kids, id: \.id) { kid in renderChild(kid) }
            })
        case .heading(_, let content):
            return AnyView(Text(content).font(.system(size: t.heading, weight: .bold)).foregroundColor(t.text))
        case .paragraph(let content):
            return AnyView(Text(content).font(.system(size: t.body)).foregroundColor(t.text))
        case .todo(_, let content):
            return AnyView(HStack(spacing: 8) {
                Image(systemName: "square").font(.system(size: t.body)).foregroundColor(t.textDim)
                Text(content).font(.system(size: t.body)).foregroundColor(t.text)
            })
        case .bullet(let content):
            return AnyView(HStack(spacing: 8) {
                Text("•").font(.system(size: t.body)).foregroundColor(t.textDim)
                Text(content).font(.system(size: t.body)).foregroundColor(t.text)
            })
        case .toggle(_, let content, let kids):
            return AnyView(DisclosureGroup(content) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(kids, id: \.id) { kid in renderChild(kid) }
                }
            }.foregroundColor(t.text))
        case .divider:
            return AnyView(Divider().background(t.border))
        case .callout(_, let content):
            return AnyView(HStack(spacing: 8) {
                Text("💡")
                Text(content).font(.system(size: t.body)).foregroundColor(t.text)
            }.padding(12).background(t.surface2).clipShape(RoundedRectangle(cornerRadius: t.radius("panel"))))
        case .code(_, let content):
            return AnyView(Text(content).font(.system(size: t.body, design: .monospaced)).padding(12)
                .frame(maxWidth: .infinity, alignment: .leading).background(t.surface2)
                .clipShape(RoundedRectangle(cornerRadius: t.radius("control"))))
        case .quote(let content):
            return AnyView(HStack(spacing: 8) {
                Rectangle().fill(t.border).frame(width: 3)
                Text(content).font(.system(size: t.body)).foregroundColor(t.textDim).italic()
            }.padding(.vertical, 4))
        case .shader:
            return AnyView(RoundedRectangle(cornerRadius: t.radius("card"))
                .fill(LinearGradient(colors: [t.accent, t.surface2], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(height: 160)
                .overlay(Text("Shader Surface").font(.system(size: t.caption)).foregroundColor(.white)))
        default:
            return AnyView(EmptyView())
        }
    }

    func renderChild(_ entry: ChildEntry) -> AnyView {
        renderNode(Node(id: entry.id, k: entry.k, style: entry.style, role: entry.role))
    }

    func evalExpr(_ expr: ValoricIR.Expr) -> String {
        switch expr {
        case .lit(let val):
            switch val {
            case .str(let s): return s
            case .int(let n): return String(n)
            case .bool(let b): return b ? "true" : "false"
            default: return "…"
            }
        case .cell(let id):
            return store.string(id)
        case .field:
            return "…"
        case .bin(let op, let a, let b):
            let av = evalExpr(a)
            let bv = evalExpr(b)
            if let an = Int(av), let bn = Int(bv) {
                switch op {
                case .add: return String(an + bn)
                case .sub: return String(an - bn)
                case .mul: return String(an * bn)
                case .div: return bn != 0 ? String(an / bn) : "∞"
                case .mod: return bn != 0 ? String(an % bn) : "∞"
                }
            }
            return "\(av)\(bv)"
        case .fn(let fn, let arg):
            let v = evalExpr(arg)
            switch fn {
            case .idStr: return v
            case .upper: return v.uppercased()
            case .showInt: return v
            case .showBool: return v
            case .readInt: return v
            case .count: return String(store.list(v).count)
            }
        }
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
