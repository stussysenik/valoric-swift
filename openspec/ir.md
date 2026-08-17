# IR Specification

## Purpose

The ValoricIR is the document model. It transforms intent into running applications through a typed IR. The grammar chooses widgets, elements, renders, layout trees, and compositions. The IR is the meta-programming layer.

**The IR is timeless; every frontend is a compilation target.**

## Design Decisions

### 1. Twenty-one NodeKind cases (11 app widgets + 10 document blocks)

The IR has 21 `NodeKind` cases. 11 app-widget cases (`stack`, `text`, `textExpr`, `button`, `input`, `each`, `img`, `grid`, `screen`, `checkout`, `shader`) and 10 document-block cases (`doc`, `heading`, `paragraph`, `todo`, `bullet`, `toggle`, `divider`, `callout`, `code`, `quote`). Document blocks are first-class IR nodes — a document is just an IR tree rooted at `.doc`.

- Proof: exhaustive pattern matching in all 4 emitters (`emitNode`, `emitReactNode`, `emitFlutterNode`, `emitMetalNode`) and the live renderer (`renderNode`) has no default case — every target handles all 21.

### 2. Seven ActionData cases (closed action algebra)

Actions are a closed enum: `set`, `toggle`, `incr`, `append`, `drop`, `patch`, `move`. Every button, input, and interactive element dispatches one of these seven. No default case.

- Proof: `emitAction(_:)` switches exhaustively on all 7 cases.

### 3. Cells are separate from nodes

State lives in cells, not in nodes. Nodes reference cells by id. This separation is what makes undo, hypertime, and the code view all read one thing.

- Proof: `IrApp.cells: [Cell]` is a flat array; `Node.k` references cells via `CellId`.

### 4. Edges bind cells to nodes

`EdgeData` defines how a cell flows into a node's slot. This is the parametric law in action — nothing is a literal, everything is a parameter.

- Proof: `EdgeData.src` (cell id) + `EdgeData.dst` (node id) + `EdgeData.slot` (text/label).

### 5. SpaceRank over raw integers

Spacing uses a closed enum (`micro`, `inline`, `withinGroup`, `groupPad`, `betweenGroups`, `betweenSections`, `page`) — 7 cases. Invalid states don't compile.

- Proof: `SpaceRank` has exactly 7 cases; `rankToSpacing` maps each to a point value.

### 6. Multi-target emission

Four targets (SwiftUI, React, Flutter, Metal) emit from the same `IrApp`. The emitter is a function of `(IrApp, Target) -> String`.

- Proof: `emit()` switches on `config.target`; each branch calls a target-specific `emitNode`.

### 7. Document blocks render through the Token system

Every document block resolves spacing, color, typography, and radius through the closed Token set — no raw literals. Headings use `t.heading` + bold, code uses monospaced design, callouts use `t.surface2` + `t.radius("panel")`, quotes use `t.border` for the gutter.

- Proof: `IrRenderer.renderNode` switches on each block case and applies only `t.*` token values.

### 8. Expression language for derived state

`Expr` supports literals, cell references, field access, binary operations, and function calls. Evaluated by `eval(_:state:cells:contextPath:)`. Div-by-zero throws.

- Proof: `testEvalLiteral`, `testEvalBinary`, `testEvalCell`, `testEvalDivByZero`.

### 9. Golem: agentic proposal engine

The Golem takes a brief (intent), proposes IR deltas, runs gates, repairs on refusal. The factory's "worker" in the generation → gate → refusal → repair loop. Component ceiling: 64 nodes max.

- Proof: `testGolemFullLoop`, `testGolemProposalCeiling`.

### 10. Spec → IR compilation

`parseSpec(_:)` parses a markdown-like spec into `Spec` (app name, sections, items, tokens). `specToIr(_:)` compiles spec to `IrApp`, generating cells for inputs/buttons and edges for bindings.

- Proof: `testSpecToIrGeneratesCellsForInput`, `testSpecToIrGeneratesCellsForButton`, `testSpecToIrStaticTextHasNoCells`.

## Type System

