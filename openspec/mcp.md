# MCP Specification

## Purpose

The ValoricMCP module exposes Valoric's capability surface to AI agents via the Model Context Protocol. It runs as a stdio JSON-RPC server, integrating with Claude Code, Cursor, Copilot, and any MCP-compatible client.

## Design Decisions

### 1. Stdio transport

The server reads JSON-RPC from stdin, writes responses to stdout. No HTTP, no sockets. This is the simplest transport for tool servers and works with every MCP client.

- Proof: `runMCPServer()` uses `readLine()` for stdin, `FileHandle.standardOutput` for output.

### 2. Tool registry pattern

All tools are declared in a static `ToolRegistry` array. Each tool has a name, description, and JSON Schema. Adding a tool = adding one array entry.

- Proof: `ToolRegistry.tools` is a `[MCPTool]` array; dispatch is a switch on tool name.

### 3. Tools mirror CLI commands

Every capability the CLI exposes is also an MCP tool:

| CLI Command | MCP Tool |
|---|---|
| `valoric templates` | `list_templates` |
| `valoric run <spec>` | `validate_spec`, `emit_code` |
| `valoric intents` | `emit_intents` |
| `valoric store` | `emit_store` |
| `valoric new` | `emit_code` (with template_id) |
| (kernel fold) | `fold_events` |

### 4. Pure string I/O

All tools take string arguments and return string results. No binary, no streaming. This keeps the MCP boundary simple and testable.

## Tools

| Tool | Input | Output |
|---|---|---|
| `list_templates` | — | Newline-separated template list |
| `get_template` | `{id: string}` | JSON-encoded IR |
| `generate_ir` | `{brief: string}` | JSON-encoded IR from Golem |
| `emit_code` | `{brief?, template_id?, target?}` | Source code string |
| `validate_spec` | `{spec: string}` | Validation result |
| `emit_intents` | `{template_id: string}` | App Intents source |
| `emit_store` | `{template_id: string}` | StoreKit B2B config |
| `fold_events` | `{events: string}` | Folded state JSON |

## Modules

| File | Responsibility | LOC |
|---|---|---|
| Server.swift | JSON-RPC loop, request dispatch | ~87 |
| ValoricTools.swift | Tool registry + implementations | ~208 |
| MCPTypes.swift | MCP protocol types (MCPTool, RPCReq, RPCResp, etc.) | ~60 |

## Gates

- `swift test` → MCP tests pass
- `testMCPInitialize` → server responds with protocol version + capabilities
- `testMCPToolsList` → all 8 tools listed with schemas
- `testMCPListTemplates` → tool returns 10 templates
- `testMEmitCode` → tool emits non-empty source for store template
