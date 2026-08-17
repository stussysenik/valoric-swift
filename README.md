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
| `ValoricMCP` | Model Context Protocol server — 8 tools, JSON-RPC 2.0 | All |
| `ValoricCLI` | `valoric` command | All |

## Quick Start

```bash
swift build              # Build everything
swift test               # Run the gate suite (144 tests)
swift run valoric        # Run the GUI workbench
./verify.sh              # Run all gates (build, test, CLI verify)
```

## Features

- **DESIGN.md ingest** — Parse a structured spec into the IR
- **Golem** — Agentic proposal engine with gates and repair
- **Multi-target emission** — SwiftUI, React, Flutter, Metal from one IR
- **Vapor-styled React** — Emits a React app with a typed sync client bound to the Vapor relay
- **Apple Intents** — Every button becomes a Siri-callable `AppIntent`
- **B2B Store** — Checkout nodes become StoreKit 2 products with B2B config
- **MCP Server** — Model Context Protocol server with 8 tools (list_templates, get_template, generate_ir, emit_code, validate_spec, emit_intents, emit_store, fold_events)
- **Live Inspector** — Edit spacing, color, see changes instantly
- **Undo + History** — Scrub through document history
- **Device frames** — Preview on iPhone or Mac bezels
- **Sync server** — Push/pull events, checkout folded state
- **Polished emission** — NavigationStack, ScrollView, fonts, button styles, card styling

## Web

The Vapor relay serves the landing page and sync API on `127.0.0.1:4640`.

The landing page includes a "How it works" section, testimonials, and CTAs.

```bash
valoric serve            # Default port 4640
```

| Method | Path | Purpose |
|--------|------|---------|
| GET | `/` | Landing page |
| GET | `/ping` | Health check |
| GET | `/v0/projects` | List project IDs |
| GET | `/v0/pull/:project?since=N` | Pull events since seq |
| POST | `/v0/push/:project` | Push events (sync) |
| GET | `/v0/checkout/:project` | Current folded state |

## MCP Server

Valoric exposes a Model Context Protocol server for AI tool use. JSON-RPC 2.0 over stdio.

```bash
swift run valoric-mcp    # Run the MCP server
```

Eight tools:
- `list_templates` — List all app templates
- `get_template` — Get IR for a template by ID
- `generate_ir` — Generate IR from a text brief
- `emit_code` — Emit source code for a target platform
- `validate_spec` — Validate a DESIGN.md spec
- `emit_intents` — Emit App Intents from a template
- `emit_store` — Emit StoreKit B2B config from a template
- `fold_events` — Fold an event log to current state

## Templates

Six ship-ready starters:
- `store` — Product catalog, cart, checkout
- `storeNav` — Multi-page store with product detail
- `portfolio` — Hero, work grid, contact
- `restaurant` — Header, menu, order button
- `saas` — Hero, features, pricing, CTA
- `blog` — Post list with title and excerpt

```bash
valoric new store       # Generate SwiftUI from store template
valoric templates       # List all templates
```

## IR

Ten `NodeKind` cases, seven `ActionData` cases. `state = fold(ledger)`. The graph is a rendering, never a second source.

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

144 tests covering:
- Fold order-independence (convergence)
- Determinism and replay
- Merge commutativity/idempotence
- Grammar validation
- Canonical serialization
- SHA-256 known vectors
- All node kinds × 4 emission targets (SwiftUI, React, Flutter, Metal)
- Cell/edge generation from spec
- `@State` generation in emitted code
- Server endpoints (push/pull/checkout)
- App Intents generation (single, nested, multiple, all action types)
- StoreKit B2B config generation (single, nested, multiple checkouts)
- Vapor-styled React emission (sync client, state bindings)
- MCP server (JSON-RPC parsing, tool dispatch, error handling)
- Template emission (all 6 templates)

## Design Tokens

Closed sets. Achromatic surfaces + one accent (`0x5C7CFF`). Motion 0,90,150,240,360ms.
