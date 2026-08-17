# Store Specification

## Purpose

The ValoricStore module generates StoreKit 2 B2B configuration from the IR. Every `checkout` node becomes a business-offerable product. Pure string output — generated code targets StoreKit 2 (iOS 16+, macOS 13+).

## Design Decisions

### 1. One product per checkout node

`emitStore(_:)` walks the IR tree, collects all `.checkout(label:list)` nodes, and generates a `ValoricStore` struct with one `Product` per checkout. Product id is the checkout node's id; title is its label.

- Proof: `StoreKitB2B.swift` — `collectCheckouts(_:)` walks the tree; `emitStore(_:)` generates one `Product(id:title:)` per checkout.

### 2. B2B config for Custom Apps

`emitB2BConfig(_:)` emits a JSON configuration for App Store Connect Custom Apps (B2B). Each checkout becomes a dictionary entry with `productType: "B2B"`, `businessTrader: true`, and a `customApp` block with bundle id and description.

- Proof: `emitB2BConfig(_:)` generates JSON with `"productType": "B2B"` per checkout.

### 3. Pure string output

Both generators emit strings. No StoreKit import in the generator itself — the generated code imports `StoreKit`. This keeps the generator cross-platform.

- Proof: `StoreKitB2B.swift` imports only `ValoricIR`; generated code starts with `import StoreKit`.

### 4. Empty checkouts produce empty output

If the IR has no checkout nodes, `emitStore(_:)` returns `""` and `emitB2BConfig(_:)` returns `"{}"`.

- Proof: `guard !checkouts.isEmpty else { return "" }` and `return "{}"`.

### 5. Bundle id derived from node id

The B2B config's bundle id follows the pattern `ai.valoric.<nodeId>`, making each product's bundle unique and deterministic.

- Proof: `emitB2BConfig(_:)` interpolates `"ai.valoric.\(id)"`.

## Modules

| File | Responsibility | LOC |
|---|---|---|
| StoreKitB2B.swift | StoreKit 2 B2B product config generation from IR checkout nodes | ~74 |

## Properties (proofs, not assertions)

1. **Every checkout generates a product**: a `.checkout` node produces a corresponding `Product` in the output.
   - Proof: `testStoreGeneratesForEachCheckout` (in StoreTests).

2. **B2B config has correct structure**: each entry has `productType`, `businessTrader`, and `customApp`.
   - Proof: `testB2BConfigStructure`.

3. **Empty IR produces empty output**: no checkouts → empty string / empty JSON.
   - Proof: `testStoreEmptyIR`.

4. **Bundle ids are deterministic**: same checkout node id → same bundle id.
   - Proof: `testB2BBundleId`.

## Gates

- `swift test` → all store tests pass
- `testStoreGeneratesForEachCheckout` → one product per checkout
- `testB2BConfigStructure` → correct B2B JSON structure
- `testStoreEmptyIR` → no checkouts → empty output
- `testB2BBundleId` → deterministic bundle id
- `valoric store <template>` → emits StoreKit config for a template
