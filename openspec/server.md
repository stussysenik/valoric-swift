# Server Specification

## Purpose

The ValoricServer is the Vapor relay. It provides sync (push/pull/merge), serve (generated apps + Leaf pages), and an AI proxy endpoint. The server is a cache and relay — never the source of truth. The document lives on the user's disk.

## Design Decisions

### 1. Server is a relay, not the source of truth

All events originate on the client. The server stores them for relay to other clients and provides convergence via the kernel's merge. Offline is the default path.

- Proof: `configure(_:port:)` sets up push/pull/merge routes; no server-side mutation logic.

### 2. Directory-backed persistence

`DirStore(path:)` persists logs and heads to disk under a configurable directory (`./store` by default). In-memory `GenStore` holds generated code ephemerally.

- Proof: `Server.swift` creates `DirStore(path: "./store")` and `GenStore()`.

### 3. Sync protocol: push/pull/merge

The relay follows the kernel's `Relay.swift` protocol: `relaySync(local:remoteHead:)` produces events to push; `applySync(local:response:)` merges pulled events. Convergence is guaranteed by the kernel's merge commutativity.

- Proof: `testRelaySync`, `testApplySync` in KernelTests.

### 4. Leaf templating for served pages

Vapor's Leaf renderer serves HTML pages (`home`, `generate`). Templates are server-rendered, not client-side.

- Proof: `app.views.use(.leaf)`; `req.view.render("home")`.

### 5. Default port 4640

The server binds to `127.0.0.1:4640` by default. The Vapor React emission targets this same endpoint for its sync client.

- Proof: `configure(_:port:)` default `port: 4640`; `emitReactVapor` emits `const API = 'http://127.0.0.1:4640'`.

### 6. Health endpoints

`GET /ping` returns `"pong"`; `GET /_health` returns `{"status": "ok"}`. Mechanical facts for deployment verification.

- Proof: route handlers in `configure(_:port:)`.

## Routes

| Method | Path | Purpose |
|---|---|---|
| GET | `/` | Landing page (Leaf `home`) |
| GET | `/generate` | Generator page (Leaf `generate`) |
| GET | `/ping` | Liveness probe |
| GET | `/_health` | Health check |
| GET | `/v0/pull/:project` | Pull events since seq |
| POST | `/v0/push/:project` | Push new events |
| GET | `/v0/checkout/:project` | Checkout (B2B config) |
| GET | `/g/:id` | Serve generated app by id |

## Modules

| File | Responsibility | LOC |
|---|---|---|
| Server.swift | Vapor app configuration, routes, stores | ~162 |

## Properties (proofs, not assertions)

1. **Sync is idempotent**: applying the same sync twice adds no duplicates.
   - Proof: `testRelaySyncIdempotent` in KernelTests.

2. **Convergence is guaranteed**: push/pull/merge converges by kernel merge commutativity.
   - Proof: `testMergeCommutative` in PropertyTests.

3. **GenStore is ephemeral**: generated code lives in process memory, lost on restart.
   - Proof: `GenStore` uses a plain `Dictionary`; no persistence.

4. **DirStore persists**: logs and heads survive process restart.
   - Proof: `testDirStoreRoundTrip`, `testDirStoreHead` in KernelTests.

## Gates

- `swift test` → server routes compile; kernel sync tests pass
- `testRelaySync` → push produces correct events + since
- `testApplySync` → pull merges without duplicates
- `testDirStoreRoundTrip` → save/load log preserves events
- `testDirStoreHead` → save/load head preserves version
- `valoric serve` → server boots on port 4640
