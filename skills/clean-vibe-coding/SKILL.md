---
name: clean-vibe-coding
description: >-
  Enterprise and startup software engineering skill for any AI coding agent
  (Antigravity, Claude Code, OpenAI Codex, Cursor, GitHub Copilot, Gemini CLI,
  OpenCode, Windsurf) and any stack (TypeScript/Node, Flutter/Dart, Python, Go).
  Enforces spec-first vertical slices, small reviewable PRs (<=250 LOC), clean
  architecture, database integrity, OWASP security, observability, meaningful
  tests, automated PR health checks, and tiered Startup/Growth/Enterprise gates.
---

# Clean Vibe Coding (v2.0 — Startup & Enterprise Edition)

**Core Principle:** AI speed with software engineering control. Treat AI-generated code
as a fast junior draft — never merged until reviewed, tested, verified, and understood.

## Five Non-Negotiable Commitments

1. Decide **what** to build — and what is **out of scope** — in writing before coding.
2. Keep human ownership of architecture, module boundaries, and the data model.
3. Read every changed line (`git diff`) and keep PRs small enough to review thoroughly.
4. Run automated tests and verify the tests themselves catch real failures.
5. Never commit code you cannot explain or operate in production.

## Tiered Adoption Profiles (Zero Bloat for Startups, Full Rigor for Enterprise)

Match governance to project stage — never over-engineer early, never under-protect real data:

| Profile | Target | Mandatory Controls |
|---|---|---|
| **Tier 1: Startup / Solo** | 1–3 engineers (MVP) | Spec + out-of-scope, modular monolith, schema constraints & migrations, 5 OWASP request gates, PRs `<=250` LOC, real-DB tests, `pr-health-check`, structured JSON logs + `/healthz` + outbound timeouts, tested backups |
| **Tier 2: Growth Team** | 4–25 engineers | All Tier 1 + PR template & Reviewer Focus Guide, Conventional Comments, `CODEOWNERS`, ADRs (`docs/decisions/`), centralized logs (`request_id`/`trace_id`) + RED metrics, `/readyz` checks, `Idempotency-Key` & `SIGTERM` shutdown, CI PR gate |
| **Tier 3: Enterprise / Regulated** | 26+ engineers or SOC 2 / ISO / HIPAA / PCI | All Tier 2 + data classification & PII redaction, immutable audit trails, SBOM + SCA + SAST + pinned CI action SHAs, full OpenTelemetry + SLO burn-rate alerts, canary/rollback runbooks, blameless postmortems |

**YAGNI Test:** *"Which concrete requirement fails without this?"* If the answer is
"it might scale later" or "best practice", defer it until measured need proves it.

## New Project Lifecycle (10 Stages)

| # | Stage | Primary Artifact |
|---|---|---|
| 1 | Requirements & scope | `docs/requirements.md` |
| 2 | Minimal architecture | `docs/architecture.md` + initial ADRs in `docs/decisions/` |
| 3 | Data model & schema | `0001_initial_schema.sql` (numbered migration) |
| 4 | Repo skeleton, rules & CI | `AGENTS.md` / `CLAUDE.md`, `.env.example`, `.github/workflows/` |
| 5 | Vertical slice roadmap | Ordered slice plan (one focused branch/PR per slice) |
| 6 | Feature-by-feature build | Small reviewed commits (`<=250` LOC target) |
| 7 | Automated test suite & CI | Unit, real-DB integration/API, contract, few E2E journeys |
| 8 | Independent code review | Fresh-context review using Conventional Comments |
| 9 | Security & ops readiness | OWASP audit + `docs/security-checklist.md` + health/logging |
| 10 | Checklist-gated release | Backed-up migration, progressive deploy, verified rollback |

## Per-Feature 12-Step Delivery Loop

### Before Writing Code (Steps 1–5)
1. **Define the feature:** user story, Given/When/Then acceptance criteria (including
   permission and idempotency cases), and an explicit **out-of-scope** list.
2. **Restate & verify:** restate requirements cleanly and surface contradictions.
3. **Enumerate edge cases (7 categories):** empty states, boundaries, duplicates/retries,
   ordering/timing, permissions, external failures, and hostile input. Ask on product
   decisions — never guess.
4. **Propose the plan:** exact files to touch, function signatures, migration plan,
   tests to write, and explicitly what will **not** change. Split any plan exceeding ~400 LOC.
5. **Get approval:** wait for user sign-off. *(Skip formal planning only for trivial,
   unambiguous edits such as typos.)*

