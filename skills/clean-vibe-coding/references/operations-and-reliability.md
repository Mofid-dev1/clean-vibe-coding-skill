# Operations, Reliability & Scale Tiers

Production readiness scales with blast radius, team size, and regulatory exposure.
Start lean for an early MVP, then adopt stricter operational controls deliberately as
users, revenue, and compliance obligations grow — never add enterprise ceremony without
a matching risk, and never skip essential reliability controls once real users depend
on the system.

---

## 1. Three-Tier Adoption Matrix

| Dimension | Tier 1: Startup MVP (1–3 devs) | Tier 2: Growth Team (4–25 devs) | Tier 3: Enterprise / Regulated (26+ devs) |
|---|---|---|---|
| **Governance** | Lightweight `AGENTS.md` + one-page specs | Written architecture boundaries + change ownership | Formal SDLC gates, change tickets, separation of duties |
| **PR Reviews** | Self-review diff + fresh AI review before merge | Mandatory 1+ human reviewer on protected `main` | 2+ reviewers incl. domain/security owner; signed commits |
| **CODEOWNERS** | Optional | Required for auth, billing, schema, and infra paths | Required across all modules, IaC, CI workflows, and policies |
| **ADRs** | 3–5 line notes for irreversible choices | Numbered `docs/decisions/` ADRs for architectural shifts | Mandatory ADR review board for cross-team/compliance impacts |
| **Observability** | Structured JSON logs + uptime probe + 5xx alert | Centralized logs, RED metrics, dashboards, `trace_id` | Full OpenTelemetry logs/metrics/traces, SLO burn-rate alerts |
| **CI/CD** | Lint, typecheck, unit/integration tests on push | Required status checks, preview/staging env, automated deploy | SAST/SCA, SBOM, pinned action SHAs, staged approvals, canary |
| **Security & Compliance** | 20-item Essential Release Gate (OWASP baseline) | Security scanning in CI, role audits, data retention rules | SOC 2 / ISO 27001 / GDPR / HIPAA / PCI controls + external pen-test |
| **Backups / RPO / RTO** | Daily automated backups; manual scratch restore tested | Point-in-time recovery (RPO ≤ 15m, RTO ≤ 1h); quarterly drills | Multi-region replicas (RPO ≤ 5m, RTO ≤ 30m); automated DR drills |
| **Release Strategy** | Direct deploy after backup + smoke test | Expand/contract migrations + feature flags + staging soak | Progressive canary/blue-green with automated rollback thresholds |

**Graduation rule:** Move an individual dimension up one tier as soon as its failure
cost exceeds its maintenance cost (for example, an MVP handling payments should adopt
Tier 2/3 idempotency, audit logging, and backups immediately).

---

## 2. Observability (Logs, Metrics, Traces)

You cannot debug production incidents from unstructured `console.log` lines. Instrument
all three telemetry pillars consistently from the start:

### Structured JSON Logs & Correlation
- Emit single-line JSON logs with stable keys: `timestamp` (UTC ISO-8601), `level`,
  `service`, `env`, `event`, `request_id`, `trace_id`, `duration_ms`, and `status_code`.
- Generate or propagate `request_id` / `trace_id` at the edge (e.g., W3C `traceparent`
  or `X-Request-Id`), attach it to every downstream HTTP/RPC header, and persist it inside
  async job payloads so API and background worker logs correlate end to end.
- Sanitize newline/control characters (`\r`, `\n`) in user-supplied fields to prevent log
  forging/injection.

### Mandatory PII & Secret Redaction List
Never write the following to logs, metrics labels, trace attributes, or error trackers:
- Passwords, password hashes, MFA seeds, recovery codes, or security answers.
- `Authorization` headers, cookies, session IDs, JWTs, OAuth/API keys, or signing secrets.
- Database/cache connection strings containing credentials or signed storage URLs.
- Payment data (PAN, CVV, bank routing/account numbers) or government IDs (SSN, passport).
- Sensitive personal/health data (emails, phone numbers, addresses, medical or financial
  records) unless explicitly masked/tokenized and approved by data-handling policy.