| Type | Cases / Structure |
|---|---|
| `NodeKind` | 21 cases (11 app widgets + 10 doc blocks) |
| `ActionData` | 7 cases (closed action algebra) |
| `Ty` | `int`, `str`, `bool`, `list(Ty)`, `rec([Field])` |
| `Val` | `int(Int)`, `str(String)`, `bool(Bool)`, `list(Ty, [Val])`, `rec([String: Val])` |
| `Expr` | `lit(Val)`, `cell(CellId)`, `field(String)`, `bin(BinOp, Expr, Expr)`, `fn(FnName, Expr)` |
| `BinOp` | `add`, `sub`, `mul`, `div`, `mod` |
| `FnName` | `idStr`, `upper`, `showInt`, `showBool`, `readInt`, `count` |
| `SpaceRank` | 7 cases (closed spacing set) |
| `Dir` | `h`, `v` |
| `Cols` | `two`, `three`, `four`, `six` |
| `Role` | `head`, `sub`, `body`, `note`, `nav`, `item`, `media`, `val`, `none` |
| `Slot` | `text`, `label` |
| `Target` | `swiftUI`, `react`, `flutter`, `metal` |

## Properties (proofs, not assertions)

1. **Emission is total**: every `NodeKind` case is handled by every target emitter.
   - Proof: switch statements are exhaustive (no `default` case).

2. **Cell references are valid**: every `EdgeData.src` references an existing cell id.
   - Proof: `specToIr` creates cells before creating edges that reference them.

3. **IR is `Sendable`**: all types are value types or `Sendable` enums, safe to pass across concurrency boundaries.
   - Proof: all structs/enums derive `Sendable`; no reference types.

4. **Mutation is pure**: `setNodeStyle` and `updateCell` return new `IrApp` values rather than mutating in place.
   - Proof: functions take `IrApp` and return `IrApp`; `IrApp` is a struct.

5. **Wire format round-trips**: `decode(encode(node)) == node` for all node kinds.
   - Proof: `testWireEncodeDecode`.

6. **Multi-screen detection**: `isMultiScreen(_:)` returns true iff root contains `.screen` nodes.
   - Proof: `testIsMultiScreenDetectsScreens`, `testIsMultiScreenSinglePage`.

7. **Navigation cell detection**: `findNavCell(_:)` returns the cell id used in `.screen(at:)` nodes.
   - Proof: `testNavCellIsNotRouteCell`.

## Modules

| File | Responsibility | LOC |
|---|---|---|
| IrTypes.swift | All IR types: NodeKind, ActionData, Cell, Edge, Expr, IrApp, mutation | ~279 |
| Emitter.swift | 4-target code generation (SwiftUI, React, Flutter, Metal) | ~858 |
| Golem.swift | Agentic proposal engine: propose → gate → repair → apply | ~289 |
| Router.swift | Multi-screen navigation detection and router emission | ~30 |
| Wire.swift | JSON wire format encode/decode | ~40 |
| DesignIngest.swift | Spec parsing (`parseSpec`) and IR compilation (`specToIr`) | ~120 |

## Gates

- `swift test` → all IR tests pass (ComponentTests + PropertyTests)
- `testEmitAllNodeKinds` → all 9 app-widget kinds emit valid SwiftUI
- `testEmitDocBlocksSwiftUI` → all 10 document blocks emit valid SwiftUI
- `testEmitDocBlocksReact` → all 10 document blocks emit valid React
- `testEmitDocBlocksFlutter` → all 10 document blocks emit valid Flutter
- `testEmitDocBlocksMetal` → all 10 document blocks emit valid Metal
- `testEmitReactAllKinds` → all 9 app-widget kinds emit valid React
- `testEmitFlutterAllKinds` → all 9 app-widget kinds emit valid Flutter
- `testEmitMetalContainsShaderSurface` → shader node emits MTKView wrapper
- `testEmitMetalContainsShaderSource` → `emitMetalShader` emits vertex + fragment
- `testEmitReactVaporContainsSyncClient` → Vapor React emits pull/push/checkout
- `testDocTemplateHasAllBlockTypes` → doc template contains all 10 block types
- `testDocTemplateIsDocRoot` → doc template root is `.doc`
- `testAllTemplatesEmitAllTargets` → all 10 templates emit all 4 targets
- `testSpecToIrGeneratesCellsForInput` → inputs generate cells
- `testSpecToIrGeneratesCellsForButton` → buttons generate cells with incr actions
- `testSpecToIrStaticTextHasNoCells` → static text generates no cells
- `testGolemFullLoop` → generate → gate → apply → emit pipeline works
- `testGolemProposalCeiling` → 64-node ceiling enforced
- `testFullPipeline` → spec → parse → propose → gate → apply → emit
- `testMultiScreenEmitsRouter` → multi-screen emits `switch view` router
- `testReactMultiScreenEmitsRouter` → React multi-screen emits `switch (view)`
