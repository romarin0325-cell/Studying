// Observe the released app with its DOM, menus, HUD and adaptive DPR enabled.
// The probe measures display intervals even when the combat loop has stopped.
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { openBrowser } from './harness.mjs';

const browser = await openBrowser();
try {
  for (const version of process.argv.slice(2)) {
    const { page, cdp, close } = await browser.page();
    page.on('pageerror', error => { throw error; });
    await cdp.send('Emulation.setCPUThrottlingRate', { rate: 2 });
    await cdp.send('Performance.enable');
    const metrics = async () => Object.fromEntries((await cdp.send('Performance.getMetrics')).metrics.map(m => [m.name, m.value]));
    async function measure(screen) {
      const before = await metrics();
      const sample = await page.evaluate(() => new Promise(resolve => {
        const intervals = [];
        let last;
        function frame(t) {
          if (last !== undefined) intervals.push(t - last);
          last = t;
          if (intervals.length < 120) return requestAnimationFrame(frame);
          intervals.sort((a, b) => a - b);
          resolve({ fps: 120000 / intervals.reduce((a, b) => a + b), p95: intervals[114],
            p99: intervals[118], worst: intervals[119], phase: astralDiagnostics.phase, paused: astralDiagnostics.paused });
        }
        requestAnimationFrame(frame);
      }));
      const after = await metrics();
      console.log(JSON.stringify({ version, screen, ...sample, scriptMs: (after.ScriptDuration - before.ScriptDuration) * 1000,
        layoutMs: (after.LayoutDuration - before.LayoutDuration) * 1000 }));
    }
    await page.goto(pathToFileURL(resolve(version, 'dist/AstralBloom.html')).href);
    await page.waitForFunction(() => window.astralDiagnostics?.ready);
    await measure('sortie');
    await page.click('#library');
    await measure('library');
    await page.click('#library-close');
    await page.click('#launch');
    await page.click('#help-done');
    await page.waitForFunction(() => astralDiagnostics.phase === 'wave');
    await measure('wave');
    await page.keyboard.press('Escape');
    await page.waitForFunction(() => astralDiagnostics.paused);
    await measure('pause');
    await close();
  }
} finally {
  await browser.close();
}
