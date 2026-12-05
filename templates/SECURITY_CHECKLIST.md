# Production Security & Release Checklist

> Copy this file to `docs/security-checklist.md` in your repository.
> Compatible out-of-the-box with **Prompt 12 (Pre-Deployment Release Gate)**.
>
> **How to complete:** Evaluate every item and record **`PASS`**, **`FAIL`**, or
> **`CANNOT VERIFY`** with concrete evidence (`file:line`, test name, or CI/command output).
> Never assume. **Block release on any `FAIL`** (and resolve `CANNOT VERIFY` before launch).

- **Release / Branch:** `<version-or-branch>`
- **Target Tier:** `[ ] Tier 1 (Startup MVP)` | `[ ] Tier 2 (Growth)` | `[ ] Tier 3 (Enterprise / Regulated)`
- **Reviewer & Date (UTC):** `<name>` — `<YYYY-MM-DD>`

---

## Essential Production Release Gate (20 Items — Required for All Tiers)

### Access & Identity
| Done | # | Control | Status (`PASS` / `FAIL` / `CANNOT VERIFY`) | Evidence (`file:line` or CI output) |
|---|---|---|---|---|
| [ ] | 1 | Every route requires authentication unless explicitly marked public. | `PENDING` | |
| [ ] | 2 | Every query on user-owned data filters by the authenticated user ID. | `PENDING` | |
| [ ] | 3 | Two-user automated tests prove user A cannot read or mutate user B's data. | `PENDING` | |
| [ ] | 4 | Passwords use Argon2id (or OWASP-approved equivalent); never stored raw. | `PENDING` | |
| [ ] | 5 | Cookie sessions use `Secure`, `HttpOnly`, explicit `SameSite`, server-side timeouts, and server-side logout. | `PENDING` | |

### Input & Output
| Done | # | Control | Status (`PASS` / `FAIL` / `CANNOT VERIFY`) | Evidence (`file:line` or CI output) |
|---|---|---|---|---|
| [ ] | 6 | Every request body, query string, and path parameter is validated against a schema. | `PENDING` | |
| [ ] | 7 | All SQL is parameterized; dynamic identifiers use exact-match allowlists (`Map` / `Object.hasOwn`). | `PENDING` | |
| [ ] | 8 | No unsafe HTML rendering, or user HTML is sanitized with a maintained library + CSP. | `PENDING` | |
| [ ] | 9 | Layered CSRF defense is active for cookie sessions; CORS is restricted to owned origins. | `PENDING` | |
| [ ] | 10 | Request size limits and account + IP rate limits protect auth and expensive endpoints. | `PENDING` | |

### Secrets & Dependencies
| Done | # | Control | Status (`PASS` / `FAIL` / `CANNOT VERIFY`) | Evidence (`file:line` or CI output) |
|---|---|---|---|---|
| [ ] | 11 | Zero secrets in repository or Git history; `.env` is gitignored and `.env.example` is current. | `PENDING` | |
| [ ] | 12 | Production secrets differ from dev secrets, live in the host secret manager, and are validated at startup. | `PENDING` | |
| [ ] | 13 | Lockfile is committed, CI uses deterministic installs, and vulnerability audits are reviewed. | `PENDING` | |
| [ ] | 14 | Every dependency is intentional, verified, maintained, and free of typosquatting. | `PENDING` | |

### Operations & Reliability
| Done | # | Control | Status (`PASS` / `FAIL` / `CANNOT VERIFY`) | Evidence (`file:line` or CI output) |
|---|---|---|---|---|
| [ ] | 15 | HTTPS is enforced; debug mode and verbose stack/error output are disabled. | `PENDING` | |
| [ ] | 16 | Errors return generic messages; logs exclude secrets, tokens, and sensitive personal data. | `PENDING` | |
| [ ] | 17 | Structured JSON logs record authentication failures and authorization denials (with `request_id`/`trace_id` at Tier 2+). | `PENDING` | |
| [ ] | 18 | Uptime monitoring (`/healthz`, plus `/readyz` at Tier 2+) and 5xx error alerts are configured. | `PENDING` | |
| [ ] | 19 | Automated off-host backups are running and a scratch-database restore has been tested. | `PENDING` | |
| [ ] | 20 | Written rollback plan covers application deployment, feature flags, and schema migrations. | `PENDING` | |

---

## Growth & Enterprise Extensions (6 Items — E5–E6 for Tier 2+; E1–E4 for Tier 3 / Regulated)

| Done | # | Control | Status (`PASS` / `FAIL` / `CANNOT VERIFY`) | Evidence (`file:line` or CI output) |
|---|---|---|---|---|
| [ ] | E1 | **Data Classification & Encryption (Tier 3 / Regulated):** PII/Restricted fields classified; TLS 1.2+ in transit, KMS encryption at rest, retention/deletion policy documented. | `PENDING` | |
| [ ] | E2 | **Supply-Chain CI Gates (Tier 3 / Regulated):** Automated SBOM (CycloneDX/SPDX), SCA, SAST, and pre-commit + CI secret scanning pass with zero unwaived Critical/High findings. | `PENDING` | |
| [ ] | E3 | **Pinned CI & Base Images (Tier 3 / Regulated):** Third-party CI actions pinned to full 40-char commit SHAs and container base images pinned by `@sha256` digest. | `PENDING` | |
| [ ] | E4 | **Immutable Audit Logging (Tier 3 / Regulated):** Append-only who/what/when/where/outcome audit records capture auth, role/permission changes, admin actions, and sensitive exports. | `PENDING` | |
| [ ] | E5 | **Resilience & Graceful Shutdown (Tier 2+):** Outbound timeouts, bounded jittered retries, `Idempotency-Key` on side-effect mutations, and `SIGTERM` request/worker draining verified. | `PENDING` | |
| [ ] | E6 | **Contracts, Load & Runbook (Tier 2+):** API contract tests pass, baseline load test meets SLO p99/error targets, and service runbook + RPO/RTO drill are up to date. | `PENDING` | |

---

## Pre-Release Verification Commands (Attach CI / Terminal Output)

- [ ] **Automated tests, typecheck & lint pass:** `<command + pass summary>`
- [ ] **Migrations reviewed & pre-deploy backup verified:** `<migration files + backup ID/timestamp>`
- [ ] **Dependency audit & secret scan clean:** `<audit command + result>`
- [ ] **Post-deploy smoke test & rollback target recorded:** `<critical user journey + previous image/tag>`

---

## Release Decision

- **Blocking `FAIL` Items:** `<none or prioritized fix list>`
- **Unresolved `CANNOT VERIFY` Items:** `<none or owner + verification step>`
- **Final Verdict:** `[ ] APPROVED FOR DEPLOY` | `[ ] BLOCKED`
