// The whole sitting in a real browser: the first tap, the guide, a defeat, every reward screen, the ending, the
// challenge and the online parts, at phone sizes. Pictures go to test-results/ for a person to look at.
//   node shooter_public/tests/flow.mjs [chromium] [webkit]
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import playwright from 'playwright';
import { web } from '../build.mjs';
import { serve } from '../tools/serve.mjs';
import { RELEASE } from '../src/release.js';

const root = fileURLToPath(new URL('../', import.meta.url)), out = path.join(root, 'test-results'), engines = process.argv.slice(2).filter(n => ['chromium', 'webkit'].includes(n));
if (!engines.length) engines.push('chromium');
await fs.rm(out, { recursive: true, force: true }); await fs.mkdir(out, { recursive: true });
const report = { engines: {}, problems: [] };
const KEY = 'astral-bloom-public-v1';

// Handed in before the page's own script: the same hook src/app.js offers, plus a way through a stage in no time.
const HOOK = () => {
  globalThis.__ASTRAL_TEST__ = api => { globalThis.__t = api; };
  globalThis.__through = until => {
    const g = globalThis.__t.game;
    for (let i = 0; i < 30000 && g.phase !== until; i++) {
      g.player.invincible = 9;
      if (g.phase === 'wave') { for (const e of g.enemies) if (e.hp > 0) g.damage(e, e.hp + 1e6, e.x, e.y); g.time = Math.max(g.time, g.stage.duration + .1); g.scriptClock = g.time; g.planIndex = g.plan.length; }
      if (g.phase === 'boss' && g.boss?.card >= 0 && g.boss.hp > 0) { g.boss.invuln = 0; g.damage(g.boss, g.boss.hp + 1e6, g.boss.x, g.boss.y); }
      g.update(1 / 60);
    }
    return g.phase;
  };
  globalThis.__fall = () => { const g = globalThis.__t.game; g.player.lives = 0; g.phase = 'defeat'; g.finished = true; g.emit('defeat'); };
};
async function open(browser, { url, width, height, storage, touch = true, reduced = false, engine }) {
  const context = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: 2, hasTouch: touch, isMobile: engine === 'chromium' && touch, reducedMotion: reduced ? 'reduce' : 'no-preference', locale: 'ko-KR', timezoneId: 'Asia/Tokyo' });
  const page = await context.newPage(), errors = []; page.on('pageerror', e => errors.push(e.message)); page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  await page.addInitScript(HOOK); const ready = () => page.waitForFunction(() => globalThis.astralDiagnostics?.ready); await page.goto(url); await ready();
  if (storage) { await page.evaluate(([key, value]) => localStorage.setItem(key, value), [KEY, JSON.stringify(storage)]); await page.reload(); await ready(); }
  const name = `${engine}-${width}x${height}`, tap = selector => page.locator(selector).click(), state = () => page.evaluate(() => astralDiagnostics);
  // Everything a finger needs must be on the screen, and no word may be cut off.
  async function look(id) {
    await page.waitForTimeout(480); await page.screenshot({ path: path.join(out, `${name}-${id}.png`) }); if (process.env.ASTRAL_SHOTS_IN_LOG) await page.screenshot({ path: path.join(out, `${name}-${id}.jpg`), type: 'jpeg', quality: 46, scale: 'css' });
    const found = await page.evaluate(() => {
      const bad = [], shown = el => el.getClientRects().length && getComputedStyle(el).visibility !== 'hidden' && !el.closest('[hidden]'), layer = document.querySelector('#modal:not([hidden])') ?? document.querySelector('#title:not([hidden])') ?? document.querySelector('#screen:not([hidden])'); if (!layer) return bad;
      for (const el of layer.querySelectorAll('button')) { if (!shown(el)) continue; const r = el.getBoundingClientRect(), scrolls = el.closest('.menu-scroll,.roster,.pop-body,.draw-body,.wardrobe-heroes,.ending-body,.sortie'); if (!scrolls && (r.left < -1 || r.right > innerWidth + 1 || r.top < -1 || r.bottom > innerHeight + 1)) bad.push(`밖으로 나간 버튼: ${el.id || el.textContent.trim().slice(0, 20)}`); }
      for (const el of layer.querySelectorAll('h1,h2,h3,b,strong,small,p,.primary,.secondary,.launch,.gift')) { if (!shown(el) || el.closest('.sizer,[aria-hidden]')) continue; const s = getComputedStyle(el); if (el.scrollWidth > el.clientWidth + 2 && el.clientWidth && s.display !== 'inline' && s.overflowX !== 'visible') bad.push(`잘린 글: ${el.textContent.trim().slice(0, 30)}`); else { const r = el.getBoundingClientRect(), box = el.closest('button,.gift,.panel')?.getBoundingClientRect(); if (box && r.width && (r.right > box.right + 3 || r.left < box.left - 3) && !el.closest('.roster,.run-artifact,.road')) bad.push(`상자를 넘은 글: ${el.textContent.trim().slice(0, 30)}`); } }
      return [...new Set(bad)];
    });
    for (const problem of found) report.problems.push(`${name} ${id}: ${problem}`);
  }
  return { page, context, errors, tap, state, look, through: until => page.evaluate(u => __through(u), until), fall: () => page.evaluate(() => __fall()), when: (fn, arg) => page.waitForFunction(fn, arg), close: () => context.close() };
}
const flying = p => p.when(() => astralDiagnostics.where === 'flight' && ['intro', 'wave'].includes(astralDiagnostics.phase));
const drag = async (page, moves) => { await page.mouse.move(195, 560); await page.mouse.down(); for (const [x, y] of moves) await page.mouse.move(x, y, { steps: 6 }); await page.mouse.up(); };

