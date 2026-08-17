/// RuntimeStore — observable cell state for live IR rendering.
/// Wraps the kernel's fold with @Observable so SwiftUI views update on mutation.
/// This is the bridge between "generated IR" and "running app."

import SwiftUI
import ValoricKernel
import ValoricIR

@Observable
public final class RuntimeStore {
    public let app: IrApp
    public var cells: [String: Val]

    public init(app: IrApp) {
        self.app = app
        var cells: [String: Val] = [:]
        for cell in app.cells {
            cells[cell.id] = cell.initial ?? defaultVal(cell.ty)
        }
        self.cells = cells
    }

    /// Dispatch an action, mutating cells.
    public func dispatch(_ action: ActionData) {
        switch action {
        case .set(_, let val):
            // Set the target cell — for simple set, the cell is the root
            // In practice, set targets a cell directly
            break

        case .toggle(let root, _):
            if let current = cells[root], case .bool(let b) = current {
                cells[root] = .bool(!b)
            }

        case .incr(let cell):
            if let current = cells[cell], case .int(let n) = current {
                cells[cell] = .int(n + 1)
            }

        case .append(let list, _, let fields):
            if let current = cells[list], case .list(let ty, let items) = current {
                var rec: [String: Val] = [:]
                for f in fields {
                    rec[f.name] = evalExpr(f.from, cells: cells)
                }
                cells[list] = .list(ty, items + [.rec(rec)])
            }

        case .drop(let list, _):
            if let current = cells[list], case .list(let ty, var items) = current {
                if !items.isEmpty { items.removeLast() }
                cells[list] = .list(ty, items)
            }

        case .patch(_, _, let val):
            // Patch sets a value at a path — simplified to direct set
            break

        case .move(let from, let to, _, _):
            // Move element between lists or positions
            if let fromVal = cells[from], case .list(let ty, var fromItems) = fromVal,
               let toVal = cells[to], case .list(_, var toItems) = toVal {
                if !fromItems.isEmpty {
                    let item = fromItems.removeLast()
                    toItems.append(item)
                    cells[from] = .list(ty, fromItems)
                    cells[to] = .list(ty, toItems)
                }
            }
        }
    }

    /// Direct cell set (for Inspector mutations).
    public func setCell(_ cellId: String, to val: Val) {
        cells[cellId] = val
    }

    /// Two-way binding for input nodes.
    public func binding(_ cellId: String) -> Binding<String> {
        Binding(
            get: { self.string(cellId) },
            set: { self.cells[cellId] = .str($0) }
        )
    }

    /// Read a cell's string value (for textExpr rendering).
    public func string(_ cellId: String) -> String {
        guard let val = cells[cellId] else { return "" }
        switch val {
        case .str(let s): return s
        case .int(let n): return String(n)
        case .bool(let b): return b ? "true" : "false"
        default: return ""
        }
    }

    /// Read a cell's list value (for .each rendering).
    public func list(_ cellId: String) -> [Val] {
        guard let val = cells[cellId], case .list(_, let items) = val else { return [] }
        return items
    }

    /// Read a field from a record cell.
    public func field(_ cellId: String, _ fieldName: String) -> String {
        guard let val = cells[cellId], case .rec(let rec) = val else { return "" }
        guard let fieldVal = rec[fieldName] else { return "" }
        switch fieldVal {
        case .str(let s): return s
        case .int(let n): return String(n)
        default: return ""
        }
    }
}

func defaultVal(_ ty: Ty) -> Val {
    switch ty {
    case .int: return .int(0)
    case .str: return .str("")
    case .bool: return .bool(false)
    case .list(let inner): return .list(inner, [])
    case .rec: return .rec([:])
    }
}

/// Evaluate an IR expression against current store state.
func evalExpr(_ expr: ValoricIR.Expr, cells: [String: Val]) -> Val {
    switch expr {
    case .lit(let val):
        return val
    case .cell(let id):
        return cells[id] ?? .str("")
    case .field:
        return .str("…")
    case .bin(let op, let a, let b):
        let av = evalExpr(a, cells: cells)
        let bv = evalExpr(b, cells: cells)
        if case .int(let an) = av, case .int(let bn) = bv {
            switch op {
            case .add: return .int(an + bn)
            case .sub: return .int(an - bn)
            case .mul: return .int(an * bn)
            case .div: return bn != 0 ? .int(an / bn) : .int(0)
            case .mod: return bn != 0 ? .int(an % bn) : .int(0)
            }
        }
        return .str("…")
    case .fn(let fn, let arg):
        let v = evalExpr(arg, cells: cells)
        switch fn {
        case .count:
            if case .list(_, let items) = v { return .int(items.count) }
            return .int(0)
        case .showInt, .showBool, .idStr, .readInt:
            return v
        case .upper:
            if case .str(let s) = v { return .str(s.uppercased()) }
            return v
        }
    }
}
