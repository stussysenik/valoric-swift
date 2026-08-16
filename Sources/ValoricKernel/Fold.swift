/// The folded document: path -> field -> integer.
/// Floats unrepresentable by law.
public typealias State = [String: [String: Int]]

/// Pure fold: reduce an event log to the current state.
/// Order-independent: uses event seq as deterministic tiebreaker (LWW-register).
/// Guarantees replay(shuffle(events)) == replay(events).
public func fold(_ events: [Event]) -> State {
    // Two-pass: first find latest event per (path, field), then build state.
    // pendingSets: (path, field) -> (value, seq)
    var pendingSets: [String: [String: (value: Int, seq: Int)]] = [:]
    // pendingRemoves: (path, field) -> seq
    var pendingRemoves: [String: [String: Int]] = [:]

    for event in events {
        switch event.kind {
        case .set:
            for (field, val) in event.payload.fields {
                if let val {
                    var node = pendingSets[event.payload.path] ?? [:]
                    if let existing = node[field] {
                        if event.seq > existing.seq {
                            node[field] = (val, event.seq)
                        }
                    } else {
                        node[field] = (val, event.seq)
                    }
                    pendingSets[event.payload.path] = node
                }
            }
        case .remove:
            for (field, _) in event.payload.fields {
                var node = pendingRemoves[event.payload.path] ?? [:]
                if let existing = node[field] {
                    if event.seq > existing {
                        node[field] = event.seq
                    }
                } else {
                    node[field] = event.seq
                }
                pendingRemoves[event.payload.path] = node
            }
        case .markOpen, .markClose:
            break
        }
    }

    // Build final state: a field exists if its latest set seq > latest remove seq (or no remove)
    var state: State = [:]
    for (path, fields) in pendingSets {
        var node: [String: Int] = [:]
        for (field, entry) in fields {
            if let removeSeq = pendingRemoves[path]?[field] {
                if entry.seq > removeSeq {
                    node[field] = entry.value
                }
            } else {
                node[field] = entry.value
            }
        }
        if !node.isEmpty {
            state[path] = node
        }
    }
    return state
}

/// Fold starting from a checkpoint.
public func foldFrom(_ state: State, events: [Event]) -> State {
    // Merge checkpoint as synthetic events with seq 0, then fold
    var allEvents: [Event] = []
    for (path, fields) in state {
        var fieldsWithNil: [String: Int?] = [:]
        for (field, value) in fields {
            fieldsWithNil[field] = value
        }
        allEvents.append(Event(seq: 0, t: 0, w: .import, kind: .set,
                                payload: Payload(path: path, fields: fieldsWithNil)))
    }
    for event in events {
        allEvents.append(event)
    }
    return fold(allEvents)
}

/// Read a single field from state.
public func field(_ state: State, _ path: String, _ field: String) -> Int? {
    state[path]?[field]
}

/// Read a whole node from state.
public func node(_ state: State, _ path: String) -> [String: Int]? {
    state[path]
}
