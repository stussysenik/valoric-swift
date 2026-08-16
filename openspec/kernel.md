# Kernel Specification

## Purpose

The ValoricKernel is the substrate. It provides the append-only event log, the pure fold, grammar validation, canonical serialization, SHA-256 hashing, version history, the store, the merge, the theme contract, and the relay protocol.

## Properties (proofs, not assertions)

1. **Fold is order-independent**: `fold(events) == fold(shuffle(events))` for any event multiset.
   - Proof: each (path, field) resolves to the value from the event with the highest sequence number (LWW-register).
   - Remove also uses seq as tiebreaker: field exists iff `latestSetSeq > latestRemoveSeq`.

2. **Fold is deterministic**: same event list → same state, always.
   - Proof: the two-pass algorithm collects the latest event per (path, field) by seq comparison, which is deterministic.

3. **Fold checkpoint resumes correctly**: `foldFrom(checkpoint, events) == fold(allEvents)`.
   - Proof: checkpoint is merged as synthetic events with seq=0; the fold then resolves all (path, field) by seq.

4. **Merge is commutative**: `merge(ancestor, a, b) == merge(ancestor, b, a)`.
   - Proof: field resolution depends only on which branch changed it, not on order of comparison.

5. **Canonical serialization is deterministic**: `serialize(json)` always produces the same string.
   - Proof: object keys are sorted before writing; no platform-dependent formatting.

6. **SHA-256 matches known vectors**: `sha256("")` and `sha256("abc")` match NIST test vectors.
   - Proof: pure Swift implementation, verified against RFC 6234.

## Modules

| File | Responsibility | LOC Target |
|---|---|---|
| Event.swift | Writer, Kind, Payload, Event types | <50 |
| Log.swift | Append-only log with auto-seq | <50 |
| Fold.swift | Pure fold (order-independent) | <100 |
| Grammar.swift | Validation with named refusals | <110 |
| Op.swift | Atomic ops: apply, invert, coalesce | <80 |
| History.swift | Version DAG with SHA-256 hashing | <80 |
| Merge.swift | Three-way merge with LWW tiebreaker | <80 |
| Store.swift | In-memory + directory persistence | <100 |
| Expr.swift | Expression language for derived state | <80 |
| Canonical.swift | RFC 8785 JSON + pure SHA-256 | <130 |
| Theme.swift | Design token contract (closed sets) | <80 |
| Relay.swift | Sync protocol (push/pull/merge) | <50 |
| Analysis.swift | Machine-upward observability | <60 |

## Gates

- `swift test` → all 66+ tests pass
- `valoric verify` → fold determinism, grammar, SHA-256
- Property tests for convergence, merge, canonical, history
