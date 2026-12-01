# GitHub Copilot Instructions

Follow `AGENTS.md` at the repository root and the `clean-vibe-coding` skill
(`.github/skills/clean-vibe-coding/SKILL.md` or `.agents/skills/clean-vibe-coding/SKILL.md`).

Core rules:
- Plan first for non-trivial changes: list exact files to touch, edge cases, and what will not change.
- Keep diffs small and focused on one vertical slice; do not refactor unrelated code or add dependencies without asking.
- Separate entry/UI, schema validation, pure domain/service logic, and parameterized repository queries.
- Enforce authentication (401), authorization (403), and query-level ownership filtering (404) on the server.
- Write acceptance-driven tests (happy path, permissions, boundaries, failures) and never edit tests to hide bugs.
- Never read, log, or commit `.env` files or secrets.