### Metrics (RED Method) & OpenTelemetry Basics
- Track **RED** metrics on every HTTP route and RPC handler:
  - **Rate:** requests per second (grouped by route template, never raw IDs).
  - **Errors:** 4xx/5xx count and error ratio.
  - **Duration:** latency histograms (`p50`, `p95`, `p99`).
- For background workers, also emit **queue depth**, **oldest-job age (lag)**, **retry count**,
  and **dead-letter queue (DLQ) size**.
- **OpenTelemetry basics:** enable standard HTTP, DB, and queue auto-instrumentation first;
  propagate W3C Trace Context across service boundaries; keep custom span/metric attributes
  low-cardinality (never put `user_id`, email, or raw URLs in metric labels); configure
  tail or head sampling once traffic volume grows.

---

## 3. Health Probes & Graceful Shutdown

Orchestrators and load balancers rely on distinct signals to route traffic and restart
unhealthy processes safely.

### Liveness vs. Readiness
- **`GET /healthz` (Liveness):** proves the process event loop/runtime is alive and not
  deadlocked. Return `200 OK` fast with minimal payload and **no external network or DB
  calls** — coupling liveness to a database turns a brief DB failover into a fleet-wide
  restart storm.
- **`GET /readyz` (Readiness):** proves this instance can serve traffic right now. Verify
  critical dependencies (primary DB `SELECT 1`, required cache/broker) using **short
  bounded timeouts** (e.g., 500ms–2s). Return `503 Service Unavailable` when draining or
  when a critical dependency is unreachable so the load balancer stops sending new requests.

### `SIGTERM` Graceful Shutdown Sequence
Handle `SIGTERM` (and `SIGINT` locally) deterministically on every API and worker process:
1. Flip internal `isShuttingDown = true` immediately so `/readyz` returns `503`.
2. Wait briefly if required by the orchestrator's load-balancer deregistration window,
   then stop accepting new incoming HTTP connections.
3. Drain in-flight HTTP requests up to a bounded grace timeout (strictly shorter than the
   platform kill timeout, e.g., 20s drain inside a 30s `SIGKILL` window).
4. Stop claiming new background jobs; allow currently executing jobs to finish or cleanly
   release their leases back to the queue.
5. Close database pools, cache clients, and telemetry exporters (flushing buffered spans/logs),
   then exit with code `0` (or non-zero if forced timeout expires).

---

## 4. Resilience & Failure Isolation

Assume every network call will eventually hang, fail, or be delivered twice.

- **Mandatory Timeouts Everywhere:** set explicit connect and total/read timeouts on
  **every** outbound HTTP client, RPC call, DB statement (`statement_timeout`), cache call,
  and HTTP server (`headersTimeout` / `requestTimeout`). Never inherit infinite defaults.
- **Bounded Retries with Exponential Backoff + Jitter:** retry only **transient** failures
  (connection resets, timeouts on safe ops, `429`, `502`/`503`/`504`, DB serialization/deadlock
  errors). Cap attempts (e.g., max 3), respect `Retry-After`, apply exponential backoff with
  full jitter to prevent thundering herds, and **never** retry `400`/`401`/`403`/`404`/`422`.
- **Idempotency Keys:** require an `Idempotency-Key` header on mutating endpoints with
  side effects (payments, order creation, outbound emails, webhooks). Persist
  `(actor_scope, idempotency_key, request_hash, response_snapshot, expires_at)` inside a
  unique-constrained store so safe retries return the original result without duplicate effects.
- **Circuit Breakers (Growth/Enterprise):** wrap flaky external integrations so sustained
  failure rates trip the circuit open, fail fast with a controlled fallback/error, and
  periodically half-open probe for recovery.
- **Bulkheads:** isolate failure domains with dedicated connection pools, concurrency
  semaphores, or separate worker queues so heavy reports, webhooks, or one noisy tenant
  cannot exhaust threads/connections for core user requests.

### Practical Starting Budgets (Tune From Production Telemetry)

| Control | Starting Default | Rule of Thumb |
|---|---|---|
| Outbound HTTP connect / total timeout | 2s connect / 5–10s total | Shorter than the caller's remaining request deadline |
| Database query `statement_timeout` | 5s (API) / 30s (batch) | Prevent runaway queries from starving the shared pool |
| Retry policy (transient errors only) | Max 3 attempts, 100ms–2s jitter | Require idempotency key before retrying any mutation |
| Graceful shutdown drain window | 15–25s | Always ≥5s shorter than orchestrator `SIGKILL` grace |

