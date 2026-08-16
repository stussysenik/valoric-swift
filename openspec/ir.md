# IR Specification

## Purpose

The ValoricIR is the document model. It transforms intent into running applications through a typed IR. The grammar chooses widgets, elements, renders, layout trees, and compositions. The IR is the meta-programming layer.

**The IR is timeless; every frontend is a compilation target.**

## Design Decisions

### 1. Nine NodeKind cases (not seven)

The IR has 9 `NodeKind` cases: `stack`, `text`, `button`, `input`, `each`, `img`, `grid`, `screen`, `checkout`. Two (`screen`, `checkout`) are beyond the original 7 because navigation and commerce are first-class concepts, not afterthoughts.

- Proof: exhaustive pattern matching in `emitNode` has no default case — every target handles all 9.

### 2. Cells are separate from nodes

State lives in cells, not in nodes. Nodes reference cells by id. This separation is what makes undo, hypertime, and the code view all read one thing.

- Proof: `IrApp.cells: [Cell]` is a flat array; `Node.k` references cells via `CellId`.

### 3. Edges bind cells to nodes

`EdgeData` defines how a cell flows into a node's slot. This is the parametric law in action — nothing is a literal, everything is a parameter.

- Proof: `EdgeData.src` (cell id) + `EdgeData.dst` (node id) + `EdgeData.slot` (text/label).

### 4. SpaceRank over raw integers

Spacing uses a closed enum (`micro`, `inline`, `withinGroup`, `groupPad`, `betweenGroups`, `betweenSections`, `page`) rather than raw integers. Invalid states don't compile.

- Proof: `SpaceRank` has exactly 7 cases; `rankToSpacing` maps each to a point value.

### 5. Multi-target emission

Three targets (SwiftUI, React, Flutter) emit from the same `IrApp`. The emitter is a function of `(IrApp, Target) -> String`.

- Proof: `emit()` switches on `config.target`; each branch calls a target-specific `emitNode`.

## Properties (proofs, not assertions)

1. **Emission is total**: every `NodeKind` case is handled by every target emitter.
   - Proof: switch statements are exhaustive (no `default` case).

2. **Cell references are valid**: every `EdgeData.src` references an existing cell id.
   - Proof: `specToIr` creates cells before creating edges that reference them.

3. **IR is `Sendable`**: all types are value types or `Sendable` enums, safe to pass across concurrency boundaries.
   - Proof: all structs/enums derive `Sendable`; no reference types.

4. **Mutation is pure**: `setNodeStyle` and `updateCell` return new `IrApp` values rather than mutating in place.
   - Proof: functions take `IrApp` and return `IrApp`; `IrApp` is a struct.

## Gates

- `swift test` → 72 tests pass
- `testEmitSwiftAllKinds` → all 9 node kinds emit valid SwiftUI
- `testEmitReactAllKinds` → all 9 node kinds emit valid React
- `testEmitFlutterAllKinds` → all 9 node kinds emit valid Flutter
- `testSpecToIrGeneratesCellsForInput` → inputs generate cells
- `testSpecToIrGeneratesCellsForButton` → buttons generate cells with incr actions
- `testSpecToIrStaticTextHasNoCells` → static text generates no cells
