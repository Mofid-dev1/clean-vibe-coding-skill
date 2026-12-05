# Anti-Patterns & Reusable Prompt Toolkit

## 1. Twenty AI-Assisted Coding Anti-Patterns

| # | Anti-Pattern | Root Cause | Impact | Concrete Prevention |
|---|---|---|---|---|
| 1 | Whole app in one prompt | Feels faster upfront | Unreviewable diffs, hidden decisions, compounding bugs | Slice into small end-to-end increments; one reviewable change per prompt |
| 2 | Accepting diffs unread | Output looks polished | Silent bugs, security holes, unmaintainable code | Read `git diff` line-by-line; never commit lines you cannot explain |
| 3 | Unrelated file edits | Agents tidy outside scope | Noisy diffs, regressions, merge conflicts | Name exact allowed files upfront; forbid refactoring outside scope |
| 4 | Patching symptoms | Pasting errors repeatedly | Fragile layers of workarounds hiding root defects | Stop after 1–2 failed fixes; reproduce with a failing test; fix root cause |
| 5 | Duplicated business logic | Copying beats searching | Divergent rules across endpoints/UI | Keep rules in pure domain services; search existing code before writing |
| 6 | Ad hoc schema changes | Shortcut to green tests | Environment drift, broken production deploys | Schema changes only through numbered, reviewed, immutable migrations |
| 7 | Dependency sprawl | Reaching for packages by habit | Larger supply-chain attack surface, bloat | Require approval + justification before adding any package; reuse stdlib |
| 8 | Skipping automated tests | Manual clicking feels enough | Every future change risks silent regressions | Turn acceptance criteria into tests; include tests in definition of done |
| 9 | Hardcoded secrets | Fastest way to test locally | Credential leaks in Git history and logs | `.env` gitignored from commit 1, `.env.example`, startup validation, rotation |
| 10 | Coding without a data model | Inventing tables on the fly | Missing constraints, duplicated facts | Design and review schema + constraints before writing feature code |
| 11 | Shared mutable global state | Quickest cross-function sharing | Cross-user data leaks on servers; tangled UI | Pass inputs explicitly; keep request state scoped to the request |
| 12 | Ignored error handling | Only happy path prompted | Silent failures or leaked stack traces | One typed domain error model, one central handler, zero empty `catch` |
| 13 | Inconsistent naming | Each session invents style | Fragmented codebase, harder search | Document conventions in rules file; enforce with linters & formatters |
| 14 | Prompting without commits | Momentum without checkpoints | No safe rollback when AI goes off-track | Commit before risky edits and after each reviewed slice; check untracked files |
| 15 | Launching without security checks | Urgency to ship | Exposed user data, broken auth/authz | Run OWASP audit + release gate checklist before every release |
| 16 | Single-session self-review | Convenience of one chat | Reviewer inherits author's blind spots | Separate Planner, Implementer, and fresh-context Reviewer roles |
| 17 | Monolithic files & components | Appending to existing files | Context bloat, tightly coupled changes | Treat large files as review flags; split by responsibility early |
| 18 | Oversized mixed PRs (`>400` LOC) | Mixing refactor + feature + schema | Rubber-stamped reviews, hidden defects, slow merges | Cap PRs at `<=250` LOC; stack separate migration, refactor, and feature PRs |
| 19 | Missing timeouts & idempotency | Happy-path local testing | Hung workers, cascading outages, duplicate charges | Set explicit timeouts on all outbound I/O; enforce `Idempotency-Key` on mutations |
| 20 | Permanent unowned feature flags | Shipping fast without cleanup | Combinatorial dead branches, untestable state | Assign every flag an owner + expiry date; delete flag + dead branch post-rollout |

---

## 2. Six-Part Structured Prompt Anatomy