---

## 5. Safe Releases, Feature Flags & Rollbacks

Production deployments should be boring, incremental, and reversible.

- **Expand / Contract Database Deploys:** never couple a breaking column drop or rename
  with an application deploy.
  1. *Expand:* add new nullable column/table or dual-write trigger in a backward-compatible migration.
  2. *Migrate:* deploy app writing both and reading safely; backfill existing rows in batches.
  3. *Verify:* enforce `NOT NULL`/constraints after data passes integrity checks.
  4. *Contract:* remove legacy code paths first, then drop obsolete columns in a later release.
- **Progressive Rollout & Canary (Growth/Enterprise):** route a small traffic slice
  (e.g., 1% → 10% → 50% → 100%) or internal cohort first; monitor 5xx error rate, p99
  latency, and saturation before advancing; halt automatically on threshold breach.
- **Feature Flags with Hygiene:** every flag must declare an **owner**, **purpose**, and
  **expiry/removal date** in code or config. Remove retired flags promptly; test both
  enabled and disabled paths for release-critical flags.
- **Written Rollback Plan:** document exact revert steps before shipping — (a) toggle
  kill-switch flag, (b) redeploy previous immutable artifact/image tag, and (c) confirm
  whether the DB migration is backward-compatible or requires a prepared forward-fix
  migration (avoid destructive `DOWN` scripts on live data).

---

## 6. SLOs, Actionable Alerting & Blameless Postmortems

### SLOs & Error Budgets
Define 2–3 user-centered Service Level Indicators (SLIs) for critical journeys (e.g.,
login, checkout, core CRUD API) rather than monitoring dozens of unowned metrics:
- **Availability SLO:** percentage of valid requests returning non-5xx (e.g., `99.9%` over
  30 days = 43.2 minutes of error budget).
- **Latency SLO:** percentage of requests completing below a user-perceivable threshold
  (e.g., `99%` of API reads `< 300ms`).
- **Freshness / Queue SLO:** percentage of background jobs starting within budget
  (e.g., `99%` of webhooks processed `< 60s`).

When error-budget burn rate is high, pause feature launches and prioritize reliability fixes
until the system stabilizes.

### Symptom-Based Alerting
Alert on **user-visible symptoms**, not noisy infrastructure trivia:
- **Page immediately:** 5xx error-budget burn rate exceeding SLO threshold, elevated p99
  latency on critical journeys, `/readyz` fleet outage, webhook/worker DLQ spike or
  unbounded queue lag, or missed/failed production backup.
- **Ticket / dashboard only:** single-instance CPU/memory spikes that auto-recover,
  client `4xx` spikes unless linked to a recent deploy or abuse event.

### Five-Step Incident Loop
1. **Mitigate:** restore user service first (rollback, kill-switch flag, rate-limit, failover).
2. **Diagnose:** collect timeline, correlated `trace_id` logs, metrics, and recent deploys.
3. **Root Cause:** identify the underlying systemic weakness (not just the last person/commit).
4. **Regression Test:** add an automated test reproducing the failure before closing the fix.
5. **Preventative Action Item:** ship one concrete guardrail (timeout, constraint, alert, check)
   with an owner and due date.

### Concise Runbook & Postmortem Outlines

**Service Runbook (`docs/runbooks/<service>.md`):**
- Owner/on-call channel, architecture dependencies, and dashboard/log links.
- Quick health checks (`/healthz`, `/readyz`, DB pool, queue lag) and top 3 failure modes.
- Exact rollback, feature-flag disable, and backup-restore commands.

**Blameless Postmortem (`docs/postmortems/YYYY-MM-DD-<slug>.md`):**
- **Summary & Impact:** duration, affected users/requests, SLO budget consumed.
- **Timeline (UTC):** detection, mitigation, and resolution timestamps.
- **Root Cause & Contributing Factors:** technical and process gaps — zero blame on individuals.
- **What Worked / What Hurt:** telemetry, runbooks, or tooling that helped or slowed recovery.
- **Action Items:** concrete tasks (regression test, alert, code/infra fix) with owner and target date.
