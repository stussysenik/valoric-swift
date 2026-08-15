/// Expression language for derived state.
/// Pure evaluator — reads state, returns an integer, never mutates.

public indirect enum Expr: Sendable {
    case field(String)          // read a field from context
    case cell(String)           // read a cell value by id
    case lit(Int)               // literal integer
    case bin(BinOp, Expr, Expr) // binary operation
    case fn(FnName, Expr)       // named function
}

public enum BinOp: Sendable {
    case add, sub, mul, div, mod
}

public enum FnName: Sendable {
    case idStr, upper, showInt, showBool, readInt, count
}

public struct EvalError: Error, Sendable {
    public let message: String
    public init(_ message: String) { self.message = message }
}

/// Evaluate an expression against a state and cell store.
/// Cells are a separate namespace — the runtime's mutable variables.
public func eval(
    _ expr: Expr,
    state: State,
    cells: [String: Int],
    contextPath: String
) throws -> Int {
    switch expr {
    case .field(let name):
        guard let v = state[contextPath]?[name] else {
            throw EvalError("missing field \(name) at \(contextPath)")
        }
        return v
    case .cell(let id):
        guard let v = cells[id] else {
            throw EvalError("missing cell \(id)")
        }
        return v
    case .lit(let v):
        return v
    case .bin(let op, let l, let r):
        let lv = try eval(l, state: state, cells: cells, contextPath: contextPath)
        let rv = try eval(r, state: state, cells: cells, contextPath: contextPath)
        return try applyOp(op, lv, rv)
    case .fn(let fn, let inner):
        let v = try eval(inner, state: state, cells: cells, contextPath: contextPath)
        return try applyFn(fn, v)
    }
}

private func applyOp(_ op: BinOp, _ l: Int, _ r: Int) throws -> Int {
    switch op {
    case .add: return l + r
    case .sub: return l - r
    case .mul: return l * r
    case .div:
        guard r != 0 else { throw EvalError("div by zero") }
        return l / r
    case .mod:
        guard r != 0 else { throw EvalError("mod by zero") }
        return l % r
    }
}

private func applyFn(_ fn: FnName, _ v: Int) throws -> Int {
    switch fn {
    case .idStr, .upper, .showInt, .showBool, .readInt:
        return v
    case .count:
        return v
    }
}

public let maxDepth = 32
