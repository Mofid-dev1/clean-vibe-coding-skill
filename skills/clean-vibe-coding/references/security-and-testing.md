# Security & Testing Standards

Security practices align with **OWASP Top 10:2025**, **OWASP API Security Top 10 (2023)**,
**OWASP ASVS 5.0**, and the **OWASP Cheat Sheet Series**. For regulated workloads
(payments, healthcare, financial compliance), always add an independent professional
security review. Treat AI security audits as lead lists — verify every finding manually.

---

## 1. OWASP Top 10:2025 — Common AI Failure Modes

| ID | Risk Category | Typical AI-Generated Mistake |
|---|---|---|
| A01 | Broken Access Control | Missing ownership checks, client-side-only guards |
| A02 | Security Misconfiguration | Debug mode enabled, wildcard CORS, unsafe defaults |
| A03 | Software Supply Chain Failures | Hallucinated or unvetted packages, unpinned lockfiles |
| A04 | Cryptographic Failures | Weak/custom password hashing, plaintext secrets |
| A05 | Injection | String-concatenated SQL, raw HTML rendering |
| A06 | Insecure Design | No abuse/threat modeling, missing limits on sensitive flows |
| A07 | Authentication Failures | Weak login flows, IP-only or missing rate limits, account enumeration |
| A08 | Software or Data Integrity Failures | Trusting unverified payloads, webhooks, or artifacts |
| A09 | Security Logging & Alerting Failures | Missing auth/authz logs, or logs leaking secrets/PII |
| A10 | Mishandling of Exceptional Conditions | Swallowed errors, 500 responses exposing internals |

Also guard against **OWASP API Security Top 10 (2023)** #1: **Broken Object Level
Authorization (BOLA)** — authenticated user A accessing user B's resource by ID.

---

## 2. Five Ordered Request Security Gates

Every non-public API request must pass these gates in order:
1. **Size & rate limits** → `413` (payload too large) / `429` (too many requests)
2. **Authentication** (verify session or token) → `401 Unauthorized`
3. **Input schema validation** (body, query, params, headers) → `400 Bad Request`
4. **Authorization & ownership filter inside the query** → `404 Not Found` (hide existence) or `403 Forbidden`
5. **Parameterized execution & explicit response DTO** → `200` / `201` (never return raw DB rows)

---

## 3. Hardening Controls

### Authentication & Passwords
- Hash passwords with **Argon2id** (OWASP minimum floor: 19 MiB memory, 2 iterations,
  parallelism 1; `scrypt` next; `bcrypt` only for legacy). Never invent custom schemes.
- Allow long passphrases (at least 64 characters) without silent truncation.
- Prevent **account enumeration**: return identical generic error messages, status codes,
  and response timing for unknown email vs. wrong password (verify against a dummy hash
  when the account does not exist).
- Apply strict rate limits on login, signup, password reset, and email-sending endpoints,
  **keyed by both account identifier and client IP** (not IP alone). Configure HTTP server
  timeouts to mitigate slow-connection attacks. Add MFA when protecting high-value accounts.

### Sessions & Cookies
- Cookie flags: `HttpOnly`, `Secure`, explicit `SameSite` (`lax` when users arrive from
  external links; `strict` where appropriate), and `__Host-` cookie name prefix.
- Enforce **both idle and absolute timeouts** (`maxAge` + server-side expiration checks).
- Regenerate the session ID immediately after login/privilege change, and invalidate the
  session **server-side** on logout (clearing the browser cookie alone is insufficient).
- Use a persistent server-side session store in production (never default in-memory stores).
- Configure `trust proxy` accurately when running behind TLS-terminating reverse proxies
  so `Secure` cookies and client IP extraction work properly. Make `secure` / `__Host-`
  environment-aware so local plain-HTTP integration tests continue to work.
- Never store session tokens in browser `localStorage`.

### Authorization
- Follow OWASP principles: **deny by default**, least privilege, validate on every request,
  never rely on client-side checks.
- Filter every user-owned query by the authenticated user ID (`WHERE id = $1 AND user_id = $2`).
  Map "not found" and "belongs to another user" to the same `404` response.
- Keep `401` and `403` distinct in role/permission middleware: missing user/session →
  `401 UNAUTHORIZED`; authenticated user lacking required role → `403 FORBIDDEN`.

### Input Validation, SQLi, XSS, CSRF & Public Share Links
- **Validation:** treat every external input (body, query, params, headers, cookies, files,
  webhooks) as untrusted. Validate **syntax and semantics** — use real calendar date parsing
  (rejecting dates like `2026-02-30`), enforce numeric min/max bounds matching DB column
  types (e.g., 32-bit int max `2,147,483,647` or `bigint`), enforce body size limits before
  parsing, and strip unknown keys to stop mass assignment.
- **SQL Injection:** use parameterized queries everywhere (including raw ORM escape hatches).
  For non-parameterizable SQL parts (e.g., `ORDER BY` column or direction), map user input
  through an exact-match allowlist using a `Map` or `Object.hasOwn(allowlist, key)` — never
  plain `allowlist[key] ?? default`, which matches inherited prototype keys (`toString`,
  `constructor`, `__proto__`).
