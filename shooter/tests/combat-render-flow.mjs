// Draws every fight for real. Unit tests run the rules without a screen, so a
// wrong effect name or a missing picture only shows up here. The release HTML
// is stepped by hand: any error while updating or drawing fails the run.
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import { chromium } from 'playwright';

const root = new URL('../', import.meta.url);
await fs.mkdir(new URL('artifacts/', root), { recursive: true });
const original = await fs.readFile(new URL('dist/AstralBloom.html', root), 'utf8');
const marker = "Object.defineProperty(globalThis, 'astralDiagnostics'";
assert.ok(original.includes(marker));
const file = new URL('artifacts/combat-render.html', root);
await fs.writeFile(file, original.replace(marker, `globalThis.__combat={Game,HEROES,DUNGEONS,get renderer(){return renderer},get art(){return art},get game(){return game},get paused(){return paused},startGame,resumeGame,stop(){cancelAnimationFrame(raf)}};\n${marker}`));
const browser = await chromium.launch({ headless: true });
try {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } }), errors = [];
  page.on('pageerror', e => errors.push(e.message));
  await page.goto(file.href); await page.waitForFunction(() => astralDiagnostics?.ready);
  await page.evaluate(async () => { await __combat.startGame(0, true); __combat.stop(); });
  const result = await page.evaluate(async () => {
    const { Game, HEROES, DUNGEONS, renderer, art } = __combat, failures = [], count = { cards: 0, sentinels: 0, rooms: 0, weapons: 0, ultimates: 0, draws: 0 };
    const run = (label, g, seconds, each, every = 4) => {
      try {
        for (let i = 0; i < seconds * 60; i++) { g.player.invincible = Math.max(g.player.invincible, .1); each?.(g, i); g.update(1 / 60); if (i % every === 0) { renderer.render(g, every / 60); count.draws++; } }
      } catch (error) { failures.push(`${label}: ${error.stack?.slice(0, 300) || error}`); }
    };
    const make = options => { const g = new Game({ height: renderer.height, seed: 41, ...options, onEvent: e => renderer.feedback(e.type, e) }); g.costumeIndex = -1; return g; };
    for (const dungeon of DUNGEONS) {
      await art.ensureGameplay({ stage: dungeon.id, hero: 0, challenge: false });
      for (let card = 0; card < 3; card++) {
        const g = make({ stage: dungeon.id, mode: 'hard', hero: dungeon.id % 9 }); g.startStage(dungeon.id, 2); g.spawnBoss(); g.phase = 'boss'; g.declareCard(card);
        run(`${dungeon.name} card ${card}`, g, 12, g => { g.boss.hp = Math.max(g.boss.hp, 1e6); }); count.cards++;
        g.boss.invuln = 0; try { g.damage(g.boss, 1e9, g.boss.x, g.boss.y); } catch (error) { failures.push(`${dungeon.name} break: ${error.message}`); }
        run(`${dungeon.name} after card ${card}`, g, 2);
      }
      const s = make({ stage: dungeon.id, challenge: dungeon.id === 6 }); s.startStage(dungeon.id, 1); s.phase = 'wave'; s.plan = []; s.spawnSentinel(); run(`${dungeon.name} sentinel`, s, 7); count.sentinels++;
      const e = s.enemies.find(e => e.miniboss); if (e) s.damage(e, 1e9, e.x, e.y); run(`${dungeon.name} sentinel falls`, s, 1);
      const r = make({ stage: dungeon.id, challenge: dungeon.id === 6, hero: 4 }); r.startStage(dungeon.id, 0); run(`${dungeon.name} room`, r, 22, null, 6); count.rooms++;
    }
    for (let hero = 0; hero < 9; hero++) {
      await art.ensureGameplay({ stage: 1, hero, challenge: false });
      for (let weapon = 0; weapon < 2; weapon++) { const g = make({ stage: 1, hero, weapon }); g.startStage(1, 0); g.power = 5; run(`${HEROES[hero].name} weapon ${weapon}`, g, 9); count.weapons++; }
      for (const artifacts of [[], ['sun'], ['holyflame']]) {
        const g = make({ stage: 1, hero, artifacts }); g.startStage(1, 2); g.spawnBoss(); g.phase = 'boss'; g.declareCard(0);
        run(`${HEROES[hero].name} ultimate ${artifacts}`, g, artifacts.length ? 3 : 9, (g, i) => { g.boss.hp = 1e6; if (i === 130) { g.bombs = 1; g.bomb(); } }); count.ultimates++;
      }
      const hurt = make({ stage: 1, hero }); hurt.startStage(1, 0); hurt.phase = 'wave'; hurt.player.invincible = 0; hurt.hitPlayer(); run(`${HEROES[hero].name} hurt`, hurt, 1.5);
    }
    for (const [layer, error] of renderer.faults) failures.push(`${layer}: ${error.stack?.slice(0, 300) || error}`);
    return { failures, count };
  });
  assert.deepEqual(result.failures, []); assert.deepEqual(errors, []);
  assert.deepEqual([result.count.cards, result.count.sentinels, result.count.rooms, result.count.weapons, result.count.ultimates], [36, 12, 12, 18, 27]);
  // When something cannot be drawn: a decoration is skipped, a threat pauses the run before it can hit unseen.
  await page.evaluate(async () => { await __combat.startGame(0, true); });
  await page.waitForFunction(() => ['intro', 'wave'].includes(__combat.game?.phase));
  if (await page.locator('#help-done').isVisible().catch(() => false)) await page.click('#help-done');
  const broken = await page.evaluate(async () => {
    const { renderer } = __combat, frames = n => new Promise(done => { const step = () => n-- > 0 ? requestAnimationFrame(step) : done(); step(); });
    const damage = name => { renderer[name] = function () { this.c.save(); this.c.beginPath(); this.c.rect(0, 0, 1, 1); this.c.clip(); this.c.globalAlpha = 0; throw new Error('broken ' + name); }; };
    const out = {};
    let bulletsDrawn = 0; const drawBullets = renderer.drawBullets; renderer.drawBullets = function (...a) { bulletsDrawn++; return drawBullets.apply(this, a); };
    damage('drawBlasts'); await frames(20); delete renderer.drawBlasts;
    out.decoration = { paused: __combat.paused, bulletsDrawn, faults: [...renderer.faults.keys()] };
    damage('drawBullets'); await frames(20); const time = __combat.game.totalTime; await frames(10);
    out.threat = { paused: __combat.paused, stopped: __combat.game.totalTime === time, title: document.querySelector('#modal h2')?.textContent };
    delete renderer.drawBullets; __combat.resumeGame(); await frames(20);
    out.repaired = { paused: __combat.paused, moving: __combat.game.totalTime > time };
    const update = __combat.game.update; __combat.game.update = () => { throw new Error('broken update'); }; await frames(10);
    out.rules = { paused: __combat.paused, title: document.querySelector('#modal h2')?.textContent };
    delete __combat.game.update; __combat.resumeGame(); await frames(10); out.after = __combat.paused;
    // A clip left behind by the broken layer must not survive it.
    const c = renderer.c; c.fillStyle = '#ff0000'; c.setTransform(1, 0, 0, 1, 0, 0); c.globalAlpha = 1; c.fillRect(100, 100, 4, 4); out.pixel = [...c.getImageData(101, 101, 1, 1).data].slice(0, 3);
    return out;
  });
  assert.equal(broken.decoration.paused, false); assert.ok(broken.decoration.bulletsDrawn > 5); assert.deepEqual(broken.decoration.faults, ['blasts']);
  assert.deepEqual(broken.threat, { paused: true, stopped: true, title: '게임을 멈췄어요' });
  assert.deepEqual(broken.repaired, { paused: false, moving: true });
  assert.deepEqual(broken.rules, { paused: true, title: '게임을 멈췄어요' }); assert.equal(broken.after, false);
  assert.deepEqual(broken.pixel, [255, 0, 0]);
  // A score star really has a star's shape, gold or (when it pays nothing) grey.
  const stars = await page.evaluate(() => {
    const { renderer } = __combat, c = renderer.c, fills = []; c.fill = function (...a) { fills.push(c.fillStyle); return CanvasRenderingContext2D.prototype.fill.apply(c, a); };
    renderer.drawCancels({ cancels: [{ x: 100, y: 200, age: .1, value: 10 }, { x: 200, y: 200, age: .1, value: 0 }] }, 0); delete c.fill; return fills;
  });
  assert.deepEqual(stars, ['#fff6cf', '#8d95ab']);
  console.log(JSON.stringify({ checks: [`Drew ${result.count.cards} spell cards, ${result.count.sentinels} sentinels, ${result.count.rooms} rooms, ${result.count.weapons} weapons and ${result.count.ultimates} ultimates (${result.count.draws} frames) without an error`] }));
} finally { await browser.close(); }
