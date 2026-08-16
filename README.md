# Valoric/Swift

One application-building workbench, written in pure Swift.

A person creates, understands, changes, and ships an application through one typed document. The native and web surfaces are hosts of the same product, not competing applications.

## Architecture

| Module | Role | Platform |
|---|---|---|
| `ValoricKernel` | Append-only log, pure fold, grammar, expressions, SHA-256, history, store, merge, theme | All |
| `ValoricIR` | Document IR: nodes, cells, edges, actions, wire format | All |
| `ValoricGUI` | SwiftUI surface: Media Factory, Checkpoint, Workspace, Inspector, Command Palette | Apple |
| `ValoricServer` | Vapor relay: sync, serve, AI proxy | Linux, macOS |
| `ValoricIntents` | App Intents generation from IR actions | Apple |
| `ValoricStore` | StoreKit 2 B2B config from IR checkout nodes | Apple |
| `ValoricTemplates` | App starters — store, portfolio, restaurant, SaaS, blog | All |
| `ValoricCLI` | `valoric` command | All |

## Quick Start

```bash
swift build              # Build everything
swift test               # Run the gate suite (89 tests)
swift run valoric        # Run the GUI workbench
./verify.sh              # Run all gates (build, test, CLI verify)
```

## Features

- **DESIGN.md ingest** — Parse a structured spec into the IR
- **Golem** — Agentic proposal engine with gates and repair
- **Multi-target emission** — SwiftUI, React, Flutter from one IR
- **Vapor-styled React** — Emits a React app with a typed sync client bound to the Vapor relay
- **Apple Intents** — Every button becomes a Siri-callable `AppIntent`
- **B2B Store** — Checkout nodes become StoreKit 2 products with B2B config
- **Live Inspector** — Edit spacing, color, see changes instantly
- **Undo + History** — Scrub through document history
- **Device frames** — Preview on iPhone or Mac bezels
- **Sync server** — Push/pull events, checkout folded state

## Web Localhost

The Vapor relay serves the sync API on `127.0.0.1:4640`.

```bash
valoric serve            # Default port 4640
```

| Method | Path | Purpose |
|--------|------|---------|
| GET | `/ping` | Health check |
| GET | `/v0/projects` | List project IDs |
| GET | `/v0/pull/:project?since=N` | Pull events since seq |
| POST | `/v0/push/:project` | Push events (sync) |
| GET | `/v0/checkout/:project` | Current folded state |

## IR

Nine `NodeKind` cases, seven `ActionData` cases. `state = fold(ledger)`. The graph is a rendering, never a second source.

## Laws

See `CLAUDE.md` — the working agreement. The kernel is the law. The GUI is the face. The gates are the correctness.

## CLI

```bash
valoric run <file>       Run a creation
valoric verify           Run the gate suite
valoric serve [port]     Start the relay (default 4640)
valoric intents          Emit App Intents from a demo IR
valoric store            Emit StoreKit B2B config from a demo IR
valoric templates        List available app templates
valoric new <id>         Generate SwiftUI from a template
valoric status           Print ledger status
```

## Tests

89 tests covering:
- Fold order-independence (convergence)
- Determinism and replay
- Merge commutativity/idempotence
- Grammar validation
- Canonical serialization
- SHA-256 known vectors
- All 9 node kinds × 3 emission targets
- Cell/edge generation from spec
- `@State` generation in emitted code
- Server endpoints (push/pull/checkout)
- App Intents generation (single, nested, multiple, all action types)
- StoreKit B2B config generation (single, nested, multiple checkouts)
- Vapor-styled React emission (sync client, state bindings)

## Design Tokens

Closed sets. Achromatic surfaces + one accent (`0x5C7CFF`). Motion 0,90,150,240,360ms.
