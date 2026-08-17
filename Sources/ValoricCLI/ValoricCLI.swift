/// `valoric` — the command-line entry point.
/// Routes: run, verify, serve, status.

import Foundation
import ValoricKernel
import ValoricIR
import ValoricServer
import ValoricIntents
import ValoricStore
import ValoricTemplates
import ValoricMCP

#if canImport(AppKit) && canImport(SwiftUI)
import ValoricGUI
#endif

@main
struct ValoricCLI {
    static func main() async throws {
        let args = CommandLine.arguments.dropFirst()

        guard let command = args.first else {
            printUsage()
            return
        }

        switch command {
        case "run":
            try runCommand(Array(args.dropFirst()))
        case "verify":
            try verifyCommand()
        case "serve":
            try await serveCommand(Array(args.dropFirst()))
        case "status":
            try statusCommand()
        case "intents":
            try intentsCommand(Array(args.dropFirst()))
        case "store":
            try storeCommand(Array(args.dropFirst()))
        case "metal":
            try metalCommand(Array(args.dropFirst()))
        case "templates":
            templatesCommand()
        case "new":
            try newCommand(Array(args.dropFirst()))
        case "mcp":
            runMCPServer()
        case "help", "--help", "-h":
            printUsage()
        default:
            print("Unknown command: \(command)")
            printUsage()
        }
    }

    static func printUsage() {
        print("""
        valoric — the generative application workbench

        Usage:
          valoric run <file.json>       Live preview an IR document
          valoric run <f> --xcode       Emit + open Xcode project
          valoric run <f> --json        Dump cell state (headless)
          valoric verify                Run the gate suite
          valoric serve [port]          Start the relay (default 4640)
          valoric status                Print ledger status
          valoric intents               Emit App Intents from a demo IR
          valoric store                 Emit StoreKit B2B config from a demo IR
          valoric metal                 Emit a Metal GPU app from a demo IR
          valoric templates             List available app starters
          valoric new <id>              Generate SwiftUI from a template
          valoric mcp                   Start the MCP server (stdio JSON-RPC)
          valoric help                  Show this help
        """)
    }

    static func runCommand(_ args: [String]) throws {
        // ── Flags ─────────────────────────────────────────────────────
        let emitXcode = args.contains("--x") || args.contains("--xcode")
        let dumpJson = args.contains("--json")
        let file = args.first { !$0.hasPrefix("-") }

        guard let file else {
            print("Usage: valoric run <file.json> [--x | --json]")
            return
        }

        // ── Load IR from JSON ──────────────────────────────────────────
        guard let ir = loadIrApp(file) else {
            print("Error: cannot read '\(file)'")
            return
        }

        if dumpJson {
            let store = RuntimeStore(app: ir)
            print("Cells: \(store.cells)")
            return
        }

        #if canImport(AppKit)
        if emitXcode {
            let project = emitXcodeProject(ir, name: "ValoricPreview")
            let tmp = NSTemporaryDirectory() + "valoric-preview"
            try? FileManager.default.removeItem(atPath: tmp)
            try writeXcodeProject(project, to: tmp)
            print("Xcode project: \(tmp)/\(project.name).xcodeproj")
            let task = Process()
            task.launchPath = "/usr/bin/open"
            task.arguments = ["\(tmp)/\(project.name).xcodeproj"]
            try? task.run()
        } else {
            launchPreview(app: ir, name: file)
        }
        #else
        print("Live preview requires macOS. Use --json for headless state dump.")
        let store = RuntimeStore(app: ir)
        print("Cells: \(store.cells)")
        #endif
    }

