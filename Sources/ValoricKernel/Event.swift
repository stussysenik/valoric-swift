/// Append-only event log primitives.
/// State is `fold(events)` — pure, deterministic, replayable.

import Foundation

/// Who authored an event.
public enum Writer: String, Codable, Sendable {
    case human
    case golem
    case `import`
}

/// The kind of an event.
public enum Kind: String, Codable, Sendable {
    case set
    case remove
    case markOpen
    case markClose
}

/// A single mutation: a path and the fields written on it.
public struct Payload: Codable, Sendable, Equatable {
    public let path: String
    /// A value on a `set`, an absence (nil) on a `remove`.
    public let fields: [String: Int?]

    public init(path: String, fields: [String: Int?]) {
        self.path = path
        self.fields = fields
    }
}

/// One entry in the append-only log.
public struct Event: Codable, Sendable, Equatable {
    public let seq: Int
    public let t: Int  // bigint on the wire, folded to Int
    public let w: Writer
    public let kind: Kind
    public let payload: Payload

    public init(seq: Int, t: Int, w: Writer, kind: Kind, payload: Payload) {
        self.seq = seq
        self.t = t
        self.w = w
        self.kind = kind
        self.payload = payload
    }
}
