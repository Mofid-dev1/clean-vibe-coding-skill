# Workflow: Security & Pre-Release Audit

Use for security reviews, OWASP checks, compliance checks, or pre-deployment release gates. **Evidence rule: report `PASS`, `FAIL`, or `CANNOT VERIFY` with exact `file:line` or command output — never assume.**

## Steps
1. **Verify the 5 OWASP Request Gates** on every modified/exposed endpoint:
   1. Authentication verified before touching resources.
   2. Server-side authorization & ownership/tenant check (BOLA/IDOR prevention).
   3. Strict input schema validation (types, bounds, allowlists).
   4. Business invariants enforced atomically (transactions, idempotency, rate limits).
   5. Safe responses & logs (generic client errors, zero secrets/PII/stack traces).
2. **Check supply chain, secrets & data safety:**
   - Run [pr-health-check.ps1](../scripts/pr-health-check.ps1) or [pr-health-check.sh](../scripts/pr-health-check.sh).
   - Confirm `.env` untracked, production secrets externalized, lockfile committed, migrations additive & reversible, and outbound I/O has explicit timeouts.
3. **Evaluate the Release Gate (`docs/security-checklist.md`):**
   - **All Modes (Solo / Team / Enterprise):** Verify Essential Items `1–20`.
   - **Team (`mode: team`):** Also verify `E5–E6` (resilience/idempotency/`SIGTERM`, contracts, load baseline, runbook).
   - **Enterprise (`mode: enterprise`):** Also verify `E1–E4` (data classification/PII/KMS, SBOM/SCA/SAST, 40-char pinned CI action SHAs & `@sha256` images, immutable audit logs).
4. **Emit release verdict:**
   - Block release (`BLOCKED`) on **any** `FAIL` item; list fixes in priority order.
   - Assign an explicit owner + verification command for every `CANNOT VERIFY` item.

## Deep References (Load ONLY If Needed)
- OWASP Top 10:2025, 20-item gate, and compliance controls: [security-and-testing.md](../references/security-and-testing.md)
- Probes (`/healthz`/`/readyz`), SLOs, backups, and rollbacks: [operations-and-reliability.md](../references/operations-and-reliability.md)