- **XSS:** rely on framework output escaping; avoid `dangerouslySetInnerHTML` / `innerHTML`.
  If user-authored HTML is required, sanitize with a maintained library (e.g., DOMPurify)
  and pair with a Content Security Policy (CSP) as defense in depth.
- **CSRF (for cookie sessions):** layer defenses — framework CSRF tokens, `Origin` /
  `Sec-Fetch-Site` verification, `SameSite` cookies, restricted CORS, and never mutate state
  on `GET`. If enforcing `Content-Type: application/json`, only check it when a request body
  is present so bodyless `POST` / `DELETE` endpoints (e.g., logout or state toggles) do not fail.
- **Public share links:** generate unguessable CSPRNG tokens (≥32 random bytes, `base64url`),
  store only a **SHA-256 hash** in the database, return a minimal explicit DTO (zero internal
  IDs), apply rate limiting, and return a generic `404` for invalid tokens.

### Secrets, Dependencies, Logging & Backups
- **Secrets (Twelve-Factor):** `.env` in `.gitignore` before the first commit; commit only
  `.env.example` with variable names; validate all required env vars at startup with a schema;
  use secret scanning in pre-commit/CI; separate dev and production secrets in the host's
  secret store; rotate any leaked secret immediately (rewriting Git history alone is not enough).
- **Supply chain:** confirm every AI-suggested dependency actually exists, is maintained,
  and cannot be replaced by the standard library or an existing package. Commit lockfiles,
  use deterministic installs (`npm ci` / frozen lockfiles) in CI, audit vulnerabilities, and
  check for typosquatting.
- **Logging & monitoring:** emit structured JSON logs capturing auth successes/failures,
  authorization denials, validation errors, application errors, and admin actions. Sanitize
  line breaks against log injection. **Never log** passwords, tokens, session IDs, keys,
  connection strings, or sensitive personal data. Configure at least an uptime check and 5xx alert.
- **Backups:** automate regular off-host DB backups, prove you can restore into a scratch
  database, document the restore steps, and take a fresh backup before every production migration.

---

## 4. Testing & Quality Assurance

A passing build or typecheck only proves syntax and types — it says nothing about behavior
or access control.

### Test Pyramid

| Layer | Verifies | Speed | Target Balance |
|---|---|---|---|
| Unit | Pure domain/business functions in isolation | Milliseconds | Many (incl. boundary cases) |
| Integration | Service + repository against a **real test DB** | Fast–moderate | Moderate |
| API / Contract | Endpoints, status codes, auth, ownership, DTO shapes | Moderate | One suite per route/rule |
| End-to-End (E2E) | Critical user journeys in a real browser/app | Slow | Few high-value journeys |
| Regression | Previously fixed production bugs never return | Varies | One per fixed bug |

### Five Rules for Meaningful AI-Generated Tests
1. **Test behavior from acceptance criteria**, not from the implementation (ideally write
   tests before implementation or in a separate session).
2. **Test failure paths explicitly:** invalid input (`400`), unauthenticated (`401`),
   another user's resource (`404`), duplicate/retried calls, and downstream failures.
3. **Prefer real dependencies where cheap:** a real test database catches SQL, transaction,
   and constraint bugs that mocked repositories hide.
4. **Bug-fix rule:** write a failing test reproducing the bug *before* fixing it.
5. **Forbid hollow assertions:** reject tests that only check `toHaveBeenCalled()`,
   `toBeDefined()`, or `expect(true)`.

### E2E Isolation Hygiene
Use role/accessibility-based locators, isolate test data per run (avoid shared hardcoded
accounts/records across runs), satisfy the real validation schema in payloads, mock only
uncontrolled external third-party services, and inject test credentials via environment variables.

### Reviewing AI-Written Tests (7-Item Checklist)
- [ ] Does every test name read as a clear statement of expected behavior?
- [ ] Does each test assert specific outcomes (status code, payload, DB state)?
- [ ] **Mutation check:** if you deliberately break a line of logic (flip `<` to `<=` or drop
      an owner filter), does at least one test fail?
- [ ] Are boundary, failure, duplicate, and permission cases covered (not only the happy path)?
- [ ] Do tests avoid brittle assertions on private implementation details?
- [ ] Is anything mocked that could use a real test dependency cheaply?
- [ ] Were any existing tests modified or deleted? (Read every test diff — never allow silent weakening.)

---

## 5. Production Deployment Gate (20-Item Checklist)

Answer **`PASS`**, **`FAIL`**, or **`CANNOT VERIFY`** with concrete evidence (file:line or
command output) for every item. Block release on any `FAIL`.

**Access & Identity**
1. Every route requires authentication unless explicitly public.
2. Every query on user-owned data filters by the authenticated user.
3. Two-user automated tests prove user A cannot read or mutate user B's data.
4. Passwords are hashed with Argon2id (or OWASP-approved equivalent), never stored raw.
5. Cookie sessions use `Secure`, `HttpOnly`, explicit `SameSite`, server-side timeouts, and server-side logout.

