/// Layout result — the solved output of FissionAI.
/// A frame for every node. Renderer consumes this to place views.

import Foundation
import ValoricIR

public struct LayoutFrame: Sendable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }

    public init(_ point: Point, _ size: Size) {
        self.x = point.x; self.y = point.y; self.width = size.width; self.height = size.height
    }
}

public struct LayoutResult: Sendable {
    public let frames: [NodeId: LayoutFrame]
    public let contentSize: Size

    public init(frames: [NodeId: LayoutFrame], contentSize: Size) {
        self.frames = frames
        self.contentSize = contentSize
    }

    public func frame(for nodeId: NodeId) -> LayoutFrame {
        frames[nodeId] ?? LayoutFrame(x: 0, y: 0, width: 0, height: 0)
    }
}

/// The full pipeline: IR → constraints → solution → frames.
public struct FissionEngine {
    public let context: LayoutContext
    public let rules: [SpaceRank: SpacingRule]

    public init(
        context: LayoutContext,
        rules: [SpaceRank: SpacingRule] = defaultSpacingRules
    ) {
        self.context = context
        self.rules = rules
    }

    public func layout(_ app: IrApp) -> LayoutResult {
        let constraints = generateConstraints(for: app, in: context, rules: rules)
        var solver = CassowarySolver()
        solver.add(constraints)
        let solution = solver.solve()
        return framesFromSolution(solution, root: app.root)
    }
}

func framesFromSolution(_ solution: [LayoutVariable: Double], root: Node) -> LayoutResult {
    var frames: [NodeId: LayoutFrame] = [:]
    var maxX: Double = 0
    var maxY: Double = 0

    func walk(_ node: Node) {
        let x = solution[LayoutVariable(node.id, .x)] ?? 0
        let y = solution[LayoutVariable(node.id, .y)] ?? 0
        let w = solution[LayoutVariable(node.id, .width)] ?? 0
        let h = solution[LayoutVariable(node.id, .height)] ?? 0
        frames[node.id] = LayoutFrame(x: x, y: y, width: w, height: h)

        maxX = max(maxX, x + w)
        maxY = max(maxY, y + h)

        for child in children(of: node) {
            walk(child)
        }
    }

    walk(root)

    return LayoutResult(
        frames: frames,
        contentSize: Size(width: maxX, height: maxY)
    )
}

func children(of node: Node) -> [Node] {
    switch node.k {
    case .stack(_, _, let kids), .grid(_, _, let kids), .each(_, let kids),
         .screen(_, let kids), .doc(let kids):
        return kids.map { Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role) }
    case .toggle(_, _, let kids):
        return kids.map { Node(id: $0.id, k: $0.k, style: $0.style, role: $0.role) }
    default:
        return []
    }
}