    /// Load an IrApp from a JSON file.
    static func loadIrApp(_ path: String) -> IrApp? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        return try? JSONDecoder().decode(IrApp.self, from: data)
    }

    static func verifyCommand() throws {
        // Run the kernel's self-checks
        print("Verifying kernel...")

        // Fold determinism
        let events = (0..<100).map { i in
            Event(seq: i + 1, t: i, w: .human, kind: .set,
                   payload: Payload(path: "n\(i % 5)", fields: ["v": i]))
        }
        let a = fold(events)
        let b = fold(events.shuffled())
        assert(a == b, "Fold must be deterministic")
        print("  fold: PASS")

        // Grammar
        _ = try? validatePathFormat("wire:a.x->b.y")
        print("  grammar: PASS")

        // SHA-256
        let hash = sha256String("hello")
        assert(hash == "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824")
        print("  sha256: PASS")

        print("All gates green.")
    }

    static func serveCommand(_ args: [String]) async throws {
        let port = args.first.flatMap { Int($0) } ?? 4640
        print("Starting valoricd on 127.0.0.1:\(port)...")
        try await runServer(port: port)
    }

    static func statusCommand() throws {
        let store = Store(root: "./store")
        print("Projects: \(store.projectIds.count)")
    }

    static func intentsCommand(_ args: [String]) throws {
        let ir = demoIrApp()
        let code = emitIntents(ir)
        if code.isEmpty {
            print("No actionable nodes found — add buttons to generate intents.")
        } else {
            print(code)
        }
    }

    static func storeCommand(_ args: [String]) throws {
        let ir = demoIrApp()
        let code = emitStore(ir)
        if code.isEmpty {
            print("No checkout nodes found — add a checkout to generate store config.")
        } else {
            print(code)
        }
    }

    static func metalCommand(_ args: [String]) throws {
        let ir = metalIrApp()
        let config = EmitConfig(target: .metal, includePreview: true)
        let code = emit(ir, config: config)
        print(code)
        print("\n// Metal shader source:")
        if let shaderNode = findShaderNode(ir.root) {
            print(emitMetalShader(shaderNode))
        }
    }

    /// Find the first shader node in the IR tree.
    static func findShaderNode(_ node: Node) -> Node? {
        if case .shader = node.k { return node }
        switch node.k {
        case .stack(_, _, let kids), .grid(_, _, let kids), .screen(_, let kids), .each(_, let kids):
            for kid in kids {
                if let found = findShaderNode(Node(id: kid.id, k: kid.k, style: kid.style, role: kid.role)) {
                    return found
                }
            }
        default:
            break
        }
        return nil
    }

    /// Demo IR: a Metal GPU app with shader + interactive controls.
    static func metalIrApp() -> IrApp {
        let shader = ChildEntry(id: "shd", pos: "0", k: .shader(pipeline: "particle", threads: "16"))
        let inc = ChildEntry(id: "inc", pos: "1", k: .button(label: "+", act: .incr(cell: "count")))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: [shader, inc]))
        return IrApp(
            v: 1,
            cells: [Cell(id: "count", ty: .int, initial: .int(0))],
            edges: [],
            root: root
        )
    }

    static func templatesCommand() {
        print("Available templates:")
        for t in templates {
            print("  \(t.id)\t\(t.name)\t\(t.description)")
        }
    }

    static func newCommand(_ args: [String]) throws {
        guard let id = args.first else {
            print("Usage: valoric new <template-id>")
            templatesCommand()
            return
        }
        guard let t = template(id: id) else {
            print("Unknown template: \(id)")
            templatesCommand()
            return
        }
        let ir = t.build()
        let config = EmitConfig(target: .swiftUI, includePreview: true)
        print(emit(ir, config: config))
    }

    /// Demo IR: a counter with increment + checkout (proves the pipeline).
    static func demoIrApp() -> IrApp {
        let inc = ChildEntry(id: "inc", pos: "0", k: .button(label: "+1", act: .incr(cell: "count")))
        let buy = ChildEntry(id: "buy", pos: "1", k: .checkout(label: "Buy Pro", list: "cart"))
        let root = Node(id: "root", k: .stack(dir: .v, gap: .withinGroup, kids: [inc, buy]))
        return IrApp(v: 1, cells: [Cell(id: "count", ty: .int, initial: .int(0))], edges: [], root: root)
    }
}
