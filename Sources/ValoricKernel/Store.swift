/// Durable persistence for logs and versions.
/// Platform-agnostic core — filesystem binding provided by platform layer.

import Foundation

public struct Store: Codable, Sendable {
    public let root: String
    public private(set) var projects: [String: Log]
    public private(set) var heads: [String: String]  // project -> version id

    public init(root: String) {
        self.root = root
        self.projects = [:]
        self.heads = [:]
    }

    public mutating func create(_ id: String) {
        projects[id] = Log()
        heads[id] = nil
    }

    public func log(_ id: String) -> Log? { projects[id] }

    public mutating func setLog(_ id: String, _ log: Log) {
        projects[id] = log
    }

    public mutating func setHead(_ id: String, _ version: String) {
        heads[id] = version
    }

    public func head(_ id: String) -> String? { heads[id] }

    public var projectIds: [String] { Array(projects.keys).sorted() }
}

/// Directory-backed store — loads/saves JSON files.
/// `events.jsonl`, `versions.jsonl`, `HEAD` per project.
public struct DirStore {
    /// List project IDs by scanning the store directory.
    public var projectIds: [String] {
        guard let entries = try? FileManager.default.contentsOfDirectory(atPath: path) else {
            return []
        }
        return entries.filter { !$0.hasPrefix(".") }.sorted()
    }
    public let path: String

    public init(path: String) {
        self.path = path
    }

    private func projectPath(_ id: String) -> String {
        "\(path)/\(id)"
    }

    public func loadLog(_ id: String) -> Log? {
        let dir = projectPath(id)
        let eventsPath = "\(dir)/events.jsonl"
        guard let data = try? String(contentsOfFile: eventsPath, encoding: .utf8) else {
            return nil
        }
        var events: [Event] = []
        for line in data.split(separator: "\n") {
            if let lineData = line.data(using: .utf8),
               let event = try? JSONDecoder().decode(Event.self, from: lineData) {
                events.append(event)
            }
        }
        return Log(events: events)
    }

    public func saveLog(_ id: String, _ log: Log) throws {
        let dir = projectPath(id)
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        var content = ""
        for event in log.events {
            if let data = try? JSONEncoder().encode(event),
               let json = String(data: data, encoding: .utf8) {
                content += json + "\n"
            }
        }
        try content.write(toFile: "\(dir)/events.jsonl", atomically: true, encoding: .utf8)
    }

    public func loadHead(_ id: String) -> String? {
        let headPath = "\(projectPath(id))/HEAD"
        return try? String(contentsOfFile: headPath, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public func saveHead(_ id: String, _ head: String) throws {
        let dir = projectPath(id)
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try head.write(toFile: "\(dir)/HEAD", atomically: true, encoding: .utf8)
    }
}
