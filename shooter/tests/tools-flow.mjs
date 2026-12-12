import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { chromium } from 'playwright';
import { convertSave } from '../save.js';
import { HEROES, DUNGEONS } from '../content.js';
import { SPELLS } from '../spells.js';

const browser = await chromium.launch();
try {
  const page = await browser.newPage({ offline: true, viewport: { width: 390, height: 844 } });
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  const open = name => page.goto(new URL('../dist/AstralBloom' + name + '.html', import.meta.url).href);
  await open('SaveMigrator');
  const old = { campaign: { version: 2, tickets: [{ difficulty: 'hard', dungeon: 3 }] }, best: { 'hard-3': 15 } };
  await page.fill('textarea', JSON.stringify(old));
  const download = page.waitForEvent('download');
  await page.click('button');
  assert.deepEqual(JSON.parse(await readFile(await (await download).path())), convertSave(old));
  assert.equal(await page.evaluate(() => localStorage.length), 0);

  await open('BalanceLab');
  const ready = count => page.waitForFunction(n => globalThis.lab?.arenas.length === n && lab.arenas.every(a => a.g), count);
  await ready(2);
  assert.equal(await page.locator('[data-pick="A"] option').count(), HEROES.length * 2);
  await page.click('[data-tab="table"]');
  await page.click('[data-tab="boss"]');
  await ready(1);
  assert.equal(await page.locator('#b-stage option').count(), DUNGEONS.length);
  await page.selectOption('#b-stage', '11');
  await ready(1);
  await page.click('[data-card="2"]');
  await ready(1);
  assert.equal(await page.evaluate(() => {
    lab.step(.1);
    return lab.arenas[0].g.spell.name;
  }), SPELLS[11][2].name);
  await page.click('[data-tab="compare"]');
  await ready(2);
  await page.evaluate(() => lab.step(.5));
  assert.deepEqual(errors, []);
  console.log('Offline converter download and all four balance lab tabs passed.');
} finally {
  await browser.close();
}
