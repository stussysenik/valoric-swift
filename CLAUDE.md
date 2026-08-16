# Valoric/Swift — Working Agreement

## Session Start (mandatory)

- **Read this file first** — it is the law for the Swift tree. Every decision stated here is settled; never re-derive it.
- Then review `openspec/` if a spec exists for the unit you are opening.
- The canonical product records live in the sibling repos (`~/Desktop/valoric`, `~/Desktop/valoric-typescript`). Those `.md` files are the product law; this file is the **implementation law** for the Swift tree. Where they disagree on product direction, they win and this file is the bug.

## What this tree is

Valoric is one application-building workbench, written in **pure Swift**. A person creates, understands, changes, and ships an application through one typed document. The native and web surfaces are hosts of the same product, not competing applications.

This tree replaces the prior Haxe/Rust/TypeScript stack with a single language. Swift is the kernel, the IR, the GUI, the server, and the CLI. One language, one document model, one fold.

### Module map

| Module | Role | Platform |
|---|---|---|
| `ValoricKernel` | Append-only log, pure fold, grammar, expressions, canonical bytes, SHA-256, history, store, merge, theme | All (Linux, macOS, iOS, WASM) |
| `ValoricIR` | Document IR: nodes, cells, edges, actions, expressions, wire format | All |
| `ValoricGUI` | SwiftUI surface: Media Factory, Checkpoint, Workspace, Inspector, Command Palette | Apple (macOS, iOS) |
| `ValoricServer` | Vapor relay: sync, serve, AI proxy | Linux, macOS |
| `ValoricIntents` | App Intents generation from IR actions | Apple (macOS, iOS) |
| `ValoricStore` | StoreKit 2 B2B config from IR checkout nodes | Apple (macOS, iOS) |
| `ValoricTemplates` | App starters — store, portfolio, restaurant, SaaS, blog | All |
| `ValoricCLI` | `valoric` command: run, verify, serve, status, intents, store, templates, new | All |

## The substrate is the product

Performance is non-negotiable. The kernel's pulse bound is the law. Every action must complete in under 100ms. No lag, no waiting. Swift's value types, stack allocation, and ARC discipline are the mechanism — not an afterthought.

## Compiler Law — Valoric is a compiler, not a generator

Valoric transforms intent into running applications through a typed IR. The grammar chooses widgets, elements, renders, layout trees, and compositions. The IR is the meta-programming layer.

**The IR is timeless; every frontend is a compilation target.** SwiftUI, web (WASM), and future targets are rows in a target registry, not languages the product is written in. No kernel type may exist because a target made it convenient — the detector is exhaustive pattern matching with no default case.

## Primitive Law

Few primitives, rich composition. Seven `NodeKind` cases, seven `ActionData` cases, one closed ~100-word lexicon. `state = fold(ledger)`. A small total algebra can be walked exhaustively, rewritten mechanically, and rendered many ways.

## Parametric Law

Nothing in a creation is a literal; everything is a parameter — one row of `(name, type, domain, value)` on a node. The visual state of an app is exactly the vector of those values, and nothing else is state — which is why undo, hypertime, morph, the code view and the served page are all reading one thing.

## Local-first is the architecture

- The document lives on the user's disk. The server is a relay and a cache, never the source of truth.
- All mutation is an **append-only event log**. State is `fold(events)` — pure, deterministic, replayable.
- Concurrent edits converge without a server round-trip. Convergence is proved by a property test, not asserted.
- Offline is the default path, not a degraded mode.
- Undo is a first-class read of the log.

## Paradigm

Immutable data, pure transforms, `UI = f(state)`. Components dispatch intents and render data; they hold no business logic.

**Constructive data modeling:** Types represent only valid states, making invalid states unrepresentable by construction. Parse unstructured inputs at system boundaries; once parsed, downstream components assume structural correctness.

## Gates, not sentences

A gate is a script or test that exits non-zero on refusal. `swift test` runs the suite.

- Property tests for every convergence and replay claim: `replay(shuffle(events)) == replay(events)`.
- **Proofs over tests where a spec exists.** A proof covers all cases a test cannot.
- **A gate that only passes because a sentence exists is a defective gate.**
- **No visual gate is ever self-certified.** Build, serve, report the mechanical facts — the user judges the face.

## Face Law

Held beside Figma, Resolve, or Linear, a screenshot that reads as a generic web page has failed regardless of green gates. Professional tool, never a hobbyist toy. macOS-first fidelity; the web build is the same face, never a lesser one.

### Design tokens (closed sets)

| Token | Dark | Light | Use |
|---|---|---|---|
| `color:bg` | 0x0E0E10 | 0xFFFFFF | canvas |
| `color:surface` | 0x17171C | 0xF7F7F8 | panels |
| `color:surface-2` | 0x1F1F26 | 0xE5E5E8 | raised controls |
| `color:border` | 0x2C2C35 | 0xD4D4D9 | hairlines |
| `color:text` | 0xEDEDF0 | 0x111118 | primary text |
| `color:text-dim` | 0x9A9AA6 | 0x575766 | secondary text |
| `color:text-faint` | 0x63636E | 0x8E8E99 | tertiary |
| `color:accent` | 0x5C7CFF | 0x5C7CFF | primary action |
| `color:danger` | 0xFF5C5C | 0xE53935 | destructive |

Type: 11/12/13/15/20/28px. Spacing: 2,4,8,12,16,24,32,48,64. Radius: 2,4,6,8,999. Motion: 0,90,150,240,360ms.

## Code is a liability

Minimal is a consequence of essentialism, not a cap. Every line justified or absent. No placeholders, no "temporary" code. Target `<100 LOC` per unit — if the work needs more, decompose it.

## Naming convention

Names are law. Short as possible without losing meaning.

- **IDs:** single word, no type suffix. `inc` not `incrementBtn`.
- **Actions:** short imperative verb. `set` not `updateState`.
- **Kinds:** 2-4 char abbreviation. `txt`, `btn`, `lst`, `chk`.
- **State fields:** single word lowercase.
- **Case encodes category:** `PascalCase` for types/enums, `UPPER` for constants, `lowercase` for ids/values.

## One statechart

The application is a single centralized state machine (Harel semantics) with parallel regions for concurrency. Impossible states don't compile. Inactive subtrees cost zero. Re-derived in Swift, never imported.

## Keyboard-first

An Alfred-class palette over the command registry. `⌘K` is the universal command doorway. `⌘1`–`⌘9` switch pages. Keymaps are data bound to named commands — never a rc file, never a script.

## Three languages, one Swift

The prior stack (Haxe, Rust, TypeScript) collapses to **one Swift**. The kernel is cross-platform Swift (no Apple-framework dependency in `ValoricKernel`). The GUI is SwiftUI. The server is Vapor. The CLI is Swift. A fourth language reaching for a familiar library is how a stack silently becomes five.

## Surgical minimalism

- Everything is a loadable: except the bare organs (kernel, ledger, grammar), capability ships as data through a registry.
- Bootstrap is allowed and it is the first move — not scope creep.
- Cost-per-km: spend is fuel, progress is distance. Every session buys kilometres of verified product.

## Communication format

Lead with the answer. One intention per reply. Answer first, act second. Every reply ends with the user's next move — one fork, stated as a choice.

## Session budget

150k–200k tokens is the hard cap. Read in slices, never whole files. Grep first, read once. Filter every command output. Verify cheap first, cumulative last. Land at a checkbox, never mid-edit.
