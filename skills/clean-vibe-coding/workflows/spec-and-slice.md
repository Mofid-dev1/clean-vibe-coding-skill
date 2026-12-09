# Workflow: Spec, Plan & Vertical Slicing

Use when starting a new project/feature, breaking down a PRD, splitting work >250 LOC, or drafting an ADR/RFC. **Do not write production code in this phase.**

## Steps
1. **Frame the requirement:** Write the user story, Given/When/Then acceptance criteria (include permission and idempotency rules), and an explicit **Out of Scope** list.
2. **Restate & surface gaps:** Restate requirements concisely; flag contradictions or missing product decisions. Ask the user on product choices — never guess.
3. **Audit 7 edge-case categories:**
   - Empty / null / missing states
   - Numeric, length, date, and pagination boundaries
   - Duplicates, double-submits, and retry idempotency
   - Ordering, concurrency, and timing races
   - Auth, role, and cross-tenant ownership (BOLA)
   - External API / DB timeouts and partial failures
   - Hostile or malformed input
4. **Propose vertical slices (`<= 250` LOC each):**
   - List ordered slices (each independently testable and shippable).
   - For the next slice, name exact files to touch, function/API signatures, schema/migration impact, tests to add, and what will **not** change.
   - Split any slice estimated above ~400 LOC before coding.
5. **Wait for explicit approval** before moving to implementation.

## Mode Delta
- **Solo (`mode: solo`):** Keep the spec to a short checklist in chat or `docs/requirements.md`; use a 3–5 line decision note for major choices.
- **Team / Enterprise (`mode: team | enterprise`):** Record irreversible architectural choices (DB, auth, queue, vendor) in `docs/decisions/NNNN-short-title.md` (from `docs/decisions/0000-template.md`). Use a short RFC for cross-team API or schema changes.

## Deep References (Load ONLY If Needed)
- Architecture, module boundaries, or context rules: [architecture-and-clean-code.md](../references/architecture-and-clean-code.md)
- Schema design, constraints, or migrations: [database-engineering.md](../references/database-engineering.md)