// ---------- one person, from the first tap to the ending ----------
async function sitting(browser, engine, url, width, height) {
  const p = await open(browser, { url, width, height, engine }), { page, tap, look, state } = p, times = {};
  await look('01-title'); assert.equal((await state()).where, 'title'); assert.equal(await page.locator('#title button:visible').count(), 2, 'one start button and the sound');
  const before = Date.now(); await tap('#title-start'); await flying(p); times.firstTapToSky = Date.now() - before;
  await page.waitForSelector('#coach.visible.move'); await look('02-guide-move'); // it follows the game's own clock, slow on a slow machine
  assert.equal(await page.locator('#coach').evaluate(el => getComputedStyle(el).pointerEvents), 'none', 'the guide takes no touch');
  // Leaving in the middle of the guide, by every door, and coming back.
  await tap('#pause'); await look('03-pause'); await tap('#return'); await page.waitForSelector('#title-start'); assert.ok((await page.locator('#title-start').textContent()).includes('이어서')); await tap('#title-start'); await flying(p);
  await page.reload(); await p.when(() => astralDiagnostics?.ready); assert.equal((await state()).where, 'title'); await tap('#title-start'); await flying(p);
  await page.goBack().catch(() => {}); await p.when(() => astralDiagnostics.paused); await tap('#resume'); assert.equal((await state()).paused, false);
  await page.evaluate(() => { __t.game.player.invincible = 1e9; }); await drag(page, [[90, 500], [300, 620], [195, 540]]); await page.waitForTimeout(2600); await look('04-first-minute');
  await page.evaluate(() => { __t.game.player.invincible = 0; __t.game.bombs = 3; }); await p.through('quiz'); await page.waitForSelector('.run-artifact'); await look('05-pick'); await tap('.run-artifact >> nth=0'); await p.when(() => astralDiagnostics.room === 1 && astralDiagnostics.where === 'flight');
  assert.equal((await state()).artifacts.length, 4); await page.reload(); await p.when(() => astralDiagnostics?.ready); await tap('#title-start'); await p.when(() => astralDiagnostics.room === 1); assert.equal((await state()).artifacts.length, 4, 'the stage and its relic survive a reload');
  await p.through('quiz'); await page.waitForSelector('.run-artifact'); await look('06-pick-boss'); await page.locator('[data-pick]:not(:disabled)').last().click(); /* a breath, or a relic when life and bombs are full */ await p.when(() => astralDiagnostics.room === 2 && astralDiagnostics.where === 'flight');
  await p.through('boss'); await page.evaluate(() => { const g = __t.game; for (let i = 0; i < 200 && !(g.boss?.card >= 0 && g.boss.started); i++) g.update(1 / 60); g.boss.hp = g.boss.maxHp * .4; }); await page.waitForTimeout(1500); await look('07-boss');
  await p.fall(); await page.waitForSelector('#revive'); await look('08-revive'); await tap('#revive'); await p.when(() => astralDiagnostics.where === 'flight'); await p.fall(); await page.waitForSelector('#retry'); await look('09-defeat');
  await tap('#swap'); await look('10-swap'); await tap('#swap-go'); await p.when(() => astralDiagnostics.cheer === 1 && astralDiagnostics.room === 2);
  await p.through('victory'); await page.waitForSelector('#onward'); await look('11-win'); await tap('#onward'); await page.waitForSelector('#meet-fly'); await look('12-new-guardian'); await tap('#meet-fly'); await page.waitForSelector('#reveal-next'); await page.waitForTimeout(900); await look('13-draw-three');
  await tap('#reveal-next'); await flying(p); assert.equal((await state()).hero, 1); assert.equal((await state()).target.dungeon, 1); await page.waitForTimeout(1200); await look('14-second-sky');
  for (let id = 1; id < 6; id++) {
    assert.equal((await state()).target.dungeon, id);
    for (let room = 0; room < 2; room++) { await p.through('quiz'); await page.waitForSelector('.run-artifact'); await tap('.run-artifact >> nth=0'); await p.when(r => astralDiagnostics.room === r && astralDiagnostics.where === 'flight', room + 1); }
    await p.through('victory'); await page.waitForSelector('#onward'); if (id === 5) await look('15-last-win'); await tap('#onward');
    if (await page.locator('#meet-stay').count()) { if (id === 3) await look('16-guardian'); await tap(id % 2 ? '#meet-fly' : '#meet-stay'); } await page.waitForSelector('#reveal-next'); if (id === 4) { await page.waitForTimeout(900); await look('17-draw-later'); } await tap('#reveal-next');
    if (id === 1) { await page.waitForSelector('#costume-done'); await look('17-costume-comes'); } if (id === 2) assert.ok((await state()).profile.equipped.length === 4, 'the fourth slot is filled');
    if (await page.locator('#costume-done').count()) await tap('#costume-done'); if (id < 5) await flying(p);
  }
  await page.waitForSelector('#ending-go'); await page.waitForTimeout(700); await look('18-ending'); const s = await state(); assert.equal(s.profile.owned.length, 21); assert.ok(s.profile.ended); assert.equal(Object.keys(s.profile.clears.normal).length, 6);
  await tap('#ending-note'); await look('19-note'); await tap('[data-stop="easy"]'); await page.locator('#note-wish').fill('보스가 더 자주 나왔으면 좋겠어요'); await tap('#note-close');
  await page.waitForSelector('#ending-go'); await tap('#ending-close'); await page.waitForSelector('#launch'); await look('20-home'); assert.deepEqual((await state()).renderFaults, []); assert.deepEqual(p.errors, []);
  const kept = await page.evaluate(k => localStorage.getItem(k), KEY); await p.close(); return { times, save: JSON.parse(kept) };
}
// ---------- every other screen, from a save that has seen the ending ----------
async function rooms(browser, engine, url, width, height, save) {
  const rich = structuredClone(save); rich.flight = null; Object.assign(rich.profile, { shards: 34, tickets: 0 });
  const p = await open(browser, { url, width, height, engine, storage: rich }), { page, tap, look, state } = p;
  await look('30-home'); await tap('#dungeons'); await look('31-dungeons'); await tap('[data-level="hard"]'); await look('32-dungeons-hard'); await tap('#dungeon-close'); await tap('#equipment'); await look('33-relics'); await tap('#equipment-close');
  await tap('#wardrobe-open'); await look('34-wardrobe'); await tap('#costume-draw'); await page.waitForTimeout(400); await look('35-costume'); await tap('#costume-done'); await tap('#wardrobe-close'); await tap('#records'); await look('36-records'); await tap('#records-close'); await tap('#help'); await look('37-help'); await tap('#help-done');
  await tap('[data-hero="8"]'); await look('38-locked-guardian'); await tap('#event-open'); await look('39-event-chosen'); await tap('#launch'); await flying(p); await page.waitForTimeout(1500); await look('40-event-sky'); for (let r = 0; r < 2; r++) { await p.through('quiz'); await page.waitForSelector('.run-artifact'); await page.locator('[data-pick]:not(:disabled)').last().click(); /* a breath, or a relic when life and bombs are full */ await p.when(n => astralDiagnostics.room === n && astralDiagnostics.where === 'flight', r + 1); }
  await p.through('victory'); await page.waitForSelector('#onward'); await tap('#onward'); await page.waitForSelector('#reveal-next'); await tap('#reveal-close'); await page.waitForSelector('#launch');
  await tap('[data-sky="6"]'); await look('41-challenge-chosen'); await tap('#launch'); await flying(p); await p.through('quiz'); await page.waitForSelector('[data-pick="life"]'); await look('42-challenge-breath'); await page.locator('[data-pick]:not(:disabled)').first().click(); await p.when(() => astralDiagnostics.room === 1 && astralDiagnostics.where === 'flight'); await p.through('quiz'); await page.waitForSelector('[data-pick]'); await page.locator('[data-pick]:not(:disabled)').first().click(); await p.when(() => astralDiagnostics.room === 2 && astralDiagnostics.where === 'flight'); await p.through('quiz'); await page.waitForSelector('.run-artifact'); await look('43-challenge-relic'); await tap('.run-artifact >> nth=1'); await p.when(() => astralDiagnostics.stage === 1 && astralDiagnostics.where === 'flight');
  await page.reload(); await p.when(() => astralDiagnostics?.ready); await look('44-go-on'); await tap('#resume-later'); await look('45-home-go-on'); await tap('#resume-flight'); await p.when(() => astralDiagnostics.stage === 1 && astralDiagnostics.where === 'flight'); await p.fall(); await page.waitForSelector('#again'); await look('46-challenge-end'); assert.ok((await state()).profile.challenge.normal.score > 0); await tap('#to-home');
  assert.deepEqual(p.errors, []); await p.close();
  const many = structuredClone(rich); Object.assign(many.profile, { tickets: 5 }); let q = await open(browser, { url, width, height, engine, storage: many }); await q.tap('#equipment'); await q.page.waitForTimeout(1300); await q.look('50-draw-five'); await q.close();
  many.profile.tickets = 18; q = await open(browser, { url, width, height, engine, storage: many }); await q.tap('#equipment'); await q.page.waitForTimeout(1700); await q.look('51-draw-eighteen'); await q.close();
}
// ---------- a phone that refuses to save: the sitting still goes on ----------
async function unsaved(browser, engine, url) {
  const context = await browser.newContext({ viewport: { width: 390, height: 844 }, locale: 'ko-KR' }), page = await context.newPage(), errors = []; page.on('pageerror', e => errors.push(e.message));
  await page.addInitScript(HOOK); await page.addInitScript(() => { Storage.prototype.setItem = () => { throw new DOMException('no', 'QuotaExceededError'); }; }); await page.goto(url); await page.waitForFunction(() => globalThis.astralDiagnostics?.ready);
  const p = { page, when: (fn, arg) => page.waitForFunction(fn, arg) }, through = until => page.evaluate(u => __through(u), until), tap = s => page.locator(s).click();
  await tap('#title-start'); await flying(p); for (let r = 0; r < 2; r++) { await through('quiz'); await page.waitForSelector('.run-artifact'); await tap('.run-artifact >> nth=0'); await p.when(n => astralDiagnostics.room === n && astralDiagnostics.where === 'flight', r + 1); }
  await through('victory'); await page.waitForSelector('#onward'); assert.ok(await page.locator('.save-note').count()); await tap('#onward'); await tap('#meet-fly'); await page.waitForSelector('.draw-card'); await tap('#reveal-next'); await p.when(() => astralDiagnostics.where === 'flight' && astralDiagnostics.target.dungeon === 1); assert.equal(await page.evaluate(() => astralDiagnostics.profile.owned.length), 6); assert.deepEqual(errors, []); await context.close();
}
// ---------- the hosted page with ranking, counts and notes switched on ----------
async function hosted(browser, engine, save) {
  const config = path.join(out, 'release-on.json'), folder = path.join(out, 'web'); await fs.writeFile(config, JSON.stringify({ ranking: true, analytics: true, feedback: true })); await web({ outdir: folder, configFile: config }); const site = await serve(folder);
  try {
    const context = await browser.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, locale: 'ko-KR' }), page = await context.newPage(), errors = [], hosts = new Set(); let bytes = 0;
    page.on('pageerror', e => errors.push(e.message)); page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); }); page.on('request', r => { const u = new URL(r.url()); if (u.protocol.startsWith('http')) hosts.add(u.host); }); page.on('response', async r => { bytes += Number(r.headers()['content-length'] || (await r.body().catch(() => '')).length); });
    await page.addInitScript(HOOK); await page.goto(site.url); await page.waitForFunction(() => astralDiagnostics?.ready); await page.waitForTimeout(300); report.engines[engine].titleBytes = bytes; await page.waitForLoadState('networkidle'); report.engines[engine].readyBytes = bytes;
    await page.evaluate(([k, v]) => localStorage.setItem(k, v), [KEY, JSON.stringify({ ...save, flight: null, profile: { ...save.profile, challenge: { normal: { score: 43210, sky: 7, hero: 1, weapon: 0, done: false } } } })]); await page.reload(); await page.waitForFunction(() => astralDiagnostics?.ready);
    const tap = s => page.locator(s).click(), shot = async id => { await page.screenshot({ path: path.join(out, `${engine}-web-${id}.png`) }); if (process.env.ASTRAL_SHOTS_IN_LOG) await page.screenshot({ path: path.join(out, `${engine}-web-${id}.jpg`), type: 'jpeg', quality: 46, scale: 'css' }); };
    await tap('#records'); await page.waitForSelector('#rank-form'); await page.locator('#rank-name').fill('a'); await tap('#rank-form button'); await page.waitForSelector('.rank-error'); await page.locator('#rank-name').fill('별빛 루미'); await tap('#rank-form button'); await page.waitForSelector('.rank-error'); await page.locator('#rank-name').fill('별빛루미'); await tap('#rank-form button'); await page.waitForSelector('.rank-row.mine'); await page.waitForTimeout(400); await shot('60-ranking');
    assert.equal(site.db.prepare('SELECT score FROM rank_scores').get().score, 43210); await tap('#records-note'); await tap('[data-stop="stuck"]'); await page.locator('#note-wish').fill('두 번째 보스가 어려워요'); await shot('61-note'); await tap('#note-send'); await page.waitForSelector('.records-panel'); assert.equal(site.db.prepare('SELECT wish FROM notes').get().wish, '두 번째 보스가 어려워요');
    await tap('#rank-leave'); await page.waitForSelector('#rank-form'); assert.equal(site.db.prepare('SELECT count(*) AS n FROM rank_scores').get().n, 0); await tap('#records-close'); await tap('#launch'); await page.waitForFunction(() => astralDiagnostics.where === 'flight'); await page.evaluate(() => { Object.defineProperty(document, 'hidden', { configurable: true, get: () => true }); document.dispatchEvent(new Event('visibilitychange')); }); await page.waitForTimeout(600);
    const counted = site.db.prepare('SELECT event,sum(hits) AS n FROM daily_counts GROUP BY event').all().map(r => r.event); for (const e of ['step', 'flight_start', 'away']) assert.ok(counted.includes(e), e);
    assert.deepEqual([...hosts], [new URL(site.url).host], 'the page talks to nobody else'); assert.deepEqual(await context.cookies(), []); assert.deepEqual(errors, []); await context.close();
  } finally { await site.close(); await fs.rm(folder, { recursive: true, force: true }); }
}

