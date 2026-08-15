/// An atomic operation: forward and inverse field writes.
/// The unit of change — applied, inverted, and coalesced.

public struct Op: Codable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let fwd: [String: [String: Int?]]
    public let inv: [String: [String: Int?]]
    public let from: Int
    public let to: Int

    public init(
        id: String, name: String,
        fwd: [String: [String: Int?]],
        inv: [String: [String: Int?]],
        from: Int, to: Int
    ) {
        self.id = id
        self.name = name
        self.fwd = fwd
        self.inv = inv
        self.from = from
        self.to = to
    }
}

/// Apply an op to a state, producing a new state.
public func applyOp(_ state: State, _ op: Op) -> State {
    var s = state
    for (path, fields) in op.fwd {
        var node = s[path] ?? [:]
        for (field, value) in fields {
            if let value {
                node[field] = value
            } else {
                node.removeValue(forKey: field)
            }
        }
        if node.isEmpty {
            s.removeValue(forKey: path)
        } else {
            s[path] = node
        }
    }
    return s
}

/// Invert an op — swap forward and inverse.
public func invert(_ op: Op) -> Op {
    Op(id: op.id, name: op.name, fwd: op.inv, inv: op.fwd, from: op.from, to: op.to)
}

/// Coalesce two ops into one — combines their forward writes.
public func coalesce(_ a: Op, _ b: Op) -> Op {
    var fwd = a.fwd
    for (path, fields) in b.fwd {
        var node = fwd[path] ?? [:]
        for (field, value) in fields {
            node[field] = value
        }
        fwd[path] = node
    }
    var inv = b.inv
    for (path, fields) in a.inv {
        var node = inv[path] ?? [:]
        for (field, value) in fields {
            node[field] = value
        }
        inv[path] = node
    }
    return Op(id: b.id, name: b.name, fwd: fwd, inv: inv, from: a.from, to: b.to)
}
