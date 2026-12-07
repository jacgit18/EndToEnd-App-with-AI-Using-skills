---
name: spec-drift-gate
description: Gate before substantial multi-file or multi-session AI-assisted builds with no written spec, plus mid-build drift checkpoints. Triggers: "make me a dashboard", "ready to merge / shipped?" on a spec-gated build, vague one-line build asks. Not a one-shot, `design-scoping`, `ambiguity-gate`, `change-surface-audit`, `incremental-build-pacing`, or an untested idea (`idea-to-first-test`); settled-spec slices go to `spec-executor`. Not `feature-brief` (planning one feature before the build).
---

# Spec Drift Gate

Long AI-assisted builds fail less often from a wrong first answer than from a slow, unnoticed drift away from what was actually asked — a scope that grows one "while I'm in here" at a time, a tradeoff that gets asserted in the final answer but was never actually weighed, a plan that existed in someone's head at the start of session one and nowhere in writing by session four. This skill forces the plan into writing before code starts, and checks the build against it as it goes — instead of only ever checking the most recent message.

## Step 1 — Does the gate apply?

| Situation | What to do |
|---|---|
| A single, fully-specified request — the request itself is the spec | Skip this skill. Do not manufacture a spec document for "add a null check here." |
| A request to design, architect, or redesign a whole system | `design-scoping` owns that front door. Once its scope statement is settled, treat it as this skill's Step 2 items 1 and 3 (problem framing, scope boundary) satisfied — but items 2, 4 and 6 (tradeoffs actually weighed, a controlled-experiment slice, the decision register — seeded from its "Acknowledged, deferred" line) are not design-scoping's job and are still required before moving to Step 3. |
| Substantial implementation about to start — multiple files, multiple turns, or multiple sessions expected — and no written spec exists | Continue to Step 2. |
| Mid-build: a new phase is starting, a session is resuming after a gap, or a proposed action touches something the original spec never mentioned | Skip to Step 4. |
| Mid-build: a PR or slice is ready to merge, or is being called "done" / "shipped" | Step 4b. |
| Mid-build: the user wants the remaining slices delivered slowly / file by file to learn the codebase | Hand the *delivery* to `incremental-build-pacing` once a slice is named; the spec and the Step 4 drift checks stay here. |

## Step 2 — The gate: refuse to start writing code until a spec exists

Before touching a file, get these stated — draft them from context and confirm with the user rather than silently skipping, the same "state it back, don't invent it unchallenged" discipline other gates in this catalog use:

1. **Problem framing** — what problem, for whom, in a sentence or two. Not the request restated; the actual need behind it.
2. **Tradeoffs actually considered** — at least one real alternative named and why it lost. A tradeoff that shows up for the first time in the finished answer, never having been weighed against anything, is a rationalization, not a decision.
3. **Scope boundary** — explicit in-scope *and* explicit out-of-scope. The out-of-scope line is the one that gets skipped, and it is the one that actually stops drift later — "in scope" alone doesn't bound anything.
4. **A controlled-experiment slice**, when the approach is genuinely uncertain or the infrastructure commitment is heavy — scope a narrow, cheap-to-discard first slice (just the read path, just one component, just the frontend piece) to learn real system behavior before committing to the full build. Skip this for routine, well-understood work — not every change needs a spike.
5. **Reconciliation invariant**, when the build displays a total, balance or count derived from other data — state the equality that must hold (e.g. "dashboard net equals the sum of the transactions list") and make it the first slice's test, so a wrong definition fails on the cheapest slice.
6. **Decision register** — every requirement marked *decided*, *assumed* (default stated), or *deferred until something is built* (and what will settle it), with the one-way doors flagged (see Step 2a). An assumed one-way door is confirmed before code (under "just build it", it heads the assumptions list instead); a deferred one-way door becomes the item 4 slice or a Step 3 tripwire, built cheap to discard. An assumed two-way door can ride. Small builds: a few lines.
7. **PR overlap table**, when the build will ship as 2+ PRs: list the files each PR touches. PRs that share a file (Dockerfile, compose, CI config, lockfiles) merge one after the other; work that only shares a file branches from `main` and is built in parallel, while work that depends on an open PR's code is built on its tip and opens its PR against `main` after that merges (no PR opened against another PR's branch); PRs sharing no file run in parallel; repo-wide hygiene (untracking files, mass renames, formatter runs) lands first as its own PR. Write the table as a touch map (task, files created or modified, shared files, wave) and put any shared type, route or table in its own first PR so the later tasks consume it in parallel (`parallel-agent-structure.md`); at each checkpoint compare `git diff --name-only` with the map.

