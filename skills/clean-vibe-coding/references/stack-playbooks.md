# Stack Playbooks (TypeScript, Flutter/Dart, Python, Go)

Apply the universal **4-layer architecture** consistently across every stack:
**Entry / Route / UI** → **Schema Validation** → **Pure Domain / Service** → **Repository / Data**.

| Stack | Entry / UI | Validation | Domain / Service | Data / Persistence | Verification Gate |
|---|---|---|---|---|---|
| TS / Node / Next.js | Routes, Actions, React | Zod / Valibot | Pure TS modules | Parameterized SQL / ORM | `tsc`, ESLint, Vitest, Playwright |
| Flutter / Dart | Widgets, Riverpod/BLoC | Typed DTOs / forms | Pure Dart + `Isolate` | `sqflite` / `drift` + secure storage | `flutter analyze`, `flutter test` |
| Python / FastAPI / Django | Routers, thin views | Pydantic v2 strict | Pure Python services | SQLAlchemy / `psycopg` + Alembic | `ruff`, `mypy`/`pyright`, `pytest` |
| Go | `net/http` / gRPC handlers | Explicit decode + checks | Pure Go packages | `sqlc` / `pgx` parameterized | `go vet`, `golangci-lint`, `go test -race` |

---

## 1. TypeScript / Node.js / React / Next.js

### Architecture & Layout
- Organize by feature (`src/modules/<feature>/{routes,schema,service,repo}.ts` on backend;
  `src/features/<feature>/` on frontend).
- Keep React components and Next.js Server Actions thin: validate inputs, verify auth
  server-side, delegate business logic to pure domain functions, and return typed results.
- Never import server repositories, DB clients, or secrets into client components (`"use client"`).

### Type Safety & Validation
- Enable strict compiler checks in `tsconfig.json`: `"strict": true`,
  `"noUncheckedIndexedAccess": true`, `"noImplicitReturns": true`.
- Forbid `any`, `as unknown as`, and `@ts-ignore` unless narrowly justified with a comment.
- Parse **every** external boundary (HTTP params/query/body, webhooks, env vars, `JSON.parse`,
  external API responses) with **Zod** or **Valibot** before entering service code.

### Errors, Security & Frontend Hygiene
- Define a single `AppError(code, message, details?)` class and map it in one central
  Express/Fastify error middleware or Next.js route wrapper (`400/401/403/404/409`, generic `500`).
- Never send raw `err.stack` or ORM/SQL driver errors to clients; log structured context
  internally with secrets and PII scrubbed.
- In React, explicitly render **loading**, **error**, and **empty** states, cancel stale
  requests with `AbortController`, and avoid storing derived server state in redundant `useEffect` chains.

### Common AI Pitfalls & CI Gate
- **Watch for:** missing `await` on async handlers, unvalidated `req.params`/`searchParams`,
  leaking server secrets via `NEXT_PUBLIC_*` env vars, or mocking repositories in API tests.
- **Unit & API integration:** `Vitest` + `Supertest` (or Fastify `inject`) against a real
  test database — never mock SQL queries to test repository behavior.
- **E2E:** `Playwright` for a small set of critical user journeys (auth, checkout, core CRUD).
- **CI commands:** `npm ci` → `npx tsc --noEmit` → `npm run lint` (ESLint + Prettier check) → `npm test`.

---

## 2. Flutter / Dart

### Architecture & Layout
- Use feature-first directories (`lib/features/<feature>/{presentation,application,domain,data}`).
- Keep `Widget.build()` purely declarative: **zero** business rules, SQL queries, HTTP calls,
  or heavy computation inside widgets.
- Manage state with **Riverpod** (`Notifier` / `AsyncNotifier` — avoid legacy `StateNotifier`)
  or **BLoC/Cubit**, keeping controllers thin and delegating rules to pure Dart domain services.

### Concurrency & UI Responsiveness
- Offload heavy CPU or I/O-bound transforms (large JSON/XML/ZIP parsing, crypto, image
  encoding, PDF generation/rendering) off the UI isolate with `Isolate.run(...)` so frames
  stay smooth (`< 16 ms`).
- Guard widget `BuildContext` usage across async gaps (`if (!context.mounted) return;`) and
  cancel or dispose controllers, `TextEditingController`s, timers, and streams in `dispose()`.

### Persistence, Secrets & Error Handling
- Store API keys, OAuth tokens, and sensitive credentials exclusively in
  `flutter_secure_storage` — never in `SharedPreferences`, plain SQLite, or logs.
- Use parameterized queries with `sqflite` or type-safe `drift`, explicitly enabling
  `PRAGMA foreign_keys = ON` on connection open and applying numbered schema migrations.
- Model expected failures with sealed Dart 3 result/error types (`sealed class AppFailure`)
  and exhaustive `switch` expressions rather than catching `Object` and ignoring it.

### Common AI Pitfalls & Verification Gate
- **Watch for:** `dynamic` map indexing without validation, calling `setState` after unmount,
  blocking the UI thread on file/ZIP/PDF work, or skipping RTL/BiDi text direction isolation.
- **Static analysis:** `dart format --output=none --set-exit-if-changed .` and
  `flutter analyze` (**0 issues**, strict lint rules enabled in `analysis_options.yaml`).
- **Tests:** unit tests for pure domain/repository logic (`package:test`), widget tests for
  loading/error/empty/interaction states (`WidgetTester`), and targeted `integration_test`
  smoke flows on emulator or physical device (`flutter test`).

---

## 3. Python / FastAPI / Django

### Architecture & Layout
- Organize by domain module (`app/modules/<feature>/{router,schemas,service,repository}.py`,
  or Django apps with thin views/serializers calling dedicated `services.py` functions).
