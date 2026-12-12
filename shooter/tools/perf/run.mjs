// Runs tools/perf/bench.html in headless Chromium with a phone viewport and a slowed CPU,
// once per renderer version, alternating the order, and prints frame-time percentiles.
//
//   node shooter/tools/perf/run.mjs [--base <folder>] [--throttle 4] [--reps 3] [--frames 600]
//                                   [--scenarios wave,dense,spell,bomb,chain] [--flush] [--gpu] [--json out.json]
//
// <folder> is another checkout's shooter folder (for example a `git worktree` of main) and must be
// inside the folder this script serves, which is the parent of the repository. Without --base only
// the current version is measured. Headless Chromium draws on the CPU, so these numbers show where
// work went and whether it shrank; they are not phone frame rates.
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { serve, openBrowser } from './harness.mjs';

const here = path.dirname(fileURLToPath(import.meta.url)), shooter = path.resolve(here, '../..');
const args = process.argv.slice(2), opt = (name, fallback) => { const i = args.indexOf(`--${name}`); return i >= 0 ? args[i + 1] : fallback; };
const root = path.resolve(shooter, '../..'), throttle = Number(opt('throttle', 4)), reps = Number(opt('reps', 3)), frames = Number(opt('frames', 600));
const scenarios = opt('scenarios', 'wave,dense,spell,bomb,chain').split(','), flush = args.includes('--flush');
const versions = [{ name: 'new', dir: shooter }];
if (opt('base')) versions.unshift({ name: 'base', dir: path.resolve(opt('base')) });
for (const v of versions) { v.url = '/' + path.relative(root, v.dir).split(path.sep).join('/'); if (v.url.startsWith('/..')) throw new Error(`${v.dir} is outside ${root}`); }

const { origin, close: stopServer } = await serve(root);

const pct = (sorted, q) => sorted.length ? sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * q))] : 0;
function summarize(result) {
  const col = i => result.rows.map(r => r[i]).sort((a, b) => a - b), mean = a => a.reduce((s, x) => s + x, 0) / Math.max(1, a.length);
  const interval = col(0), update = col(1), draw = col(2), readback = col(3), total = result.rows.map(r => r[1] + r[2] + r[3]).sort((a, b) => a - b);
  return {
    fps: 1000 / mean(interval), p50: pct(interval, .5), p95: pct(interval, .95), p99: pct(interval, .99),
    over25: interval.filter(x => x > 25).length / interval.length, over34: interval.filter(x => x > 34).length / interval.length,
    updateP95: pct(update, .95), drawP95: pct(draw, .95), drawMean: mean(draw), readbackP95: pct(readback, .95), workP95: pct(total, .95), workP99: pct(total, .99), worst: interval.at(-1), workMean: mean(total),
    allocMBps: result.allocatedBytes / 1048576 / (result.frames / 60), collections: result.collections, bullets: Math.max(...result.rows.map(r => r[4])), faults: result.faults
  };
}
const median = list => { const s = [...list].sort((a, b) => a - b); return (s[Math.floor((s.length - 1) / 2)] + s[Math.floor(s.length / 2)]) / 2; };

const browser = await openBrowser({ gpu: args.includes('--gpu') }), out = [];
try {
  for (const scenario of scenarios) {
    const [name, hero] = scenario.split(':');
    const runs = Object.fromEntries(versions.map(v => [v.name, []]));
    for (let rep = 0; rep < reps; rep++) for (const v of rep % 2 ? [...versions].reverse() : versions) {
      const { page, cdp, wait, close } = await browser.page(), errors = [];
      page.on('pageerror', e => errors.push(e.message));
      await cdp.send('Emulation.setCPUThrottlingRate', { rate: throttle });
      const query = new URLSearchParams({ src: v.url, scenario: name, frames, ...(hero ? { hero } : {}), ...(flush ? { flush: 1 } : {}) });
      await page.goto(`${origin}/${path.relative(root, here).split(path.sep).join('/')}/bench.html?${query}`);
      await wait(() => globalThis.benchResult || globalThis.benchError, { timeout: 600000, polling: 500 });
      const [result, benchError] = await page.evaluate(() => [globalThis.benchResult, globalThis.benchError]);
      await close();
      if (errors.length || benchError || !result || result.faults.length) throw new Error(`${scenario} ${v.name}: ${benchError || errors.join('; ') || result?.faults.join(', ')}`);
      runs[v.name].push(summarize(result));
    }
    const row = { scenario };
    for (const v of versions) {
      const list = runs[v.name], keys = Object.keys(list[0]).filter(k => typeof list[0][k] === 'number');
      row[v.name] = Object.fromEntries(keys.map(k => [k, median(list.map(r => r[k]))]));
      row[v.name].faults = [...new Set(list.flatMap(r => r.faults))];
    }
    out.push(row);
    const f = x => x.toFixed(1);
    for (const v of versions) { const r = row[v.name]; console.log(`${scenario.padEnd(8)} ${v.name.padEnd(4)} fps ${f(r.fps)}  frame p50/p95/p99 ${f(r.p50)}/${f(r.p95)}/${f(r.p99)} ms  >25ms ${(r.over25 * 100).toFixed(0)}%  >34ms ${(r.over34 * 100).toFixed(0)}%  update p95 ${f(r.updateP95)}  draw p95 ${f(r.drawP95)}  readback p95 ${f(r.readbackP95)}  work p95 ${f(r.workP95)} ms  alloc ${f(r.allocMBps)} MB/s  gc ${r.collections}`); }
  }
} finally { await browser.close(); stopServer(); }
if (opt('json')) await fs.writeFile(opt('json'), JSON.stringify({ throttle, reps, frames, flush, gpu: args.includes('--gpu'), results: out }, null, 2));
