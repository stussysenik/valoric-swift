/// SwiftUI Layout integration for FissionAI.
/// Apple-only (SwiftUI). The cross-platform solver lives in FissionAI module.

import SwiftUI
import FissionAI
import ValoricIR

/// A SwiftUI Layout that places children at FissionAI-solved positions.
public struct FissionLayout: Layout {
    public let result: LayoutResult

    public init(_ result: LayoutResult) {
        self.result = result
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        CGSize(
            width: result.contentSize.width,
            height: result.contentSize.height
        )
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        for subview in subviews {
            let nodeId = subview[NodeIdKey.self]
            guard !nodeId.isEmpty else { continue }
            let frame = result.frame(for: nodeId)
            subview.place(
                at: CGPoint(x: bounds.minX + frame.x, y: bounds.minY + frame.y),
                proposal: ProposedViewSize(width: frame.width, height: frame.height)
            )
        }
    }
}

public struct NodeIdKey: LayoutValueKey {
    public static let defaultNodeId: NodeId = ""
    public typealias Value = NodeId
    public static var defaultValue: NodeId { "" }
}

extension View {
    /// Tags a view with its IR node ID for FissionLayout lookup.
    public func nodeId(_ id: NodeId) -> some View {
        layoutValue(key: NodeIdKey.self, value: id)
    }
}

/// Top-level view: solves IR → renders with FissionLayout.
public struct FissionView: View {
    public let app: IrApp
    public let context: LayoutContext

    public init(app: IrApp, context: LayoutContext) {
        self.app = app
        self.context = context
    }

    public var body: some View {
        let engine = FissionEngine(context: context)
        let result = engine.layout(app)

        FissionLayout(result) {
            NodeView(node: app.root, app: app)
        }
    }
}

struct NodeView: View {
    let node: Node
    let app: IrApp

    var body: some View {
        let frame = LayoutFrame(x: 0, y: 0, width: 0, height: 0)
        Group {
            switch node.k {
            case .stack(let dir, _, let kids):
                if dir == .v {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(kids, id: \.id) { kid in
                            NodeView(node: Node(id: kid.id, k: kid.k, style: kid.style, role: kid.role), app: app)
                        }
                    }
                } else {
                    HStack(spacing: 0) {
                        ForEach(kids, id: \.id) { kid in
                            NodeView(node: Node(id: kid.id, k: kid.k, style: kid.style, role: kid.role), app: app)
                        }
                    }
                }
            case .text(let content):
                Text(content)
            case .button(let label, _):
                Text(label)
            default:
                EmptyView()
            }
        }
        .nodeId(node.id)
    }
}
