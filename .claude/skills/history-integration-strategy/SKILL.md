---
name: history-integration-strategy
description: Gate for HOW to fold one branch into another (merge commit, fast-forward, squash-merge, rebase) or bring a branch up to date with trunk; withholds the recommendation until five facts are stated. Fires on "merge or rebase", "squash or merge this PR", "my branch is behind main — merge or rebase". NOT `commit-and-push` (stages/commits/pushes), NOT `learning-gate` (conceptual explainer). Also queued-PR order and conflict triage.
---

# History integration strategy

The failure this prevents: reaching for a default — always squash, always rebase, always a
merge commit — without checking the two or three facts that actually decide it, and in the
worst case **rewriting commits other people have already pulled**. "Squash it" is wrong when
a branch holds three separately revertible changes; "rebase onto main" is wrong when the
branch is shared; a merge commit is noise for a one-line fix.

This is a **gate**. When someone asks "merge, squash, or rebase?", it does not answer until
the deciding facts are stated. Once they are, it gives one recommendation with the reason,
not a survey of all options.

## When to use

- "I'm about to merge this PR — squash, rebase, or merge commit?"
- "My feature branch is 20 commits behind main. Merge main in, or rebase?"
- "Should I clean up / squash these WIP commits before merging?"
- "Do we want a merge commit here or a fast-forward?"
- "What's the right way to get this long-lived branch back in sync?"
- "In what order should I land these 5 open PRs?" — skip the five-fact precondition (it picks the method, not the order); go to Queued PRs.

## Out of scope — hand these off

- **Staging, writing the commit message, pushing** — that's `commit-and-push`. It stops
  after `git push` and explicitly defers the integration-strategy choice to this skill;
  this skill decides the method and hands back. **Order:** when cleanup is wanted, this gate runs
  *before* the push — once `commit-and-push` has pushed, Q1 ("already published") flips to yes
  and rules out local rewrites.
- **Guessing at merge-conflict resolutions** — only the triage below is allowed (lockfiles, purely additive hunks). Anything else: stop and report, same as `commit-and-push`.
- **Walking an interactive rebase / history surgery step by step** — this skill picks
  *rebase vs merge vs squash*; it does not narrate `rebase -i`, `reflog` recovery, or
  `filter-repo`. Once the strategy is chosen, executing it is ordinary work.
- **"Explain how rebase differs from merge" with nothing concrete to integrate** — that's a
  learning request; `learning-gate` sets the ceiling. This skill needs a real branch and a
  real target.
- **Which branch, or which direction** is unclear — `ambiguity-gate` first. This skill
  assumes you know what you're integrating into what.
- **`problem-solving-gates` Options Generator** — the integration options are a fixed set of
  four (merge commit / fast-forward / squash / rebase), not an open design space, so its
  "list your own candidate options and a leaning first" rep doesn't apply. The five-fact
  precondition here is the rep. Options Generator's own trigger list names this skill for
  exactly this reason.
- **Tests fail or behaviour broke after a merge** — debugging, `problem-solving-gates`; **conflict concepts** ("why do lockfile conflicts happen") — `learning-gate`.
- **A bare conceptual question** — "what is a fast-forward merge?" — answered directly, no
  gate.

---

## The precondition

Before recommending anything, get answers to these five. **Surface what you can read first**, then ask only for what is left; if the user hasn't supplied one and it can't be read, ask for it and stop — don't assume.

