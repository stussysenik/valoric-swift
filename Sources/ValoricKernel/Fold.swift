/// The folded document: path -> field -> integer.
/// Floats unrepresentable by law.
public typealias State = [String: [String: Int]]

/// Pure fold: reduce an event log to the current state.
public func fold(_ events: [Event]) -> State {
    var state: State = [:]
    for event in events {
        switch event.kind {
        case .set:
            for (field, value) in event.payload.fields {
                if let value {
                    var node = state[event.payload.path] ?? [:]
                    node[field] = value
                    state[event.payload.path] = node
                }
            }
        case .remove:
            for (field, _) in event.payload.fields {
                var node = state[event.payload.path] ?? [:]
                node.removeValue(forKey: field)
                if node.isEmpty {
                    state.removeValue(forKey: event.payload.path)
                } else {
                    state[event.payload.path] = node
                }
            }
        case .markOpen, .markClose:
            break
        }
    }
    return state
}

/// Fold starting from a checkpoint.
public func foldFrom(_ state: State, events: [Event]) -> State {
    var s = state
    for event in events {
        switch event.kind {
        case .set:
            for (field, value) in event.payload.fields {
                if let value {
                    var node = s[event.payload.path] ?? [:]
                    node[field] = value
                    s[event.payload.path] = node
                }
            }
        case .remove:
            for (field, _) in event.payload.fields {
                var node = s[event.payload.path] ?? [:]
                node.removeValue(forKey: field)
                if node.isEmpty {
                    s.removeValue(forKey: event.payload.path)
                } else {
                    s[event.payload.path] = node
                }
            }
        case .markOpen, .markClose:
            break
        }
    }
    return s
}

/// Read a single field from state.
public func field(_ state: State, _ path: String, _ field: String) -> Int? {
    state[path]?[field]
}

/// Read a whole node from state.
public func node(_ state: State, _ path: String) -> [String: Int]? {
    state[path]
}
