# Architecture, Requirements, Clean Code & Context Engineering

## 1. Requirements & Scope Discipline

Before prompting for implementation, turn any rough idea into four explicit answers:
1. **Target user:** a concrete persona, not "everyone".
2. **Core problem:** the specific pain point being solved.
3. **Minimal viable scope:** the smallest end-to-end solution that delivers value.
4. **Explicit out-of-scope list:** capabilities intentionally excluded for now (your primary
   defense against unrequested AI feature creep).

### Functional vs. Non-Functional Requirements
- **Functional requirements** define *what* the system does.
- **Non-functional requirements (NFRs)** define *how well* it works: security, data
  correctness, reliability, performance, and privacy.
- **Measurable targets:** every performance or reliability NFR must state a concrete
  number (e.g., p95 latency under 500 ms for 1,000 records), or be explicitly marked
  `TBD — benchmark before launch` so targets are set from measurements rather than
  guessed by the AI.

### User Stories, Acceptance Criteria & Edge Cases
- Write acceptance criteria as observable `Given / When / Then` statements — they translate
  directly into automated tests.
- Always include at least one **permission/ownership** criterion (e.g., another user's
  resource returns `404` and mutates nothing) and one **idempotency** criterion (repeating
  a state transition succeeds safely without side effects).
- Enumerate edge cases across **7 categories** before designing code:
  1. **Empty states:** zero records, empty collections, first-time user.
  2. **Boundaries:** today's date, month-end, leap day, max string lengths, zero/max numbers.
  3. **Duplicates & retries:** double clicks, retried HTTP requests, re-run background jobs.
  4. **Ordering & timing:** concurrent updates, delayed job running after state changed.
  5. **Permissions:** another user's ID, expired session, revoked role, deleted account.
  6. **Failures:** third-party API outage, timeout, partial database failure.
  7. **Hostile input:** negative numbers, integer overflow, malformed dates, Unicode, HTML/scripts.

### Vertical Slicing & Ready-to-Prompt Checklist
Slice features thinly from end to end (UI/entry → logic → storage → tests) so every slice
leaves the application working. Build authentication, data models, and access rules before
dependent features.

**Ready-to-prompt checklist:**
- [ ] One-paragraph goal, target user, and explicit out-of-scope list are written down.
- [ ] Functional and non-functional requirements are listed (with numbers or `TBD` tags).
- [ ] First-slice stories have Given/When/Then criteria, including permission and idempotency cases.
- [ ] Edge cases across the 7 categories are listed for the current slice.
- [ ] Roadmap is sliced so each step produces a small, reviewable commit.

---

## 2. Architecture & Module Boundaries

Architecture consists of decisions that are expensive to reverse. Make them upfront and
record them in `docs/architecture.md`.

### Architecture Decision Matrix

| Context | Recommended Shape | Defer Until Needed |
|---|---|---|
| Prototype, solo dev, no real users | Single app, SQLite or single Postgres, minimal layout | Heavy layering, complex modules, exhaustive tests |
| Production app with real users/data (1–5 devs) | **Modular monolith**, single primary DB, numbered migrations, tests, DB-backed worker if needed | Microservices, separate databases, distributed caches |
| Multi-team org with a measured scaling/deploy hotspot | Extract **only** the proven hotspot module into a service | Full-system rewrites |

### System Responsibility Boundaries

| Layer | Owns | Must Never Own |
|---|---|---|
| Client / UI | Rendering, input collection, immediate UX feedback | Security decisions, authoritative pricing, permissions, sole copy of business rules |
| Backend / API | Authentication, authorization, input validation, business rules, orchestration | UI rendering, mutable per-user state held in process memory across requests |
| Database | Durable storage, relational integrity (keys, constraints, transactions) | Hidden business workflows buried inside complex triggers |
| Background workers | Asynchronous, retryable, or scheduled tasks (emails, exports, webhooks) | Synchronous operations the user blocks waiting on |

### Backend Layering & Feature-Based Layout
Within the backend, separate each request into four distinct layers:
1. **Route / Entry:** maps endpoint/command to handler; contains zero business logic.
2. **Validation:** parses external input against a strict schema and rejects bad data early.
3. **Service / Domain:** pure business rules and orchestration; imports no HTTP or UI primitives.
4. **Repository / Data:** the only layer issuing queries; accepts plain values and returns domain objects.

Organize files **by feature/module**, not by technical file type:
```text
project/
├── AGENTS.md / GEMINI.md         # Standing agent instructions (<200 lines)
├── docs/
│   ├── requirements.md
│   ├── architecture.md
│   ├── security-checklist.md
│   └── decisions/                # Short 2–5 line ADRs
├── packages/shared/              # Optional: only when client & server truly share pure domain rules
├── client/                       # Feature folders: features/<name>/, components/, lib/
├── server/
│   └── src/
│       ├── modules/<feature>/    # routes, schema, service, rules, repo, tests
│       ├── lib/                  # Generic shared helpers (money, dates, errors)
│       ├── db/migrations/        # Numbered, immutable migrations
│       ├── config/               # Startup-validated environment config
│       ├── app.*                 # App wiring (testable without listening)
│       └── server.*              # Process startup
└── .env.example                  # Variable names only, never secrets
```

### Clarified Module Boundary Rules
- **No cross-module writes:** a module may call another module's **service** API, never write
  directly into another module's tables or reach into its private repository.
- **Documented cross-module reads:** read-only SQL joins across modules (for reporting or
  atomic queries) are permitted when explicitly documented in `docs/architecture.md`.
- **Shared client/server rules:** never import server code directly from a client app. If
  both sides need the same pure rule (e.g., status or overdue logic), place it in an
  explicit shared package (`packages/shared/`) and keep a single canonical location per rule.

