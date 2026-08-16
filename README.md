# Valoric/Swift

One application-building workbench, written in pure Swift.

A person creates, understands, changes, and ships an application through one typed document. The native and web surfaces are hosts of the same product, not competing applications.

## Architecture

| Module | Role | Platform |
|---|---|---|
| `ValoricKernel` | Append-only log, pure fold, grammar, expressions, SHA-256, history, store, merge, theme | All |
| `ValoricIR` | Document IR: nodes, cells, edges, actions, wire format | All |
| `ValoricGUI` | SwiftUI surface: Media Factory, Checkpoint, Workspace | Apple |
| `ValoricServer` | Vapor relay: sync, serve, AI proxy | Linux, macOS |
| `ValoricCLI` | `valoric` command | All |

## Quick Start

```bash
swift build              # Build everything
swift run valoric        # Run the GUI workbench
valoric serve            # Start the relay on 127.0.0.1:4640
valoric verify           # Run the gate suite
valoric status           # Print ledger status
```

## Web Localhost

The Vapor relay (`valoricd`) serves the sync API on `127.0.0.1:4640`.

```bash
valoric serve            # Default port 4640
valoric serve 8080       # Custom port
```

Endpoints:

| Method | Path | Purpose |
|--------|------|---------|
| GET | `/ping` | Health check → `pong` |
| GET | `/_health` | Health check → `{"status":"ok"}` |
| GET | `/v0/projects` | List project IDs |
| GET | `/v0/pull/:project?since=N` | Pull events since seq |
| POST | `/v0/push/:project` | Push events (sync) |
| GET | `/v0/checkout/:project` | Current folded state |
| GET | `/v0/boundary` | Current tier + version |

The store is directory-backed (`./store`). The server is a cache and relay — the document lives on disk, never in the server's memory.

## Build

```bash
swift build
```

## Run

```bash
# GUI
swift run valoric

# CLI
valoric run <project>
valoric verify
valoric serve
valoric status

# Tests
swift test
```

## Laws

See `CLAUDE.md` — the working agreement. The kernel is the law. The GUI is the face. The gates are the correctness.

## Design Tokens

Closed sets. Achromatic surfaces + one accent (`0x5C7CFF`). Type 11/12/13/15/20/28px. Spacing 2,4,8,12,16,24,32,48,64. Motion 0,90,150,240,360ms.

## IR

Seven `NodeKind` cases, seven `ActionData` cases, one closed ~100-word lexicon. `state = fold(ledger)`. The graph is a rendering, never a second source.
