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
for a in "$@"; do case "$a" in --output-path=*) out="${a#*=}" ;; esac; done
s="${SCORE:-1}"; m='{"numericValue":0,"score":1,"scoreDisplayMode":"numeric"}'
printf '{"categories":{"performance":{"score":%s},"accessibility":{"score":%s},"best-practices":{"score":1},"seo":{"score":1}},"audits":{"first-contentful-paint":%s,"largest-contentful-paint":%s,"total-blocking-time":%s,"cumulative-layout-shift":%s}}' "$s" "${A11Y:-1}" "$m" "$m" "$m" "$m" > "$out"
[ -n "${LOAD_AFTER:-}" ] && echo "$LOAD_AFTER" > "$LOAD_FILE"
exit 0
SH
  chmod +x "$T/bin/npx"
}
lh() { # lh <load at start> [args...]
  echo "$1" > "$T/load"; shift
  PATH="$T/bin:$PATH" LOAD_FILE="$T/load" LOAD_LIMIT=6 run node --import "$T/preload.mjs" "$T/proj/scripts/lighthouse.mjs" --url=http://stub.invalid/ "$@"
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
t_nothing() { mkproj; FAKE_FAIL=1 lh 1; assert_status "$RC" 2; }
case_ "lighthouse: nothing audited is never exit 0" t_nothing
finish
