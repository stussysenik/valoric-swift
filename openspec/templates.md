# Templates Specification

## Purpose

The ValoricTemplates module provides app starters as pure data. Every template is a zero-argument function `() -> IrApp` that constructs a parametric IR document. No literals leak — all content flows through cells and expressions.

**Templates are not code generators. They are IR constructors.** The emitter turns IR into code; templates turn intent into IR.

## Design Decisions

### 1. Ten templates, closed set

Ten templates cover the core app categories: commerce (store, storeNav, restaurant), personal (portfolio), marketing (saas), content (blog, doc), productivity (dashboard), social (chat), health (fitness).

- Proof: `templates.count == 10`; adding a new template requires a spec entry and tests.

### 2. Every template is a pure function

`typealias TemplateBuilder = () -> IrApp` — no side effects, no globals, no platform coupling. The same builder runs on Linux, macOS, iOS, WASM.

- Proof: all template functions are free of `import Foundation` mutation, file I/O, and platform APIs.

### 3. Content lives in cells, not literals

The `text(content:)` node is allowed only for chrome ("Store", "Blog", "Refresh"). User-facing data — product names, post titles, metric values — must flow through `Cell` + `textExpr`.

- Proof: `walkTemplate` asserts no `.text(content:)` node contains user data; user data uses `.text(expr: .field(...))`.

### 4. Metrics are parametric

The dashboard template binds its metrics grid and chart to a `metrics` cell. Changing the cell's initial data changes the rendered dashboard — no node mutation needed.

- Proof: `dashboardTemplate().cells` contains `metrics` of type `.list(Ty.rec([label, value]))`.

### 5. Navigation is screen-based

Multi-page templates use `.screen(at:)` nodes keyed by a route cell. The emitter generates a `switch` over the route cell's value — no hand-rolled navigation logic.

- Proof: `storeNavTemplate()` contains 3 `.screen` nodes; emitted code contains `switch view`.

### 6. Document template is a block playground

The `doc` template constructs a `.doc` root with all 10 document block types: heading, paragraph, todo, bullet, toggle, divider, callout, code, quote. This is the seed for the DocEditor surface.

- Proof: `docTemplate().root.k == .doc(kids:)` with 14 children covering all 10 block types.

## Template Catalog

| ID | Name | Category | Cells | Blocks |
|---|---|---|---|---|
| `store` | Store | commerce | products, cart, cartSeq | catalog + cart + checkout |
| `storeNav` | Store+ | commerce | homeRoute, detailRoute, cartRoute, view, cart, cartSeq | 3 screens with nav |
| `portfolio` | Portfolio | personal | msg | hero + work grid + contact |
| `restaurant` | Restaurant | commerce | orderCount | header + menu + order |
| `saas` | SaaS Landing | marketing | signedUp | hero + features + pricing + CTA |
| `blog` | Blog | content | posts | post list with title + excerpt |
| `dashboard` | Dashboard | productivity | metrics, refreshCount | metrics grid + refresh |
| `chat` | Chat | social | msgInput, msgCount | messages + input + send |
| `fitness` | Fitness | health | workouts, workoutCount | workout list + timer + log |
| `doc` | Document | content | (none) | all 10 block types |

## Properties (proofs, not assertions)

1. **All templates produce valid IR**: every `template.build()` passes structural validation.
   - Proof: `testAllTemplatesProduceValidIr` iterates all 10.

2. **All templates emit to all targets**: every template emits valid SwiftUI, React, Flutter, Metal.
   - Proof: `testAllTemplatesEmitAllTargets` — 10 templates × 4 targets = 40 emissions.

3. **Template count is stable**: adding or removing a template changes the count.
   - Proof: `testTemplateCount` asserts `== 10`.

4. **Template IDs are unique**: no two templates share an ID.
   - Proof: `testTemplateIds` checks the exact ordered list.

5. **Doc template has all block types**: the `doc` template contains all 10 document block types.
   - Proof: `testDocTemplateHasAllBlockTypes`.

6. **Doc template root is `.doc`**: the `doc` template's root node is `.doc`.
   - Proof: `testDocTemplateIsDocRoot`.

## Modules

| File | Responsibility | LOC |
|---|---|---|
| Templates.swift | Template registry + 10 builders | ~296 |

## Gates

- `swift test` → all template tests pass
- `testAllTemplatesProduceValidIr` → 10/10 valid
- `testAllTemplatesEmitAllTargets` → 40/40 emissions non-empty
- `testTemplateCount` → count == 10
- `testTemplateIds` → exact ordered list
- `testDashboardHasMetricsCell` → metrics cell exists
- `testChatHasInputCell` → input cell exists
- `testFitnessHasWorkoutsCell` → workouts cell exists
- `testDocTemplateHasAllBlockTypes` → all 10 block types present
- `testDocTemplateIsDocRoot` → root is `.doc`
