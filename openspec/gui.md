# GUI Specification

## Purpose

The ValoricGUI is the SwiftUI surface. A person creates, understands, changes, and ships an application through one typed document. The native and web surfaces are hosts of the same product, not competing applications.

## Design Decisions

### 1. Three surfaces, one IR

The GUI has three surfaces: Media Factory (generative pipeline), Checkpoint (brief entry), and Workspace (visual editor). All three read/write the same IR. `RootView` switches on `AppState.surface`.

- Proof: `ValoricApp.swift` — `RootView` renders `MediaFactory`, `Checkpoint`, or `Workspace` based on `state.surface`; all share `AppState`.

### 2. Factory is the orchestration layer

`FactoryState` owns the pipeline: spec → parse → propose → gate → apply → emit → render. It's an `@MainActor ObservableObject` that publishes changes to the SwiftUI views.

- Proof: `FactoryState.runPipeline()` is `async`; `@Published` properties trigger view updates; `mutate(_:)` applies pure transforms and re-emits.

### 3. Inspector is parametric

The Inspector shows the selected node's properties as editable controls (spacing via `StepperBinding`, color swatches). Changes dispatch through `factory.mutate()` which applies a pure transform to the IR and re-emits.

- Proof: `setNodeStyle(app, nodeId, style)` returns a new `IrApp`; the old value is preserved in `undoStack`.

### 4. Design tokens are closed

Every color, spacing, radius, and motion value comes from a closed set defined in `Theme.swift` and resolved through `Token`. No literals leak into the views.

- Proof: `Token` struct resolves all values from `Theme.dark` or `Theme.light`; `colorValue(_:)` is the only raw color resolution and maps to a closed set.

### 5. Device frames for context

The live IR render is wrapped in a `DeviceFrame` (iPhone or Mac) so users see their creation in context, not floating in a void. Toggled from the toolbar.

- Proof: `DeviceFrame` renders bezels around `IrView`; `deviceKind` is `@State` toggled from `topToolbar`.

### 6. History as hypertime

The undo stack doubles as a history timeline. Users scrub through past states with a `Slider` and return to the latest with a button. `factory.viewHistory(index)` restores that IR snapshot.

- Proof: `historyScrubber` binds a `Slider` to `factory.historyIndex`; `viewHistory(index)` restores IR snapshot and re-emits.

### 7. Command palette (⌘K)

`CommandPalette` is an Alfred-class palette over a static command registry. `⌘K` opens it. `⌘1`–`⌘3` switch surfaces. Keymaps are data-bound to named commands.

- Proof: `ValoricApp.swift` `.onKeyPress("k")` toggles `commandPaletteOpen`; `.onKeyPress("1")` switches to `.mediaFactory`.

### 8. Token-driven components

All reusable components (`Block`, `Btn`, `Inp`, `Lbl`, `Div`, `StatusStrip`, `Rail`, `StepperBinding`, `DeviceFrame`) take a `Token` parameter and resolve all visual values from it. No component holds business logic.

- Proof: every component's `init` takes `t: Token`; no `Color(red:green:blue:)` calls in component code.

### 9. Live IR rendering

`IrView` renders any `IrApp` as a live SwiftUI view tree. `renderNode(_:)` switches exhaustively on all 21 `NodeKind` cases. No code generation needed — the IR IS the running app.

- Proof: `IrRenderer.swift` — `renderNode` has a case for every `NodeKind`; document blocks render with token-driven styling.

### 10. Export via save dialog

`export(code:target:)` opens an `NSSavePanel` and writes the emitted code to disk. File extension derived from target (`.swift`, `.tsx`, `.dart`, `.metal`).

- Proof: `Components.swift` — `export` uses `NSSavePanel` with `fileExtension(_:)`.

## Modules

| File | Responsibility | LOC |
|---|---|---|
| ValoricApp.swift | App entry, `AppState`, `RootView`, surface switching, ⌘K | ~73 |
| MediaFactory.swift | Generative pipeline surface (dark mode) | ~143 |
| Checkpoint.swift | Brief entry surface (light mode) | ~84 |
| Workspace.swift | Visual editor with layers, inspector, canvas, history | ~344 |
| FactoryState.swift | Pipeline orchestration: parse → propose → gate → emit | ~227 |
| IrRenderer.swift | Live SwiftUI rendering from IR nodes | ~195 |
| Components.swift | Reusable token-driven components | ~400 |
| Tokens.swift | `Token` struct resolving colors, type, spacing, radius, motion | ~81 |
| CommandPalette.swift | ⌘K command palette over command registry | ~101 |

## Properties (proofs, not assertions)

1. **State is `UI = f(state)`**: views have no business logic; they read `FactoryState` and dispatch intents.
   - Proof: all view structs are pure functions of their `@ObservedObject` and `@State` parameters.

2. **Mutation is pure**: every IR transform returns a new value; nothing is mutated in place.
   - Proof: `mutate()`, `setNodeStyle()`, `updateCell()` all return new `IrApp` structs.

3. **Animations are token-driven**: all motion uses `Token.motion()` which maps to the closed set {0, 90, 150, 240, 360}ms.
   - Proof: `.animation(.easeOut(duration: t.motion("base")))` — no raw duration values in views.

4. **Undo is stack-based**: `undoStack` preserves every prior `IrApp`; `undo()` pops and restores.
   - Proof: `FactoryState.undo()` removes last, restores prior, re-emits.

5. **History is non-destructive**: `viewHistory(index)` reads from `undoStack` without removing entries.
   - Proof: `FactoryState.viewHistory(_:)` only changes `historyIndex` and `irApp`.

6. **Selection drives Inspector**: `selectedNodeId` determines which node's properties are shown.
   - Proof: `Workspace.rightPanel` reads `factory.selectedNodeId` and renders controls.

## Gates

- `swift test` → all GUI-related tests pass (ComponentTests covers IR rendering prerequisites)
- `testEmitSwiftAllKinds` → all 9 app-widget node kinds render in SwiftUI
- `testFoldShuffleInvariant` → convergence guaranteed (used by hypertime)
- `testGolemFullLoop` → generate → gate → apply → emit pipeline works
- `testFullPipeline` → spec → parse → propose → gate → apply → emit
- `./verify.sh` → all gates green
