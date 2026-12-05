<!-- Copy to docs/decisions/NNNN-short-title.md (e.g. 0001-use-postgres-job-queue.md) -->
# ADR NNNN: <Short Imperative Decision Title>

- **Status:** `Proposed` | `Accepted` | `Deprecated` | `Superseded by NNNN`
- **Date:** `YYYY-MM-DD`
- **Owner / Deciders:** `<name(s) or team>`
- **Related PR / Issue / RFC:** `#<id>`

## Context
`<2–4 sentences describing the concrete engineering problem, current constraints (team size, traffic, latency, compliance, deadlines), and why a decision is needed now. State facts and measurements — avoid speculation.>`

**Key drivers:**
- `<driver 1, e.g., single-team operational simplicity>`
- `<driver 2, e.g., strict transactional consistency with primary DB>`

## Decision
`<Clear, unambiguous statement of what we are choosing to do and where it applies. Include the key architectural boundary, invariant, or standard this enforces.>`

**Explicitly out of scope:** `<what this decision does NOT cover or change>`

## Alternatives Considered

| Option | Pros | Cons | Why Rejected |
|---|---|---|---|
| **Option A (Chosen):** `<name>` | `<key benefits>` | `<known trade-offs>` | *Selected* |
| **Option B:** `<name>` | `<key benefits>` | `<key drawbacks>` | `<concrete reason>` |
| **Option C:** `<name>` | `<key benefits>` | `<key drawbacks>` | `<concrete reason>` |

## Consequences & Reversibility
- **Positive:** `<immediate clarity, simplicity, speed, reliability, or security gains>`
- **Negative / Trade-offs:** `<accepted limitations, operational overhead, or constraints>`
- **Follow-up work:** `<migrations, tooling, docs, or cleanup tickets required>`
- **Reversibility:** `High` | `Medium` | `Low` — `<brief exit path if we later outgrow or undo this choice>`

## Review Trigger
Revisit this decision (by creating a new superseding ADR — never silently rewriting this file)
if any of the following occurs:
- `<measurable metric threshold, e.g., sustained queue depth > 10k jobs or p95 > 500 ms>`
- `<organizational or product change, e.g., second independent backend team onboarded>`
- `<scheduled check-in date if time-boxed, e.g., YYYY-MM-DD>`

## References
- **Architecture doc:** `docs/architecture.md`
- **Related ADRs:** `<none, or link to docs/decisions/NNNN-*.md>`
- **Benchmarks / prototypes / tickets:** `<links or issue IDs>`

<!-- Lifecycle rule: keep ADRs to ~1 page. Once Accepted, only update Status to Deprecated or Superseded by NNNN. -->

