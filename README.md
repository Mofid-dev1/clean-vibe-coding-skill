# Clean Vibe Coding Skill

**AI speed with software engineering discipline — works with any AI coding agent and any tech stack.**

A universal, open-standard Agent Skill (`SKILL.md` + progressive-disclosure reference guides + cross-agent rule templates + one-command installers) designed for **Claude Code**, **OpenAI Codex**, **Antigravity**, **Cursor**, **GitHub Copilot**, **Gemini CLI**, **OpenCode**, **Windsurf**, and any tool supporting `SKILL.md` or `AGENTS.md`.

---

## Supported Agents & Tools

| Agent / Tool | Global Skill Path | Project Skill Path | Project Rules Template |
|---|---|---|---|
| **Claude Code** | `~/.claude/skills/clean-vibe-coding/` | `.claude/skills/clean-vibe-coding/` | `templates/CLAUDE.md` + `templates/AGENTS.md` |
| **OpenAI Codex** | `~/.codex/skills/clean-vibe-coding/` *(or `~/.agents/skills/`)* | `.agents/skills/clean-vibe-coding/` | `templates/AGENTS.md` |
| **Antigravity** | `~/.gemini/config/skills/clean-vibe-coding/` | `.agents/skills/clean-vibe-coding/` | `templates/AGENTS.md` *(or `GEMINI.md`)* |
| **Cursor** | `~/.cursor/skills/clean-vibe-coding/` | `.cursor/skills/clean-vibe-coding/` *(or `.agents/skills/`)* | `templates/cursor-rule.mdc` + `templates/AGENTS.md` |
| **GitHub Copilot** | `~/.copilot/skills/clean-vibe-coding/` | `.github/skills/clean-vibe-coding/` *(or `.agents/skills/`)* | `templates/copilot-instructions.md` + `templates/AGENTS.md` |
| **Gemini CLI** | `~/.gemini/skills/clean-vibe-coding/` | `.gemini/skills/clean-vibe-coding/` *(or `.agents/skills/`)* | `templates/AGENTS.md` *(or `GEMINI.md`)* |
| **OpenCode** | `~/.config/opencode/skills/clean-vibe-coding/` | `.opencode/skills/clean-vibe-coding/` *(or `.agents/skills/`)* | `templates/AGENTS.md` |
| **Windsurf / Cline / Aider / Others** | `~/.agents/skills/clean-vibe-coding/` | `.agents/skills/clean-vibe-coding/` | `templates/AGENTS.md` |

---

## What This Skill Enforces

- **Spec-First Planning:** User stories, Given/When/Then acceptance criteria, explicit out-of-scope lists, and a 7-category edge-case check before writing code.
- **Small Vertical Slices:** One focused, reviewable change and one commit per slice — never an unreviewable multi-feature dump.
- **Clean Architecture & Code Hygiene:** Modular monolith defaults, feature-based layout, strict layer separation (entry → validation → domain/service → repository), central typed errors (`400`/`401`/`403`/`404`/`409`/`500`), and YAGNI guardrails.
- **Database Integrity:** Schema-first constraints, audited `ON DELETE` chains, overflow-safe integer money (`bigint`), `LEFT JOIN` + `COALESCE` totals, numbered immutable migrations (4-step expand/contract), atomic transactions, and lease-based SQL job queues.
- **OWASP-Aligned Security:** Five ordered request gates, OWASP Top 10:2025 & API Security Top 10 checks, Argon2id hashing, account + IP rate limiting, hardened sessions, exact-match SQL allowlists, bodyless-safe JSON middleware, and a 20-item pre-deployment gate.
- **Meaningful Testing & Role Separation:** Acceptance-driven tests against real dependencies (no mock-only assertions), purposeful mutation checks, and fresh-context read-only code & security reviews.

---

## Quick Install

### Option 1: One-Command Installer Script (Recommended)

Clone the repository once:
```bash
git clone https://github.com/Mofid-dev1/clean-vibe-coding-skill.git
cd clean-vibe-coding-skill
```

**Windows (PowerShell):**
```powershell
# Install globally for ALL supported agents:
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target all -Scope global

# Or install for a single agent (antigravity | claude | codex | cursor | copilot | gemini | agents | opencode):
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target claude -Scope global
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target codex -Scope global

# Or install into a specific project workspace:
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target all -Scope project -ProjectDir "C:\path\to\your-project"
```

