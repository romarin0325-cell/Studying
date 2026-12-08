import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';
import {chromium} from 'playwright';

const game = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const viewer = path.join(game, 'scripts/art/StarGardenExpansionSDComparison.html');
const screenshot = path.join(game, 'test-results/expansion-comparison-smoke.png');
const mobileScreenshot = path.join(game, 'test-results/expansion-comparison-mobile.png');
await fs.mkdir(path.dirname(screenshot), {recursive: true});
const browser = await chromium.launch({headless: true});
const errors = [];
try {
  const page = await browser.newPage({viewport: {width: 1440, height: 1000}});
  page.on('pageerror', error => errors.push(error.message));
  await page.goto(pathToFileURL(viewer).href);
  await page.locator('#grid [data-pick]').first().waitFor();
  assert.equal(await page.locator('#grid [data-pick]').count(), 58, 'current expansion roster count');

  await page.locator('#filter').selectOption('expansion');
  assert.equal(await page.locator('#grid [data-pick]').count(), 16, 'expansion-only filter count');
  await page.locator('#filter').selectOption('all');
  await page.locator('#rosterView').selectOption('all');
  assert.equal(await page.locator('#grid [data-pick]').count(), 58, 'four-direction roster count');

  await page.locator('[data-pick="sakura"]').click();
  await page.getByRole('button', {name: '네 방향', exact: true}).click();
  assert.ok(await page.locator('#stage .rowlab').count() >= 4, 'four-direction comparison stage');
  await page.getByRole('button', {name: '두 캐릭터 겹침', exact: true}).click();
  assert.equal(await page.locator('#blendControls').isHidden(), false, 'overlay controls visible');

  await page.locator('#lineScope').selectOption('pins');
  await page.locator('#lineFeature').selectOption('eye');
  assert.ok(await page.locator('#lineStrip [data-line-ref]').count() >= 2, 'selected companion lineup');
  await page.locator('#lineFrontLock').check();
  const frontOrder = await page.locator('#lineStrip [data-line-ref]').evaluateAll(nodes => nodes.map(node => node.dataset.lineRef));
  await page.locator('#lineStep').click();
  assert.equal(await page.locator('#lineDir').inputValue(), '1', 'lineup rotates one direction at a time');
  const backOrder = await page.locator('#lineStrip [data-line-ref]').evaluateAll(nodes => nodes.map(node => node.dataset.lineRef));
  assert.deepEqual(backOrder, frontOrder, 'front height order remains fixed while rotating');
  await page.locator('#lineStep').click();
  assert.equal(await page.locator('#lineDir').inputValue(), '2', 'lineup advances to the next direction');
  await page.locator('#openRuler').click();
  assert.equal(await page.locator('#rulerDialog').isVisible(), true, 'ruler dialog opens');
  await page.locator('#rulerDialog [data-close]').click();

  await page.locator('#reviewWho').selectOption('ancient_soul');
  await page.locator('#memo').fill('확장판 현재 배포본 기준 스모크 기록');
  assert.ok(await page.evaluate(() => Object.keys(localStorage).some(key => key.startsWith('sg.cast.review.v1.'))), 'review is persisted locally');

  await page.screenshot({path: screenshot, fullPage: true});
  await page.setViewportSize({width: 390, height: 844});
  await page.reload();
  await page.locator('#grid [data-pick]').first().waitFor();
  const mobileGeometry = await page.evaluate(() => ({
    documentWidth: document.documentElement.scrollWidth,
    viewportWidth: innerWidth,
    visibleToolbar: document.querySelector('.toolbar')?.getBoundingClientRect().bottom <= innerHeight + 1,
  }));
  assert.ok(mobileGeometry.documentWidth <= mobileGeometry.viewportWidth + 1, 'mobile comparison viewer has no horizontal overflow');
  assert.equal(mobileGeometry.visibleToolbar, true, 'mobile toolbar remains visible');
  await page.evaluate(() => window.scrollTo(0, 0));
  await page.screenshot({path: mobileScreenshot, fullPage: false});
  assert.deepEqual(errors, [], 'comparison viewer has no page errors');
  console.log(JSON.stringify({ok: true, roster: 58, expansion: 16, mobile: mobileGeometry, screenshot, mobileScreenshot}, null, 2));
} finally {
  await browser.close();
}
