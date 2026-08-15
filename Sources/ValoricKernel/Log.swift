/// Append-only event log. The canonical source of truth.
/// Every mutation appends; nothing is ever mutated in place.

public struct Log: Codable, Sendable {
    public var events: [Event]

    public init(events: [Event] = []) {
        self.events = events
    }

    /// Append an event. Returns the new sequence number.
    public mutating func append(_ event: Event) -> Int {
        events.append(event)
        return event.seq
    }

    /// Build the next event with an auto-assigned sequence number.
    public mutating func next(t: Int, w: Writer, kind: Kind, payload: Payload) -> Event {
        let seq = (events.map(\.seq).max() ?? 0) + 1
        let event = Event(seq: seq, t: t, w: w, kind: kind, payload: payload)
        events.append(event)
        return event
    }

    /// Current state — the fold of all events.
    public var state: State {
        fold(events)
    }

    /// The head event (latest), nil if empty.
    public var head: Event? {
        events.last
    }

    /// Events after a given sequence number (for incremental sync).
    public func after(_ seq: Int) -> [Event] {
        events.filter { $0.seq > seq }
    }

    public var isEmpty: Bool { events.isEmpty }
    public var count: Int { events.count }
}
