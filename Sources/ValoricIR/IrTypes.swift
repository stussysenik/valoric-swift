/// The canonical document IR — one spelling, every projection.
/// Mirrors the Haxe authority at ~/Desktop/valoric/kernel/ir/Ir.hx.
/// No Apple frameworks. Cross-platform. Sendable.

import Foundation

// ── Identity ──────────────────────────────────────────────────────────

public typealias NodeId = String
public typealias CellId = String

// ── Enums ─────────────────────────────────────────────────────────────

public enum Dir: String, Codable, Sendable { case h, v }

public enum Cols: String, Codable, Sendable { case two = "2", three = "3", four = "4", six = "6" }

public enum SpaceRank: String, Codable, Sendable {
    case micro, inline, withinGroup = "within-group", groupPad = "group-pad"
    case betweenGroups = "between-groups", betweenSections = "between-sections", page
}

public indirect enum Ty: Codable, Sendable, Equatable {
    case int, str, bool
    case list(Ty)
    case rec([Field])
}

public struct Field: Codable, Sendable, Equatable {
    public let name: String
    public let ty: Ty
    public init(name: String, ty: Ty) { self.name = name; self.ty = ty }
}

public enum Kind: String, Codable, Sendable {
    case stack, text, button, input, each, img, grid, screen, checkout, shader
}

public enum Role: String, Codable, Sendable {
    case head, sub, body, note, nav, item, media, val, none
}

public enum Slot: String, Codable, Sendable { case text, label }

public enum FnName: String, Codable, Sendable {
    case idStr = "id-str", upper, showInt = "show-int", showBool = "show-bool"
    case readInt = "read-int", count
}

public enum BinOp: String, Codable, Sendable { case add = "+", sub = "-", mul = "*", div = "/", mod = "%" }

// ── Values ────────────────────────────────────────────────────────────

public indirect enum Val: Codable, Sendable, Equatable {
    case int(Int)
    case str(String)
    case bool(Bool)
    case list(Ty, [Val])
    case rec([String: Val])
}

// ── Expressions ───────────────────────────────────────────────────────

public indirect enum Expr: Codable, Sendable, Equatable {
    case lit(Val)
    case cell(CellId)
    case field(String)
    case bin(BinOp, Expr, Expr)
    case fn(FnName, Expr)
}

// ── Actions ───────────────────────────────────────────────────────────

public indirect enum ActionData: Codable, Sendable, Equatable {
    case set(cell: CellId, to: Val)
    case toggle(root: CellId, steps: [PathStep])
    case incr(cell: CellId)
    case append(list: CellId, seq: CellId, fields: [AField])
    case drop(list: CellId, key: Expr)
    case patch(root: CellId, steps: [PathStep], to: Val)
    case move(from: CellId, to: CellId, key: String, before: String?)
}

public struct AField: Codable, Sendable, Equatable {
    public let name: String
    public let from: Expr
    public init(name: String, from: Expr) { self.name = name; self.from = from }
}

public enum PathStep: Codable, Sendable, Equatable {
    case key(String)
    case field(String)
}

// ── Cells ─────────────────────────────────────────────────────────────

public struct Cell: Codable, Sendable, Equatable {
    public let id: CellId
    public let ty: Ty
    public let initial: Val?
    public let from: Expr?
    public init(id: CellId, ty: Ty, initial: Val? = nil, from: Expr? = nil) {
        self.id = id; self.ty = ty; self.initial = initial; self.from = from
    }
}

// ── Edges ─────────────────────────────────────────────────────────────

public struct EdgeData: Codable, Sendable, Equatable {
    public let src: String
    public let fn: FnName
    public let dst: NodeId
    public let slot: Slot
    public init(src: String, fn: FnName, dst: NodeId, slot: Slot) {
        self.src = src; self.fn = fn; self.dst = dst; self.slot = slot
    }
}

// ── Style ─────────────────────────────────────────────────────────────

public struct IrStyle: Codable, Sendable, Equatable {
    public let align: String?
    public let bg: String?
    public let fg: String?
    public let family: String?
    public let weight: String?
    public let step: String?
    public let track: String?
    public let measure: String?
    public let pad: SpaceRank?
    public let radius: String?
    public let shadow: String?
    public let border: BorderStyle?
    public let motion: String?

    public init(
        align: String? = nil, bg: String? = nil, fg: String? = nil,
        family: String? = nil, weight: String? = nil, step: String? = nil,
        track: String? = nil, measure: String? = nil, pad: SpaceRank? = nil,
        radius: String? = nil, shadow: String? = nil, border: BorderStyle? = nil,
        motion: String? = nil
    ) {
        self.align = align; self.bg = bg; self.fg = fg; self.family = family
        self.weight = weight; self.step = step; self.track = track; self.measure = measure
        self.pad = pad; self.radius = radius; self.shadow = shadow; self.border = border
        self.motion = motion
    }
}

public struct BorderStyle: Codable, Sendable, Equatable {
    public let w: String
    public let p: String
    public init(w: String, p: String) { self.w = w; self.p = p }
}

// ── Nodes ─────────────────────────────────────────────────────────────

public struct ChildEntry: Codable, Sendable, Equatable {
    public let id: NodeId
    public let pos: String
    public let k: NodeKind
    public let style: IrStyle?
    public let role: Role?
    public let x: Int?
    public let y: Int?
    public let w: Int?
    public let h: Int?