Write it down — a markdown file, or at minimum a stated block in the conversation the user can point back to. This is the artifact Step 4 checks against; without it, Step 4 has nothing to compare.

## Step 2a — When context doesn't supply the spec: run a scoped extraction interview

If the request is a one-liner, or the items above can't be drafted honestly from what's on the table, interview for them — don't guess, and don't start building to find out.

- **Batch, don't barrage.** 2–3 rounds of 4–6 numbered questions, not fifteen at once. Round 1 is fundamentals (the problem, who it's for, must-haves vs. explicitly out); later rounds drill into what those answers exposed. You can't ask a sharp edge-case question before you know what the thing is.
- **Order by cost of being wrong.** After round 1's fundamentals, ask the one-way doors first and in depth: data model and identity, money and rounding, who owns which data, auth and multi-user, how history and corrections are kept, anything an outside system or user will depend on. Two-way doors (layout, labels, copy, colours) get a stated default, not a question. Stop when every open item left is cheap to change; an unknown that only building will reveal goes in the register as deferred, not into another round. If the user asks for exhaustive questioning, list the two-way defaults in one block for them to overturn.
- **Ask why for each business rule that sits on a one-way door** — folded into that rule's question, not a separate one. Record the intent next to the rule ("refunds net against the original month, because the dashboard reports cash spent per month"). When the rule changes later, the intent says what must still hold.
- **Every question must be able to change the build.** If you'd do the same thing regardless of the answer, cut it. (A rule's why counts: it says what must still hold when the rule changes.) Never ask what the conversation, the files, or memory already answered.
- **Probe across:** what triggered the request and what success looks like in the user's own words; audience and context of use; scope in *and* explicitly out; constraints (deadline, stack, brand, platform, integrations); where data comes from and real examples; business rules (invariants, corrections and reversals, time zones, rounding, concurrent edits); edge cases and failure states; taste references; whether it's one-off or maintained; and what would make them reject the result on delivery — that last one is often the most revealing.
- **Adapt depth to stakes.** A throwaway script needs a few questions; a client-facing build needs the full pass.
- **If the user says "just build it":** don't gatekeep. Compress to the 3 questions whose answers would most change the outcome, say you'll proceed on stated assumptions, and if they decline even those, build immediately with every assumption listed at the top of the deliverable so a wrong guess is visible and cheap to fix.

Feed the answers straight into the Step 2 spec block, confirm it, then continue. Once that spec exists, don't re-interview the same build — later revisions get at most one or two clarifying questions, and a contradiction with the spec is a Step 4 decision, not a fresh interview.

## Step 3 — Precision instruction

Once the spec is settled, the next instruction should be scoped to one slice of it — the next concrete step on the map, not "now build all of it." A spec describes the destination; a precision instruction is the next move toward it.

**Name the tripwires with the slice.** Decision density often only shows up mid-build, so state
up front what discovery should stop the work and go back to the user instead of getting a
default picked silently — a schema or key other things build on, a nullable/required or
lifecycle choice the spec's rules don't settle, retention / audit / PII handling, a term the
business hasn't defined. Two or three lines; they ride along in the slice brief (including a
`spec-executor` brief, Step 3a), and a tripped one is a Step 4 amend-or-pull-back decision.

