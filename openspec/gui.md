# GUI Specification

## Purpose

The ValoricGUI is the SwiftUI surface. A person creates, understands, changes, and ships an application through one typed document. The native and web surfaces are hosts of the same product, not competing applications.

## Design Decisions

### 1. Three surfaces, one IR

The GUI has three surfaces: Media Factory (generative pipeline), Checkpoint (brief entry), and Workspace (visual editor). All three read/write the same IR.

- Proof: `RootView` switches on `AppState.surface`; all surfaces share the same `FactoryState` object.

### 2. Factory is the orchestration layer

`FactoryState` owns the pipeline: spec → parse → propose → gate → apply → emit. It's an `@ObservableObject` that publishes changes to the SwiftUI views.

- Proof: `FactoryState.runPipeline()` is `async`; `@Published` properties trigger view updates.

### 3. Inspector is parametric

The Inspector shows the selected node's properties as editable controls (spacing, color). Changes dispatch through `factory.mutate()` which applies a pure transform to the IR and re-emits.

- Proof: `setNodeStyle(app, nodeId, style)` returns a new `IrApp`; the old value is preserved in `undoStack`.

### 4. Design tokens are closed

Every color, spacing, radius, and motion value comes from a closed set defined in `Theme.swift`. No literals leak into the views.

- Proof: `Token` struct resolves all values from `Theme.dark` or `Theme.light`; no `Color(red:green:blue:)` calls in view code.

### 5. Device frames for context

The live IR render is wrapped in a `DeviceFrame` (iPhone or Mac) so users see their creation in context, not floating in a void.

- Proof: `DeviceFrame` renders bezels around the `IrView`; `deviceKind` is a `@State` variable toggled from the toolbar.

### 6. History as hypertime

The undo stack doubles as a history timeline. Users scrub through past states with a slider and return to the latest with a button.

- Proof: `historyScrubber` binds a `Slider` to `factory.historyIndex`; `viewHistory(index)` restores that IR snapshot.

## Properties (proofs, not assertions)

1. **State is `UI = f(state)`**: views have no business logic; they read `FactoryState` and dispatch intents.
   - Proof: all view structs are pure functions of their `@ObservedObject` and `@State` parameters.

2. **Mutation is pure**: every IR transform returns a new value; nothing is mutated in place.
   - Proof: `mutate()`, `setNodeStyle()`, `updateCell()` all return new `IrApp` structs.

3. **Animations are token-driven**: all motion uses `Token.motion()` which maps to the closed set {0, 90, 150, 240, 360}ms.
   - Proof: `.animation(.easeOut(duration: t.motion("base")))` — no raw duration values.

## Gates

- `swift test` → 72 tests pass
- `testEmitSwiftAllKinds` → all 9 node kinds render in SwiftUI
- `testFoldShuffleInvariant` → convergence guaranteed
- `testGolemFullLoop` → generate → gate → apply → emit pipeline works
- `testSpecToIrGeneratesCellsForInput` → inputs create state cells
- `./verify.sh` → all gates green
