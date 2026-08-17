# Design: Fission Runtime

## Architecture

```
┌─────────────────────────────────────────────────────┐
│                    ValoricGUI                         │
│                                                       │
│  IrView(app:IrApp, store:RuntimeStore)                │
│    ├── .textExpr → eval(expr, store.cells)           │
│    ├── .input → TextField($store.binding(cell))      │
│    ├── .button → Button { store.dispatch(act) }      │
│    └── .each → ForEach(store.list(src)) { ... }      │
│                                                       │
│  RuntimeStore ( @Observable )                         │
│    ├── cells: [CellId: Val]                          │
│    ├── dispatch(_: ActionData)                       │
│    ├── binding(_: CellId) -> Binding<Val>            │
│    └── persist() -> ModelContext (SwiftData)         │
│                                                       │
├─────────────────────────────────────────────────────┤
│                    ValoricIR                          │
│                                                       │
│  emitXcodeProject(app, name) -> XcodeProject          │
│    ├── emit(app, .swiftUI) → ContentView.swift       │
│    ├── emitModels(app) → Models.swift                │
│    ├── emitEntry(app) → <Name>App.swift              │
│    └── pbxprojTemplate(name) → project.pbxproj       │
│                                                       │
├─────────────────────────────────────────────────────┤
│                    ValoricKernel                      │
│                                                       │
│  Store (existing) — event log + fold                  │
│    └── RuntimeStore wraps this for observation        │
│                                                       │
└─────────────────────────────────────────────────────┘
```

## Data Flow

1. **Factory generates IR** (existing pipeline)
2. **RuntimeStore initializes** from IR cells
3. **IrView renders** with live bindings to RuntimeStore
4. **User interacts** → RuntimeStore.dispatch → cell mutates → SwiftData persists → view re-renders
5. **Export** → emitXcodeProject writes a real `.xcodeproj` to disk

## Binding Resolution

```swift
extension RuntimeStore {
    func binding(_ cellId: String) -> Binding<Val> {
        Binding(
            get: { self.cells[cellId] ?? .str("") },
            set: { self.cells[$0] = $1; self.persist() }
        )
    }
}
```

Each `Val` case maps to a Swift type:
- `.int` → `Int`
- `.str` → `String`
- `.bool` → `Bool`
- `.list` → `[Val]`
- `.rec` → `[String: Val]`

## Xcode Project Template

The `project.pbxproj` is a minimal valid Xcode project (UUIDs generated deterministically from content hash). Structure:

```
MyStore.xcodeproj/
  project.pbxproj       (references source files)
MyStore/
  MyStoreApp.swift      (@main entry, WindowGroup)
  ContentView.swift     (IrView + RuntimeStore)
  Models.swift          (SwiftData @Model classes)
  Info.plist            (bundle id, display name)
```

## Persistence Strategy

SwiftData models are generated only for cells that hold user-mutable state (lists, records). Static text cells (`.text(content:)`) don't generate models — they're chrome.

The `RuntimeStore` creates a `ModelContainer` at init from the generated `Model` classes. On each dispatch, SwiftData's autosave persists changes.

## Design Tokens in Generated Apps

Generated apps import a `ValoricDesign` package (a thin shim over the kernel's `Theme`) so the look is consistent. This avoids baking token values into generated code — the generated app reads from the same token contract.

## Trade-offs

| Choice | Alternative | Why |
|---|---|---|
| SwiftData over Core Data | Core Data, raw SQLite | SwiftData is the modern API, less boilerplate, `@Model` is one line |
| RuntimeStore as class | `@Observable` struct | Class allows reference semantics for the store shared across the view tree |
| Deterministic UUIDs | Random UUIDs | Reproducible builds; same IR → same project |
| Separate Models.swift | Inline in ContentView | Separation of concerns; models are data, views are presentation |
