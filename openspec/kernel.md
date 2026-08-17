# Kernel Specification

## Purpose

The ValoricKernel is the substrate. It provides the append-only event log, the pure fold, grammar validation, canonical serialization, SHA-256 hashing, version history, the store, the merge, the theme contract, and the relay protocol. It is cross-platform Swift — no Apple frameworks.

## Design Decisions

### 1. Append-only event log with auto-sequence

All mutation is an `Event` with a monotonic `seq`. The `Log` assigns sequence numbers automatically. Events are never mutated or deleted — only appended.

- Proof: `Log.append(_:)` auto-increments `seq`; no remove API exists.

### 2. Pure fold: `state = fold(events)`

State is a deterministic pure function of the event list. Last-writer-wins per `(path, field)` by `seq`. Order-independent: `fold(events) == fold(shuffle(events))`.

- Proof: `Fold.swift` collects latest event per `(path, field)` by seq comparison; property test `testFoldShuffleInvariant` runs 50 random shuffles.

### 3. Checkpoint resumes correctly

`foldFrom(checkpoint, events)` merges the checkpoint as synthetic `seq=0` events, then folds. Equivalent to folding all events.

- Proof: `testFoldFromCheckpoint` — fold(all) == foldFrom(fold(partial), remainder).

### 4. Three-way merge with LWW tiebreaker

`merge(ancestor, a, b)` resolves each field by which branch changed it from ancestor. Commutative and deterministic.

- Proof: `testMergeCommutative` — merge(ancestor, a, b) == merge(ancestor, b, a).

### 5. Canonical serialization is deterministic

Object keys are sorted before writing. `serialize(json)` always produces the same string for the same input.

- Proof: `testCanonicalDeterministic` — output has sorted keys, verified against known prefix.

### 6. Pure SHA-256 matching NIST vectors

No platform crypto dependency. `sha256("")` and `sha256("abc")` match RFC 6234.

- Proof: `testSHA256KnownVectors`.

### 7. Grammar validates with named refusals

`validateState(_:)` and `validatePathFormat(_:)` throw typed `Refusal` errors with a `rule` field (e.g., `"empty_path"`, `"negative_value"`). No silent failures.

- Proof: `testValidateEmptyPath`, `testValidateNegativeValue` catch specific `Refusal.rule` values.

### 8. SpaceRank over raw integers

Spacing uses a closed enum (`micro`, `inline`, `withinGroup`, `groupPad`, `betweenGroups`, `betweenSections`, `page`) — 7 cases. Invalid states don't compile.

- Proof: `SpaceRank` has exactly 7 cases; `rankToSpacing` maps each to a point value.

### 9. Theme is a closed token set

All colors, type sizes, spacing, radius, and motion values are resolved through `Theme` from a closed dictionary. `Theme.validate(_:)` rejects unknown tokens.

- Proof: `testThemeValidate` — `"color:bg"` passes, `"color:neon_pink"` throws.

## Modules

| File | Responsibility | LOC |
|---|---|---|
| Event.swift | Writer, Kind, Payload, Event types | ~45 |
| Log.swift | Append-only log with auto-seq | ~45 |
| Fold.swift | Pure fold (order-independent) | ~90 |
| Grammar.swift | Validation with named refusals | ~100 |
| Op.swift | Atomic ops: apply, invert, coalesce | ~70 |
| History.swift | Version DAG with SHA-256 hashing | ~70 |
| Merge.swift | Three-way merge with LWW tiebreaker | ~70 |
| Store.swift | In-memory + directory persistence | ~90 |
| Expr.swift | Expression language for derived state | ~70 |
| Canonical.swift | RFC 8785 JSON + pure SHA-256 | ~120 |
| Theme.swift | Design token contract (closed sets) | ~70 |
| Relay.swift | Sync protocol (push/pull/merge) | ~45 |
| Analysis.swift | Machine-upward observability | ~55 |

## Properties (proofs, not assertions)

1. **Fold is order-independent**: `fold(events) == fold(shuffle(events))`.
   - Proof: LWW-register by seq; property test over 50 shuffles × 200 events.

2. **Fold is deterministic**: same event list → same state.
   - Proof: deterministic seq comparison; `testFoldIsDeterministic` with 1000 events.

3. **Fold checkpoint resumes**: `foldFrom(checkpoint, events) == fold(allEvents)`.
   - Proof: checkpoint merged as synthetic seq=0 events.

4. **Merge is commutative**: `merge(ancestor, a, b) == merge(ancestor, b, a)`.
   - Proof: field resolution depends only on which branch changed it.

5. **Merge is idempotent**: `merge(ancestor, a, ancestor) == a`.
   - Proof: `testMergeIdempotent`.

6. **Canonical is deterministic**: sorted keys, no platform formatting.
   - Proof: `testCanonicalDeterministic` verifies exact output string.

7. **SHA-256 matches NIST**: `sha256("")` and `sha256("abc")` match RFC 6234.
   - Proof: `testSHA256KnownVectors`.

8. **Op round-trip**: `applyOp(applyOp(s, op), invert(op)) == s`.
   - Proof: `testApplyInvertRoundTrip`.

9. **Coalesce is associative**: `coalesce(coalesce(a, b), c) == coalesce(a, coalesce(b, c))`.
   - Proof: `testCoalesceAssociative`.

10. **Relay sync is idempotent**: applying the same sync twice adds no duplicates.
    - Proof: `testRelaySyncIdempotent`.

## Gates

- `swift test` → all kernel tests pass (KernelTests + FactoryTests)
- `testFoldIsConvergent` → 100 events, ordered == shuffled
- `testFoldShuffleInvariant` → 50 shuffles × 200 events converge
- `testFoldConcurrentEditsConverge` → two interleaved writers converge
- `testMergeCommutative` → merge(a, b) == merge(b, a)
- `testMergeIdempotent` → merge(a, ancestor) == a
- `testCanonicalDeterministic` → exact sorted-key output
- `testSHA256KnownVectors` → matches NIST
- `testApplyInvertRoundTrip` → op + invert == identity
- `testCoalesceAssociative` → (a⊕b)⊕c == a⊕(b⊕c)
- `testRelaySyncIdempotent` → no duplicate events on re-sync
- `testDirStoreRoundTrip` → save/load log preserves events
- `valoric verify` → fold determinism, grammar, SHA-256
