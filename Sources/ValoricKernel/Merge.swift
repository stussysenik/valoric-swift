/// Merge concurrent edits — the convergence guarantee.
/// `replay(shuffle(events)) == replay(events)` is the property.

/// A three-way merge: given a common ancestor state and two branches,
/// produce a merged state. Conflicts are resolved by last-writer-wins
/// on the field grain, with a deterministic tiebreaker.
public func merge(ancestor: State, a: State, b: State) -> State {
    var merged = ancestor
    let allPaths = Set(ancestor.keys).union(a.keys).union(b.keys)

    for path in allPaths {
        let aNode = a[path] ?? [:]
        let bNode = b[path] ?? [:]
        let ancNode = ancestor[path] ?? [:]
        let allFields = Set(ancNode.keys).union(aNode.keys).union(bNode.keys)

        var node: [String: Int] = [:]
        for field in allFields {
            let aVal = aNode[field]
            let bVal = bNode[field]
            let ancVal = ancNode[field]

            if aVal == bVal {
                // Both agree — take it (even if nil)
                if let v = aVal { node[field] = v }
            } else if aVal == ancVal {
                // Only b changed — take b
                if let v = bVal { node[field] = v }
            } else if bVal == ancVal {
                // Only a changed — take a
                if let v = aVal { node[field] = v }
            } else {
                // True conflict — deterministic: higher value wins
                // (the tiebreaker is arbitrary but deterministic)
                let av = aVal ?? Int.min
                let bv = bVal ?? Int.min
                node[field] = max(av, bv)
            }
        }
        if !node.isEmpty {
            merged[path] = node
        } else {
            merged.removeValue(forKey: path)
        }
    }
    return merged
}

/// Coalesce a sequence of events into a minimal set.
/// Adjacent sets on the same path collapse to the final value.
public func coalesceEvents(_ events: [Event]) -> [Event] {
    var result: [Event] = []
    for event in events {
        if let last = result.last,
           last.kind == .set,
           event.kind == .set,
           last.payload.path == event.payload.path {
            // Replace the last event's fields with the new ones
            var mergedFields = last.payload.fields
            for (k, v) in event.payload.fields {
                mergedFields[k] = v
            }
            result[result.count - 1] = Event(
                seq: last.seq, t: last.t, w: last.w, kind: last.kind,
                payload: Payload(path: last.payload.path, fields: mergedFields)
            )
        } else {
            result.append(event)
        }
    }
    return result
}
