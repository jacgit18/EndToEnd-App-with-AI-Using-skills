#!/usr/bin/env node
// Lighthouse on the production build, mobile and desktop, first visit (a fresh profile each run, service worker not involved).
//   node scripts/lighthouse.mjs                 build, serve, audit, print the scores
//   node scripts/lighthouse.mjs --check         the same, and exit 1 if a score is under the floors below (a regression), 2 if it could not say
//   node scripts/lighthouse.mjs --url=URL       audit a running site (the live app, a preview) instead; no build
//   node scripts/lighthouse.mjs --tab=daily     audit ?open=<tab> (board, daily, progress, program, settings)
// Scores wobble by about 3 points on a busy machine: repeat (--runs=3 takes the median) before calling a change a regression or a fix.
// Load gate: the 1-minute load average is read before the build and after every audit. A start above half the cores (LOAD_LIMIT=n sets another
// limit), or a later reading above twice that limit or 6 over it, whichever is higher (the build and Chrome add load of their own), marks the
// performance and layout-shift numbers INVALID, neither a pass nor a regression, and --check exits 2. An accessibility, best practices or SEO
// floor that was measured and failed still exits 1, because load does not cause it. Exit 2 also means something was not measured: a form factor
// with no result, a score or layout shift Lighthouse could not compute, or (with --check) a crashed run among several.
// Needs Playwright's Chromium (npx playwright install chromium; found through Playwright itself, so it works on Linux, macOS and Windows, or set CHROME_PATH).
// Lighthouse runs from npx at the pinned version below: its scoring changes between majors, so raise LIGHTHOUSE together with the floors, on purpose.
import { spawn, spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync } from 'node:fs';
import { createServer } from 'node:net';
import * as os from 'node:os';
import { join } from 'node:path';
import { chromium } from '@playwright/test';

const args = process.argv.slice(2);
const opt = (name, fallback) => (args.find(a => a.startsWith(`--${name}=`)) || '').slice(name.length + 3) || fallback;
const runs = Number(opt('runs', '1'));
if (!Number.isInteger(runs) || runs < 1) { console.error('--runs must be a whole number, 1 or more'); process.exit(2); }
const cores = os.availableParallelism?.() ?? os.cpus().length; // availableParallelism arrived in Node 18.14
const loadLimit = Number(process.env.LOAD_LIMIT?.trim() || cores / 2);
if (!(loadLimit > 0 && Number.isFinite(loadLimit))) { console.error('LOAD_LIMIT must be a number above 0'); process.exit(2); }
const peakLimit = Math.max(2 * loadLimit, loadLimit + 6); // the 6 is room for the run's own load on a small machine
const loads = [];
const sampleLoad = () => { if (process.platform !== 'win32') loads.push(os.loadavg()[0]); }; // Windows has no load average (always 0)
const LIGHTHOUSE = 'lighthouse@13.5.0';
const shell = process.platform === 'win32'; // npx and npm are .cmd files there
const tab = opt('tab', '');
// Floors: the lowest scores that count as "not worse than now". The goal is 100 everywhere; raise a floor when a change earns it.
const FLOORS = { mobile: { performance: 88, accessibility: 100, 'best-practices': 100, seo: 100 }, desktop: { performance: 97, accessibility: 100, 'best-practices': 100, seo: 100 } };
const MAX_CLS = 0.01;

const chrome = process.env.CHROME_PATH || chromium.executablePath();
if (!chrome || !existsSync(chrome)) { console.error('No Chromium found. Run: npx playwright install chromium (or set CHROME_PATH)'); process.exit(2); }

let server;
const stop = () => { if (server && server.exitCode === null) server.kill(); };
process.on('exit', stop);
let base = opt('url', '');
sampleLoad();
if (!base) {
  if (spawnSync('npm', ['run', 'build'], { stdio: 'inherit', shell }).status !== 0) process.exit(2);
  // A port nobody is using, so a server left over from an earlier run can never be audited in place of this build (--strictPort: if it is taken
  // in the meantime, vite exits and we stop).
  const port = await new Promise(r => { const t = createServer(); t.listen(0, '127.0.0.1', () => { const { port: p } = t.address(); t.close(() => r(p)); }); });
  // Vite is run with node directly, not through npx or a shell: killing a wrapper would leave the real server running.
  server = spawn(process.execPath, [join('node_modules', 'vite', 'bin', 'vite.js'), 'preview', '--port', String(port), '--strictPort', '--host', '127.0.0.1'], { stdio: ['ignore', 'ignore', 'inherit'] });
  base = `http://127.0.0.1:${port}/`;
  const up = async () => { try { return (await fetch(base)).ok; } catch { return false; } };
  const deadline = Date.now() + 30_000;
  while (!(await up())) {
    if (server.exitCode !== null) { console.error(`The preview server stopped (is port ${port} already in use?). Nothing was audited.`); process.exit(2); }
    if (Date.now() > deadline) { console.error('The preview server did not answer within 30 s.'); process.exit(2); }
    await new Promise(r => setTimeout(r, 250));
  }
}
const url = tab ? `${base}${base.includes('?') ? '&' : '?'}open=${tab}` : base;
const out = mkdtempSync(join(os.tmpdir(), 'lighthouse-'));
const median = xs => [...xs].sort((a, b) => a - b)[Math.floor(xs.length / 2)];