### Build, Verify & Ship (Steps 6–12)
6. **Implement one vertical slice:** fresh branch/task, touching only approved files.
7. **Self-review & run PR health check:** inspect `git status` + `git diff` (or
   `git diff main...HEAD` for committed branches) and run
   [pr-health-check.ps1](./scripts/pr-health-check.ps1) /
   [pr-health-check.sh](./scripts/pr-health-check.sh).
8. **Run full verification:** full test suite, typecheck, and linter. Never edit or
   weaken tests to hide a production bug.
9. **Review migrations:** read line-by-line (additive, lock-safe, reversible steps).
   Never modify applied migrations or run ad hoc DDL.
10. **Run security & resilience pass:** auth/ownership, schema validation, explicit
    timeouts, structured PII-free logs, and no leaked internals.
11. **Commit & prepare reviewable PR:** one logical change per commit/PR with a clear
    Reviewer Focus Guide (never mix features, refactors, and migrations).
12. **Sync documentation:** update `docs/`, ADRs, and rules files only for what changed.

## Non-Negotiable Guardrails

- **Search before writing:** reuse existing helpers; abstract only after a real third recurrence.
- **Strict layer separation:** Entry/Route/UI → Schema Validation → Pure Domain/Service
  (no HTTP/UI imports) → Data/Repository (parameterized queries only).
- **Strict scope:** no unrequested refactors, no new dependencies without justification,
  no edits outside approved files. Stop and ask if another file must change.
- **Explicit errors & resilience:** central typed errors (`400`, `401`, `403`, `404`,
  `409`, generic `500`), zero empty `catch` blocks, explicit timeouts on all outbound I/O.
- **Safe Git rollback:** `git restore .` reverts **tracked** files only; always check
  `git status` and preview untracked files via `git clean -fdn` before removing.
- **Evidence over claims:** verify by running commands; report `PASS`, `FAIL`, or
  `CANNOT VERIFY` with exact file:line or command output.

## Stop & Reset Triggers

Stop immediately, revert to the last green commit, narrow scope, and restart fresh when:
- The same bug fails to fix twice and the diff keeps expanding.
- Files outside the agreed plan are modified or PR size blows past the review budget.
- Unrequested dependencies, wrappers, or abstractions appear.
- Any line in the diff cannot be explained clearly.

## Role Separation

Never let a single session plan, write, and approve its own work:
- **Planner (read-only):** turns specs into a scoped plan and surfaces edge cases/risks.
- **Implementer:** builds one approved slice and runs tests without expanding scope.
- **Reviewer / Security Auditor (fresh session or read-only subagent):** inspects diff
  and criteria using `[BLOCKER] / [MAJOR] / [MINOR] / [NIT]` without editing files.

## Reference Guides & Scripts (Load on Demand)

- [architecture-and-clean-code.md](./references/architecture-and-clean-code.md):
  requirements framing, architecture decision matrix, module boundaries, clean code,
  error model, and context engineering (`AGENTS.md` / `CLAUDE.md`).
- [code-review-and-maintainability.md](./references/code-review-and-maintainability.md):
  PR size budgets (`<=250` LOC), Conventional Comments, AI diff-smell checklist,
  tech-debt governance, Strangler Fig, feature-flag lifecycles, and ADRs.
- [database-engineering.md](./references/database-engineering.md):
  schema-first constraints, `ON DELETE` path audits, overflow-safe `bigint` money,
  indexes, 4-step migrations, atomic transactions, and lease-based SQL job queues.
- [security-and-testing.md](./references/security-and-testing.md):
  OWASP Top 10:2025, 5 security gates, Enterprise compliance (PII/SBOM/SAST/audit logs),
  test pyramid, mutation checks, and 20-item pre-deployment gate.
- [operations-and-reliability.md](./references/operations-and-reliability.md):
  3-tier adoption matrix, OpenTelemetry/structured logging, `/healthz` & `/readyz`,
  graceful shutdown, timeouts/retries/idempotency, SLOs, and blameless postmortems.
- [stack-playbooks.md](./references/stack-playbooks.md):
  concrete idioms for TypeScript/Node/React, Flutter/Dart, Python/FastAPI, and Go.
- [prompts-and-antipatterns.md](./references/prompts-and-antipatterns.md):
  20 AI-assisted coding anti-patterns, 6-part prompt anatomy, and 16 reusable prompts.
- Executable checks: [pr-health-check.ps1](./scripts/pr-health-check.ps1) ·
  [pr-health-check.sh](./scripts/pr-health-check.sh) ·
  [validate-skill.ps1](./scripts/validate-skill.ps1) ·
  [validate-skill.sh](./scripts/validate-skill.sh)
