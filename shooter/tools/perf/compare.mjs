// Compares two renderer versions pixel by pixel on the bench scenarios (see compare.html).
//
//   node shooter/tools/perf/compare.mjs --base <folder> [--other <folder>] [--scenarios wave,dense,spell,bomb,chain]
//                                       [--snaps 60,150,240] [--out <folder for PNG pairs>]
//
// --other defaults to this checkout. A pixel counts as different when any colour channel differs
// by more than 2 (of 255); gradients are dithered, so a difference of 1-2 is normal.
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { serve, openBrowser } from './harness.mjs';

const here = path.dirname(fileURLToPath(import.meta.url)), shooter = path.resolve(here, '../..');
const args = process.argv.slice(2), opt = (name, fallback) => { const i = args.indexOf(`--${name}`); return i >= 0 ? args[i + 1] : fallback; };
const root = path.resolve(shooter, '../..'), base = path.resolve(opt('base') || shooter), other = path.resolve(opt('other') || shooter), outDir = opt('out');
const rel = dir => '/' + path.relative(root, dir).split(path.sep).join('/');
const { origin, close: stopServer } = await serve(root), browser = await openBrowser();
let worst = 0;
try {
  for (const scenario of opt('scenarios', 'wave,dense,spell,bomb,chain').split(',')) {
    const [name, hero] = scenario.split(':');
    const { page, wait, close } = await browser.page(), errors = [];
    page.on('pageerror', e => errors.push(e.message));
    const query = new URLSearchParams({ a: rel(base), b: rel(other), scenario: name, ...(outDir ? { png: 1 } : {}), snaps: opt('snaps', '60,150,240'), ...(hero ? { hero } : {}) });
    await page.goto(`${origin}${rel(here)}/compare.html?${query}`);
    await wait(() => globalThis.compareResult, { timeout: 600000, polling: 500 }).catch(() => {});
    const result = await page.evaluate(() => globalThis.compareResult); await close();
    if (errors.length || !result) throw new Error(`${scenario}: ${errors.join('; ') || 'no result'}`);
    for (const f of result.frames) {
      if (!f.same || f.over2) process.exitCode = 1;
      worst = Math.max(worst, f.over2);
      console.log(`${scenario.padEnd(8)} frame ${String(f.frame).padStart(4)}  differing pixels ${(f.over2 * 100).toFixed(3)}% (>8: ${(f.over8 * 100).toFixed(3)}%)  max ${f.max}  mean ${f.mean.toFixed(3)}${f.same ? '' : '  GAME STATE DIFFERS'}`);
      if (outDir) for (const side of ['a', 'b']) { await fs.mkdir(outDir, { recursive: true }); await fs.writeFile(path.join(outDir, `${scenario.replace(':', '-')}-${f.frame}-${side === 'a' ? 'base' : 'new'}.png`), Buffer.from(f[side].split(',')[1], 'base64')); }
    }
    if (result.faults.some(list => list.length)) throw new Error(`${scenario} faults: base ${result.faults[0].join(', ') || 'none'} / new ${result.faults[1].join(', ') || 'none'}`);
  }
} finally { await browser.close(); stopServer(); }
console.log(`largest share of differing pixels: ${(worst * 100).toFixed(3)}%`);
