# Project Engineering Rules (AGENTS.md)

> Copy this file to your project root as `AGENTS.md` and fill in the `<placeholders>`.
> Works automatically with OpenAI Codex, Cursor, GitHub Copilot, Gemini CLI, Antigravity,
> Windsurf, and OpenCode. For Claude Code, also add `templates/CLAUDE.md` (`@AGENTS.md`).

## Overview
`<One-sentence description of the project and target users.>`
Read `docs/requirements.md` and `docs/architecture.md` before planning any feature.

## Commands
- Install: `<e.g. npm ci / flutter pub get / uv sync>`
- Dev: `<e.g. npm run dev / flutter run>`
- Full test suite: `<e.g. npm test / flutter test / pytest>` (run before every commit)
- Typecheck / Analyze: `<e.g. npm run typecheck / flutter analyze / mypy .>`
- Lint: `<e.g. npm run lint / ruff check .>`
- New migration: `<e.g. npm run migrate:new -- <name>>`

## Architecture Rules
- Organize code by feature/module under `<modules-or-features-path>`, not by file type.
- Strict layer boundaries: Entry/Route/UI → Schema Validation → Pure Domain/Service → Repository/Data.
- Business logic lives in services/pure functions with zero HTTP or UI framework imports.
- Queries live only in repository/data files and are always parameterized.
- Every query on user-owned data filters by the authenticated user's ID.
- Store monetary values as integer minor units (`bigint`-safe); use timezone-aware timestamps (`timestamptz`).
- Use the central typed error model (`400`, `401`, `403`, `404`, `409`, generic `500`); never swallow errors.
- Reference module for structure and conventions: `<path-to-reference-module>`.

## Working Agreements
- Plan first for non-trivial changes; list exact files to touch and what will NOT change before editing.
- Implement one small vertical slice at a time; stop and ask if another file must change.
- Search for existing helpers before creating new ones.
- Do not refactor, rename, or reformat code outside the current task.
- Do not add dependencies without asking and justifying them first.
- Never edit an already-applied migration or run ad hoc schema DDL; add a new numbered migration.
- Never read, print, log, or commit `.env` files, secrets, or sensitive personal data.

## Testing & Review
- Write tests from acceptance criteria (include permission, boundary, duplicate, and failure cases).
- Prefer real test dependencies over mocks; forbid mock-only assertions.
- Never edit or weaken an existing test to hide a bug.
- Use a fresh session or read-only reviewer for code review and security audits.
