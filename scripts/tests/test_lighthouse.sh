#!/usr/bin/env bash
# web-vitals-audit/lighthouse.mjs: the load gate and the exit codes. Playwright, npx and the load average are stubbed; no browser runs.
# LIGHTHOUSE_SCRIPT=<copy> points the cases at a modified runner.
. "$(dirname "$0")/lib.sh"
command -v node >/dev/null || { echo "SKIP  lighthouse: node not found"; exit 0; }
LH="${LIGHTHOUSE_SCRIPT:-$REPO/.claude/skills/web-vitals-audit/lighthouse.mjs}"

mkproj() { # mkproj  -> $T/proj with the runner, a stub Playwright, a stub npx (writes a report, may change the load) and a fake load average
  mkdir -p "$T/proj/scripts" "$T/proj/node_modules/@playwright/test" "$T/bin"
  cp "$LH" "$T/proj/scripts/lighthouse.mjs"
  echo '{"name":"@playwright/test","type":"module","exports":"./index.js"}' > "$T/proj/node_modules/@playwright/test/package.json"
  echo 'export const chromium = { executablePath: () => process.execPath };' > "$T/proj/node_modules/@playwright/test/index.js"
  cat > "$T/preload.mjs" <<'JS'
import os from 'node:os';
import { readFileSync } from 'node:fs';
import { syncBuiltinESMExports } from 'node:module';
os.loadavg = () => [Number(readFileSync(process.env.LOAD_FILE, 'utf8')), 0, 0];
syncBuiltinESMExports();
JS
  cat > "$T/bin/npx" <<'SH'
#!/usr/bin/env bash
[ -n "${FAKE_FAIL:-}" ] && exit 1
form=mobile
for a in "$@"; do case "$a" in --output-path=*) out="${a#*=}" ;; --preset=desktop) form=desktop ;; esac; done
[ "${FAIL_FORM:-}" = "$form" ] && exit 1
[ -n "${FAIL_ONCE:-}" ] && [ ! -e "$FAIL_ONCE" ] && { : > "$FAIL_ONCE"; exit 1; }
m='{"numericValue":0,"score":1,"scoreDisplayMode":"numeric"}'
c='{"numericValue":'"${CLS:-0}"',"score":1,"scoreDisplayMode":"numeric"}'
printf '{"categories":{"performance":{"score":%s},"accessibility":{"score":%s},"best-practices":{"score":%s},"seo":{"score":%s}},"audits":{"first-contentful-paint":%s,"largest-contentful-paint":%s,"total-blocking-time":%s,"cumulative-layout-shift":%s}}' "${SCORE:-1}" "${A11Y:-1}" "${BP:-1}" "${SEO:-1}" "$m" "$m" "$m" "$c" > "$out"
[ -n "${LOAD_AFTER:-}" ] && echo "$LOAD_AFTER" > "$LOAD_FILE"
exit 0
SH
  chmod +x "$T/bin/npx"
}
lh() { # lh <load at start> [args...]
  echo "$1" > "$T/load"; shift
  PATH="$T/bin:$PATH" LOAD_FILE="$T/load" LOAD_LIMIT="${LIMIT-6}" run node --import "$T/preload.mjs" "$T/proj/scripts/lighthouse.mjs" --url=http://stub.invalid/ "$@"
}

t_idle() { mkproj; lh 1 --check; assert_status "$RC" 0; assert_contains "$OUT" "(limit 6)"; assert_not_contains "$OUT" "INVALID"; }
case_ "lighthouse: an idle machine over the floors passes --check" t_idle
t_under() { mkproj; SCORE=0.5 lh 1 --check; assert_status "$RC" 1; assert_contains "$OUT" "UNDER FLOOR"; }
case_ "lighthouse: an idle machine under a floor exits 1" t_under
t_busy_start() { mkproj; LOAD_AFTER=1 lh 17 --check; assert_status "$RC" 2; assert_contains "$OUT" "INVALID"; }
case_ "lighthouse: a busy start is invalid even when every score passes" t_busy_start
t_busy_later() { mkproj; LOAD_AFTER=29 SCORE=0.5 lh 5.5 --check; assert_status "$RC" 2; assert_contains "$OUT" "peak 29.0"; }
case_ "lighthouse: load that rises during the audits is invalid, not a regression" t_busy_later
t_own_load() { mkproj; LOAD_AFTER=8 lh 3.8 --check; assert_status "$RC" 0; assert_not_contains "$OUT" "INVALID"; }
case_ "lighthouse: the run's own load, under twice the limit, stays valid" t_own_load
t_busy_report() { mkproj; lh 17; assert_status "$RC" 0; assert_contains "$OUT" "INVALID"; }
case_ "lighthouse: without --check a busy run reports, stamped INVALID" t_busy_report
t_busy_a11y() { mkproj; A11Y=0.9 lh 17 --check; assert_status "$RC" 1; assert_contains "$OUT" "accessibility 90 < 100"; }
case_ "lighthouse: load does not excuse an accessibility floor" t_busy_a11y
t_start_edge() { mkproj; LOAD_AFTER=1 lh 5.9 --check; assert_status "$RC" 0; LOAD_AFTER=1 lh 6.1 --check; assert_status "$RC" 2; }
case_ "lighthouse: the start limit is LOAD_LIMIT" t_start_edge
t_peak_edge() { mkproj; LOAD_AFTER=11.9 lh 1 --check; assert_status "$RC" 0; LOAD_AFTER=12.1 lh 1 --check; assert_status "$RC" 2; assert_contains "$OUT" "(limit 12.0)"
  LIMIT=10 LOAD_AFTER=19.9 lh 1 --check; assert_status "$RC" 0; LIMIT=10 LOAD_AFTER=20.1 lh 1 --check; assert_status "$RC" 2; }
