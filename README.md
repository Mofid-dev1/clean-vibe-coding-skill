# Clean Vibe Coding Skill (v2.0 — Startup & Enterprise Edition)

[![CI](https://github.com/Mofid-dev1/clean-vibe-coding-skill/actions/workflows/ci.yml/badge.svg)](https://github.com/Mofid-dev1/clean-vibe-coding-skill/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-emerald.svg)](./LICENSE)

**AI speed with software engineering discipline — engineered for solo builders, fast-moving startups, and regulated enterprise teams across any AI coding agent and any tech stack.**

A universal, open-standard Agent Skill (`SKILL.md` + 7 focused progressive-disclosure reference guides + automated PR quality-gate scripts + ready-to-drop team templates + GitHub Actions CI + one-command installers) for **Antigravity**, **Claude Code**, **OpenAI Codex**, **Cursor**, **GitHub Copilot**, **Gemini CLI**, **OpenCode**, and **Windsurf**.

---

## Why Teams & Startups Adopt v2.0

| Pillar | What It Solves | Built-In Mechanism |
|---|---|---|
| **Higher Productivity** | Stops AI loops, rewrites, and context rot | 12-Step Loop, Stop/Reset triggers, Progressive Disclosure (`<=200`-line rules), 16 ready prompts |
| **3× Faster Code Reviews** | Eliminates 1,000-line rubber-stamped AI PRs | `<=250` LOC PR budget, Reviewer Focus Guide, Conventional Comments (`[BLOCKER]`..`[NIT]`), automated `pr-health-check` script |
| **Easier Maintenance** | Prevents architectural drift & duplicated logic | Modular monolith boundaries, 4-layer separation, stack playbooks (TS/Flutter/Python/Go), ADRs, Strangler-Fig & flag-expiry rules |
| **Enterprise Reliability & Security** | Closes BOLA, injection, outage & compliance gaps | 3-Tier Startup/Growth/Enterprise governance, OWASP Top 10:2025, 5 Request Gates, `/healthz` + `/readyz`, timeouts/idempotency, 20+6 item release gate |

---

## 3-Tier Adoption Model (Scale Without Bloat)

- **Tier 1 — Startup / Solo MVP (1–3 devs):** Spec + out-of-scope list, vertical slices (`<=250` LOC), schema constraints & migrations, 5 OWASP request gates, real-DB tests, `pr-health-check`, structured JSON logs + `/healthz` + outbound timeouts, tested backups.
- **Tier 2 — Growth Team (4–25 devs):** Adds PR template + Reviewer Focus Guide, Conventional Comments, `CODEOWNERS`, ADRs (`docs/decisions/`), centralized logs (`request_id`/`trace_id`) & RED metrics, `/readyz` checks, `Idempotency-Key` & `SIGTERM` shutdown, CI PR gate workflow.
- **Tier 3 — Enterprise / Regulated (26+ devs or SOC 2 / ISO 27001 / HIPAA / PCI):** Adds data classification & PII redaction, immutable audit logs, SBOM + SCA + SAST + pinned CI action SHAs, full OpenTelemetry + SLO burn-rate alerts, canary/rollback runbooks, and blameless postmortems.

---

## Supported Agents & Tools

| Agent / Tool | Global Skill Path | Project Skill Path | Standing Rules Template |
|---|---|---|---|
| **Antigravity** | `~/.gemini/config/skills/clean-vibe-coding/` | `.agents/skills/clean-vibe-coding/` | `templates/AGENTS.md` *(or `GEMINI.md`)* |
| **Claude Code** | `~/.claude/skills/clean-vibe-coding/` | `.claude/skills/clean-vibe-coding/` | `templates/CLAUDE.md` + `templates/AGENTS.md` |
| **OpenAI Codex** | `~/.codex/skills/clean-vibe-coding/` *(or `~/.agents/skills/`)* | `.agents/skills/clean-vibe-coding/` | `templates/AGENTS.md` |
| **Cursor** | `~/.cursor/skills/clean-vibe-coding/` | `.cursor/skills/clean-vibe-coding/` *(or `.agents/skills/`)* | `templates/cursor-rule.mdc` + `templates/AGENTS.md` |
| **GitHub Copilot** | `~/.copilot/skills/clean-vibe-coding/` | `.github/skills/clean-vibe-coding/` *(or `.agents/skills/`)* | `templates/copilot-instructions.md` + `templates/AGENTS.md` |
| **Gemini CLI** | `~/.gemini/skills/clean-vibe-coding/` | `.gemini/skills/clean-vibe-coding/` *(or `.agents/skills/`)* | `templates/AGENTS.md` *(or `GEMINI.md`)* |
| **OpenCode** | `~/.config/opencode/skills/clean-vibe-coding/` | `.opencode/skills/clean-vibe-coding/` *(or `.agents/skills/`)* | `templates/AGENTS.md` |
| **Windsurf / Cline / Aider** | `~/.agents/skills/clean-vibe-coding/` | `.agents/skills/clean-vibe-coding/` | `templates/AGENTS.md` |

---

## Quick Install

### Option 1: One-Command Installer Script (Recommended)

```bash
git clone https://github.com/Mofid-dev1/clean-vibe-coding-skill.git
cd clean-vibe-coding-skill
```

**Windows (PowerShell):**
```powershell
# Install globally for ALL supported agents:
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target all -Scope global

# Install for a single agent (antigravity | claude | codex | cursor | copilot | gemini | agents | opencode):
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target claude -Scope global

# Install into a team repository WITH enterprise templates (PR template, ADR, Security Checklist, CI gate):
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target all -Scope project -ProjectDir "C:\path\to\your-project" -WithTemplates
```

**macOS / Linux (Bash):**
```bash
chmod +x install.sh

# Install globally for ALL supported agents:
./install.sh --target all --scope global

# Install into a team repository WITH enterprise templates (non-destructive — skips existing files):
./install.sh --target all --scope project --project-dir /path/to/your-project --with-templates
```

### Option 2: Agent Skills CLI (`npx skills`)

```bash
npx skills add Mofid-dev1/clean-vibe-coding-skill
```

---

## Automated PR Health Check (Local & CI)

Run the included zero-dependency quality gate before opening any PR (or wire `templates/ci-quality-gate.yml` into GitHub Actions):

**Windows (PowerShell):**
```powershell
powershell -ExecutionPolicy Bypass -File .\skills\clean-vibe-coding\scripts\pr-health-check.ps1 -BaseRef main
```

**macOS / Linux (Bash):**
```bash
./skills/clean-vibe-coding/scripts/pr-health-check.sh --base main
```

What it automatically checks:
- **PR Diff Budget:** `<=250` LOC PASS · `251–400` WARN · `>400` split recommended (`--strict` fails CI).
- **Immutable Migrations:** fails if any existing migration under `migrations/` or `db/migrations/` was modified or deleted.
- **Secrets & `.env` Guard:** fails on tracked `.env` files or high-confidence secret/private-key patterns.
- **Dependency Audit Trigger:** flags changes to `package.json`, `pubspec.yaml`, `pyproject.toml`, `go.mod`, `Cargo.toml`.
- **AI Diff Smells & Test Hygiene:** flags newly added `console.log`, `debugger`, `dangerouslySetInnerHTML`, `eval(`, empty `catch`, `: any`, and deleted test assertions.

---

## Repository Layout

```text
clean-vibe-coding-skill/
├── README.md
├── LICENSE
├── .gitignore
├── .gitattributes
├── install.ps1                                       # Windows multi-agent + templates installer
├── install.sh                                        # macOS / Linux multi-agent + templates installer
├── .github/workflows/ci.yml                          # Self-testing CI for this repository
├── templates/
│   ├── AGENTS.md                                     # Universal project standing rules
│   ├── CLAUDE.md                                     # Claude Code wrapper (@AGENTS.md)
│   ├── cursor-rule.mdc                               # Cursor rule template
│   ├── copilot-instructions.md                       # GitHub Copilot instructions
│   ├── pull_request_template.md                      # AI-aware PR template + Reviewer Focus Guide
│   ├── ADR_TEMPLATE.md                               # 1-page Architecture Decision Record
│   ├── SECURITY_CHECKLIST.md                         # 20 Essential + 6 Enterprise release gate items
│   └── ci-quality-gate.yml                           # Drop-in GitHub Actions PR gate workflow
└── skills/
    └── clean-vibe-coding/
        ├── SKILL.md                                  # Core skill & 3-Tier / 12-Step command center
        ├── scripts/
        │   ├── pr-health-check.ps1                   # Windows PR diff & safety gate
        │   ├── pr-health-check.sh                    # macOS / Linux / CI PR diff & safety gate
        │   ├── validate-skill.ps1                    # Skill integrity validator (Windows)
        │   └── validate-skill.sh                     # Skill integrity validator (Unix/CI)
        └── references/
            ├── architecture-and-clean-code.md        # Requirements, architecture, clean code, context
            ├── code-review-and-maintainability.md    # PR budgets, Conventional Comments, AI smells, tech debt
            ├── database-engineering.md               # Constraints, ON DELETE audits, migrations, job queues
            ├── security-and-testing.md               # OWASP Top 10:2025, Enterprise compliance, test pyramid
            ├── operations-and-reliability.md         # 3-Tier matrix, observability, probes, resilience, SRE
            ├── stack-playbooks.md                    # TypeScript/Node, Flutter/Dart, Python, Go playbooks
            └── prompts-and-antipatterns.md           # 20 anti-patterns & 16 reusable prompts
```

---

## Usage Examples

- *"Use clean-vibe-coding to plan a subscription-cancellation feature — do not write code yet."*
- *"Draft an ADR using clean-vibe-coding comparing SQL lease queues vs. Redis for email retries."*
- *"Review my current git diff with fresh eyes using Conventional Comments (`[BLOCKER]`/`[MAJOR]`/`[NIT]`)."*
- *"Run the pre-deployment release gate against `docs/security-checklist.md` and report PASS / FAIL / CANNOT VERIFY with evidence."*

---

## Open Standards & References

- [Agent Skills Open Format](https://agentskills.io/) & [AGENTS.md Open Specification](https://agents.md/)
- [OWASP Top 10](https://owasp.org/www-project-top-ten/), [OWASP API Security Top 10](https://owasp.org/API-Security/), [OWASP ASVS](https://owasp.org/www-project-application-security-verification-standard/) & [Cheat Sheet Series](https://cheatsheetseries.owasp.org/)
- [Google Engineering Practices — Code Review Guidelines](https://google.github.io/eng-practices/review/) & [Conventional Comments](https://conventionalcomments.org/)
- [Martin Fowler — Architecture, Refactoring, Testing & Evolutionary Database Design](https://martinfowler.com/)
- [OpenTelemetry](https://opentelemetry.io/) & [The Twelve-Factor App](https://12factor.net/)

## License

MIT License — see [LICENSE](./LICENSE).
