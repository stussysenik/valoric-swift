/// Analysis — observability over the event log and state.
/// Machine-upward: numbers, never adjectives.

public struct OpStats: Sendable {
    public let total: Int
    public let byKind: [String: Int]
    public let byWriter: [String: Int]

    public init(events: [Event]) {
        var byKind: [String: Int] = [:]
        var byWriter: [String: Int] = [:]
        for e in events {
            byKind[e.kind.rawValue, default: 0] += 1
            byWriter[e.w.rawValue, default: 0] += 1
        }
        self.total = events.count
        self.byKind = byKind
        self.byWriter = byWriter
    }
}

public struct WriterStats: Sendable {
    public let human: Int
    public let golem: Int
    public let `import`: Int

    public init(events: [Event]) {
        var h = 0, g = 0, i = 0
        for e in events {
            switch e.w {
            case .human: h += 1
            case .golem: g += 1
            case .import: i += 1
            }
        }
        self.human = h
        self.golem = g
        self.`import` = i
    }
}

public struct Analysis: Sendable {
    public let opStats: OpStats
    public let writerStats: WriterStats
    public let pathCount: Int
    public let fieldCount: Int

    public init(events: [Event], state: State) {
        self.opStats = OpStats(events: events)
        self.writerStats = WriterStats(events: events)
        self.pathCount = state.count
        self.fieldCount = state.values.reduce(0) { $0 + $1.count }
    }
}