case_ "lighthouse: a later reading is limited to twice the start limit" t_peak_edge
t_peak_small() { mkproj; LIMIT=2 LOAD_AFTER=7.9 lh 1 --check; assert_status "$RC" 0; LIMIT=2 LOAD_AFTER=8.1 lh 1 --check; assert_status "$RC" 2; }
case_ "lighthouse: a small start limit still leaves room for the run's own load" t_peak_small
t_default() { mkproj; local half; half="$(node -p '(require("node:os").availableParallelism?.() ?? require("node:os").cpus().length) / 2')"
  LIMIT= LOAD_AFTER=0 lh "$(node -p "$half - 0.1")" --check; assert_status "$RC" 0; LIMIT= LOAD_AFTER=0 lh "$(node -p "$half + 0.1")" --check; assert_status "$RC" 2; }
case_ "lighthouse: without LOAD_LIMIT the start limit is half the cores" t_default
t_bad_limit() { mkproj; local v; for v in 0 -1 abc; do LIMIT="$v" lh 1 --check; assert_status "$RC" 2 "LOAD_LIMIT=$v"; assert_contains "$OUT" "above 0"; done
  LIMIT=" " LOAD_AFTER=0 lh 0 --check; assert_status "$RC" 0 "blank LOAD_LIMIT is unset"; }
case_ "lighthouse: LOAD_LIMIT must be above 0, and blank means unset" t_bad_limit
t_cls() { mkproj; CLS=0.05 lh 1 --check; assert_status "$RC" 1; assert_contains "$OUT" "UNDER FLOOR: CLS"; CLS=0.05 lh 17 --check; assert_status "$RC" 2; }
case_ "lighthouse: layout shift fails when idle and is inconclusive when busy" t_cls
t_busy_steady() { mkproj; BP=0.9 lh 17 --check; assert_status "$RC" 1 "best practices"; SEO=0.9 lh 17 --check; assert_status "$RC" 1 "seo"; }
case_ "lighthouse: load does not excuse best practices or SEO" t_busy_steady
t_null() { mkproj; A11Y=null lh 17 --check; assert_status "$RC" 2; assert_contains "$OUT" "NOT MEASURED: accessibility"; assert_not_contains "$OUT" "UNDER FLOOR"
  CLS=null lh 1 --check; assert_status "$RC" 2; assert_contains "$OUT" "NOT MEASURED: CLS"; }
case_ "lighthouse: a score it could not compute is not measured, never 0" t_null
t_one_form() { mkproj; FAIL_FORM=desktop A11Y=0.9 lh 1 --check; assert_status "$RC" 1; assert_contains "$OUT" "accessibility 90 < 100"
  FAIL_FORM=desktop lh 1 --check; assert_status "$RC" 2; }
case_ "lighthouse: a form factor with no result does not hide a failure on the other" t_one_form
t_crash_one() { mkproj; FAIL_ONCE="$T/once" lh 1 --runs=2 --check; assert_status "$RC" 2; rm "$T/once"
  FAIL_ONCE="$T/once" SCORE=0.5 lh 1 --runs=2 --check; assert_status "$RC" 1; }
case_ "lighthouse: one crashed run is inconclusive unless a floor was measured as failed" t_crash_one
t_nothing() { mkproj; FAKE_FAIL=1 lh 1; assert_status "$RC" 2; assert_contains "$OUT" "Lighthouse failed"; FAKE_FAIL=1 lh 1 --check; assert_status "$RC" 2; }
case_ "lighthouse: nothing audited exits 2 with and without --check" t_nothing
finish
