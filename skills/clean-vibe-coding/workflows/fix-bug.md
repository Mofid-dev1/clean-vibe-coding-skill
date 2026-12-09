# Workflow: Root-Cause Bug Fix & Incident Triage

Use when diagnosing errors, regressions, flaky tests, runtime crashes, or production incidents.

## Steps
1. **Reproduce first:** Capture the exact failing command, stack trace, or write a minimal failing test that reliably reproduces the bug before editing production code.
2. **Trace root cause (never guess):** Read the actual code path, logs, and data state. Identify *why* it fails — do not apply blind patches or suppress errors with empty `catch` blocks.
3. **Apply the minimal scoped fix:** Change only the lines required to resolve the root cause. Do not bundle unrelated refactors, dependency upgrades, or style sweeps.
4. **Verify thoroughly:**
   - Confirm the new reproduction test fails before the fix and passes after.
   - Run the full relevant test suite, typecheck, and linter.
   - Run [pr-health-check.ps1](../scripts/pr-health-check.ps1) or [pr-health-check.sh](../scripts/pr-health-check.sh).

## Mandatory Stop & Reset Guard
Stop immediately if **2 fix attempts fail** or the diff keeps expanding into unrelated files:
1. Check `git status` and revert tracked changes (`git restore .`; preview untracked files via `git clean -fdn` before deleting).
2. Re-read the error from scratch, narrow the hypothesis, and restart clean.

## Mode Delta
- **Solo (`mode: solo`):** Keep the regression test and commit with a clear root-cause message.
- **Team / Enterprise (`mode: team | enterprise`):** For production incidents, stabilize/rollback first, link the regression test in the PR, and write a concise blameless postmortem with concrete prevention actions.

## Deep References (Load ONLY If Needed)
- Production incidents, probes, SLOs, and blameless postmortems: [operations-and-reliability.md](../references/operations-and-reliability.md)
- Debugging anti-patterns and root-cause prompts: [prompts-and-antipatterns.md](../references/prompts-and-antipatterns.md)