### Client / UI Hygiene
Build screens in order: component hierarchy (one job each) → static layout → minimal state
→ single state owner → upward data callbacks.
- Always handle **loading**, **error**, and **empty** states explicitly.
- Reset `loading = true` when triggering manual reloads.
- Cancel or ignore stale async requests on unmount/re-fetch (`AbortController`, Flutter
  `mounted` check / `CancelToken`, etc.).
- Avoid untyped escape hatches (`any`, untyped `dynamic`).

### Six Overengineering Red Flags
Reject these unless a concrete requirement fails without them:
1. Microservices, message brokers, event sourcing, or CQRS for a small single-team product.
2. Generic `BaseRepository<T>` / abstract factory hierarchies over a database you will not swap.
3. Heavy DI frameworks where passing an explicit function argument works cleanly.
4. Caching layers added before profiling a slow query or endpoint.
5. Feature-flag engines or plugin architectures for unbuilt features.
6. Multi-cluster Kubernetes setups before a single environment deploys reliably.

---

## 3. Clean Code & Error Handling

| Principle | Common AI Default | Enforced Standard |
|---|---|---|
| Single Responsibility | One handler validating, querying, emailing, and rendering | Split entry, validation, service, and repository |
| DRY | Copies business logic into each new file | Search for existing helpers first; abstract at ~3rd real repeat |
| KISS | Adds unrequested patterns and wrapper layers | Simplest design that satisfies stated requirements |
| Separation of Concerns | Business rules inside UI widgets or SQL in route handlers | Pure domain functions free of UI/HTTP imports |
| Small Functions | 150-line deeply nested functions | Functions fitting on one screen (~30 lines) with early returns |
| Meaningful Names | `data`, `res2`, `handleClick`, `item1` | Domain-specific names (`overdueOrders`, `markOrderPaid`) |
| Explicit Errors | Empty `catch {}`, `console.log(e)` and continue | Typed domain error class + single central error handler |

### Central Error Model
Define one typed error class for expected domain failures and handle all errors centrally:
- `VALIDATION` → `400`
- `UNAUTHORIZED` → `401` (missing or invalid credentials/session)
- `FORBIDDEN` → `403` (authenticated user lacks required role/permission)
- `NOT_FOUND` → `404` (resource missing **or** owned by another user — identical response)
- `CONFLICT` → `409` (duplicate key, invalid state transition)
- Unexpected errors → log full details internally (without secrets/PII) and return a generic
  `500` payload with zero stack traces or database messages.

### Safe Date & Time Comparisons
Never compare mixed string formats (such as `YYYY-MM-DD` against full ISO-8601 timestamps
like `2026-11-02T00:00:00Z`). Normalize both sides to strict calendar dates (`YYYY-MM-DD`)
or parsed UTC timestamps, and define explicitly which timezone determines "today".

### Reviewing AI-Written Code (7-Item Checklist)
- [ ] Does each function have a single responsibility describable without "and"?
- [ ] Is any business rule or helper duplicated elsewhere in the repository?
- [ ] Are all queries parameterized and confined to repository/data files?
- [ ] Is all external input validated against a schema before use?
- [ ] Are errors typed, handled centrally, and never swallowed?
- [ ] Were any unrequested dependencies, abstractions, or out-of-scope files added?
- [ ] Can every changed line be explained clearly to a teammate?

---

## 4. Context Engineering & Project Rules

AI agents degrade as the context window fills and retain zero memory across sessions
unless decisions are persisted in repository files.

| Context Layer | Contents | Location | Update Cadence |
|---|---|---|---|
| Project rules | Verifiable commands, architecture rules, working agreements | `AGENTS.md` / `GEMINI.md` / `CLAUDE.md` | Rarely |
| Project docs | Requirements, architecture map, ADRs, security checklist | `docs/` | Per feature |
| Task prompt | Goal, acceptance criteria, allowed file list, stop conditions | User prompt | Every task |
| Working files | Source code opened for the current slice | Repository | Continuously |

### Writing Effective Agent Rules Files
- Keep rules files concise (**under ~200 lines**); remove any line whose absence would not
  cause mistakes.
- Include verifiable commands (install, dev, full test suite, typecheck, lint, migrations),
  layer/module rules, a **named reference module** to imitate, and strict working agreements
  ("list files before editing", "no new dependencies without asking", "never edit applied
  migrations", "never read/print/commit `.env`").
- Do **not** include language tutorials, README duplicates, or formatting rules already
  enforced by linters/formatters.
- Keep shared rules in `AGENTS.md` and import/reference them from tool-specific files
  (`GEMINI.md`, `CLAUDE.md`) to avoid drift.

### Preventing Unwanted Rewrites (4 Levels)
1. **Rules file:** state explicitly *"Do not refactor, rename, or reformat code outside the task."*
2. **Task prompt:** list the exact allowed files and require stopping if another file seems necessary.
3. **Approved plan:** compare the final diff against the planned file list.
4. **Git discipline:** commit before risky changes; revert anything outside scope. Always run
   refactors as dedicated commits separate from feature work.

### Context Health Checklist
- [ ] `AGENTS.md` / `GEMINI.md` / `CLAUDE.md` exists, is under ~200 lines, and uses verifiable rules.
- [ ] Exact test, typecheck, lint, and migration commands are documented.
- [ ] `docs/requirements.md`, `docs/architecture.md`, `docs/decisions/`, and `docs/security-checklist.md` are current.
- [ ] Every implementation prompt names allowed files and what must not change.
- [ ] Planning, implementation, and review happen in separate contexts/roles.
- [ ] Unrelated tasks start in fresh sessions.
