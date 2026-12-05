<!-- Copy to .github/PULL_REQUEST_TEMPLATE.md -->

## Summary & Linked Issue
- **Closes / Refs:** `#<issue-number>`
- **What changed:** `<1–2 sentences describing the user-visible or technical change>`
- **Why:** `<Concrete problem or acceptance criterion this PR satisfies>`
- **Type:** `Feature slice` | `Bugfix` | `Preparatory refactor` | `Schema migration` | `Dependency update`

## Exact Scope & Explicit Out-of-Scope
**In scope (files/modules touched):**
- `<module or file path>` — `<brief purpose>`
- `<module or file path>` — `<brief purpose>`

**Explicitly out of scope (not changed here):**
- `<deferred items, unrelated refactors, or follow-up slices>`

## Reviewer Focus Guide
> Start reading here to review this PR in <= 15 minutes:
1. `<path/to/primary-service-or-migration>` — `<core business logic / schema change>`
2. `<path/to/entry-or-route>` — `<validation, auth, and error mapping>`
3. `<path/to/tests>` — `<acceptance, permission, and edge-case coverage>`

**Tricky areas or trade-offs to scrutinize:**
- `<call out any subtle concurrency, migration lock, security, or UX decision>`

## Risk, Data & Rollback Plan
- **Blast radius:** `Low` | `Medium` | `High` — `<affected endpoints, jobs, tables, or screens>`
- **Breaking / migration notes:** `<None, OR confirm additive & backward-compatible deploy order>`
- **Feature flag (if used):** `<flag_name>` | Owner: `@<handle>` | Expiry: `YYYY-MM-DD` | Cleanup issue: `#<id>`
- **Rollback steps:** `<e.g., revert PR / toggle flag off; note whether schema changes stay safely applied>`

## Verification Evidence
Mark each as `PASS`, `FAIL`, or `N/A` with the exact command run:
- [ ] Full test suite: `<command>` — `<PASS / FAIL / N/A>`
- [ ] Typecheck / static analysis: `<command>` — `<PASS / FAIL / N/A>`
- [ ] Linter & formatter: `<command>` — `<PASS / FAIL / N/A>`
- [ ] `pr-health-check` / diff audit: `<command>` — `<PASS / FAIL / N/A>`
- [ ] Manual / device / UI verification: `<brief evidence>`

**UI screenshots / API contract diff (if applicable):**
- `<attach before/after screenshots, or state "N/A — backend only">`

## AI-Diff Hygiene Checklist
- [ ] **PR size budget:** non-generated diff is `<= 250 LOC` ideal (`<= 400 LOC` max), or split/justified above.
- [ ] **Single concern:** does not mix refactors, schema migrations, dependency upgrades, and new features.
- [ ] **Self-reviewed:** I read the entire `git diff main...HEAD` and can explain every changed line.
- [ ] **Auth & ownership:** server-side auth and user/tenant ownership filters verified on every touched query.
- [ ] **Schema & migrations:** migrations (if any) are numbered, additive, lock-safe, and reviewed line-by-line.
- [ ] **Error & secret hygiene:** typed errors only (no silent `catch`), no secrets/PII in code, diffs, or logs.
- [ ] **No AI diff smells:** verified no hallucinated APIs, duplicated helpers, broad type casts, or N+1 queries.
- [ ] **Dependencies & tests:** no unapproved dependencies added; no existing test assertions weakened or skipped.
- [ ] **Docs & ADRs:** updated `docs/` or linked `docs/decisions/NNNN-*.md` if architecture/contracts changed.

## Reviewer Notes
> Use Conventional Comments prefixes: `[BLOCKER]`, `[MAJOR]`, `[MINOR]`, `[NIT]`, `[QUESTION]`.
> Approve immediately when only `[MINOR]` or `[NIT]` items remain.

