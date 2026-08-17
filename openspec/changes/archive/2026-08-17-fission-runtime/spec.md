# Specification: Fission Runtime

## Purpose

Transform Valoric from a code generator into a product engine. The IR is already complete; this spec defines how IR becomes a running, persistent, shippable app.

## Design Decisions

### 1. RuntimeStore — observable cell state

`RuntimeStore` is an `@Observable` class that holds the current `IrApp` and dispatches `ActionData` mutations. It replaces the static `.constant("")` bindings in IrView.

- `RuntimeStore(app: IrApp)` initializes cells from their `initial` `Val`.
- `dispatch(_ action: ActionData)` applies the action to the store, returns a new cell value.
- All mutations go through the kernel's `fold` — the store IS the folded state.

### 2. IrView binds to RuntimeStore

Every interactive node binds to the store:
- `.input(cell:)` → `TextField` with `$store.binding(cell:)` (two-way)
- `.button(label:act:)` → `Button` that calls `store.dispatch(act)`
- `.textExpr(expr:)` → evaluates `expr` against current cell values
- `.each(src:)` → iterates the cell's list value

No more `.constant("")`. The rendered app is the running app.

### 3. ActionData → RuntimeStore mapping

| ActionData | RuntimeStore behavior |
|---|---|
| `.set(cell:to:)` | Set cell value |
| `.toggle(cell:)` | Bool negation |
| `.incr(cell:)` | Int +1 |
| `.append(list:seq:fields:)` | Append record to list cell |
| `.drop(list:seq:)` | Remove last from list |
| `.patch(cell:fields:)` | Merge fields into record cell |
| `.move(list:from:to:)` | Reorder list element |

### 4. Xcode Project Emitter

`emitXcodeProject(_ app: IrApp, name: String) -> XcodeProject` produces:

```
MyStore/
  MyStore.xcodeproj/
    project.pbxproj
  MyStore/
    MyStoreApp.swift      (generated entry)
    ContentView.swift     (generated from IR)
    Models.swift          (SwiftData models from cells)
    Info.plist            (auto-generated)
```

The emitter reuses the existing `emit()` for `.swiftui` source, then wraps it in a project structure with a `project.pbxproj` template.

### 5. SwiftData persistence

Each `Cell` with a non-zero initial value and a `list` or `rec` type generates a `@Model` class. The `RuntimeStore` injects a `ModelContext` on appear. On dispatch, changes persist automatically through SwiftData.

Generated model pattern:
```swift
@Model
class Product {
    var name: String
    var price: Int
    init(name: String, price: Int) { ... }
}
```

### 6. Project structure is data

`XcodeProject` is a struct of `(path, content)` pairs. Writing it to disk is a pure filesystem walk — no templating engine, no string interpolation beyond what's needed.

## Type System Additions

| Type | Definition |
|---|---|
| `RuntimeStore` | `@Observable` class wrapping `IrApp` + dispatch |
| `XcodeProject` | `struct { name: String, files: [(path: String, content: String)] }` |
| `BindingResolver` | `(CellId) -> Binding<Val>` protocol for IrView |

## Properties (proofs)

1. **Action dispatch is deterministic**: same `(store, action)` → same resulting store.
   - Proof: `testDispatchSet`, `testDispatchIncr`, `testDispatchAppend`

2. **RuntimeStore round-trip**: `dispatch(action)` then `dispatch(invert(action))` → original state.
   - Proof: `testDispatchInvertRoundTrip`

3. **Xcode project structure is complete**: `emitXcodeProject` produces at minimum: pbxproj, entry, content, models, plist.
   - Proof: `testXcodeProjectStructure`

4. **Generated models match cells**: one `@Model` per `list`/`rec` cell with initial data.
   - Proof: `testModelsMatchCells`

## Modules

| File | Responsibility | Est LOC |
|---|---|---|
| `Sources/ValoricGUI/RuntimeStore.swift` | Observable store + action dispatch | ~80 |
| `Sources/ValoricGUI/IrView+Binding.swift` | IrView extensions for live binding | ~60 |
| `Sources/ValoricIR/XcodeEmitter.swift` | `emitXcodeProject()` + project template | ~120 |
| `Sources/ValoricIR/ModelEmitter.swift` | SwiftData `@Model` generation from cells | ~70 |

## Gates

- `swift test` → all runtime tests pass
- `testRuntimeStoreSetDispatch` → set action updates cell
- `testRuntimeStoreAppendDispatch` → append adds to list
- `testRuntimeStoreInvertRoundTrip` → action + invert == identity
- `testXcodeProjectStructure` → project has all required files
- `testModelsMatchCells` → one model per list/rec cell
- `valoric new store MyStore ./output` → real project at `./output/MyStore/`