**Facts you may surface from the repo (Q1-Q3), don't ask the user for these:**
- Q1: `git branch -r --contains <commit>` / `git log @{u}..` and `gh pr view` show whether the commits are pushed or in an open PR, and `git tag --contains` shows release tags. Pushed to a personal branch nobody else is on still needs the user's word on who else pulled it.
- Q2: `gh api repos/:owner/:repo/branches/<base>/protection` (or the repo's merge-button settings via `gh repo view --json squashMergeAllowed,mergeCommitAllowed,rebaseMergeAllowed`), plus `CONTRIBUTING.md`, `.gitattributes`, and a PR template. Report what you found and cite the file.
- Q3: `git log --oneline <base>..HEAD` shows the actual commit subjects ("wip", "fix", "oops"); judge buildability only if the user says so or you ran it.
- Q4 and Q5 are judgment calls and always come from the user (Q5 can be inferred from a `git log` of trunk if the answer is obvious, and say you inferred it).

If a read fails (no `gh`, no network, no access), say so and ask that one question instead.

1. **Is any commit you'd be rewriting already published where others could have based work
   on it?** (pushed to a shared branch, in an open PR others are reviewing against, a
   release tag). Rewriting shared history — rebase, squash, amend, force-push — is off the
   table unless every affected person has agreed.
2. **Does the repo or forge already mandate a strategy?** A squash-only merge button, a
   "require linear history" branch-protection rule, a written "no merge commits" (or the
   opposite) convention, a `.gitattributes`/CONTRIBUTING note. If there's a rule, it wins —
   say so and stop.
3. **Is each commit on the branch independently meaningful** — buildable, revertible,
   useful under `git bisect` / `git blame` — **or is it WIP noise?** ("wip", "fix",
   "review comments", "oops", "typo", commits that don't build).
4. **Are you integrating a finished branch into the trunk, or syncing an in-progress branch
   with the trunk?** Different questions: the first is about what trunk history should look
   like afterward; the second is about how to absorb upstream changes with least disruption.
5. **Does the team use history for archaeology** — bisecting, reverting a whole feature as
   one unit, reading the trunk as a sequence of deliberate changes — **or is trunk treated
   as a flat changelog** where one commit per PR is all anyone wants?

Once these are answered, Claude gives **one** recommendation and the reason. It may note a
close second choice in a sentence; it does not lay out all four options and leave the
decision open.

---

## The decision

Apply A–D in order — the first that matches wins. Queued PRs and Conflict triage below apply independently of A–D.

### A. A mandated strategy exists (Q2)

Follow it. A squash-only merge button, enforced linear history, or a written convention is
not yours to override in a single PR. Say which rule applies and stop.

### B. Rewriting would touch shared history (Q1) and no one has agreed

Rebase, squash, and amend are out. Your options collapse to: **merge the trunk into the
branch** (for syncing) or **a merge commit** (for integrating). Note that the history is
messier than ideal and why that's the correct trade.

### C. Syncing an in-progress branch with its trunk (Q4 = syncing)

- Branch is **private to you** and commits are still malleable → **rebase onto the trunk**.
  Keeps the branch a clean linear delta, no recurring "Merge main" commits. Re-run as
  often as needed.
- Branch is **shared** with others, or already merged into elsewhere → **merge the trunk
  in**. A rebase would force everyone else to recover. Accept the merge commits.
- Either way: if conflicts appear, run the triage below, then stop and report whatever it doesn't clear.
- A branch that needs a **second** sync (merge or rebase) because other PRs landed means the open PRs overlap. Stop syncing and re-plan the order (see Queued PRs).

### D. Integrating a finished branch into the trunk (Q4 = integrating)

| Commits (Q3) | Team reads history? (Q5) | Recommendation |
|---|---|---|
| WIP noise | either | **Squash-merge** — one coherent commit on trunk, message written from the whole diff. |
| Each meaningful | yes, archaeology | **Merge commit (`--no-ff`)** — keeps the individual commits *and* a merge commit marking the feature boundary, so the feature reverts and bisects as a unit. |
| Each meaningful | no, flat changelog | **Rebase then fast-forward** — replays the clean commits onto the trunk tip, linear, no merge commit. Only if the branch is private (Q1). |
| Exactly one commit, trunk hasn't moved | either | **Fast-forward** — no merge commit for a single change; nothing to mark. |
| Each meaningful, but branch is shared (Q1) | either | **Merge commit** — you cannot rebase; keep the commits, accept the merge node. |
| One meaningful commit plus WIP noise, or one commit and trunk HAS moved | either | **Squash-merge** if the noise is only on this branch; **rebase then fast-forward** a lone clean commit if the branch is private, else a merge commit. |

Note on rule B: squash-merge into trunk creates a new commit on trunk and does not rewrite the branch's own published commits, so a shared PR branch can still be squash-merged and then discarded; it is off the table only when the squash would be applied to the branch itself (a local squash then force-push).

### Queued PRs — decide the landing order first

When 2+ PRs are open at once, state the order before merging the first. PRs that share a file merge one after the other; work that only shares a file branches from `main` and is built in parallel (no PR opened against another PR's branch, see `dependent-work-and-pr-review.md`); among those, default order: lockfile/dependency-only PRs, then CI, then backend/infra, then frontend. Land repo-wide hygiene commits (untracking files, mass renames, formatters) before any feature PR, or their churn shows up in every sync merge.

Owner rule (2026-10-17): order PRs only when they share a file. List the files each PR changes (`gh pr diff <n> --name-only`); no overlap means parallel, and an overlap names the file that forces the order. A code dependency counts as overlap (B uses something A adds): B is built now on A's tip, and B's PR is opened against `main` after A merges (rebase `--onto`); no PR is opened against A's branch. Recurring conflict hotspots to check first: the changelog, registry files with append-at-end lists (`features.ts`-style), shared e2e specs, and tracked generated files such as screenshots. For hotspots, prefer `merge=union` in `.gitattributes` or per-PR fragments, and keep generated binaries out of git. See `.claude/rules/session-git-hygiene.md`.

### Conflict triage (stop-and-report still applies to the last class)

Classify each hunk, then act:

1. **Generated file** (`package-lock.json`, `uv.lock`, other lockfiles) — never hand-merge. Take the trunk's version and rerun the install. Say you did. Hand-written manifests (`package.json`, `pyproject.toml`) are classed by hunk (2 or 3): resolve the manifest first, then regenerate the lockfile from it.
2. **Additive on both sides** (both PRs append different lines: imports, CI steps, test cases) — keep both, check ordering, run the tests.
3. **Same lines changed differently** — a semantic conflict. Stop, show both sides and what each intended, and let the user decide. Do not pick `-X ours` / `-X theirs`. If the user explicitly says "pick mine/theirs", they have decided: show both sides, confirm once, apply.

Judgment-heavy git: Sonnet or Opus (`git-actions.md`).

### E. Long-lived branch, badly diverged

If the branch has drifted for weeks and Q1 makes rebase unsafe, the real answer is often
*not* a clever integration — it's to cut a fresh branch from the trunk and re-apply the
work in reviewable pieces. Say so when that's the case.

---

## Output

A short chat block — no file:

```
Integration strategy: <squash-merge | merge commit (--no-ff) | rebase then fast-forward | fast-forward | merge trunk in>

Why: <the one or two preconditions that decided it — e.g. "commits are WIP noise + squash-only
merge button" or "branch is shared, so rebase is unsafe">

Close second: <one line, or "none — this one is clear">

Watch out: <the specific risk for this path — e.g. "don't force-push after; the PR branch is
shared" or "resolve conflicts as they come, don't -X theirs">
```

Then stop. Executing the merge/rebase/squash is ordinary work; a conflict during it is a
stop-and-report, per `commit-and-push`.

---

## Escape hatch

If the user says "just tell me", "I don't care", or it is merge day and they want an answer now: do not skip the gate silently. Surface Q1-Q3 from the repo yourself, state your assumptions for Q4-Q5 in one line (default: integrating, trunk read for archaeology unless the log says otherwise), give the recommendation, and name the one assumption that would flip it. Never rewrite published history to satisfy the hurry.

## Never

- Recommend rebase, squash-of-the-branch, amend, or force-push on commits that are already published to others without their agreement.
- Override a repo or forge mandated strategy (Q2) in a single PR.
- Lay out all four options and leave the choice open.
- Guess at a semantic conflict (triage class 3); stop and report. Generated files and purely additive hunks follow the triage.
- Ask the user for a fact you can read from git, the forge, or CONTRIBUTING.

If `scripts/git/land.sh` is available, it executes the chosen method with `--merge`, `--squash`, or `--rebase`.

---

## Example invocations

> "Feature branch, six commits, half of them are 'fix review comments'. Merging to main today.
> Squash, rebase, or merge?"

Gate: ask Q1 (is the branch shared / PR based-on by anyone?), Q2 (does the repo force
squash or linear history?), Q5 (does the team bisect / revert features as a unit?). With
"private branch, no rule, we don't really bisect" → **squash-merge**, message from the full
diff. With "we revert whole features and each commit builds" → **merge commit**, keep them.

> "My branch is 30 commits behind main, what's the cleanest way to catch up?"

That's Q4 = syncing. Ask Q1. Private branch → **rebase onto main**. Shared branch →
**merge main in**.

> "Can you explain when you'd rebase instead of merge?"

No concrete integration to decide → this is a learning request. `learning-gate` sets the
ceiling; answer conceptually, don't run the gate.

> "Should I merge this?" (unclear which branch into which)

`ambiguity-gate` first — establish the source and target before this skill can decide the
method.

---

## Portability

Repo-agnostic — it reasons about branches and history, assumes no paths. Copy the directory
into another repo's `.claude/skills/`. See `README.md` for where it sits next to
`commit-and-push`.

## Routing boundaries (full)

- Fires on "merge or rebase", "squash or merge this PR", "merge / squash / rebase", "how should I integrate this branch", "my branch is behind main — merge or rebase", "squash these commits before merging", "clean up history before the merge", "should this be a fast-forward".
- NOT `learning-gate` — "explain how rebase differs from merge" with no specific integration to decide is a learning request, this skill decides a concrete case.
- Not for what to tag the release after it merges: that is `release-version-calc`; this skill only picks how the release branch is folded in.
