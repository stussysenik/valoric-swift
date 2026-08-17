# Intents Specification

## Purpose

The ValoricIntents module generates App Intents source code from the IR. Every actionable node (button) becomes a Siri-callable intent. The generator is pure string output — no AppIntents import here. The generated code targets iOS 16+ / macOS 13+.

## Design Decisions

### 1. One intent per actionable node

`emitIntents(_:)` walks the IR tree, collects all nodes with actions (buttons), and generates one App Intent struct per action. Each intent has a name, a title, and an `perform()` implementation that mutates shared `AppState`.

- Proof: `Intents.swift` — `collectActions(_:)` walks the tree; `emitIntent(name:action:node:cells:)` generates one struct per action.

### 2. Shared AppState for intent-to-app communication

All intents mutate a singleton `@Observable AppState` that mirrors the IR's cells. The generated `AppState` has one property per cell with the correct type and initial value.

- Proof: `emitIntents(_:)` generates `final class AppState { static let shared = AppState(); var <cell>: <type> = <initial> }`.

### 3. Entity definitions for dynamic data

Record-type cells generate `AppEntity` conformances so Siri can reason about dynamic data (products, posts, workouts).

- Proof: `emitEntities(_:)` generates entity structs for `.rec` and `.list(.rec)` cell types.

### 4. ShortcutsProvider for automatic donation

A `ShortcutsProvider` struct is generated with all intent names, enabling automatic intent donation to Siri.

- Proof: `emitShortcutsProvider(names:)` generates the provider with the collected intent names.

### 5. Pure string output

The generator emits Swift source code as a string. No AppIntents import in the generator itself — the generated code imports `AppIntents`. This keeps the generator cross-platform.

- Proof: `Intents.swift` imports only `ValoricIR`; generated code starts with `import AppIntents`.

### 6. Empty actions produce empty output

If the IR has no actionable nodes, `emitIntents(_:)` returns `""`. No stub code.

- Proof: `guard !actions.isEmpty else { return "" }`.

## Modules

| File | Responsibility | LOC |
|---|---|---|
| Intents.swift | App Intents code generation from IR actions | ~235 |

## Properties (proofs, not assertions)

1. **Every action generates an intent**: a button with an action produces a corresponding intent struct.
   - Proof: `testIntentsGenerateForEachAction` (in IntentsTests).

2. **AppState mirrors cells**: the generated `AppState` has one property per cell with correct type.
   - Proof: `testIntentsAppStateMirrorsCells`.

3. **Empty IR produces empty output**: no actions → empty string.
   - Proof: `testIntentsEmptyIR`.

4. **ShortcutsProvider includes all intents**: every generated intent name appears in the provider.
   - Proof: `testIntentsShortcutsProvider`.

## Gates

- `swift test` → all intent tests pass
- `testIntentsGenerateForEachAction` → one intent per button
- `testIntentsAppStateMirrorsCells` → AppState matches IR cells
- `testIntentsEmptyIR` → no actions → empty string
- `testIntentsShortcutsProvider` → all names in provider
- `valoric intents <template>` → emits App Intents for a template
