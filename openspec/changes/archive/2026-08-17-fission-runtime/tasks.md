# Tasks: Fission Runtime

## Weekend Sprint — 3 Units, ~12 hours total

### Unit 1: RuntimeStore (hours 1-4)

- [ ] **1.1** Create `Sources/ValoricGUI/RuntimeStore.swift`
  - `@Observable` class with `cells: [String: Val]`
  - `init(app: IrApp)` — populate cells from `app.cells` initial values
  - `dispatch(_ action: ActionData)` — apply action, update cells
  - `binding(_ cellId: String) -> Binding<Val>` — two-way binding factory
- [ ] **1.2** Action dispatch mapping
  - Implement all 7 ActionData cases (set, toggle, incr, append, drop, patch, move)
  - Each maps to a pure `Val` transform (no side effects)
- [ ] **1.3** Tests
  - `testDispatchSet` — set action updates cell value
  - `testDispatchToggle` — toggle negates bool
  - `testDispatchIncr` — incr adds 1
  - `testDispatchAppend` — append adds record to list
  - `testDispatchInvertRoundTrip` — action + invert == identity

### Unit 2: Live IrView Binding (hours 5-8)

- [ ] **2.1** Create `Sources/ValoricGUI/IrView+Binding.swift`
  - Extension on `IrView` that takes `RuntimeStore` instead of static values
  - `.input(cell:)` → `TextField` bound to `store.binding(cell)`
  - `.button(label:act:)` → `Button { store.dispatch(act) }`
  - `.textExpr(expr:)` → `Text(eval(expr, store.cells))`
  - `.each(src:)` → `ForEach(store.list(src))`
- [ ] **2.2** FactoryState integration
  - `FactoryState` creates a `RuntimeStore` when IR is generated
  - `IrView` in Workspace uses the live store
  - Undo/redo work on the store (existing undoStack already captures snapshots)
- [ ] **2.3** Tests
  - `testIrViewBindsToStore` — rendered view reflects store state
  - `testButtonDispatchUpdatesView` → tapping button changes displayed value

### Unit 3: Xcode Project Emitter + SwiftData (hours 9-12)

- [ ] **3.1** Create `Sources/ValoricIR/XcodeEmitter.swift`
  - `emitXcodeProject(_ app: IrApp, name: String) -> XcodeProject`
  - Generates: pbxproj, entry point, content view, models, plist
  - Reuses existing `emit(app, .swiftUI)` for ContentView
- [ ] **3.2** Create `Sources/ValoricIR/ModelEmitter.swift`
  - `emitModels(_ app: IrApp) -> String`
  - One `@Model` class per list/rec cell with initial data
  - `emitEntry(_ app: IrApp, name: String) -> String` — `@main` struct with ModelContainer
- [ ] **3.3** Wire into CLI
  - `valoric new <template> <name> --out <dir>` writes the Xcode project to disk
- [ ] **3.4** Tests
  - `testXcodeProjectStructure` — project contains all required files
  - `testModelsMatchCells` — one model per list/rec cell
  - `testProjectWriteToDisk` — files written to temp directory

## Definition of Done

- [ ] All 176 existing tests still pass
- [ ] New tests for RuntimeStore pass (5+)
- [ ] New tests for Xcode project emitter pass (3+)
- [ ] `valoric new store MyStore ./output` produces an `.xcodeproj` that opens in Xcode
- [ ] Generated Store app: tapping "Add to Cart" updates the cart count live
- [ ] Generated app persists cart state across relaunch (SwiftData)

## Out of Scope (separate changes)

- Cloud sync (Relay already handles event sync; cloud persistence is a deploy target)
- Auth/multi-tenancy
- LLM integration in Golem (the Golem is rule-based; wiring Claude/GPT is its own spec)
- Web frontend for the generate → preview flow
