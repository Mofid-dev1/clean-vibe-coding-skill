# Workflow: Fresh-Context PR & Diff Review

Use when reviewing a branch/PR diff, auditing AI-generated code, or drafting a Reviewer Focus Guide. **Role constraint: read-only — do not edit files during review.**

## Steps
1. **Run automated health check first:** Execute [pr-health-check.ps1](../scripts/pr-health-check.ps1) or [pr-health-check.sh](../scripts/pr-health-check.sh) against the base ref (or working tree) to catch size-budget violations, altered migrations, secrets, and risky patterns.
2. **Inspect `git diff` in strict priority order:**
   1. **Behavior & Acceptance Criteria:** edge cases, duplicates, boundaries, and failure paths.
   2. **Security & Authorization:** auth checks, server-side owner/tenant checks (BOLA), schema validation, PII-free logs, safe errors.
   3. **Data Integrity & Migrations:** constraints, atomic transactions, lock safety, backward compatibility.
   4. **Tests & Verification:** real behavior tested (not mock-only tautologies); no weakened or deleted assertions.
   5. **Architecture & Clarity:** layer boundaries, cohesion, naming, and maintainability (skip nits enforced by linters).
3. **Scan for AI code-quality smells:** linter/type suppressions (`@ts-ignore`, `eslint-disable`, `// ignore:`, `# type: ignore`, `# noqa`), `as any`, silent `catch {}`, orphan `TODO:`, trivial narrating comments, deep nesting (`>= 4` levels), unbounded list queries, undisposed streams/controllers, N+1 queries, missing timeouts, or unrequested scope/deps.
4. **Report using Conventional Comments** with exact `file:line` references:
   - `[BLOCKER]` — security, data loss, broken contract, or missing critical test (must fix).
   - `[MAJOR]` — significant bug, race, or maintainability defect (should fix).
   - `[MINOR]` / `[NIT]` — small clarity improvements (non-blocking; approve if only these remain).
   - `[QUESTION]` — clarify intent or product trade-off.
5. **Summarize top 2–3 highest-risk files** to inspect first and state verdict (`APPROVE` / `REQUEST CHANGES`).

## Mode Delta
- **Solo (`mode: solo`):** Treat this as an adversarial self-review in a fresh context before committing or merging.
- **Team / Enterprise (`mode: team | enterprise`):** Output a ready-to-paste PR description using `.github/PULL_REQUEST_TEMPLATE.md` when asked to prepare a PR.

## Deep Reference (Load ONLY If Needed)
- Full AI diff-smell checklist, stacked PRs, and review SLAs: [code-review-and-maintainability.md](../references/code-review-and-maintainability.md)
