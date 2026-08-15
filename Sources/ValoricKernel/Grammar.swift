/// Grammar validation for operations and state.
/// Returns a named refusal on any violation — never a raw string.

public struct Refusal: Error, Equatable, Sendable {
    public let rule: String
    public let path: String

    public init(rule: String, path: String) {
        self.rule = rule
        self.path = path
    }

    public var render: String { "\(path): \(rule)" }
}

/// Validate an operation against the current state.
public func validateOp(_ state: State, _ op: Op) throws {
    for path in op.fwd.keys {
        try validatePathFormat(path)
    }
    // Duplicate wire guard
    for (path, fields) in op.fwd where path.hasPrefix("wire:") {
        if fields["active"] == 1 && field(state, path, "active") == 1 {
            throw Refusal(rule: "duplicate_wire", path: path)
        }
    }
    // No-op motion guard
    for (path, fields) in op.fwd where path.hasPrefix("motion:") {
        if fields["active"] == 1 && field(state, path, "active") == 1 {
            let current = node(state, path) ?? [:]
            var candidate = current
            for (field, value) in fields {
                if let value { candidate[field] = value }
                else { candidate.removeValue(forKey: field) }
            }
            if candidate == current {
                throw Refusal(rule: "noop_motion", path: path)
            }
        }
    }
    let candidate = applyOp(state, op)
    try validateState(candidate)
}

/// Validate the resulting state.
public func validateState(_ state: State) throws {
    for (path, node) in state {
        if path.isEmpty {
            throw Refusal(rule: "empty_path", path: path)
        }
        for (_, value) in node where value < 0 {
            throw Refusal(rule: "negative_value", path: path)
        }
    }
}

/// Validate a path's format.
public func validatePathFormat(_ path: String) throws {
    if path.isEmpty {
        throw Refusal(rule: "empty_path", path: path)
    }
    if let body = path.stripPrefix("wire:") {
        guard let arrowRange = body.range(of: "->") else {
            throw Refusal(rule: "malformed_wire", path: path)
        }
        let from = String(body[..<arrowRange.lowerBound])
        let to = String(body[arrowRange.upperBound...])
        try validateWireEndpoint(from, path)
        try validateWireEndpoint(to, path)
    } else if let body = path.stripPrefix("motion:") {
        if body.isEmpty {
            throw Refusal(rule: "empty_motion_target", path: path)
        }
    }
}

private func validateWireEndpoint(_ endpoint: String, _ path: String) throws {
    guard let (_, field) = endpoint.rsplitOnce(".") else {
        throw Refusal(rule: "malformed_wire", path: path)
    }
    if field.isEmpty {
        throw Refusal(rule: "malformed_wire", path: path)
    }
}

private func cut(_ s: Character) -> (String) -> (String, String)? {
    { str in
        guard let idx = str.firstIndex(of: s) else { return nil }
        return (String(str[..<idx]), String(str[str.index(after: idx)...]))
    }
}

extension String {
    func splitOnce(_ separator: Character) -> (String, String)? {
        guard let idx = firstIndex(of: separator) else { return nil }
        return (String(self[..<idx]), String(self[index(after: idx)...]))
    }
    func rsplitOnce(_ separator: Character) -> (String, String)? {
        guard let idx = lastIndex(of: separator) else { return nil }
        return (String(self[..<idx]), String(self[index(after: idx)...]))
    }
    func stripPrefix(_ prefix: String) -> String? {
        hasPrefix(prefix) ? String(dropFirst(prefix.count)) : nil
    }
}
