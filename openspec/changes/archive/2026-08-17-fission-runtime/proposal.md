# Proposal: Fission Runtime — From Generated String to Shippable Product

## Problem

Valoric generates *code strings*, not *products*. The IrView renders IR statically — buttons don't fire, inputs don't bind, and the emitted output is a `.swift` file, not an `.xcodeproj`. A B2B customer cannot take Valoric's output and ship it. The gap between "generated" and "chargeable" is the runtime: state must live, actions must wire, and the output must be a real Xcode project.

## Proposal

Close the loop: **IR → running app → shippable bundle.** Three capabilities, each a weekend-sized unit:

1. **Live IR Runtime** — IrView binds to a real store; actions fire; cells mutate.
2. **Xcode Project Emitter** — emit a real `.xcodeproj` + `Info.plist` + signing config, not just a `.swift` string.
3. **SwiftData Persistence** — generated apps save state across launches; the kernel's event log is the persistence layer.

## Scope

- In scope: IrView state binding, `RuntimeStore` (cells → `@Observable`), `emitXcodeProject()` (bundle + plist + entitlements), SwiftData model generation from IR cells.
- Out of scope: cloud sync, auth, LLM integration (separate changes).

## Impacted Modules

| Module | Change |
|---|---|
| ValoricGUI | IrView gains a `RuntimeStore` binding; actions fire |
| ValoricIR | New `emitXcodeProject()` in Emitter.swift |
| ValoricKernel | `RuntimeStore` wraps `Store` with observation |
| ValoricTemplates | Templates gain persistence annotations |

## Success Criteria

- A generated Store template runs as a live app: tapping "Add to Cart" adds to the cart.
- `valoric new store MyStore` produces a folder containing `MyStore.xcodeproj` that opens in Xcode.
- Quitting and relaunching the generated app preserves cart state.
