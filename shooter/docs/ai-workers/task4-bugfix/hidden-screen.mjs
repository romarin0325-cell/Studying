// The grading checks for task 3, run in the real built game. Usage: node hidden-screen.mjs <game folder>
// Copied into tests/ of the game under test so that playwright resolves. Prints one line per check.
import fs from 'node:fs/promises';
import { chromium } from 'playwright';
const root = new URL('../', import.meta.url);
const original = await fs.readFile(new URL('dist/AstralBloom.html', root), 'utf8'), marker = "Object.defineProperty(globalThis, 'astralDiagnostics'";
if (!original.includes(marker)) throw new Error('build has no diagnostics');
const file = new URL('artifacts/hidden-screen.html', root); await fs.mkdir(new URL('artifacts/', root), { recursive: true });
await fs.writeFile(file, original.replace(marker, `globalThis.__t={get renderer(){return renderer},get game(){return game},get paused(){return paused},startGame};\n${marker}`));
const browser = await chromium.launch({ headless: true });
const DRAWS = ['drawWorld', 'drawSpellField', 'drawHazards', 'drawZones', 'drawSights', 'drawEnemies', 'drawPickups', 'drawSunBeam', 'drawBlasts', 'drawCancels', 'drawTrait', 'drawPlayer', 'drawBomb', 'drawLasers', 'drawBullets', 'drawSparks', 'drawPopups', 'drawOverlays'];
const TITLE = '게임을 멈췄어요', NORMAL = '잠시, 숨 고르기';
let passed = 0, total = 0;
async function check(name, body) {
  total++; const page = await browser.newPage({ viewport: { width: 390, height: 844 } }), errors = [];
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); }); page.on('pageerror', e => errors.push(`page: ${e.message}`));
  try {
    await page.goto(file.href); await page.waitForFunction(() => globalThis.astralDiagnostics?.ready);
    await page.evaluate(async () => { await __t.startGame(0, true); });
    if (await page.locator('#help-done').isVisible().catch(() => false)) await page.click('#help-done');
    await page.waitForFunction(() => __t.game?.totalTime > .2);
    await page.evaluate(() => {
      __t.game.player.invincible = 1e9;
      globalThis.ticks = n => new Promise(done => { const step = () => n-- > 0 ? requestAnimationFrame(step) : done(); step(); });
      // A step that breaks half way: it has saved, rotated, clipped and faded the canvas and never undoes it.
      globalThis.broke = (name, when = () => true) => { const real = __t.renderer[name]; let calls = 0; __t.renderer[name] = function (...a) { calls++; if (!when(calls, ...a)) return real.apply(this, a); const c = this.c; c.save(); c.save(); c.translate(90, 90); c.rotate(1); c.beginPath(); c.rect(0, 0, 1, 1); c.clip(); c.globalAlpha = .01; c.globalCompositeOperation = 'lighter'; throw new Error('broken ' + name); }; };
      globalThis.heal = name => { delete __t.renderer[name]; };
      globalThis.look = () => ({ paused: __t.paused, title: document.querySelector('#modal h2')?.textContent ?? '', copy: document.querySelector('#modal .intro-copy')?.textContent ?? '' });
      // Is the canvas clean when this step begins?
      globalThis.probe = name => { const real = __t.renderer[name], seen = globalThis.seen = []; __t.renderer[name] = function (...a) { const c = this.c, m = c.getTransform(); c.save(); c.setTransform(1, 0, 0, 1, 0, 0); const alpha = c.globalAlpha, mode = c.globalCompositeOperation; c.globalAlpha = 1; c.globalCompositeOperation = 'source-over'; c.fillStyle = '#ff00ff'; c.fillRect(150, 150, 6, 6); const px = c.getImageData(152, 152, 1, 1).data; c.restore(); seen.push({ scale: Math.abs(m.a - this.scaleX) < 1e-6 && Math.abs(m.b) < 1e-9, alpha, mode, clip: !(px[0] === 255 && px[1] === 0 && px[2] === 255) }); return real.apply(this, a); }; };
    });
    const fail = await body(page, errors);
    if (fail) console.log(`✖ T3 ${name}: ${fail}`); else { passed++; console.log(`✔ T3 ${name}`); }
  } catch (error) { console.log(`✖ T3 ${name}: ${String(error.message).split('\n')[0].slice(0, 160)}`); } finally { await page.close(); }
}
const is = (value, want, what) => JSON.stringify(value) === JSON.stringify(want) ? '' : `${what} ${JSON.stringify(value)}`;

await check('a frame without faults draws the same steps in the same order', async page => is(await page.evaluate(async DRAWS => {
  const order = []; for (const name of DRAWS) { const real = __t.renderer[name]; __t.renderer[name] = function (...a) { order.push(name); return real.apply(this, a); }; } order.length = 0; __t.renderer.render(__t.game, 1 / 60); return order; }, DRAWS), DRAWS, 'order'));
