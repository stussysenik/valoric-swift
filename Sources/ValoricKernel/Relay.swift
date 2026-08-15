/// Relay sync protocol — the boundary between local and server.
/// The server is a relay and a cache, never the source of truth.

public struct SyncRequest: Codable, Sendable {
    public let projectId: String
    public let sinceSeq: Int
    public let events: [Event]

    public init(projectId: String, sinceSeq: Int, events: [Event]) {
        self.projectId = projectId
        self.sinceSeq = sinceSeq
        self.events = events
    }
}

public struct SyncResponse: Codable, Sendable {
    public let projectId: String
    public let events: [Event]
    public let head: Int

    public init(projectId: String, events: [Event], head: Int) {
        self.projectId = projectId
        self.events = events
        self.head = head
    }
}

/// Compute what events need to be pushed and pulled given local and remote heads.
public func relaySync(local: Log, remoteHead: Int) -> (push: [Event], pullSince: Int) {
    let push = local.events.filter { $0.seq > remoteHead }
    return (push, local.events.map(\.seq).max() ?? 0)
}

/// Merge a sync response into the local log — appends only new events.
public func applySync(local: inout Log, response: SyncResponse) {
    let existing = Set(local.events.map(\.seq))
    for event in response.events {
        if !existing.contains(event.seq) {
            local.events.append(event)
        }
    }
    // Re-sort by seq to maintain order
    local.events.sort { $0.seq < $1.seq }
}
