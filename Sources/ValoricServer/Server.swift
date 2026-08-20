/// ValoricServer — the Vapor relay.
/// Sync, serve, AI proxy. The server is a cache, never the source of truth.

import Vapor
import Leaf
import ValoricKernel
import ValoricIR

/// In-memory store for generated apps (id → code). Process-local, ephemeral.
final class GenStore {
    private var apps: [String: String] = [:]
    private var counter = 0
    func save(_ code: String) -> String {
        counter += 1
        let id = "g\(counter)"
        apps[id] = code
        return id
    }
    func get(_ id: String) -> String? { apps[id] }
}

public func configure(_ app: Application, port: Int = 4640) throws {
    app.http.server.configuration.hostname = "127.0.0.1"
    app.http.server.configuration.port = port

    // Leaf templating
    app.leaf.cache.isEnabled = app.environment.isRelease
    app.views.use(.leaf)

    // Static files (workbench CSS/JS)
    let publicDir = app.directory.workingDirectory + "Resources/Public"
    app.middleware.use(FileMiddleware(publicDirectory: publicDir))

    // Directory-backed store for persistence
    let store = DirStore(path: "./store")

    // In-memory generator store
    let genStore = GenStore()

    // Workbench web UI
    WorkbenchController().register(app)

    // ── Routes ─────────────────────────────────────────────────────────

    // Landing page
    app.get { req async throws -> View in
        try await req.view.render("home")
    }

    // Generator page
    app.get("generate") { req async throws -> View in
        try await req.view.render("generate")
    }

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

    // ── Generator ───────────────────────────────────────────────────────

    // Generate app from brief
    app.post("v0", "generate") { req async throws -> Response in
        struct GenReq: Codable { let brief: String; let target: String }
        let genReq = try req.content.decode(GenReq.self)
        let target: Target
        switch genReq.target.lowercased() {
        case "swiftui", "swift": target = .swiftUI
        case "react": target = .react
        case "flutter": target = .flutter
        case "metal": target = .metal
        default:
            let data = try JSONEncoder().encode(["error": "Unknown target: \(genReq.target)"])
            return Response(status: .badRequest, body: .init(data: data))
        }

        let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [])))
        let golem = Golem()
        let (proposal, result) = golem.generate(brief: genReq.brief, current: empty)
        guard result.passed else {
            let data = try JSONEncoder().encode(["error": "Generation refused: \(result.refusals.map { $0.render }.joined(separator: ", "))"])
            return Response(status: .badRequest, body: .init(data: data))
        }
        let ir = golem.apply(proposal, to: empty)
        let code = emit(ir, config: EmitConfig(target: target))
        let id = genStore.save(code)
        let response = ["id": id, "code": code, "target": genReq.target]
        let data = try JSONEncoder().encode(response)
        return Response(status: .ok, body: .init(data: data))
    }

    // Download generated code
    app.get("v0", "download", ":file") { req async throws -> Response in
        guard let file = req.parameters.get("file") else {
            throw Abort(.badRequest)
        }
        let id = String(file.split(separator: ".").first ?? "")
        guard let code = genStore.get(id) else {
            throw Abort(.notFound)
        }
        let data = code.data(using: .utf8) ?? Data()
        return Response(status: .ok, headers: ["Content-Type": "text/plain"], body: .init(data: data))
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