**Input & Output**
6. Every request body, query string, and path parameter is validated against a schema.
7. All SQL is parameterized; dynamic identifiers use exact-match allowlists.
8. No unsafe HTML rendering, or output is sanitized with a maintained library.
9. Layered CSRF defense is active for cookie sessions; CORS is restricted to owned origins.
10. Request size limits and account + IP rate limits protect auth and expensive endpoints.

**Secrets & Dependencies**
11. Zero secrets in repository or Git history; `.env` is gitignored.
12. Production secrets differ from dev secrets and live in the host's secret manager.
13. Lockfile is committed, CI uses deterministic installs, and vulnerability audits are reviewed.
14. Every dependency is intentional, verified, and maintained.

**Operations**
15. HTTPS is enforced; debug mode and verbose error output are disabled.
16. Errors return generic messages; logs exclude secrets and sensitive personal data.
17. Structured logs record authentication failures and authorization denials.
18. Uptime monitoring and 5xx error alerts are configured.
19. Automated backups are running and a scratch-database restore has been tested.
20. A written rollback plan covers both application deployment and schema migrations.

### Safe Release Sequence
1. Prepare production environment & unique secrets → 2. Take & verify a backup →
3. Run reviewed migrations as an explicit pre-deploy step → 4. Deploy & check `/healthz` & `/readyz` →
5. Smoke-test the critical user journey → 6. Verify monitoring & alerts →
7. Confirm rollback instructions → 8. Tag the release and sync `docs/`.

---

## 6. Enterprise & Compliance Extensions

Adopt these additional controls for Growth teams handling sensitive customer data and
for Enterprise or regulated workloads (SOC 2, ISO 27001, GDPR, HIPAA, PCI-DSS).

### Data Classification & PII Handling
Classify every table, file bucket, and API payload explicitly so handling rules are unambiguous:

| Tier | Examples | Required Controls |
|---|---|---|
| **Public** | Marketing copy, public catalog items | Integrity checks; standard CDN/HTTP caching |
| **Internal** | Operational metrics, non-sensitive config | Auth required; no public exposure |
| **Confidential** | User emails, billing addresses, private workspace docs | Encrypted in transit & at rest; strict RBAC/ownership; log redaction |
| **Restricted** | Credentials, payment/tax IDs, health records, keys | Field-level encryption/tokenization, KMS rotation, immutable audit logs, explicit retention/deletion |

- **Encryption:** enforce TLS 1.2+ (prefer TLS 1.3 with HSTS) for all external and
  service-to-service traffic; enable encryption at rest using provider KMS-managed keys
  with scheduled rotation for databases, backups, and object storage.
- **Data minimization & retention:** collect only fields required for the feature; define
  per-table retention windows (TTL, archival, or anonymization jobs) and support user
  export/deletion workflows cleanly (including backups/logs policy).

### Supply-Chain & CI Security Controls
- **SBOM generation:** produce a machine-readable Software Bill of Materials (CycloneDX
  or SPDX) on every release build and attach it to the release artifact.
- **SCA & SAST in CI:** run automated Software Composition Analysis (dependency
  vulnerability + license checks) and Static Application Security Testing on pull requests;
  fail builds on unwaived Critical/High findings.
- **Secret scanning:** enforce secret detection both locally (pre-commit hook) and in CI
  across full diffs to block credentials before merge.
- **Pinned CI dependencies (Enterprise):** pin third-party CI actions (e.g., GitHub Actions)
  to immutable 40-character commit SHAs and pin container base images by digest (`@sha256:...`),
  never floating tags like `@main` or `:latest`.

### Audit Logging for Regulated Workloads
Emit tamper-evident, append-only audit records (stored separately from ephemeral debug logs)
for all security-sensitive actions: authentication events, MFA/password changes, role or
permission grants/revocations, admin overrides, API key/secret lifecycle events, and
bulk/sensitive data exports.
- Every audit entry must capture **who** (`actor_id`, role, tenant), **what** (`action`,
  `resource_type`, `resource_id`), **when** (UTC timestamp), **where** (source IP,
  `request_id`/`trace_id`), and **outcome** (`success` / `denied` + reason code).
- Keep audit logs strictly free of raw secrets, tokens, and unnecessary PII payloads, and
  enforce retention windows matching applicable compliance requirements.

### Contract & Performance Testing
- **Contract testing:** for APIs consumed by multiple teams, mobile clients, or external
  integrators, validate OpenAPI/JSON Schema contracts in CI (schema diff + consumer/provider
  contract tests) to catch breaking payload or status-code regressions before merge.
- **Performance & load baselines:** before making scaling claims or launching high-traffic
  flows, run repeatable baseline load tests against staging/production-like data volumes
  and verify p95/p99 latency, error rate, DB connection-pool saturation, and query plans.