await check('one broken step leaves every other step drawn', async page => is(await page.evaluate(DRAWS => {
  const seen = new Set(); for (const name of DRAWS.slice(1)) { const real = __t.renderer[name]; __t.renderer[name] = function (...a) { seen.add(name); return real.apply(this, a); }; } broke('drawWorld'); __t.renderer.render(__t.game, 1 / 60); return DRAWS.slice(1).filter(n => !seen.has(n)); }, DRAWS), [], 'missing'));
await check('the next step starts on a clean canvas', async page => is(await page.evaluate(async () => { probe('drawCancels'); broke('drawBlasts'); await ticks(12); __t.game.cam.shake = 0; return [seen.length > 5, seen.slice(-1)[0]]; }), [true, { scale: true, alpha: 1, mode: 'source-over', clip: false }], 'canvas'));
await check('the next frame starts on a clean canvas', async page => is(await page.evaluate(async () => { probe('drawWorld'); broke('drawOverlays'); await ticks(12); return [seen.length > 5, seen.slice(-1)[0]]; }), [true, { scale: true, alpha: 1, mode: 'source-over', clip: false }], 'canvas'));
await check('a broken decoration never stops the run', async page => is(await page.evaluate(async () => { for (const n of ['drawBlasts', 'drawOverlays', 'drawSparks', 'drawTrait']) broke(n); const t = __t.game.totalTime; await ticks(40); return [look().paused, __t.game.totalTime > t]; }), [false, true], 'state'));
await check('a broken step is reported once', async (page, errors) => { await page.evaluate(async () => { broke('drawBlasts'); await ticks(40); }); return errors.length === 1 ? '' : `${errors.length} console errors`; });
for (const name of ['drawEnemies', 'drawHazards', 'drawLasers', 'drawBullets', 'drawPlayer']) await check(`the run stops when ${name} stays broken`, async page => is(await page.evaluate(async name => { broke(name); await ticks(30); const t = __t.game.totalTime; await ticks(8); const s = look(); return [s.paused, __t.game.totalTime === t, s.title, s.copy]; }, name), [true, true, TITLE, '화면을 제대로 그리지 못했어요.계속해도 다시 멈추면 출격 화면으로 나가 주세요.'], 'state'));
await check('the run stops when a detonation cannot be drawn', async page => is(await page.evaluate(async () => { __t.game.effects.push({ type: 'detonation', x: 100, y: 200, radius: 60, wait: 60, life: 90, age: 0, color: '#ffffff' }); broke('drawEffect', (n, f) => f.type === 'detonation'); await ticks(30); const s = look(); return [s.paused, s.title]; }), [true, TITLE], 'state'));
await check('a broken decorative effect stops neither the run nor other effects', async page => is(await page.evaluate(async () => {
  __t.game.effects.unshift({ type: 'bogus', x: 100, y: 200, radius: 60, life: 90, age: 0, color: '#ffffff' }); __t.game.effects.push({ type: 'detonation', x: 100, y: 200, radius: 60, wait: 60, life: 90, age: 0, color: '#ffffff' });
  const real = __t.renderer.drawEffect; let drawn = 0; __t.renderer.drawEffect = function (f, ...a) { if (f.type === 'bogus') throw new Error('broken effect'); if (f.type === 'detonation') drawn++; return real.call(this, f, ...a); };
  await ticks(40); return [look().paused, drawn > 20]; }), [false, true], 'state'));
await check('two missing frames in a row are forgiven', async page => is(await page.evaluate(async () => { broke('drawBullets', n => n % 6 < 2); await ticks(60); return look().paused; }), false, 'paused'));
await check('three missing frames in a row are not', async page => is(await page.evaluate(async () => { broke('drawBullets', n => n <= 3); await ticks(20); const s = look(); return [s.paused, s.title]; }), [true, TITLE], 'state'));
await check('continue works, and stops again if still broken', async page => {
  await page.evaluate(async () => { broke('drawBullets'); await ticks(20); }); if (!(await page.evaluate(() => look().paused))) return 'did not stop';
  await page.click('#resume'); await page.evaluate(() => ticks(30)); const again = await page.evaluate(() => [look().paused, look().title]); if (again[0] !== true || again[1] !== TITLE) return `second time ${JSON.stringify(again)}`;
  await page.evaluate(() => heal('drawBullets')); await page.click('#resume'); return is(await page.evaluate(async () => { const t = __t.game.totalTime; await ticks(30); return [look().paused, __t.game.totalTime > t]; }), [false, true], 'after repair'); });
await check('the pause button shows the usual window', async page => { await page.click('#pause'); return is(await page.evaluate(() => [look().paused, look().title]), [true, NORMAL], 'state'); });
await check('Escape shows the usual window, also after a fault', async page => {
  await page.evaluate(async () => { broke('drawBullets'); await ticks(20); heal('drawBullets'); }); if (await page.locator('#resume').isVisible()) await page.click('#resume');
  await page.evaluate(() => ticks(10)); await page.keyboard.press('Escape'); return is(await page.evaluate(() => [look().paused, look().title]), [true, NORMAL], 'state'); });
console.log(`T3 screen ${passed}/${total}`);
await browser.close();
