/// WorkbenchController — REST API for the web workbench.
/// Parses briefs → IR, solves layout via FissionAI, returns frames as JSON.

import Vapor
import ValoricIR
import FissionAI

struct WorkbenchController {
    let golem = Golem()

    func register(_ app: Application) {
        app.get("workbench") { req async -> Response in
            let html = Self.workbenchHTML()
            return Response(status: .ok, headers: ["Content-Type": "text/html"], body: .init(string: html))
        }

        app.post("api", "workbench", "parse") { req async throws -> Response in
            struct ParseReq: Codable { let brief: String }
            let reqBody = try req.content.decode(ParseReq.self)
            let empty = IrApp(v: 1, cells: [], edges: [], root: Node(id: "root", k: .stack(dir: .v, gap: .page, kids: [])))
            let (proposal, result) = self.golem.generate(brief: reqBody.brief, current: empty)
            guard result.passed else {
                let data = try JSONEncoder().encode(["error": "Generation refused"])
                return Response(status: .ok, headers: ["Content-Type": "application/json"], body: .init(data: data))
            }
            let ir = self.golem.apply(proposal, to: empty)
            let data = try JSONEncoder().encode(["ir": ir])
            return Response(status: .ok, headers: ["Content-Type": "application/json"], body: .init(data: data))
        }

        app.post("api", "workbench", "layout") { req async throws -> Response in
            struct LayoutReq: Codable { let ir: IrApp; let width: Double }
            let reqBody = try req.content.decode(LayoutReq.self)
            let t0 = Date()

            let breakpoint: LayoutContext.Breakpoint = reqBody.width < 600 ? .compact : reqBody.width < 1000 ? .regular : .wide
            let context = LayoutContext(
                containerWidth: reqBody.width,
                containerHeight: 667,
                contentScale: 1.0,
                breakpoint: breakpoint
            )
            let engine = FissionEngine(context: context)
            let result = engine.layout(reqBody.ir)

            var frames: [String: [String: Double]] = [:]
            for (nodeId, frame) in result.frames {
                frames[nodeId] = ["x": frame.x, "y": frame.y, "width": frame.width, "height": frame.height]
            }
            let solveMs = String(format: "%.2f", Date().timeIntervalSince(t0) * 1000)
            let response: [String: Any] = ["frames": frames, "contentWidth": result.contentSize.width, "contentHeight": result.contentSize.height, "solveTimeMs": solveMs]
            let data = try JSONSerialization.data(withJSONObject: response)
            return Response(status: .ok, headers: ["Content-Type": "application/json"], body: .init(data: data))
        }

        app.post("api", "workbench", "emit") { req async throws -> Response in
            struct EmitReq: Codable { let ir: IrApp; let target: String }
            let reqBody = try req.content.decode(EmitReq.self)
            let target: Target = reqBody.target == "react" ? .react : reqBody.target == "flutter" ? .flutter : .swiftUI
            let code = emit(reqBody.ir, config: EmitConfig(target: target))
            let data = try JSONEncoder().encode(["code": code])
            return Response(status: .ok, headers: ["Content-Type": "application/json"], body: .init(data: data))
        }

        app.get("api", "workbench", "templates") { req async throws -> Response in
            let data = try JSONEncoder().encode(["templates": ["counter", "portfolio", "restaurant", "store", "blog"]])
            return Response(status: .ok, headers: ["Content-Type": "application/json"], body: .init(data: data))
        }
    }

    static func workbenchHTML() -> String {
        """
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Valoric — Workbench</title>
<link rel="stylesheet" href="/workbench.css">
</head>
<body>
<div id="workbench">
  <div id="topbar">
    <div class="logo">Val<span>oric</span></div>
    <input id="brief-input" class="brief-input" type="text" placeholder="Describe your app… (Enter to generate)">
    <div class="spacer"></div>
    <button class="btn" onclick="WB.togglePalette()"><span class="label">Commands</span> ⌘K</button>
    <button class="btn btn-primary" onclick="WB.solve()"><span class="label">Solve</span> ⌘↩</button>
  </div>
  <div id="tree"></div>
  <div id="canvas"><div id="canvas-frame"><div class="empty-state"><span class="icon">✨</span><p>Type a brief to begin</p></div></div></div>
  <div id="inspector"><div class="empty-state"><span class="icon">👆</span><p>Select a node to inspect</p></div></div>
</div>
<div id="statusbar">
  <span id="status-msg">Ready</span>
  <span style="flex:1"></span>
  <span>FissionAI · Cassowary</span>
</div>
<script src="/workbench.js"></script>
</body>
</html>
"""
    }
}
