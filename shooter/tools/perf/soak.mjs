// Accelerated fixed-step soak. Sample after GC, outside the timed frame benchmark.
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {serve, openBrowser} from './harness.mjs';

const here = fileURLToPath(new URL('.', import.meta.url));
const root = path.resolve(here, '../../../..');
const src = '/' + path.relative(root, path.resolve(process.argv[2] || path.join(here, '../..'))).split(path.sep).join('/');
const {origin, close} = await serve(root);
const browser = await openBrowser();
try {
  const {page, cdp} = await browser.page();
  await page.goto(origin + '/' + path.relative(root, here).split(path.sep).join('/') + '/bench.html?' +
    new URLSearchParams({src, scenario:'dense', soak:1}));
  await page.waitForFunction(() => window.advanceMinute);
  for (let minute = 0; minute <= 30; minute++) {
    if (minute) await page.evaluate(() => window.advanceMinute());
    if (minute % 5) continue;
    await cdp.send('HeapProfiler.collectGarbage');
    const {usedSize, embedderHeapUsedSize} = await cdp.send('Runtime.getHeapUsage');
    console.log(JSON.stringify({minute, usedSize, embedderHeapUsedSize, ...await page.evaluate(() => window.sample())}));
  }
} finally {
  await browser.close();
  close();
}
