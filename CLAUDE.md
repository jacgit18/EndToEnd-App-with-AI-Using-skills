# CLAUDE.md

This repo is version control for the Claude setup: a catalog of gated Claude Code skills (`.claude/skills/`, `plugins/`) and its rules, hooks and scripts (`.claude/`, `scripts/`). The `finance-dashboard/` app and the GitHub workflows were removed 2026-12-08 (git history has them).

Standing rules are in `.claude/rules/` and load automatically — read them, don't duplicate them here:
`.claude/rules/INDEX.md` lists every rule file with what it decides and what enforces it. Start there; read `repo-map.md`, `conventions.md`, `commands.md` and `definition-of-done.md` first.

## Hard rules (details in `conventions.md`)

- **Docs are not in this repo.** Write-ups are in `/home/jac/Videos/DevHiveMind/Projects/EndToEnd-App-with-AI-Using-skills/Artifact/` (no `docs/` subfolder). Quote paths (spaces).
- **Git:** branch per change, PRs to `main`, never push to `main`. Stage explicit pathspecs only (never `git add -A` / `.`). Use `scripts/git/commit.sh`, `push.sh`, `land.sh`.
- **PR descriptions:** never hand-written. `node scripts/pr-body.mjs --what "..." > body.md`, then `gh pr create --draft --body-file body.md`; it ticks the Audience box from the diff. Kit: `.claude/skills/commit-and-push/pr-kit/`.
- **No CI in this repo.** Run `scripts/tests/run.sh`, `scripts/skills/lint.sh --strict` and `scripts/rules/sync-check.sh` before a PR.
- **Never commit** `*.csv` (personal financial exports) or `.claude/_Prompts/logs/`.
- Never post anything externally (e.g. LinkedIn drafts) — save as files only.

## Skills

- Skills are flat: `.claude/skills/<name>/SKILL.md`. Descriptions carry the sibling carve-outs; keep them ≤ ~430 chars. No `$<digit>` in SKILL.md.
- Lint: `scripts/skills/lint.sh --strict`. Script smoke tests: `scripts/tests/run.sh`.
- New skill: `/new-skill <name> [Group]`. Catalog check: `/sync-catalog`.
- Slash-only skills (suggest `/name`, never invoke): tech-decision-walkthrough, system-design-communication, bug-hunt-drill, decision-journal, problem-journal, repo-reality-audit, context-promotion.
- PR review: the review of record is the fork-chat `/code-review` after the pull request is open (rule `dependent-work-and-pr-review.md`). This repo has no review bot (rule `pr-review-bot.md`).
