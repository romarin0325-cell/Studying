import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import { chromium } from 'playwright';
import { createProfile } from '../card_pixel/game/src/engine/meta.js';
import { createRun } from '../card_pixel/game/src/engine/run.js';
import { createSaveStore, RUN_VERSION } from '../card_pixel/game/src/engine/save.js';
import { create as createDaily } from '../card_pixel/game/src/engine/daily-store.js';
import { createCoreRoster } from '../card_pixel/game/tests/support/core.mjs';

const url = path => new URL('../' + path, import.meta.url).href;
const file = input => ({ name: 'original.json', mimeType: 'application/json', buffer: Buffer.from(JSON.stringify(input)) });
const browser = await chromium.launch();
const context = await browser.newContext({ offline: true, acceptDownloads: true });
const tool = await context.newPage();
const errors = [];
context.on('page', page => page.on('pageerror', error => errors.push(error.message)));
tool.on('pageerror', error => errors.push(error.message));
await tool.addInitScript(() => {
  Object.defineProperty(window, 'localStorage', { get() { throw Error('변환기가 게임 저장소에 접근했습니다.'); } });
});

async function convert(input) {
  await tool.locator('#source').setInputFiles(file(input));
  await tool.waitForFunction(() => document.querySelector('#report').textContent !== '기록을 읽고 있습니다.');
  const message = await tool.locator('#report').textContent();
  assert.ok(await tool.locator('#download').isEnabled(), message);
  const downloaded = tool.waitForEvent('download');
  await tool.locator('#download').click();
  const download = await downloaded;
  assert.equal(download.suggestedFilename(), 'original-converted.json');
  return JSON.parse(await fs.readFile(await download.path(), 'utf8'));
}

async function reject(input) {
  await tool.locator('#source').setInputFiles(file(input));
  await tool.waitForFunction(() => document.querySelector('#report').textContent !== '기록을 읽고 있습니다.');
  assert.ok(await tool.locator('#download').isDisabled());
}

const oldRun = {
  mode: 'origin', gameType: 'challenge', tickets: 19, enemyScale: 6,
  inventory: ['holy_night', 'holy_night', 'kobold'], deck: ['holy_night', null, 'kobold'],
  activeBonusPoolIds: ['holy_night'], currentToeicSession: { temporary: true },
  activeSpecialCardSelections: { jasmine: 'jasmine_valentine' },
  quiz_stats: { correct: 7, total: 9 }, extension: { preserve: true }
};
const oldGlobal = {
  unlocked_modes: ['origin', 'chaos'], unlocked_bonus_cards: ['holy_night'],
  unlocked_special_cards: ['jasmine_valentine'], achievements: { origin: true },
  chaosTickets: 17, chaosTicketVersion: 2, bonusPoolPresets: [[], ['holy_night'], null],
  activeBonusPoolPresetIndex: 1, monthlyMission: { missions: { endless40: { progress: 1 } } }
};

