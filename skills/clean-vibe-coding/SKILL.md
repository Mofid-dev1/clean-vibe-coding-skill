---
name: clean-vibe-coding
description: >-
  Cross-agent software engineering skill (Antigravity, Claude Code, OpenAI Codex,
  Cursor, GitHub Copilot, Gemini CLI, and any AGENTS.md/SKILL.md agent) for any
  stack (Flutter/Dart, TypeScript/Node, Python, Go, etc.). Use whenever planning,
  writing, modifying, refactoring, debugging, testing, reviewing, or deploying
  code to enforce spec-first vertical slices, clean architecture, database
  integrity, OWASP security, meaningful tests, and pre-deployment checks.
---

# Clean Vibe Coding

**Core Principle:** AI speed with software engineering control. Treat AI-generated code
as a fast junior draft — never trusted until reviewed, tested, and understood.

Works with any coding agent or IDE (Antigravity, Claude Code, OpenAI Codex, Cursor,
GitHub Copilot, Gemini CLI, Windsurf, OpenCode) and any programming stack.

## Five Non-Negotiable Commitments

1. Decide **what** to build (and what is out of scope) in writing before generating code.
2. Keep human ownership of architecture, boundaries, and the data model.
3. Read every changed file and diff before accepting or committing.
4. Run automated tests and review the tests themselves for real coverage.
5. Never commit a line you cannot explain.

## Essential vs. Scale-Dependent (YAGNI)

- **Essential (every shipped project):** written requirements & acceptance criteria,
  input validation, server-side authorization, parameterized queries, numbered migrations,
  automated tests, secrets hygiene, small commits, error handling, and tested backups.
- **Scale-Dependent (defer until proven need):** microservices, message brokers, caching
  layers, event sourcing, complex RBAC matrices, Kubernetes, multi-region setups.
- **YAGNI test:** *"Which concrete requirement fails without this?"* If the answer is
  "it might scale later" or "it's best practice", leave it out.

## New Project Lifecycle (10 Stages)

| # | Stage | Primary Artifact |
|---|---|---|
| 1 | Requirements & scope | `docs/requirements.md` |
| 2 | Minimal architecture | `docs/architecture.md` |
| 3 | Data model & schema | `0001_initial_schema.sql` (numbered migration) |
| 4 | Repo skeleton & agent rules | `AGENTS.md` / `CLAUDE.md` / `GEMINI.md`, `.env.example`, tooling |
| 5 | Vertical slice roadmap | Ordered slice list (one branch per slice) |
| 6 | Feature-by-feature build | Small, reviewed commits |
| 7 | Automated test suite & CI | Unit, real-DB integration/API, few E2E journeys |
| 8 | Independent code review | Fresh-context review report & targeted fixes |
| 9 | Security review | Audit findings + `docs/security-checklist.md` |
| 10 | Checklist-gated deployment | Live service, verified backups, rollback plan |

## Per-Feature 12-Step Delivery Loop

### Before Writing Code (Steps 1–5)
1. **Define the feature:** user story, observable Given/When/Then acceptance criteria
   (including permission and idempotency cases), and an explicit **out-of-scope** list.
2. **Restate & verify:** restate requirements in plain terms and flag contradictions.
3. **Enumerate edge cases (7 categories):** empty states, boundaries, duplicates/retries,
   ordering/timing, permissions, external failures, and hostile input. Ask the user on
   any product decision — do not guess.
4. **Propose the plan:** exact files to create/modify, function signatures, migration
   steps, tests to write, and explicitly what will **not** change.
5. **Get approval:** wait for user sign-off. *(Skip formal planning only for trivial,
   unambiguous edits such as a typo fix.)*

### Build & Verify (Steps 6–12)
6. **Implement one vertical slice:** work on a fresh branch/session and edit only the
   approved files.
7. **Walk through the diff:** review every changed line.
   - Before committing: inspect `git status` and `git diff`.
   - For a finished branch: inspect `git diff main...HEAD`.
8. **Run full verification:** execute the entire test suite, typechecker, and linter.
   Never weaken or edit tests to hide a production bug.
9. **Review database migrations:** read migrations line-by-line (additive, lock-safe,
   reversible steps). Never apply schema changes via ad hoc SQL.
10. **Run a security pass:** verify authentication, authorization/ownership, validation,
    and error/log hygiene (see `./references/security-and-testing.md`).
11. **Commit the focused slice:** commit before risky AI edits and after every green,
    reviewed slice.
12. **Sync documentation:** update `docs/` and project rules files only for what changed.

## Coding Guardrails

- **Search before writing:** reuse existing helpers/modules; extract a new abstraction
  only after a clear real recurrence (rule of three).
- **Respect layer boundaries** (adapted to the stack): Entry/Route/UI → Schema Validation
  → Pure Domain/Service logic (no HTTP/UI imports) → Data/Repository (queries only).
- **Strict scope:** no new dependencies, no unsolicited refactors, and no edits outside
  the approved file list. List target files before editing; stop and ask if another file
  must change.
- **Explicit errors:** use typed domain errors handled in one central handler (`400`,
  `401`, `403`, `404`, `409`, generic `500`). Never leave empty `catch` blocks, never
  expose stack traces or DB internals, and never log secrets or PII.
- **Safe Git rollback:** `git restore .` only reverts **tracked** files. Always check
  `git status` and preview untracked files with `git clean -fdn` before removing them.
- **Evidence over assumptions:** verify by running commands; report `PASS`, `FAIL`, or
  `CANNOT VERIFY` with concrete evidence.

## Stop & Reset Triggers

Immediately stop, revert to the last known-good commit, narrow scope, and restart fresh
whenever:
- The same bug fails to resolve after two attempts and the diff keeps growing.
- Files outside the agreed plan are modified.
- Unrequested dependencies, wrappers, or configs appear.
- Any part of the diff cannot be clearly explained.

## Role Separation

Avoid having one session plan, implement, and approve its own work:
- **Planner (read-only):** turns specs into a scoped plan and surfaces risks.
- **Implementer:** builds one approved slice and runs tests without expanding scope.
- **Reviewer / Security Auditor (fresh session or read-only subagent):** inspects the
  diff and acceptance criteria for bugs, security gaps, weak tests, and scope creep
  without editing files or nitpicking style.

## Reference Guides (Load on Demand)

- [architecture-and-clean-code.md](./references/architecture-and-clean-code.md):
  requirements framing, architecture decision matrix, layer/module rules, clean code
  guardrails, error model, and context engineering (`AGENTS.md` / `CLAUDE.md` / `GEMINI.md`).
- [database-engineering.md](./references/database-engineering.md):
  schema-first constraints, `ON DELETE` path audits, overflow-safe money types, indexes,
  4-step migrations, transactions, and lease-based SQL job queues.
- [security-and-testing.md](./references/security-and-testing.md):
  OWASP Top 10:2025 pitfalls, 5 request security gates, auth/session/CSRF/SQLi hardening,
  testing pyramid, test review checklist, and 20-item pre-deployment gate.
- [prompts-and-antipatterns.md](./references/prompts-and-antipatterns.md):
  17 AI-assisted coding anti-patterns, 6-part prompt anatomy, and 12 reusable prompts.
