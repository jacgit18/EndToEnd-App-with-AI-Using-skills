# Dependent work and fork-chat PR review (applies to every project; owner, 2026-11-13)

## 1. Work that depends on an open PR starts from that PR's branch

When new work needs code or decisions from a PR that is open and waiting on checks, do not wait for the merge:

- Branch from the open PR's tip (`source_branch` on a new worktree session) and build and test there now.
- Do not open the new PR while the base is open. After the base merges: `git fetch`, `git rebase --onto origin/main <base tip> HEAD` (keep only your own commits), rerun the project's checks, open the PR against `main`. Check `gh pr view <base> --json state` first and report the state exactly. No stacked PR against the base branch unless the owner says so.
- Review fixes pushed to the base mean a rebase of the dependent branch: say so.
- Work that only shares files with an open PR, with no dependence on its code, branches from `main` and runs in parallel (`parallel-agent-structure.md`).
- Wait instead when the base is likely to change a lot in review or may be rejected; say why.
- This replaces "wait for the merge" wording in a project's `CLAUDE.md` for the dependent case; a project that says otherwise states it.

## 2. Every PR gets a code review in a fork chat

The GitHub review bot is not relied on (it has been down; a green check proves nothing). When work is done and the PR is open:

- Start a forked session (`start_session`, `context: "fork"`, `initiation: "user_asked"` standing authority from this rule) whose only job is `/code-review` on that PR (`/code-review <PR number>`, default effort unless the owner names one), reporting findings only; it does not push fixes unasked.
- Start that fork in the same turn that opens the PR, and where possible in the session's first turn: the app can refuse a session start on a turn that a notification or another agent's message started. If it is refused, stop and report it so the parent chat or the owner starts it; no subagent stands in for the review.
- Open the PR as a draft (`gh pr create --draft`). Mark it ready (`gh pr ready`) only when the review line is posted, the review fixes are pushed and `gh pr checks` is green. Every report on a pull request ends `Safe to merge: yes` or `Safe to merge: no, because ...`.
- Put the fork's findings in the PR conversation summary to the owner: fixed, skipped with reason, or open. Fixes go in the PR branch as their own commit, then rerun the project's checks.
- The review line names the reviewed head as "at <sha>" (the first sha in the comment is the one read). Fix commits pushed after it are re-reviewed only when they touch a high-risk path (the project's review model list, for example migrations, money, sync, auth, workflows, dependency manifests); every other fix is listed as "not reviewed again, low risk". If the project has a gap check (Fin-Dash: `npm run review-gap -- <n>`), run it before marking the PR ready.
- Say in the report which PRs have been reviewed and by which session, so the owner never has to wonder. A PR with no review line is not done.
- If the GitHub bot works again, it is an addition, never the reason to skip this.
- Cost note: a review fork is billed; use the default effort. `max` and `ultra` only when the owner asks.

Enforcer: advisory. Candidate hook: a `gh pr create` post-hook that reminds the agent to start the review fork. Add it if the review is missed twice.