try {
  await tool.goto(url('card/dist/CardSaveMigrator.html'));
  const partial = await convert(oldRun);
  assert.deepEqual(Object.keys(partial.values), ['cardRpgSave']);
  const old = { format: 'astra-progress', version: 1, values: { cardRpgSave: { ...oldRun, saveSchemaVersion: 1 },
    cardRpgGlobal: oldGlobal, cardRpgVocab: ['word'], cardRpgCollocation: ['pair'], cardRpgCollocationDetails: { pair: { word: 'a' } },
    cardRpgRecords: ['이전 공통 기록'], cardRpgApiKey: 'excluded' } };
  const card = await convert(old);
  const { cardRpgSave: run, cardRpgGlobal: global } = card.values;
  assert.deepEqual(run.inventory, ['holy_bomb', 'holy_bomb', 'kobold']);
  assert.deepEqual(run.deck, ['holy_bomb', null, 'kobold']);
  assert.equal(run.saveSchemaVersion, 2);
  assert.equal(run.currentToeicSession, undefined);
  assert.deepEqual(run.extension, oldRun.extension);
  assert.deepEqual(run.activeSpecialCardSelections, oldRun.activeSpecialCardSelections);
  assert.ok(global.unlocked_bonus_cards.includes('holy_bomb'));
  assert.equal(global.chaosTickets, 17);
  assert.deepEqual(global.monthlyMission.missions.endless35.progress, 1);
  assert.deepEqual(global.cardPoolConfig.profiles.classic.presets[0].extraCardIds, []);
  assert.deepEqual(global.cardPoolConfig.profiles.classic.presets[1].extraCardIds, ['holy_bomb']);
  assert.equal(card.values.cardRpgApiKey, undefined);
  assert.deepEqual(await convert(card), card);
  const obsoleteTickets = await convert({ ...old, values: { cardRpgGlobal: { ...oldGlobal, chaosTicketVersion: 1 } } });
  assert.equal(obsoleteTickets.values.cardRpgGlobal.chaosTickets, 0);
  assert.match(await tool.locator('#report').textContent(), /17장이 0장으로 조정/);
  assert.deepEqual(await convert(obsoleteTickets), obsoleteTickets);
  await reject({ ...oldRun, saveSchemaVersion: 99 });
  await reject({ ...old, version: 2 });
  await reject({ format: 'another-game', inventory: [] });
  await reject({});
  await reject({ ...old, values: { cardRpgGlobal: { ...oldGlobal, cardPoolConfig: { version: 99 } } } });
  await reject({ ...oldRun, runCardPool: { source: 'basic_set', baseCardIds: ['unknown-card'] } });

  for (const path of ['card/dist/DREAMWEAVER.html', 'card_legacy/dist/DREAMWEAVER-Legacy.html']) {
    const page = await context.newPage();
    await page.goto(url(path));
    await page.waitForFunction(() => RPG._featuresInstalled);
    const partialWithOldProfile = await page.evaluate(({ oldRun, oldGlobal }) =>
      CardProgressTransfer.validateImport(oldRun, oldGlobal).cardRpgSave, { oldRun, oldGlobal });
    assert.deepEqual(partialWithOldProfile.runCardPool.extraCardIds, ['holy_bomb']);
    await page.evaluate(() => { RPG.loadGlobalData(); RPG.initNewGame('origin'); });
    for (let i = 0; i < 2; i++) {
      await page.evaluate(() => RPG.startGame('load'));
      assert.ok(await page.evaluate(() => RPG.saveGame(false)));
    }
    // A second tab can change a field during the confirmation step.
    await page.evaluate(async input => {
      await CardProgressTransfer.importFile(new File([JSON.stringify(input)], 'converted.json'), {
        notify: message => { window.importMessage = message; }
      });
      Storage.save(Storage.keys.VOCAB, ['saved-while-confirming']);
    }, card);
    await page.locator('#confirm-yes').click();
    const afterConflict = await page.evaluate(() => ({
      words: Storage.load(Storage.keys.VOCAB), message: window.importMessage
    }));
    assert.deepEqual(afterConflict.words, ['saved-while-confirming']);
    assert.match(afterConflict.message, /기록이 바뀌었습니다/);
    await page.evaluate(async input => {
      await CardProgressTransfer.importFile(new File([JSON.stringify(input)], 'converted.json'));
    }, card);
    await Promise.all([page.waitForNavigation(), page.locator('#confirm-yes').click()]);
    await page.waitForFunction(() => RPG._featuresInstalled);
    for (let i = 0; i < 2; i++) {
      const restored = await page.evaluate(() => {
        RPG.startGame('load');
        if (!RPG.saveGame(false)) throw Error('save failed');
        return { run: JSON.parse(localStorage.getItem(Storage.keys.SAVE)), tickets: RPG.global.chaosTickets };
      });
      assert.deepEqual(restored.run.inventory, run.inventory);
      assert.deepEqual(restored.run.deck, run.deck);
      assert.deepEqual(restored.run.quiz_stats, oldRun.quiz_stats);
      assert.deepEqual(restored.run.wrongWords, ['word']);
      assert.deepEqual(restored.run.wrongCollocationDetails, old.values.cardRpgCollocationDetails);
      assert.equal(restored.tickets, 17);
      assert.equal(restored.run.tickets, 19);
    }
    await page.close();
  }

  const deps = createCoreRoster();
  const profile = createProfile();
  profile.recruits.ash = { bond: 3, since: 1 };
  profile.notebook.chapters = [1, 2, 4];
  profile.records.runs = 1;
  profile.records.appliedRuns = ['previous-expedition'];
  profile.records.clears.ember_volcano = { easy: 1, normal: 0, nightmare: 0 };
  const slots = new Map();
  const storage = { getItem: k => slots.get(k) ?? null, setItem: (k,v) => slots.set(k,v), removeItem: k => slots.delete(k) };
  const daily = createDaily(storage, deps).start({ profile, now: new Date(2026, 10, 21, 12), expectedDayKey: '2026-11-21', kind: 'official' });
  assert.ok(daily.ok, daily.reason);
  const relayInput = createSaveStore(storage, deps).exportBackup({ profile, dailyRun: daily.run,
    run: createRun({ ...deps, dungeonId: 'dawn_forest', seed: 7 }), settings: { sound: false, shake: false, flash: true } });
  relayInput.session.run.version = 1;
  delete relayInput.session.profile.ui.entry;
  delete relayInput.session.run.run.joinOrder;
  const oldDaily = JSON.parse(relayInput.daily.active.snapshot);
  oldDaily.version = 1;
  relayInput.daily.active.snapshot = JSON.stringify(oldDaily);
  relayInput.damagedDaily = 'preserved-damaged-original';
  const relay = await convert(relayInput);
  assert.equal(relay.session.run.version, RUN_VERSION);
  assert.equal(JSON.parse(relay.daily.active.snapshot).version, RUN_VERSION);
  assert.equal(relay.session.profile.ui.entry.legacy, true);
  assert.deepEqual(relay.session.profile.recruits, profile.recruits);
  assert.equal(relay.damagedDaily, relayInput.damagedDaily);
  assert.deepEqual(relay.settings, relayInput.settings);
  assert.deepEqual(await convert(relay), relay);
  const store = createSaveStore(storage, deps);
  store.loadDetailed();
  for (let i = 0; i < 2; i++) {
    assert.ok(store.restoreBackup(relay).ok);
    assert.deepEqual(store.load().profile.records.appliedRuns, ['previous-expedition']);
    assert.equal(createDaily(storage, deps).resume().run.id, daily.run.id);
  }
  await reject({ ...relay, version: 42 });
  await reject({ ...relay, session: { ...relay.session, run: { ...relay.session.run, version: 99 } } });
  await reject({ ...relay, daily: { ...relay.daily, active: { ...relay.daily.active, snapshot: 'broken' } } });
  const page = await context.newPage();
  await page.goto(url('card_pixel/game/dist/Relaymare.html'));
  await page.locator('.coach-skip:visible').click();
  await page.locator('#title.on .b-set').click();
  await page.locator('[data-backup-action="import"]:visible').click();
  await page.locator('#meta-backup-file').setInputFiles(file(relay));
  await Promise.all([page.waitForNavigation(), page.locator('#meta-backup-confirm').click()]);
  const imported = await page.evaluate(() => {
    const prefix = localStorage.getItem('relaymare.activeSlot') === 'b' ? 'relaymare.slotB.' : '';
    return { session: JSON.parse(localStorage.getItem(prefix + 'relaymare.session')),
      daily: JSON.parse(localStorage.getItem(prefix + 'relaymare.daily')) };
  });
  assert.deepEqual(imported.session.run, relay.session.run);
  assert.deepEqual(imported.daily, relay.daily);
  assert.deepEqual(imported.session.profile.recruits, profile.recruits);
  assert.deepEqual(imported.session.profile.records.appliedRuns, ['previous-expedition']);
  assert.deepEqual(errors, []);
  console.log('Offline downloads, repeated conversion, 3 shipped game restores, active daily checkpoint and rejected files passed.');
} finally {
  await browser.close();
}
