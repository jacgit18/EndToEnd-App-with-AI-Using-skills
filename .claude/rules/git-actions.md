# Git actions: which model, and when to stop

Global copy lives in `~/.claude/CLAUDE.md`; this file is the version-controlled copy. Keep them in sync.

## Routine git work — a small model (Haiku) is enough

- staging and committing
- writing a commit message from a diff
- branching (named `<letter>-<slug>`, see `branch-naming.md`) and pushing
- opening PRs
- checking status and logs

## Judgment-heavy git work — needs Sonnet or Opus

- resolving merge conflicts
- rebasing or rewriting history
- deciding what to squash or split
- recovering from a bad state (detached HEAD, a force-push mistake)
- reviewing a diff for real problems

## How to apply

- A rule cannot switch the model mid-session. If the session is on a small model and the task is in the
  second list, **say so before starting** ("this needs a stronger model — switch with `/model`, or tell
  me to proceed") and wait. Don't attempt it silently.
- The risk with a smaller model is the destructive commands: `reset --hard`, force-push, deleting
  branches. A wrong call there is costly, so confirm first on any model.
- This repo's `.claude/settings.json` enforces that with `permissions.ask` entries for `git reset --hard`,
  force-push variants, `git branch -D` and remote branch deletion. `land.sh` is unaffected.
- Report outcomes exactly: a PR that is open but not merged is "open, not merged", not "done".
- In this repo the simple branch → PR → merge flow is routine; use `scripts/git/*` (`conventions.md`).

## Pull request descriptions (every project)

- Never hand-write a PR description. Use the project's `scripts/pr-body.mjs` (fills `.github/pull_request_template.md` and ticks the
  Audience box from the diff: n/a, admin only or everyone), then `gh pr create --draft --body-file` (draft until reviewed and green). A project without the kit gets it
  installed first: `.claude/skills/commit-and-push/pr-kit/` (README there says what to copy and adapt).
- The owner should never have to say who can see a change. The script decides from the diff; `--audience` overrides only when told.
- After opening, read `gh pr checks` and fix a failed description check at once.