## Step 3a — Execution handoff, when the slice warrants running unattended

Most slices just get built inline, in the same conversation — that's still the default. Consider handing a slice to the `spec-executor` subagent (`.claude/agents/spec-executor.md`, background, worktree-isolated; if that file is absent in this checkout, build the slice inline or use a general-purpose Agent with `isolation: "worktree"` and the same three-part brief) instead when the slice is substantial enough to run unattended and doesn't need turn-by-turn judgment calls: a well-bounded chunk of a multi-phase build, a controlled-experiment slice from Step 2 item 4, or a slice starting after the user has stepped away and won't be available to answer questions mid-build.

Brief the subagent with exactly three things: the written spec, the precision instruction for this one slice, and the worktree to run in. Nothing else — a spec-executor that has to guess at scope is the exact failure this skill exists to prevent, just relocated into an agent instead of a foreground conversation. The subagent commits its own work in the worktree but does not merge or push; it reports back what it did, what it flagged as out-of-spec, and what it thinks the next slice is — treat that report as input to Step 4, not as a merge-ready result. A request to run some slices on a cheaper model is `model-routing-decision` In-session mode, and the named agent's own model still wins over a tier guess.

Don't reach for this by default. A slice small enough to finish in the current conversation, or one where the next move genuinely depends on a judgment call only the user can make, stays inline.

## Step 4 — Drift check at each checkpoint

At a checkpoint, diff the proposed or actual work against the written spec:

- **Inside the stated scope?** Proceed.
- **Not in the spec?** This is a decision, not a default. Say so out loud, and do one of two things — never neither:
  - **Amend the spec** — write down what's expanding and why the boundary is moving. If the amendment changes something that already works, record its behavior **before → after**, and once it lands confirm the "after" by observing it, not by rereading the diff.
  - **Pull back** to what was actually scoped.

Never silently expand ("while I'm in here, I'll also...") without naming that it's happening. A silent expansion is exactly the failure this step exists to catch.

**A `spec-executor` report is a checkpoint, not an approval.** Run the same diff against it: check its "still in scope" claim against the actual spec rather than trusting the subagent's own assessment, and treat every "flagged — not in spec" item as a real Step 4 decision (amend or pull back) — the subagent surfaces drift, it doesn't resolve it.

## Step 4b — E2E verification before "shipped" or merge

When a PR or slice is ready to merge, run this checkpoint: **was the feature's actual behavior observed?**

For **UI features:** Tested in a real browser (not just test runner). Name the route, the action, the observable result. A green e2e run in a real browser that exercises that route and action counts.

For **multi-client features:** Behavior tested with the intended concurrency (two browser tabs, simulated parallel writes). If property cases exist (from the spec or `test-case-discovery`: idempotence, commutativity, "undo restores exactly"), at least one was run against the real app, by hand or as an e2e test, not only as a unit test.

For **data invariants:** If the spec's Step 2 item 5 named a reconciliation invariant (dashboard total = sum of items), verify it still holds after the feature runs. Before and after counts should match the stated equation.

For **integrations:** Tested against the real service, not a mock (or if a mock, verified against the real service separately).

For **tripwires from Step 3:** Any discovery tripwire (nullable/required choice, retention rule, PII handling) was resolved and verified, not deferred.

**If any is unchecked:** Either complete the verification now (the cost of a 15-minute manual test is smaller than a bug in production) or open an issue marked "E2E verification needed" and link it in the PR. Don't mark "shipped" if the behavior was never observed.

**Example:** Feature is "sync items across clients." Reconciliation invariant: "total items = sum of non-deleted items."
```
- [ ] Opened app in two browsers, edited item in both simultaneously
- [ ] Refreshed both — same state (conflict resolved correctly)
- [ ] Counted: 12 total, 1 deleted, 11 non-deleted. Invariant holds.
- [ ] Result: PASS, ship it.
```

