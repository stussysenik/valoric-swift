/// Version history — the version DAG.
/// Each version is a snapshot of state at a point in the log.

public struct Version: Codable, Sendable, Equatable {
    public let id: String
    public let seq: Int       // event seq this version captures
    public let parent: String? // parent version id
    public let state: State
    public let hash: String    // SHA-256 of canonical state

    public init(id: String, seq: Int, parent: String?, state: State) {
        self.id = id
        self.seq = seq
        self.parent = parent
        self.state = state
        self.hash = sha256String(serialize(stateToJson(state)))
    }
}

/// History tracks versions as a DAG.
public struct History: Codable, Sendable {
    public private(set) var versions: [String: Version]
    public private(set) var head: String?

    public init() {
        self.versions = [:]
        self.head = nil
    }

    public mutating func commit(_ version: Version) {
        versions[version.id] = version
        head = version.id
    }

    public func version(_ id: String) -> Version? { versions[id] }

    /// The path from a version back to root.
    public func ancestors(_ id: String) -> [String] {
        var path: [String] = []
        var current: String? = id
        while let c = current, let v = versions[c] {
            path.append(c)
            current = v.parent
        }
        return path.reversed()
    }
}

/// Convert a state to Json for serialization.
public func stateToJson(_ state: State) -> Json {
    var obj: [String: Json] = [:]
    let paths = state.keys.sorted()
    for path in paths {
        guard let node = state[path] else { continue }
        var nodeObj: [String: Json] = [:]
        for (field, value) in node {
            nodeObj[field] = .int(value)
        }
        obj[path] = .object(nodeObj)
    }
    return .object(obj)
}

/// Convert Json back to state.
public func jsonToState(_ json: Json) -> State {
    guard case .object(let obj) = json else { return [:] }
    var state: State = [:]
    for (path, nodeJson) in obj {
        guard case .object(let nodeObj) = nodeJson else { continue }
        var node: [String: Int] = [:]
        for (field, value) in nodeObj {
            if case .int(let v) = value {
                node[field] = v
            }
        }
        state[path] = node
    }
    return state
}