const file = pathToFileURL(path.join(root, 'dist/AstralBloomPublic.html')).href;
try {
for (const engine of engines) {
  const browser = await playwright[engine].launch(); report.engines[engine] = {};
  try {
    const { times, save } = await sitting(browser, engine, file, 390, 844); Object.assign(report.engines[engine], times); await rooms(browser, engine, file, 390, 844, save);
    if (engine === 'chromium') { await sitting(browser, engine, file, 360, 640); await rooms(browser, engine, file, 360, 640, save); await rooms(browser, engine, file, 844, 390, save); await unsaved(browser, engine, file); }
    await hosted(browser, engine, save);
  } finally { await browser.close(); }
  console.log(engine, JSON.stringify(report.engines[engine]));
}
} finally {
// Where the pictures cannot be downloaded, the log can carry them (small copies, off unless asked for).
if (process.env.ASTRAL_SHOTS_IN_LOG) for (const name of (await fs.readdir(out)).filter(n => n.endsWith('.jpg')).sort()) { const text = (await fs.readFile(path.join(out, name))).toString('base64'); for (let i = 0; i * 30000 < text.length; i++) console.log(`SHOT ${name} ${i} ${text.slice(i * 30000, (i + 1) * 30000)}`); }
await fs.writeFile(path.join(out, 'report.json'), JSON.stringify(report, null, 2)); for (const line of report.problems) console.log('살펴볼 것:', line);
}
assert.equal(RELEASE.online.ranking || RELEASE.online.analytics || RELEASE.online.feedback, false, 'the repository keeps every online switch off');
