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

## Build

```bash
swift build
```

## Run

```bash
# GUI
swift run valoric

# CLI
swiftoric run <project>
swiftoric verify
swiftoric serve
swiftoric status

# Tests
swift test
```

## Laws

See `CLAUDE.md` — the working agreement. The kernel is the law. The GUI is the face. The gates are the correctness.

## Design Tokens

Closed sets. Achromatic surfaces + one accent (`0x5C7CFF`). Type 11/12/13/15/20/28px. Spacing 2,4,8,12,16,24,32,48,64. Motion 0,90,150,240,360ms.

## IR

Seven `NodeKind` cases, seven `ActionData` cases, one closed ~100-word lexicon. `state = fold(ledger)`. The graph is a rendering, never a second source.
