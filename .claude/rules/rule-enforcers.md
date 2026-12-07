# Every rule needs an enforcer (applies to every project)

Rules written only as prose get missed (the PR Audience box, Lighthouse before/after, ux docs). Rules with a mechanical check held (a PR-create hook, a `check` reminder, a measured target-size spec, a token lint rule).

- Each rule in a project's `CLAUDE.md` names its enforcer: a hook, lint rule, test or spec, CI check, or script. If there is none, mark it `advisory`.
- Prefer, in order: a test or lint that fails, a hook that blocks, a script that prints a reminder, prose.
- When a rule is missed twice, add the enforcer instead of rewording the rule.
- A new enforcer ships with a changelog line and lists the rule it guards.
- A guard that starts non-blocking names its exit in the workflow comment: the condition that makes it blocking, who flips it, and the date to look again. When the condition is met it flips in that same PR (iron-log 2026-10-26: pip-audit non-blocking until certifi was bumped, flipped the same day). A non-blocking guard with no named exit is a rule with no enforcer.
- A new guard (a lint, a name check, a CI gate) runs against the project's current state before it merges, to catch false positives: `dep-vet` first flagged every `@types/x` package as a lookalike (2026-10-21). Put the false-positive case in its test.
- A guard that passes without doing its work is a missing guard. A check that reviewed, tested or measured nothing fails, or says "did not run" or "invalid" where its reader looks; read a check's output before citing a green one (iron-log 2026-11-02: the `review` check passed in 7 s and posted no comment). `lighthouse.mjs` exits 2 when it audited nothing. Candidate enforcer: the review workflow comments "did not run" when its step succeeds but no summary comment was posted (today it reports only a failed step).
- Switching a guard off is a decision. The same day, add a `DECISIONS.md` row: the guard, why, what replaces it and when to look again; see the replacement produce real output before relying on it (iron-log 2026-11-01: the pre-push hook went off for flaky ports, and the review check named beside CI then passed without reviewing). A flaky guard gets switched off, so fix the flake first when that is cheap. Skipping a hook for one run is `test-run-protocol.md` rule 5.
- Keep a short "rule, enforcer" table in `CLAUDE.md` or the project's `ARCHITECTURE.md`.

Enforcer: advisory; checked when a project's `CLAUDE.md` is reviewed.