Every high-signal engineering prompt should clearly define:
1. **Role:** perspective to adopt (product analyst, staff architect, database engineer, security reviewer).
2. **Context:** exact docs, rules files, ADRs, and reference modules to read first.
3. **Task:** one focused objective.
4. **Constraints:** allowed files, PR size budget, forbidden changes, dependency and layering rules.
5. **Output format:** concrete structure expected (numbered plan, Conventional Comments, severity table).
6. **Stop condition:** explicit pause point (*"Do not write code yet; ask me before assuming."*).

---

## 3. Sixteen Reusable Workflow Prompts

Replace `<placeholders>` and adapt paths/tools to your project's stack.

### 1. Requirements Discovery
```text
Act as a product analyst. Do not write any code.
Product/feature idea: <one paragraph>.
Target users: <specific persona>.
Explicitly out of scope: <list>.

1. Ask up to 10 prioritized questions (users, data, business rules, edge cases)
   needed before building.
2. After my answers, draft a concise one-page spec with sections:
   Goal, Users, Functional Requirements, Non-Functional Requirements
   (include measurable numbers or mark as "TBD — benchmark before launch"),
   Out of Scope, and Open Questions.
3. Explicitly label every assumption you made.
```

### 2. Minimal Architecture Design
```text
Act as a senior software architect. Do not write code.
Read docs/requirements.md first.
Constraints: <tier: Startup/Growth/Enterprise, team size, expected scale, stack, hosting>.

Propose the simplest architecture that satisfies the requirements:
1. Components and what each owns — and must NOT own.
2. Feature-based repository layout (including any shared package if client and
   server share pure domain logic).
3. Request/data flow from client to storage and back (including timeouts & idempotency).
4. What you intentionally excluded (and why).
5. Three key decisions I should confirm, with your recommendation for each.

Rules: no microservices, no speculative infrastructure, no abstractions without
a stated requirement. Document any justified cross-module read-only joins.
Ask before assuming.
```

### 3. Database Schema & Migration Design
```text
Act as a senior database engineer targeting <PostgreSQL / target DB>.
Read docs/requirements.md. Do not write application code.
Target feature/domain: <name>.
Primary queries to support: <list>.

Output a numbered migration with:
- Primary keys, foreign keys with explicit ON DELETE behavior, NOT NULL, UNIQUE,
  and CHECK constraints.
- Indexes matching the listed queries (including queried FK referencing columns).
- Integer minor units (bigint-safe) for money; timezone-aware timestamps.
- If any table backs async jobs, include claim/lease and retry metadata columns
  (status, locked_at, attempts, max_attempts, next_retry_at, last_error).

After the SQL:
1. Audit every ON DELETE chain for CASCADE vs. RESTRICT conflicts.
2. List every assumption, every invariant enforced by the DB, and every rule
   enforced only in application code. Ask about any ambiguity.
```

### 4. Scoped Vertical-Slice Implementation
```text
Implement ONLY this approved slice: <slice description>.
Read AGENTS.md (or CLAUDE.md/GEMINI.md), docs/architecture.md, and reference
module <reference-path> first.

Scope & rules:
- You may modify ONLY: <exact file list>. List files before editing.
- Keep total diff within the review budget (target <=250 LOC). If larger or if
  another file must change, stop and propose splitting first.
- Follow existing layer boundaries (entry -> validation -> domain/service -> repository).
- Search for existing helpers before creating new ones.
- No new dependencies, no unsolicited refactoring, no untyped escape hatches.
- Implement or verify tests against these acceptance criteria (do not weaken
  existing tests to hide bugs): <acceptance criteria>.

Run the full test suite, typechecker, linter, and pr-health-check, and show the exact output.
End with a file-by-file summary and any open uncertainties.
```

### 5. Behavior-Preserving Refactoring
```text
Refactor <target file/module> without altering observable behavior.
Goal: <e.g., split responsibilities / consolidate duplicated rule>.

1. Confirm existing behavior is covered by automated tests. If coverage is missing,
   write characterization tests that pass on the current code and show them first.
2. Propose a step-by-step split keeping the public interface unchanged.
3. After approval, apply one commit-sized step at a time (<=250 LOC each), running
   the full test suite after each step.

Do not add features, rename symbols outside scope, or introduce speculative abstractions.
```

