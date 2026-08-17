# CLI Specification

## Purpose

The ValoricCLI is the `valoric` command entry point. It routes subcommands: `run`, `verify`, `serve`, `status`, `intents`, `store`, `metal`, `templates`, `new`, `mcp`. Each command exercises one or more modules through a unified interface.

## Design Decisions

### 1. Single binary, subcommand routing

`ValoricCLI.main()` parses `CommandLine.arguments` and switches on the first argument. Unknown commands print usage.

- Proof: `main.swift` — `switch command` with cases for all 10 commands + `help`.

### 2. `run` — execute a spec file

`runCommand(_:)` reads a spec file, parses it to IR, emits to the target specified by `--target` (default SwiftUI), and writes the output to stdout or `--out`.

- Proof: `runCommand` calls `parseSpec`, `specToIr`, `emit`.

### 3. `verify` — run all gates

`verifyCommand()` runs `swift test` equivalent gates: fold determinism, grammar validation, SHA-256 known vectors. Exits non-zero on failure.

- Proof: `verifyCommand` calls kernel validation functions directly.

### 4. `serve` — boot the Vapor relay

`serveCommand(_:)` boots the Vapor server on the port specified by `--port` (default 4640). Async.

- Proof: `serveCommand` calls `configure(_:port:)` and runs the app.

### 5. `status` — show system state

`statusCommand()` prints kernel version, store head, and project count. Read-only.

- Proof: `statusCommand` reads from `Store` and prints.

### 6. `intents` — emit App Intents

`intentsCommand(_:)` takes a template id or spec file, builds the IR, and emits App Intents source.

- Proof: `intentsCommand` calls `emitIntents`.

### 7. `store` — emit StoreKit config

`storeCommand(_:)` takes a template id or spec file, builds the IR, and emits StoreKit 2 B2B config.

- Proof: `storeCommand` calls `emitStore` and `emitB2BConfig`.

### 8. `metal` — emit Metal shader surface

`metalCommand(_:)` takes a template id or spec file, builds the IR, and emits a Metal 4 GPU-accelerated SwiftUI app. Also emits `.metal` shader source via `emitMetalShader`.

- Proof: `metalCommand` calls `emit` with `.metal` target and `emitMetalShader`.

### 9. `templates` — list available templates

`templatesCommand()` prints all 10 templates with id, name, description, and category.

- Proof: `templatesCommand` iterates `ValoricTemplates.templates`.

### 10. `new` — scaffold from template

`newCommand(_:)` takes a template id and a name, builds the IR, and writes the emitted project to a directory.

- Proof: `newCommand` calls `template(id:)` then emits and writes files.

### 11. `mcp` — start MCP server

`runMCPServer()` starts the Model Context Protocol server for AI tool integration.

- Proof: `runMCPServer` calls into `ValoricMCP`.

## Commands

| Command | Args | Output |
|---|---|---|
| `run <spec>` | `--target`, `--out` | Emitted source code |
| `verify` | — | Gate results |
| `serve` | `--port` | Running server |
| `status` | — | System state |
| `intents <spec>` | — | App Intents source |
| `store <spec>` | — | StoreKit B2B config |
| `metal <spec>` | — | Metal SwiftUI + shader |
| `templates` | — | Template list |
| `new <template> <name>` | `--out` | Project scaffold |
| `mcp` | `--port` | Running MCP server |
| `help` | — | Usage text |

## Modules

| File | Responsibility | LOC |
|---|---|---|
| main.swift | Subcommand routing, argument parsing, command implementations | ~217 |

## Properties (proofs, not assertions)

1. **Unknown commands fail gracefully**: unrecognized subcommands print usage and exit.
   - Proof: `default` case in `switch command`.

2. **`run` produces valid output**: spec → IR → emit produces non-empty source.
   - Proof: `testVerticalSlice` exercises the same pipeline.

3. **`templates` lists all 10**: the command iterates the full template array.
   - Proof: `templatesCommand` iterates `templates` (count == 10).

4. **`serve` boots on configured port**: the Vapor app binds to the specified port.
   - Proof: `serveCommand` passes `--port` to `configure(_:port:)`.

## Gates

- `swift test` → CLI compiles; all module tests pass
- `valoric run <spec>` → emits valid source
- `valoric verify` → all gates green
- `valoric serve` → server boots on port 4640
- `valoric templates` → lists 10 templates
- `valoric new store MyStore` → scaffold created
