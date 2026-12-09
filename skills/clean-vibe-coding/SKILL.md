---
name: clean-vibe-coding
description: >-
  Token-efficient engineering auto-router for solo and team developers on any AI
  agent and stack. Classifies each task and loads only the single needed workflow
  (or 0 files for micro edits) covering specs, feature slices, bug fixes, PR
  reviews, security audits, and refactors.
---

# Clean Vibe Coding (v2.1 — Smart Auto-Router)

**Core Principle:** AI speed with software engineering control — **zero token waste**.

## 1. Strict Token-Budget Contract (Mandatory)
1. **Micro tasks (`<= 30` LOC: typo, copy, CSS, trivial config):** Load **0 extra files**. Apply the minimal clean diff, run the relevant check/test, and finish.
2. **All other tasks:** Load **at most 1 workflow file** from `./workflows/` matching the table below.
3. **Deep references (`./references/`):** Load **only** when the active workflow explicitly hits that domain. **Never bulk-read `workflows/` or `references/`.**

## 2. Automatic Task Router

Classify the user's request first, then read **only the single matching file**:

| Task Intent | Load Exactly This File |
|---|---|
| Micro edit (`<= 30` LOC, typo, copy, minor style/config) | **None** *(Fast Path — 0 extra tokens)* |
| Plan new project/feature, PRD, ADR/RFC, or split >250 LOC work | [spec-and-slice.md](./workflows/spec-and-slice.md) |
| Build an approved feature or vertical slice (`31–250` LOC) | [build-feature.md](./workflows/build-feature.md) |
| Debug error, regression, flaky test, crash, or incident | [fix-bug.md](./workflows/fix-bug.md) |
| Review a branch/PR diff or draft a Reviewer Focus Guide | [review-pr.md](./workflows/review-pr.md) |
| Security review, OWASP audit, or pre-deployment release gate | [security-audit.md](./workflows/security-audit.md) |
| Refactor, Strangler Fig legacy migration, or flag/dead-code cleanup | [refactor-legacy.md](./workflows/refactor-legacy.md) |

## 3. Auto Mode Detection (`solo` | `team` | `enterprise`)
- If `.cvcrc.json` exists in the repo root, follow its `"mode"` (`solo`, `team`, or `enterprise`).
- Otherwise infer **`team`** when `.github/PULL_REQUEST_TEMPLATE.md` or `CODEOWNERS` exists; else default to **`solo`** (lean local workflow, zero team ceremony).

## 4. Universal Non-Negotiables (Always Active)
- **Human ownership:** Keep architecture, module boundaries, and schema under explicit approval.
- **Strict layers & scope:** Entry → Validation → Pure Domain → Data (parameterized queries). Never bundle unrequested refactors or dependencies.
- **Immutable migrations & real tests:** Never edit applied migrations. Never weaken or delete tests to hide a bug.
- **Explicit errors & timeouts:** Central typed errors, zero empty `catch` blocks, explicit timeouts on all outbound I/O, PII-free logs.
- **Stop & Reset:** If the same bug fails twice or diff expands past scope, stop, revert (`git status` + `git restore`), narrow scope, and restart fresh.
- **Evidence over claims:** Verify via real commands; report `PASS`, `FAIL`, or `CANNOT VERIFY` with `file:line` or terminal output.

## 5. Automated Scripts & Deep References (Lazy-Load Only)

Run executable checks directly without reading them unless debugging:
- PR Gate: [pr-health-check.ps1](./scripts/pr-health-check.ps1) · [pr-health-check.sh](./scripts/pr-health-check.sh)
- Skill Validator: [validate-skill.ps1](./scripts/validate-skill.ps1) · [validate-skill.sh](./scripts/validate-skill.sh)

Open a reference **only** when the active workflow hits that exact topic:
- [architecture-and-clean-code.md](./references/architecture-and-clean-code.md) — module boundaries, error model, `AGENTS.md`
- [code-review-and-maintainability.md](./references/code-review-and-maintainability.md) — PR budgets, Conventional Comments, AI diff smells, Strangler Fig
- [database-engineering.md](./references/database-engineering.md) — constraints, `ON DELETE`, `bigint` money, 4-step migrations, job queues
- [security-and-testing.md](./references/security-and-testing.md) — OWASP Top 10:2025, Enterprise compliance, test pyramid, 20-item gate
- [operations-and-reliability.md](./references/operations-and-reliability.md) — 3-tier matrix, OTel logs, `/healthz`/`/readyz`, SLOs, postmortems
- [stack-playbooks.md](./references/stack-playbooks.md) — TypeScript/Node, Flutter/Dart, Python/FastAPI, Go idioms
- [prompts-and-antipatterns.md](./references/prompts-and-antipatterns.md) — 20 AI anti-patterns & 16 reusable prompts
