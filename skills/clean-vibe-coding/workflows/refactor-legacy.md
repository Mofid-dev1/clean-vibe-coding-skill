# Workflow: Safe Refactor & Legacy Migration

Use when simplifying complex code, extracting shared modules, retiring dead code/feature flags, or replacing legacy subsystems. **Rule: never mix refactors with feature changes or schema migrations in the same PR.**

## Steps
1. **Lock current behavior first:** Before moving or rewriting code, verify characterization/integration tests cover existing inputs, outputs, and edge cases. Add missing tests first if coverage is thin.
2. **Plan atomic slices (`<= 250` LOC):** Keep each commit/PR behavior-preserving and independently revertible. Apply the Rule of Three before introducing new abstractions.
3. **Choose the right refactor tactic:**
   - **Local cleanup:** Flatten nesting (`<= 3` levels via guard clauses), keep functions single-purpose (~30–40 lines), delete dead/commented-out code promptly.
   - **Feature flag expiry:** Remove both the expired flag check and dead branch cleanly.
   - **Legacy replacement (Strangler Fig):** Place a thin routing seam → build 1 new tested slice behind it → shift traffic/verify parity → delete legacy path once traffic is 0%.
4. **Verify zero regressions:**
   - Run full test suite, typecheck, and linter.
   - Run [pr-health-check.ps1](../scripts/pr-health-check.ps1) or [pr-health-check.sh](../scripts/pr-health-check.sh) and confirm no accidental behavior or API contract drift.

## Mode Delta
- **Solo (`mode: solo`):** Keep commits separated (`refactor:` vs `feat:`) so `git revert` stays clean.
- **Team / Enterprise (`mode: team | enterprise`):** Open a dedicated refactor PR stating *"Zero intended behavior change"* in the Reviewer Focus Guide; add an ADR in `docs/decisions/` for subsystem replacements.

## Deep References (Load ONLY If Needed)
- Complexity limits, Strangler Fig, and tech-debt rules: [code-review-and-maintainability.md](../references/code-review-and-maintainability.md)
- Clean boundaries and modular monolith structure: [architecture-and-clean-code.md](../references/architecture-and-clean-code.md)