    public init(
        id: NodeId, pos: String, k: NodeKind, style: IrStyle? = nil,
        role: Role? = nil, x: Int? = nil, y: Int? = nil, w: Int? = nil, h: Int? = nil
    ) {
        self.id = id; self.pos = pos; self.k = k; self.style = style
        self.role = role; self.x = x; self.y = y; self.w = w; self.h = h
    }
}

public indirect enum NodeKind: Codable, Sendable, Equatable {
    case stack(dir: Dir, gap: SpaceRank, kids: [ChildEntry])
    case text(content: String)
    case textExpr(expr: Expr)
    case button(label: String, act: ActionData)
    case input(cell: CellId, placeholder: String)
    case each(src: CellId, kids: [ChildEntry])
    case img(src: String, alt: String)
    case grid(cols: Cols, gap: SpaceRank, kids: [ChildEntry])
    case screen(at: CellId, kids: [ChildEntry])
    case checkout(label: String, list: CellId)
    case shader(pipeline: String, threads: String)
    // ── Document blocks ─────────────────────────────────────────────
    case doc(kids: [ChildEntry])
    case heading(level: Int, text: String)
    case paragraph(text: String)
    case todo(checked: Bool, text: String)
    case bullet(text: String)
    case toggle(collapsed: Bool, text: String, kids: [ChildEntry])
    case divider
    case callout(icon: String, text: String)
    case code(language: String, text: String)
    case quote(text: String)
}

public struct Node: Codable, Sendable, Equatable {
    public let id: NodeId
    public let k: NodeKind
    public let style: IrStyle?
    public let role: Role?
    public init(id: NodeId, k: NodeKind, style: IrStyle? = nil, role: Role? = nil) {
        self.id = id; self.k = k; self.style = style; self.role = role
    }
}

// ── The App ───────────────────────────────────────────────────────────

public struct IrApp: Codable, Sendable, Equatable {
    public let v: Int
    public let cells: [Cell]
    public let edges: [EdgeData]
    public let root: Node
    public let clock: CellId?
    public let fork: Data?

    public init(
        v: Int, cells: [Cell], edges: [EdgeData], root: Node,
        clock: CellId? = nil, fork: Data? = nil
    ) {
        self.v = v; self.cells = cells; self.edges = edges
        self.root = root; self.clock = clock; self.fork = fork
    }
}

// ── Mutation — pure transforms on the IR tree ────────────────────────

/// Mutate a node's style by id, recursively walking the tree.
public func setNodeStyle(_ app: IrApp, _ nodeId: String, _ style: IrStyle?) -> IrApp {
    let newRoot = mutateNodeStyle(app.root, nodeId, style)
    return IrApp(v: app.v, cells: app.cells, edges: app.edges, root: newRoot, clock: app.clock, fork: app.fork)
}

func mutateNodeStyle(_ node: Node, _ nodeId: String, _ style: IrStyle?) -> Node {
    if node.id == nodeId {
        return Node(id: node.id, k: node.k, style: style, role: node.role)
    }
    // Recurse into container children
    let newK: NodeKind
    switch node.k {
    case .stack(let dir, let gap, let kids):
        newK = .stack(dir: dir, gap: gap, kids: kids.map { entry in
            ChildEntry(id: entry.id, pos: entry.pos, k: mutateNodeStyle(Node(id: entry.id, k: entry.k, style: entry.style, role: entry.role), nodeId, style).k, style: entry.style, role: entry.role, x: entry.x, y: entry.y, w: entry.w, h: entry.h)
        })
    case .grid(let cols, let gap, let kids):
        newK = .grid(cols: cols, gap: gap, kids: kids.map { entry in
            ChildEntry(id: entry.id, pos: entry.pos, k: mutateNodeStyle(Node(id: entry.id, k: entry.k, style: entry.style, role: entry.role), nodeId, style).k, style: entry.style, role: entry.role, x: entry.x, y: entry.y, w: entry.w, h: entry.h)
        })
    case .screen(_, let kids):
        newK = .screen(at: "", kids: kids.map { entry in
            ChildEntry(id: entry.id, pos: entry.pos, k: mutateNodeStyle(Node(id: entry.id, k: entry.k, style: entry.style, role: entry.role), nodeId, style).k, style: entry.style, role: entry.role, x: entry.x, y: entry.y, w: entry.w, h: entry.h)
        })
    case .doc(let kids):
        newK = .doc(kids: kids.map { entry in
            ChildEntry(id: entry.id, pos: entry.pos, k: mutateNodeStyle(Node(id: entry.id, k: entry.k, style: entry.style, role: entry.role), nodeId, style).k, style: entry.style, role: entry.role, x: entry.x, y: entry.y, w: entry.w, h: entry.h)
        })
    case .toggle(_, _, let kids):
        newK = .toggle(collapsed: false, text: "", kids: kids.map { entry in
            ChildEntry(id: entry.id, pos: entry.pos, k: mutateNodeStyle(Node(id: entry.id, k: entry.k, style: entry.style, role: entry.role), nodeId, style).k, style: entry.style, role: entry.role, x: entry.x, y: entry.y, w: entry.w, h: entry.h)
        })
    default:
        newK = node.k
    }
    return Node(id: node.id, k: newK, style: node.style, role: node.role)
}

/// Update a cell's initial value.
public func updateCell(_ app: IrApp, _ cellId: String, _ value: Val) -> IrApp {
    let newCells = app.cells.map { cell in
        cell.id == cellId ? Cell(id: cell.id, ty: cell.ty, initial: value, from: cell.from) : cell
    }
    return IrApp(v: app.v, cells: newCells, edges: app.edges, root: app.root, clock: app.clock, fork: app.fork)
}