- Keep FastAPI routers and Django views responsible only for HTTP parsing, auth dependencies,
  calling one service entry point, and returning a serialized response.
- Keep `service.py` free of `Request`, `Response`, or `HTTPException` imports so domain rules
  remain reusable from CLI tasks and background workers.

### Validation, Data & Migrations
- Validate all inputs and environment config with **Pydantic v2** strict schemas
  (`ConfigDict(extra="forbid")`, `pydantic-settings` validated at startup).
- Use **SQLAlchemy 2.0** bound parameters, Django ORM safely, or **psycopg** parameterized
  queries (`%s` / `%(name)s`). Never build SQL with f-strings or `%` string formatting.
- Manage schema changes exclusively through numbered **Alembic** or Django migrations; review
  every autogenerated migration line-by-line before applying (never trust autogenerate blindly).
- Scope every user/tenant query explicitly and keep write workflows inside clear transaction
  boundaries (`async with session.begin():` or `transaction.atomic()`).

### Errors, Packaging & Verification Gate
- Raise typed domain exceptions (`DomainError` subclasses) and translate them in one central
  FastAPI exception handler or Django/DRF exception handler. Forbid bare `except:` and silent
  `except Exception: pass`.
- Pin dependencies with a lockfile (`uv.lock` via `uv`, or locked `requirements` inside a
  `venv`) and run `uv sync --frozen` in CI.
- **Watch for:** mutable default arguments (`def f(items=[])`), blocking sync I/O inside
  `async def` FastAPI routes, unawaited coroutines, or lazy ORM N+1 loads (`selectinload` /
  `prefetch_related`).
- **CI commands:** `ruff check .` → `ruff format --check .` → `mypy --strict` (or `pyright`)
  → `pytest` against a real test database (isolated schema or rollback fixture).

---

## 4. Go

### Architecture & Layout
- Group code by feature under `internal/<feature>/` (`handler.go`, `service.go`, `repo.go`,
  `model.go`) so internal packages cannot leak across module boundaries.
- Define small interfaces on the **consumer** side (`service` defines the tiny repo interface
  it needs); wire concrete dependencies explicitly in `cmd/<app>/main.go` without globals.
- Keep HTTP/gRPC handlers thin: decode & validate request (`DisallowUnknownFields` / explicit
  checks), enforce auth context, call service, and map returned errors cleanly.

### Contexts, Concurrency & Errors
- Pass `context.Context` as the first parameter to every service, repository, and outbound
  client call; enforce explicit timeouts (`context.WithTimeout`, `http.Client{Timeout: ...}`,
  server `ReadHeaderTimeout`/`WriteTimeout`).
- Wrap errors with context using `fmt.Errorf("create invoice: %w", err)` and classify domain
  failures via sentinel/typed errors checked with `errors.Is` / `errors.As`. Never ignore
  returned errors (`_ = ...` requires an explicit justification comment).
- Ensure every spawned goroutine has a clear cancellation path (`ctx.Done()` / `errgroup`)
  and bounded concurrency so requests never leak goroutines.

### Data Layer, Testing & Verification Gate
- Prefer **sqlc** (compile-time checked SQL) or parameterized **pgx** queries (`$1`, `$2`).
  Never concatenate user input into SQL strings.
- Guard every multi-step write with explicit transactions and `defer tx.Rollback(ctx)` before
  committing; always close `rows` (`defer rows.Close()`) and check `rows.Err()`.
- **Watch for:** missing `http.MaxBytesReader` on request bodies, unclosed response bodies,
  `context.Background()` inside request handlers, or shared mutable maps without synchronization.
- Write **table-driven unit tests** for pure domain logic and real-Postgres integration tests
  (ephemeral test DB or `testcontainers-go`) covering permission, conflict, and rollback paths.
- **CI commands:** `gofmt -l .` (must be empty) → `go vet ./...` → `golangci-lint run` →
  `go test -race -count=1 ./...`.

---

## 5. Cross-Stack Non-Negotiables

Regardless of language or framework, enforce these invariants on every repository:
- **Deterministic builds:** committed lockfiles (`package-lock.json`, `pubspec.lock`,
  `uv.lock`, `go.sum`) and zero floating production dependencies.
- **Startup config validation:** fail fast on boot if any required env var is missing or malformed.
- **Owner-scoped queries:** every read/write on tenant- or user-owned rows includes the
  authenticated principal filter in the query itself.
- **Zero linter suppressions without reason:** any `eslint-disable`, `// ignore:`, `# noqa`,
  or `//nolint` must explain *why* on the same line.
- **Safe logging & error contracts:** structured logs with secrets/PII redacted; typed domain
  errors mapped cleanly to external status codes with zero stack trace leaks.

### Canonical CI Verification Pipeline (Every Stack)

| Step | TypeScript / Node | Flutter / Dart | Python | Go |
|---|---|---|---|---|
| 1. Install | `npm ci` | `flutter pub get` | `uv sync --frozen` | `go mod download` |
| 2. Format | `npx prettier --check .` | `dart format --output=none --set-exit-if-changed .` | `ruff format --check .` | `test -z "$(gofmt -l .)"` |
| 3. Lint & Types | `npx tsc --noEmit && npm run lint` | `flutter analyze` | `ruff check . && mypy --strict .` | `go vet ./... && golangci-lint run` |
| 4. Tests | `npm test` | `flutter test` | `pytest` | `go test -race -count=1 ./...` |
| 5. Security | `npm audit --audit-level=high` | `flutter pub outdated` | `pip-audit` | `govulncheck ./...` |

