# Clean Vibe Coding Skill

AI speed with software engineering discipline.

A stack-agnostic agent skill (`SKILL.md` + progressive-disclosure reference guides) that keeps AI-assisted development structured, reviewable, tested, and secure across any language or framework (Flutter/Dart, TypeScript/Node, Python, Go, and more).

## What This Skill Enforces

- **Spec-First Planning:** Clear user stories, Given/When/Then acceptance criteria, explicit out-of-scope lists, and a 7-category edge-case check before writing code.
- **Small Vertical Slices:** One focused, reviewable change and one commit per slice — never an unreviewable multi-feature dump.
- **Clean Architecture & Code Hygiene:** Modular monolith defaults, feature-based folder layout, strict layer separation (entry → validation → domain/service → repository), central typed errors, and YAGNI guardrails.
- **Database Integrity:** Schema-first design, referential integrity with audited `ON DELETE` paths, overflow-safe integer money (`bigint`), numbered immutable migrations (4-step expand/contract), atomic transactions, and lease-based SQL job queues.
- **OWASP-Aligned Security:** Five ordered request gates, OWASP Top 10:2025 & API Security Top 10 checks, Argon2id password hashing, account + IP rate limiting, hardened sessions, exact-match SQL allowlists, and a 20-item pre-deployment gate.
- **Meaningful Testing & Role Separation:** Acceptance-driven tests against real dependencies (no mock-only assertions), purposeful mutation checks, and fresh-context read-only code & security reviews.

## Repository Layout

```text
clean-vibe-coding-skill/
├── README.md
├── LICENSE
├── .gitignore
└── skills/
    └── clean-vibe-coding/
        ├── SKILL.md
        └── references/
            ├── architecture-and-clean-code.md
            ├── database-engineering.md
            ├── security-and-testing.md
            └── prompts-and-antipatterns.md
```

## Installation

### Antigravity — Global (all projects)

**Windows (PowerShell):**
```powershell
New-Item -ItemType Directory -Force "$HOME\.gemini\config\skills" | Out-Null
Copy-Item -Recurse -Force ".\skills\clean-vibe-coding" "$HOME\.gemini\config\skills\clean-vibe-coding"
```

**macOS / Linux:**
```bash
mkdir -p ~/.gemini/config/skills
cp -r ./skills/clean-vibe-coding ~/.gemini/config/skills/clean-vibe-coding
```

### Antigravity — Single Workspace (shared via Git)

Copy `skills/clean-vibe-coding` into your project's `.agents/skills/` directory:

**Windows (PowerShell):**
```powershell
New-Item -ItemType Directory -Force ".\.agents\skills" | Out-Null
Copy-Item -Recurse -Force "<path-to-repo>\skills\clean-vibe-coding" ".\.agents\skills\clean-vibe-coding"
```

**macOS / Linux:**
```bash
mkdir -p .agents/skills
cp -r <path-to-repo>/skills/clean-vibe-coding .agents/skills/clean-vibe-coding
```

### Other Coding Agents

The skill follows the standard `SKILL.md` + `references/` progressive-disclosure layout and works alongside `AGENTS.md`, `GEMINI.md`, or `CLAUDE.md` in tools such as Claude Code (`.claude/skills/`), Cursor, OpenAI Codex, and Gemini CLI.

## Usage Examples

Once installed, the agent activates the skill automatically when relevant, or you can reference it directly:

- *"Plan a new feature for order cancellation using clean-vibe-coding — do not write code yet."*
- *"Design the PostgreSQL schema and numbered migration for user subscriptions."*
- *"Review my current git diff with fresh eyes for bugs, missing authorization, and weak tests."*
- *"Run the pre-deployment security gate checklist and report PASS / FAIL / CANNOT VERIFY with evidence."*

## Open Standards & References

This skill is grounded in public engineering standards and official documentation:

- [OWASP Top 10](https://owasp.org/www-project-top-ten/) & [OWASP API Security Top 10](https://owasp.org/API-Security/)
- [OWASP ASVS](https://owasp.org/www-project-application-security-verification-standard/) & [OWASP Cheat Sheet Series](https://cheatsheetseries.owasp.org/)
- [Martin Fowler — Architecture, Testing & Evolutionary Database Design](https://martinfowler.com/)
- [Google Engineering Practices — Code Review Guidelines](https://google.github.io/eng-practices/review/)
- [The Twelve-Factor App](https://12factor.net/)
- [AGENTS.md Open Specification](https://agents.md/)

## License

MIT License — see [LICENSE](./LICENSE).
