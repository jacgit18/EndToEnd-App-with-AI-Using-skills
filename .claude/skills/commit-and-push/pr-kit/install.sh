#!/usr/bin/env bash
# Install the PR kit into a project: template, two CI checks, pr-body script, its test, the dependency scan (dependency-security.md), the CI timeout check (ci-budget.md), and the CLAUDE.md rule.
# Usage: install.sh [project-dir] [--force] [--qa-scenarios <scenario-file>]   (default: current directory; existing files are kept unless --force; --qa-scenarios turns on the QA scenarios line and warning, see QA-SCENARIOS.md)
set -eu
kit="$(cd "$(dirname "$0")" && pwd)"
dir="."; force=0; qa=""
while [ $# -gt 0 ]; do case "$1" in --force) force=1 ;; --qa-scenarios) qa="${2:?--qa-scenarios needs the path of the scenario file, or of a folder of one-scenario files}"; shift ;; *) dir="$1" ;; esac; shift; done
cd "$dir"
git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "not a git repository: $PWD" >&2; exit 1; }
root="$(git rev-parse --show-toplevel)"; cd "$root"
put() { # src dest
  if [ -e "$2" ] && [ "$force" = 0 ]; then echo "kept     $2 (exists; --force to replace)"; return; fi
  mkdir -p "$(dirname "$2")"; cp "$kit/$1" "$2"; echo "wrote    $2"
}
put pull_request_template.md .github/pull_request_template.md
put pr-audience.yml .github/workflows/pr-audience.yml
put pr-changelog.yml .github/workflows/pr-changelog.yml
put pr-body.mjs scripts/pr-body.mjs
put pr-kit.json .github/pr-kit.json
put dependency-scan.yml .github/workflows/dependency-scan.yml
put dependabot.yml .github/dependabot.yml
put dep-vet.mjs scripts/dep-vet.mjs
put ci-timeouts.yml .github/workflows/ci-timeouts.yml
put ci-timeouts.mjs scripts/ci-timeouts.mjs
put claude-review.yml .github/workflows/claude-review.yml
put review-model.mjs scripts/review-model.mjs
if [ -n "$qa" ]; then # opt-in QA scenarios (QA-SCENARIOS.md): the config key and the template line, each only if missing
  QA_FILE="$qa" node -e '
    const fs = require("fs"); const file = process.env.QA_FILE;
    const cfg = ".github/pr-kit.json"; let c = fs.readFileSync(cfg, "utf8");
    if (/"qa"\s*:/.test(c)) console.log("kept     " + cfg + " (has a qa key)");
    else {
      const entry = `"qa": { "scenarioFile": ${JSON.stringify(file)}, "idPattern": "S-\\\\d{2,}" }`;
      c = /^\s*\{\s*\}\s*$/.test(c) ? `{\n  ${entry}\n}\n` : c.replace(/\{/, `{\n  ${entry},`);
      fs.writeFileSync(cfg, c); console.log("wrote    " + cfg + " (qa key)");
    }
    const tpl = ".github/pull_request_template.md"; const lines = fs.readFileSync(tpl, "utf8").split("\n");
    if (lines.some(l => /^QA scenarios:/.test(l))) console.log("kept     " + tpl + " (has the QA scenarios line)");
    else {
      let at = -1; lines.forEach((l, i) => { if (/^(Brief|Split because|PR tracker):/.test(l)) at = i; });
      if (at < 0) console.log("WARNING: " + tpl + " has no Delivery lines: add \"QA scenarios: none given (pass --qa)\" under ## Delivery by hand");
      else { lines.splice(at + 1, 0, "QA scenarios: none given (pass --qa)"); fs.writeFileSync(tpl, lines.join("\n")); console.log("wrote    " + tpl + " (QA scenarios line)"); }
    }'
fi
if [ -f package.json ] && grep -q '"vitest"' package.json; then put prBody.test.js scripts/prBody.test.js; put depVet.test.js scripts/depVet.test.js; put ciTimeouts.test.js scripts/ciTimeouts.test.js; put reviewModel.test.js scripts/reviewModel.test.js
else echo "skipped  scripts/prBody.test.js, scripts/depVet.test.js, scripts/ciTimeouts.test.js, scripts/reviewModel.test.js (no vitest in package.json)"; fi
if [ -f package.json ] && grep -q '"vitest"' package.json && [ -f scripts/prBody.test.js ]; then
  echo "smoke    running the kit tests against this project's config and template"
  npx --no-install vitest run scripts/prBody.test.js scripts/depVet.test.js scripts/ciTimeouts.test.js scripts/reviewModel.test.js || echo "WARNING: kit tests fail here: fix pr-kit.json or the template before the first PR" >&2
fi
rule='Pull requests: never write the description by hand. Run `node scripts/pr-body.mjs --what "<what and why>" > body.md`, then `gh pr create --draft --body-file body.md`.'
if [ -f CLAUDE.md ]; then
  if grep -q 'scripts/pr-body.mjs' CLAUDE.md; then echo "kept     CLAUDE.md (rule already there)"
    grep -qE 'gh pr create[^`;(]*[[:space:]]--draft([[:space:]`.,;)]|$)' CLAUDE.md || echo "WARNING: CLAUDE.md does not say 'gh pr create --draft': update its pull request rule by hand" >&2
  else printf '\n- %s\n' "$rule" >> CLAUDE.md; echo "appended CLAUDE.md rule"; fi
else echo "no CLAUDE.md: add this line to the project's instructions: $rule"; fi
node scripts/ci-timeouts.mjs || echo "WARNING: some jobs have no timeout-minutes (ci-budget.md): add one to each, about 2x its measured runtime, before the first PR" >&2
cat <<'MSG'

Done: the script and CI checks are identical in every project. Per project, edit only these two files:
- .github/pr-kit.json: "audiences" (extra rules such as admin only or paid, each with a label, a changed file or a line added to a file's diff), and optionally "notUserFacing", "ui", "autoTickWhenNoUi" (see DEFAULTS at the top of scripts/pr-body.mjs).
- .github/pull_request_template.md: one Audience box per audience label, and this project's own Checks lines.
Also per project: know that the GitHub review bot is off (claude-review.yml is manual-start only and its job skips; the fork-chat /code-review is the review of record), so no secret is needed now. Only when you switch it on again, add the CLAUDE_CODE_OAUTH_TOKEN repository secret (run `claude setup-token` in your own terminal, then `gh secret set CLAUDE_CODE_OAUTH_TOKEN --repo <owner/repo>`; it bills your Claude subscription, not API credits; without it the switched-on review posts "did not run" on every PR; model rule pr-review-bot.md, per-project settings under "review" in .github/pr-kit.json). Also, whether or not the bot is on, set a CI budget (PR wall-clock, runner minutes per PR, baseline from real runs) in its CLAUDE.md and CI-BUDGET.md (ci-budget.md), and the PR template's CI minutes line.
Optional, for a project with a QA environment and test accounts: re-run with --qa-scenarios <path of the scenario file or folder> (or follow QA-SCENARIOS.md in the kit) to turn on the QA scenarios line and warning.
scripts/prBody.test.js checks that every audience in the config has exactly one box in the template.
MSG