### 6. Fresh-Eyes Code Review (Run in a New Session or Read-Only Subagent)
```text
Act as an independent staff code reviewer who did not author this change. Do not edit files.
Input: <git diff for uncommitted work OR git diff main...HEAD for a committed branch>
and the acceptance criteria in <spec path>.

Use Conventional Comments prefixes: [BLOCKER], [MAJOR], [MINOR], [NIT], [QUESTION].
Report ONLY:
1. Functional bugs and unmet acceptance criteria.
2. Security & reliability defects (auth/ownership, input validation, SQLi/XSS/CSRF,
   missing timeouts/idempotency, leaked secrets/internals).
3. AI diff smells (hallucinated APIs, duplicated helpers, empty catch, broad casts, N+1).
4. Missing, weak, or weakened tests (especially permission, boundary, and failure cases).
5. Out-of-scope edits, oversized diff, or unrequested dependencies.

Ignore formatting already enforced by linters. For each finding give: severity tag,
file:line, impact, and a concise fix. Explicitly state any category with zero findings.
```

### 7. Root-Cause Debugging
```text
Do not modify code yet.
Expected vs. actual behavior: <description>.
Evidence: <error message, stack trace, request_id/logs, reproduction steps>.
Environment: <runtime versions, branch>.

1. Identify the most likely root cause, citing exact files and line numbers.
2. Separate verified facts from hypotheses, and explain how to confirm each guess.
3. Write a failing test that reproduces the defect.
4. Propose the smallest fix addressing the root cause (not a defensive band-aid).
Ask for missing evidence instead of speculating.
```

### 8. OWASP Security Audit (Run in a Fresh Read-Only Session)
```text
Act as an application security reviewer. Do not edit files.
Audit <target paths> against OWASP Top 10:2025, OWASP API Security Top 10 (2023),
and target compliance tier (<Startup / Growth / Enterprise>).

Inspect:
- Every route/handler: default authentication and query-level ownership checks
  (401 unauthenticated vs. 403 forbidden vs. 404 not found/not yours).
- Every input boundary: schema syntax + semantic validation (real dates, numeric
  bounds, unknown-key stripping).
- Queries: parameterized SQL and exact-match allowlists for dynamic identifiers.
- Client output: XSS sinks, unsafe URLs, CSRF layers, bodyless POST/DELETE handling.
- Auth & sessions: Argon2id, account + IP rate limits, hardened cookie flags & timeouts.
- Secrets, PII/data classification, audit logs, dependencies, lockfiles, and error payloads.

For each finding report: file:line, severity, one-sentence exploit scenario, and
minimal fix. Distinguish confirmed issues from unverified items, and list what was
not inspected.
```

### 9. Acceptance-Driven Test Authoring
```text
Write automated tests for <feature> using ONLY the acceptance criteria below.
Do not inspect the production implementation first, and do not modify production code.

Use <test framework> and helpers in <test-helpers path>.
Cover: happy path, boundary conditions, duplicate/idempotent calls, another user's
resource (expect 404), unauthenticated access (expect 401), invalid input (expect 400),
and external dependency timeout/failure.

Rules:
- Assert specific status codes, response shapes, and persisted state (use the real
  test database where cheap; no mock-only assertions).
- Name every test as a clear behavior sentence.
- Run the suite and show exact output. If a test fails, explain whether the test
  or production code is wrong — never edit a test solely to make it pass.

Acceptance criteria:
<paste criteria>
```

### 10. Evidence-Based Performance Optimization
```text
Do not optimize code yet.
Symptom & baseline measurements: <what is slow, how measured, p50/p95/p99 numbers>.

1. Identify likely bottlenecks from code and query plans (EXPLAIN ANALYZE for SQL)
   and state what measurement confirms each hypothesis.
2. Check for N+1 queries, missing indexes on filtered/joined columns, unbounded
   result sets, missing pagination, and repeated work inside loops.
3. Propose optimizations ordered from least to most invasive, stating expected gain,
   risk, and verification metric for each.
4. After I approve ONE change, implement only that change and re-measure.

Do not add caching layers or new infrastructure unless measurements prove they are needed.
```

