/// ValoricServer — the Vapor relay.
/// Sync, serve, AI proxy. The server is a cache, never the source of truth.

import Vapor
import ValoricKernel

public func configure(_ app: Application, port: Int = 4640) throws {
    app.http.server.configuration.hostname = "127.0.0.1"
    app.http.server.configuration.port = port

    // Directory-backed store for persistence
    let store = DirStore(path: "./store")

    // ── Routes ─────────────────────────────────────────────────────────

    // Health
    app.get("ping") { req async -> String in "pong" }
    app.get("_health") { req async -> [String: String] in ["status": "ok"] }

    // Projects
    app.get("v0", "projects") { _ async -> [String] in
        store.projectIds
    }

    // Pull events since a seq
    app.get("v0", "pull", ":project") { req async throws -> Response in
        guard let project = req.parameters.get("project") else {
            throw Abort(.badRequest)
        }
        let since = req.query[Int.self, at: "since"] ?? 0
        guard let log = store.loadLog(project) else {
            throw Abort(.notFound)
        }
        let events = log.events.filter { $0.seq > since }
        let response = SyncResponse(projectId: project, events: events, head: log.events.last?.seq ?? 0)
        let data = try JSONEncoder().encode(response)
        return Response(status: .ok, body: .init(data: data))
    }

    // Push events (sync)
    app.post("v0", "push", ":project") { req async throws -> Response in
        guard let project = req.parameters.get("project") else {
            throw Abort(.badRequest)
        }
        let syncReq = try req.content.decode(SyncRequest.self)
        var log = store.loadLog(project) ?? Log()
        for event in syncReq.events {
            _ = log.append(event)
        }
        try store.saveLog(project, log)
        return Response(status: .ok)
    }

    // Checkout — current state
    app.get("v0", "checkout", ":project") { req async throws -> Response in
        guard let project = req.parameters.get("project") else {
            throw Abort(.badRequest)
        }
        guard let log = store.loadLog(project) else {
            throw Abort(.notFound)
        }
        let state = log.state
        let json = stateToJson(state)
        let data = try JSONEncoder().encode(["state": serialize(json)])
        return Response(status: .ok, body: .init(data: data))
    }

    // Boundary — current tier
    app.get("v0", "boundary") { req async -> [String: String] in
        ["tier": "local-first", "version": "1"]
    }
}

public func runServer(port: Int = 4640) async throws {
    let env = Environment(name: "production", arguments: ["valoric"])
    let app = try await Application.make(env)
    do {
        try configure(app, port: port)
        try await app.execute()
    } catch {
        app.logger.report(error: error)
        try? await app.asyncShutdown()
        throw error
    }
}