**A pre-authorized `land.sh` merge does not skip this.** On a spec-gated build, "verified" means 4b passed or the PR says "E2E verification needed".

## Red flags — this gate is not doing its job

- Multi-file or multi-session work started with no spec anyone could point back to.
- A tradeoff appears in the final answer that was never actually weighed against an alternative.
- Only "in scope" was ever stated — "out of scope" never got a line.
- A later action touches something the spec never mentioned, and nobody flagged it.
- The spec was written once at the start and never looked at again across multiple sessions or phases.
- A controlled experiment was skipped on a genuinely uncertain approach in favor of building the whole thing at once and finding out later.
- "It's basically the same thing" is used to fold a new piece of work into an already-approved scope instead of naming it as an amendment.
- A `spec-executor` report on a nontrivial slice has nothing in its "flagged — not in spec" section and that absence is trusted at face value instead of being checked.
- A `spec-executor` result got merged or pushed on the strength of the subagent's own report, with no Step 4 diff performed by whoever's reviewing it.
- A PR is called "shipped" but only added tests or docs; the behavior was never observed. Check the feature exists before calling it done.
- E2E verification was skipped ("tests pass so we're good") on a feature with concurrent writes, data invariants, or property-based logic. Step 4b exists to catch this.

## Routing boundaries (full)

- Triggers on vague one-line build requests too ("make me a dashboard", "write me a script that…") — a detailed-looking request is not the same as a written spec, and Step 2a runs a short scoped interview to draft one; a whole-system one-liner ("build an app for my gym") still goes to design-scoping first per Step 1, and Step 2a only adds the build-level spec afterward.
- Not system-design specifically — purpose/audience/functional/non-functional numeric targets for a whole system is `design-scoping`'s front door; this skill treats a settled design-scoping scope statement as an equivalent input and doesn't re-gate it, but still wants the build-level spec (tradeoffs actually weighed, an explicit out-of-scope line, a controlled-experiment slice) once implementation starts.
- Not a one-shot "which reading did you mean" check (which of several readings the user meant) on a single request — `ambiguity-gate` (resolve the reading first; once intent is settled as "build this multi-step thing," this skill's spec requirement applies next, not a second clarifying question).
- Not auditing the blast radius of one already-decided change against the existing codebase's dependents — `change-surface-audit` (this skill audits the build against its OWN stated plan over time, not the codebase against a proposed change).
- Not the end-of-session context dump — `session-handoff` (this skill's spec is what a handoff should point back to, not a replacement for writing one).
- Not a "walk me through it / I've never done this" setup or procedure the user will perform and repeat themselves — that's `learning-gate` → `guided-walkthrough.md`; this gate resumes only if the task grows into an unattended multi-file or multi-session build.
- Not the delivery cadence of an already-specced build — one file at a time, paced to comprehension so the user learns the codebase — that's `incremental-build-pacing`, which starts only once this gate has settled the spec and named a slice; scope and the Step 4 drift checks stay here, that skill only sequences and explains the increments.
- Not for choosing a build's technologies out loud with tradeoffs and an ADR (`tech-decision-walkthrough`) -- settle the stack there, then spec here; not for a per-file orientation doc after files are created (`codebase-file-orientation`); not for a user stuck before starting anything (`entry-point-first`) -- a stalled start gets one low-resistance rep, not a spec interview.
- Adding one restated requirement or constraint to a spec that already exists ("put that in the spec", "I keep repeating this") is `context-promotion` (slash-only: suggest `/context-promotion`); this skill drafts and enforces a spec for a new multi-file build, and `context-promotion` hands over to it when no spec exists and the feature is a build.
- Not for checking whether a repo's own docs, ADRs or CI claims are still true, or whether its build and tests actually run (`repo-reality-audit`); that is a read-only whole-codebase check, not this skill's job.