### 11. Targeted Documentation Sync
```text
Update repository documentation to match the verified code changes.
Input: <git diff for uncommitted work OR git diff main...HEAD for a committed branch>.

Update ONLY affected documents:
1. docs/requirements.md (feature status)
2. docs/architecture.md (only if structure, boundaries, or data flow changed)
3. docs/decisions/ (ADR if a meaningful architectural trade-off was made)
4. AGENTS.md / CLAUDE.md / GEMINI.md (only if a new rule or command is needed)
5. README.md (only if setup, env vars, or usage steps changed)

Do not rewrite unchanged sections or document behavior you cannot verify in code.
List every modified document and why it changed.
```

### 12. Pre-Deployment Release Gate
```text
Act as a release gatekeeper before deploying <version/branch> to production.
Do not edit files.

Audit the repository against docs/security-checklist.md (Essential 20 items +
Enterprise extensions if applicable) and operational readiness:
- Migrations reviewed, reversible/expand-contract, and backup verified
- All env vars documented & validated; debug off; generic error payloads
- Structured logs with request_id and zero secrets/PII; /healthz & /readyz verified
- Account + IP auth rate limits; explicit outbound timeouts; committed lockfile
- CI tests, typecheck, lint, SCA/secret scan passing; written rollback plan ready

For every item respond PASS, FAIL, or CANNOT VERIFY with concrete evidence
(file:line or command output). Do not assume. Block release on any FAIL and list
required fixes in priority order.
```

### 13. Lightweight RFC / ADR Drafting
```text
Act as a principal engineer. Do not write production code.
Decision topic: <e.g., choosing SQL job queue vs. Redis queue for notifications>.
Context & constraints: <tier, team size, current stack, traffic>.

Draft a concise 1-page ADR following docs/decisions/0000-template.md:
1. Problem context and explicit constraints.
2. Clear decision statement.
3. At least 2 concrete alternatives considered, with honest trade-offs.
4. Consequences (operational cost, complexity, reversibility).
5. Concrete trigger that would cause us to revisit this decision later.
```

### 14. PR Self-Review & Reviewer Focus Guide
```text
Read my current diff (`git diff main...HEAD` or `git diff`) and draft a PR description
using .github/PULL_REQUEST_TEMPLATE.md. Do not edit code.

Include:
1. Two-sentence summary and explicit out-of-scope items.
2. Reviewer Focus Guide: list the 2–3 highest-risk files/functions the human reviewer
   should read first and why.
3. Risk & exact rollback steps.
4. Any AI diff smells, size-budget warnings (>250 LOC), or missing test cases you spot.
```

### 15. Incident Triage & Blameless Postmortem
```text
Act as an incident commander / SRE.
Incident summary: <what broke, user impact, duration, detection method>.
Evidence: <logs, metrics, recent deploys/migrations>.

Produce a concise blameless postmortem:
1. Timeline (detection, mitigation, resolution).
2. Root cause vs. contributing factors (focus on systems/process, never individual blame).
3. What worked well and what slowed recovery.
4. Concrete preventative actions (with owner & verification test) — including the exact
   regression test and alert/guardrail that prevents recurrence.
```

### 16. Legacy Strangler-Fig Migration Plan
```text
Act as a staff engineer planning a safe incremental replacement of legacy module <path>.
Do not edit code yet.

Design a Strangler-Fig migration plan:
1. Define the clean seam/interface between callers and legacy code.
2. Identify characterization tests needed before touching behavior.
3. Break the migration into small, reversible vertical slices (<=250 LOC per PR),
   each leaving production working and deployable.
4. Specify feature-flag/routing cutover, parity verification, rollback trigger, and
   the exact cleanup PR date to delete legacy code and remove the flag.
```