let failed = false;
let failedWhateverTheLoad = false;
let unaudited = false; // something has no number at all
let crashed = false; // a run among several gave no report
for (const form of ['mobile', 'desktop']) {
  const results = [];
  for (let i = 0; i < runs; i++) {
    const file = join(out, `${form}-${i}.json`);
    const r = spawnSync('npx', ['-y', LIGHTHOUSE, url, ...(form === 'desktop' ? ['--preset=desktop'] : ['--form-factor=mobile']), '--output=json', `--output-path=${file}`, '--quiet', '--chrome-flags=--headless=new --no-sandbox'], { env: { ...process.env, CHROME_PATH: chrome }, stdio: 'ignore', shell });
    sampleLoad();
    if (r.status !== 0 || !existsSync(file)) { console.error(`Lighthouse failed (${form}).`); crashed = true; continue; }
    results.push(JSON.parse(readFileSync(file, 'utf8')));
  }
  if (!results.length) { unaudited = true; continue; } // nothing audited is never a pass, with or without --check
  // A score or metric Lighthouse could not compute is null or missing: leave it out, and never read it as 0.
  const measured = xs => { const n = xs.filter(Number.isFinite); return n.length ? median(n) : null; };
  const score = k => { const s = measured(results.map(j => j.categories[k]?.score)); return s === null ? null : Math.round(100 * s); };
  const metric = id => measured(results.map(j => j.audits[id]?.numericValue));
  const shown = (v, f) => v === null ? 'n/a' : f(v);
  const cls = metric('cumulative-layout-shift');
  console.log(`\n${form} (${url}, median of ${results.length})`);
  const scores = Object.fromEntries(['performance', 'accessibility', 'best-practices', 'seo'].map(k => [k, score(k)]));
  console.log('  ' + Object.entries(scores).map(([k, v]) => `${k} ${v ?? 'n/a'}`).join('  '));
  const seconds = v => (v / 1000).toFixed(1);
  console.log(`  FCP ${shown(metric('first-contentful-paint'), seconds)} s  LCP ${shown(metric('largest-contentful-paint'), seconds)} s  TBT ${shown(metric('total-blocking-time'), Math.round)} ms  CLS ${shown(cls, v => v.toFixed(3))}`);
  const failing = new Set(results.flatMap(j => Object.values(j.audits).filter(a => a.score !== null && a.score < 1 && a.scoreDisplayMode === 'binary').map(a => a.id)));
  if (failing.size) console.log(`  failing audits: ${[...failing].join(', ')}`);
  for (const [k, floor] of Object.entries(FLOORS[form])) {
    if (scores[k] === null) { console.log(`  NOT MEASURED: ${k}`); unaudited = true; }
    else if (scores[k] < floor) { console.log(`  UNDER FLOOR: ${k} ${scores[k]} < ${floor}`); failed = true; if (k !== 'performance') failedWhateverTheLoad = true; }
  }
  if (cls === null) { console.log('  NOT MEASURED: CLS'); unaudited = true; }
  else if (cls > MAX_CLS) { console.log(`  UNDER FLOOR: CLS ${cls.toFixed(3)} > ${MAX_CLS}`); failed = true; }
}
stop();
const peak = Math.max(...loads);
const busy = loads.length > 0 && (loads[0] > loadLimit || peak > peakLimit);
console.log(loads.length ? `\nload ${loads[0].toFixed(1)} at the start (limit ${loadLimit}), peak ${peak.toFixed(1)} (limit ${peakLimit.toFixed(1)})` : '\nload not checked on this platform: confirm the machine was idle before citing these numbers');
if (busy) console.log('INVALID: the machine was too busy, so the performance and layout-shift numbers are neither a pass nor a regression. Rerun when idle.');
// Order matters: a failure that load does not cause is reported even when something else could not be measured.
const check = args.includes('--check');
if (check && failedWhateverTheLoad) process.exit(1);
if (unaudited) process.exit(2);
if (!check) process.exit(0);
process.exit(busy ? 2 : failed ? 1 : crashed ? 2 : 0);