**macOS / Linux (Bash):**
```bash
chmod +x install.sh

# Install globally for ALL supported agents:
./install.sh --target all --scope global

# Or install for a single agent (antigravity | claude | codex | cursor | copilot | gemini | agents | opencode):
./install.sh --target claude --scope global
./install.sh --target codex --scope global

# Or install into a specific project workspace:
./install.sh --target all --scope project --project-dir /path/to/your-project
```

### Option 2: Agent Skills CLI (`npx skills`)

If you use the open Agent Skills CLI:
```bash
npx skills add Mofid-dev1/clean-vibe-coding-skill
```

### Option 3: Manual Copy (Per Agent)

Copy `skills/clean-vibe-coding` into the path for your tool from the table above. Examples:

- **Claude Code (global):** `cp -r skills/clean-vibe-coding ~/.claude/skills/clean-vibe-coding`
- **OpenAI Codex (global):** `cp -r skills/clean-vibe-coding ~/.codex/skills/clean-vibe-coding`
- **Antigravity (global):** `cp -r skills/clean-vibe-coding ~/.gemini/config/skills/clean-vibe-coding`
- **Universal workspace (Codex, Antigravity, Cursor, Copilot, OpenCode):** `cp -r skills/clean-vibe-coding .agents/skills/clean-vibe-coding`

---

## Optional Project Rule Templates (`templates/`)

To give any agent standing project-specific rules alongside the skill, copy the templates you need into your repository root:

- **Universal (Codex, Cursor, Copilot, Gemini CLI, Antigravity, Windsurf, OpenCode):** copy `templates/AGENTS.md` → `./AGENTS.md` and fill in your project commands.
- **Claude Code:** also copy `templates/CLAUDE.md` → `./CLAUDE.md` (automatically imports `@AGENTS.md` with zero duplication).
- **Cursor:** optionally copy `templates/cursor-rule.mdc` → `./.cursor/rules/clean-vibe-coding.mdc`.
- **GitHub Copilot:** optionally copy `templates/copilot-instructions.md` → `./.github/copilot-instructions.md`.

---

## Repository Layout

```text
clean-vibe-coding-skill/
├── README.md
├── LICENSE
├── .gitignore
├── install.ps1                                 # Windows PowerShell multi-agent installer
├── install.sh                                  # macOS / Linux multi-agent installer
├── templates/
│   ├── AGENTS.md                               # Universal project rules template
│   ├── CLAUDE.md                               # Claude Code wrapper (@AGENTS.md)
│   ├── cursor-rule.mdc                         # Cursor rule template
│   └── copilot-instructions.md                 # GitHub Copilot instructions template
└── skills/
    └── clean-vibe-coding/
        ├── SKILL.md                            # Core skill instructions & 12-step loop
        └── references/
            ├── architecture-and-clean-code.md  # Requirements, architecture, clean code, context
            ├── database-engineering.md         # Schema, constraints, migrations, job queues
            ├── security-and-testing.md         # OWASP, 5 gates, testing, 20-item deploy gate
            └── prompts-and-antipatterns.md     # 17 anti-patterns & 12 reusable prompts
```

---

## Usage Examples

Once installed, the agent activates `clean-vibe-coding` automatically when relevant, or you can invoke it explicitly:

- *"Use clean-vibe-coding to plan a new order-cancellation feature — do not write code yet."*
- *"Design the PostgreSQL schema and numbered migration for user subscriptions."*
- *"Review my current git diff with fresh eyes for bugs, missing authorization, and weak tests."*
- *"Run the pre-deployment security gate checklist and report PASS / FAIL / CANNOT VERIFY with evidence."*

---

## Open Standards & References

Grounded in public engineering standards and official documentation:

- [Agent Skills Open Format](https://agentskills.io/) & [AGENTS.md Open Specification](https://agents.md/)
- [OWASP Top 10](https://owasp.org/www-project-top-ten/) & [OWASP API Security Top 10](https://owasp.org/API-Security/)
- [OWASP ASVS](https://owasp.org/www-project-application-security-verification-standard/) & [OWASP Cheat Sheet Series](https://cheatsheetseries.owasp.org/)
- [Martin Fowler — Architecture, Testing & Evolutionary Database Design](https://martinfowler.com/)
- [Google Engineering Practices — Code Review Guidelines](https://google.github.io/eng-practices/review/)
- [The Twelve-Factor App](https://12factor.net/)

## License

MIT License — see [LICENSE](./LICENSE).
