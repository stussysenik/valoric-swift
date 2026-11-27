# Valoric Swift

Every button in the Swift IR becomes a Siri-callable App Intent.

**Reviewed 2026-11-27** · 2026-08-15 → 2026-08-20 · 24 commits

- **What it is** — SwiftPM workbench: kernel, IR, SwiftUI GUI, Vapor relay, MCP server, CLI, and six app starters.
- **Focus** — Carries one document into native, web, agent, and App Store surfaces without re-authoring each one.
- **Learning outcome** — Generate a store app, preview edits live, then emit intents and StoreKit B2B products from the same nodes.
- **Innovation** — App Intents and StoreKit configuration are derived from IR actions and checkout nodes, so those surfaces cannot fall behind the UI.
- **Build** — 5 days, 24 commits

## Screenshots / evidence

```text
valoric — the generative application workbench

Usage:
  valoric run <file.json>       Live preview an IR document
  valoric verify                Run the gate suite
  valoric intents               Emit App Intents from a demo IR
```

## Run

```bash
swift build
swift test
swift run valoric
./verify.sh
```

## Details

- 144 tests cover fold convergence, merge commutativity, SHA-256 vectors, all six templates, and four emit targets.
