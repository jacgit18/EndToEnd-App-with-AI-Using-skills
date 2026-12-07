# Repo map

> **README drift:** `README.md` "Layout" references top-level directories — `Architecture/`,
> `Finance/`, `Goals/`, `Business Venture/`, `Communication/` — that are **not in this repo**.
> They belong to the surrounding PersonalBrain vault and were the source notes the skills
> were distilled from. Do not expect to find them here; do not try to "restore" them.

**This checkout is a working subset.** Tracked here: `.claude/`, `Artifact/`, `finance-dashboard/`,
`plugins/`, `scripts/`, `.mcp.json`, and a few root files (`README.md` stub, two LinkedIn drafts). Rows below
marked *(absent here)* describe the fuller repo — `Books/`, `curriculum/`, `.superpowers/`,
`template/`, `SKILL-BACKLOG.md`, the README catalog table, and the `Finance` / `Health` / `Research`
skill groups are **not in this checkout**. Do not try to restore them; skills and commands that
depend on them (`catalog-drift-audit` Steps 1–2, `/new-skill` bookkeeping) skip that step and say so.

| Path | What's in it |
|---|---|
| `.claude/skills/<name>/` | The skill library, one flat directory per skill (Claude Code discovers `.claude/skills/<name>/SKILL.md` one level deep; group folders are not discovered). `.claude/skills/INDEX.md` maps each skill to its group. Groups: `AI Engineering`, `Architecture` (+ `Architecture/Data`), `Business`, `Documents`, `Finance`, `Git`, `Health`, `Prompts`, `Research`, `Skill Development`, `Testing`. *(Finance, Health and Research are absent here.)* |
| `.claude/rules/` | This guidance, split into topic files and imported by `CLAUDE.md`. Edit the rule files, not the `CLAUDE.md` list. |
| `.claude/commands/` | Slash commands. `/new-skill <name> [Group]` drives the add-a-skill workflow end to end; `/sync-catalog` is a read-only catalog consistency check; `/last-handoff [file-or-keyword]` resumes from the newest `.claude/handoffs/handoff-*.md`. (Directory is `commands`, plural — Claude Code ignores a singular `command/`.) |
| `.claude/agents/` | **Not present in this checkout.** `spec-executor.md` (the one auto-discovered subagent) and the `decision-making-prioritization/` scaffolding are described in `agents.md` but are not tracked here; `spec-drift-gate` has an inline fallback. |
| `.claude/settings.json` | Wires two hooks: `UserPromptSubmit` → prompt logging, `SessionStart` → mechanical catalog-drift glance. |
| `.claude/_Prompts/logs/YYYY-MM-DD.md` | Auto-appended log of every submitted prompt. **Gitignored** — local only, never committed. |
| `.claude/_Prompts/catalog-audit-log.md` | Durable trail of `catalog-drift-audit` runs; each run reads it first to avoid re-flagging resolved items. |
| `README.md` | Human-facing catalog index with one table row per skill. Kept in sync by hand. *(Here it is a stub with no per-skill table.)* |
| `SKILL-BACKLOG.md` *(absent here)* | Skill candidates; each entry is marked `[x] Built …` with its isolation + interaction-test result recorded inline. |
| `template/skill-template/` *(absent here)* | Scaffold for a new skill — `SKILL.md` + `reference-file.md` + `README.md` skeletons. Copy to `.claude/skills/<name>/`. |
| `template/spec-system/agent-spec-template.md` *(absent here)* | Template + worthiness test for authoring a new agent. |
| `scripts/` | `hooks/log-prompt.sh`, `hooks/catalog-drift-check.sh`; `git/state.sh` (snapshot), `git/commit.sh` (staged-pathspec commit + trailer), `git/push.sh` (timeout/fallback/retry), `git/land.sh` (merge a PR via `gh` + resync local), `git/batch-git-push.sh` (bulk); `release/notes.sh` (release-note header), `release/next-version.sh` (read-only next-version evidence + arithmetic, used by `release-version-calc`); `session/resume.sh` (start a session from the newest handoff), `session/handoff-dir.sh` (vault fallback folder for handoffs, used by `context-watch`, `resume.sh` and `/last-handoff`). See `commands.md` / `conventions.md`. |
| `plugins/` | Packaged catalog subsets for other projects. `architecture-skills/` = 32 skills (the Architecture + Architecture (Data) + AI Engineering groups minus `tech-decision-walkthrough`, plus `technical-cost-decision`) as one plugin; `testing-skills/` = 10 Testing-group skills (all but `bug-hunt-drill` and `repo-reality-audit`). `planning-skills/` = `user-story-decomposition` + `ticket-evaluation` + `feature-brief` + `demand-experiment-design` (Business group). The writing trio, the two Documents skills and `prompt-authoring` / `prompt-tester` / `idea-to-first-test` / `incremental-build-pacing` / `effort-layers` and the Git group (`commit-and-push`, `history-integration-strategy`, `release-version-calc`) are in the README's personal-core symlink set instead. Skills are relative symlinks into `.claude/skills/`, so edit there. `plugins/README.md` has the install commands and the personal-core symlink set. This repo's `settings.json` disables all three `@skills-dir` plugins to avoid duplicate listings. |
| *(vault)* `Artifact/` | Talking points / catalog write-ups for external posts. **Not in this repo:** lives at `Projects/EndToEnd-App-with-AI-Using-skills/Artifact/` in DevHiveMind (`conventions.md`). |
| *(vault)* `finance-dashboard/docs` | ADRs, specs, backlog, paid-options, deploy notes, audits, UX set. **Not in this repo** (frozen copy deleted 2026-10-13): live at `Projects/EndToEnd-App-with-AI-Using-skills/finance-dashboard/` in DevHiveMind, with no `docs/` subfolder (`conventions.md`). Code comments and the README that cite `docs/…` mean that folder. |
| `curriculum/`, `.superpowers/sdd/` *(absent here)* | A separate spec-driven learning-portfolio project (specs, plans, task briefs/reports). Unrelated to the skill catalog. |
