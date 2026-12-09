# Workflow: Build a Scoped Feature Slice

Use when implementing an approved feature or vertical slice (`31–250` LOC). Keep changes atomic — never mix unrelated refactors or formatting sweeps.

## Steps
1. **Confirm scope & boundaries:** Re-read approved files, acceptance criteria, and the **Out of Scope** list. If an unapproved file or new dependency is needed, stop and ask first.
2. **Search before writing:** Reuse existing helpers, types, and queries. Abstract only after a real third recurrence (Rule of Three).
3. **Implement with strict layer separation:**
   - `Entry / Route / UI` → parse input & enforce auth/ownership
   - `Validation` → strict schema validation at boundaries
   - `Domain / Service` → pure business logic (zero HTTP/UI imports)
   - `Data / Repository` → parameterized queries, transactions, explicit timeouts
4. **Zero AI Slop & Resource Hygiene:**
   - Typed errors (`400/401/403/404/409`, generic `500`), zero empty `catch` blocks, PII-free logs, explicit outbound timeouts, and additive-only migrations.
   - **Never silence tools:** no `@ts-ignore`, `@ts-nocheck`, `eslint-disable`, `as any`, `// ignore:`, `# type: ignore`, `# noqa`, or orphan `TODO:` without an issue ID.
   - **Keep code sharp & leak-free:** functions concise (~30–40 lines), nesting `<= 3` levels, no trivial narrating comments, no hallucinated/deprecated APIs, bound all list queries with pagination/`LIMIT`, and dispose/close streams, controllers, and handles.
5. **Write meaningful tests:** Cover happy path, boundary/empty cases, permission/ownership denial, and failure paths against real behavior/DB (avoid mock-only tests). Never weaken existing tests.
6. **Self-review & run automated gates:**
   - Inspect `git status` and `git diff` line by line (explain every changed line).
   - Run [pr-health-check.ps1](../scripts/pr-health-check.ps1) or [pr-health-check.sh](../scripts/pr-health-check.sh).
   - Run full test suite, typecheck, and linter; report exact results.

## Mode Delta
- **Solo (`mode: solo`):** Commit cleanly once tests and `pr-health-check` pass; sync `docs/` only if behavior changed.
- **Team / Enterprise (`mode: team | enterprise`):** Keep PR `<= 250` LOC, fill `.github/PULL_REQUEST_TEMPLATE.md` with a **Reviewer Focus Guide** (top 2–3 risky files + rollback steps), and ensure CI checks pass before requesting review.

## Deep References (Load ONLY If Needed)
- Stack-specific idioms (TS/Node, Flutter, Python, Go): [stack-playbooks.md](../references/stack-playbooks.md)
- SQL, constraints, transactions, or migrations: [database-engineering.md](../references/database-engineering.md)
- Auth, OWASP gates, or test strategy: [security-and-testing.md](../references/security-and-testing.md)
