# Conventions

<!-- toc -->
## Contents

- [[#Standing preferences]]
- [[#Git helper scripts]]
<!-- /toc -->

- **Branches / PRs:** branch per change; PRs target `main`. Automated routines open PRs,
  they do not push to `main`. Merging a PR is fine from the terminal — `scripts/git/land.sh`
  does it through `gh` (branch protection and checks still apply); that is merging a PR, not
  a direct push to `main`.
- **Docs live in DevHiveMind (from 2026-10-03; under `Projects/` from 2026-10-13).**
  finance-dashboard's docs (ADRs, specs, backlog, paid-options, deploy, testing, audits) are in
  `/home/jac/Videos/DevHiveMind/Projects/EndToEnd-App-with-AI-Using-skills/finance-dashboard/`
  (the **docs root**) and `Artifact/` (talking points, write-ups) in
  `…/Projects/EndToEnd-App-with-AI-Using-skills/Artifact/`. There is **no `docs/` subfolder** in the
  vault, and the docs root is organised by kind (2026-10-13): `architecture/` (ADRs in
  `architecture/decisions/`, scope, stack walkthrough), `testing/`, `specs/` (`spec.md`,
  `phase7-spec.md`, `phase7-verification.md`, `phase8-spec.md`, `phase9-spec.md`), `ops/`
  (`deploy.md`, `paid-options.md`), `audits/`, `ux/`, plus `backlog.md`, `ROADMAP.md`,
  `ARCHITECTURE.md`, `DECISIONS.md`, `CHANGELOG.md`, `PriorityRead.md` at the top. So a
  `docs/…` citation in this repo's code comments and README maps like this:
  `docs/architecture/…` and `docs/testing/…` keep their path under `<docs root>`;
  `docs/spec.md` and `docs/phaseN-spec.md` become `<docs root>/specs/…`; `docs/deploy.md` and
  `docs/paid-options.md` become `<docs root>/ops/…`; `docs/backlog.md` is `<docs root>/backlog.md`.
  The repo copies were deleted 2026-10-13; do not recreate them. Any skill that writes to
  `docs/architecture/decisions/`, `docs/testing/` or similar and says "follow the repo's own
  convention" means this: resolve `docs/…` for finance-dashboard as above, and
  `Artifact/…` to `…/Artifact/…`. Quote the path (spaces elsewhere in DevHiveMind). Code,
  `.claude/` and `scripts/` stay here. Wikilinks in the vault are full vault paths
  (`[[Projects/EndToEnd-App-with-AI-Using-skills/finance-dashboard/…]]`).
- **Parallel PRs:** list the files each PR touches before opening several at once. work that depends on an open PR's code is built on that PR's tip and its PR is opened against `main` after the base merges; work that only shares a file branches from `main` and runs in parallel (no PR opened against another PR's branch; merge order: lockfiles, CI, backend/infra, frontend), and PRs with no shared file run in parallel (`parallel-agent-structure.md`); repo-wide hygiene (untracking, mass renames, formatters) lands first on its own PR. Lockfile conflicts: take main's, rerun the install (`history-integration-strategy`).
- **`.gitignore`:** `*.csv` (personal financial exports) and `.claude/_Prompts/logs/` (the
  `UserPromptSubmit` hook's prompt logs) live in the working tree but are never committed.
- **Commit messages** end with:
  `Co-Authored-By: Claude Sonnet 5 <noreply@anthropic.com>`
- **Staging** is always explicit pathspecs — never `git add -A` / `git add .`. Check
  `git diff --cached` before a pathspec-less `git commit`.

## Standing preferences

- **`land.sh` on a spec-gated build** is preceded by `spec-drift-gate` Step 4b (feature observed
  working in a real browser, not just tests green) or the PR notes "E2E verification needed". "Verified PR" means that.

- **Prod deploys** need an explicit, fresh "deploy to prod" from the user in the current
  session. A spec, an earlier approval, or the pre-authorized `land.sh` merge never stands in
  for it.
- **Pasted preambles.** When a prompt opens with a block of standing preferences, decisions or
  constraints, check each against memory, `.claude/rules/` and the spec it names. If any is not
  saved, offer once, in one line, to save it (`context-promotion` says where each belongs), then
  carry on with the task. Say nothing if they are all saved; don't repeat the offer in a session.

## Git helper scripts

`scripts/git/` wraps the rituals so a commit is one call, not four:

```bash
scripts/git/state.sh                       # one-call snapshot: branch/tracking, staged
                                           #   vs unstaged vs untracked, diffstat, recent log
scripts/git/commit.sh -m "Subject" [-m body] -- path [path...]
                                           # stage exactly those paths, sanity-check the
                                           #   staged set, append the Co-Authored-By
                                           #   trailer, then commit
scripts/git/push.sh [remote] [branch]      # push with a timeout + HTTP/1.1 fallback + one
                                           #   retry, so a stalled push fails fast
scripts/git/land.sh [PR|branch] [--merge|--squash|--rebase]
                                           # merge the PR via gh (default: merge commit),
                                           #   delete its remote branch, then check out the
                                           #   base, fast-forward it, prune, drop the local
                                           #   head branch. No arg = current branch's PR.
scripts/git/batch-git-push.sh 90 main "Add skills"   # bulk: many new files, N per push
```

`state.sh` is read-only. `commit.sh` never pushes and never `git add -A`. `push.sh` is a
thin resilience wrapper — a rejected push (non-fast-forward, protected branch) still stops
for a human. `land.sh` goes through GitHub, so a merge the web UI would block is blocked
here too; its local-resync steps are best-effort and skip (with a note) rather than force.

The scripts carry no hard dependency on this repo — copy the whole `scripts/git/` folder
(`batch-git-push.sh` calls its siblings). Portability knobs: `commit.sh` takes the commit
trailer from `COMMIT_TRAILER` (empty = none), else `git config commit-helper.trailer` — and
if neither is set, its first run writes that git-config key once, from a `<noreply@…>`
`Co-Authored-By` line the repo's recent history already uses, and says so (a fresh clone of
this repo needs no manual setup). If history has no such line, **no trailer is appended** —
set one with `git config commit-helper.trailer "…"`. `push.sh` runs without the stall guard
if neither `timeout` nor `gtimeout` is on `PATH`. `land.sh` is GitHub-only (needs `gh`); the
others are plain git and need bash (batch-git-push.sh no longer needs bash 4.4).
