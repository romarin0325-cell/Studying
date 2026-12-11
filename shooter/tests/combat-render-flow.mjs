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
  // Speed-ups in the renderer must not change the picture. Effect art is drawn without its black
  // margin (it is added with 'lighter', where black adds nothing), and the world tint, vignette and
  // a spell card's dark base are one stretched strip. Both are compared with the plain way here.
  const same = await page.evaluate(async () => {
    const { renderer, art } = __combat, out = { off: [], trimmed: 0 };
    await art.ensureGameplay({ stage: 5, hero: 0, challenge: false });
    const screen = (w, h) => { const c = Object.assign(document.createElement('canvas'), { width: w, height: h }).getContext('2d', { alpha: false }); c.fillStyle = '#000'; c.fillRect(0, 0, w, h); return c; };
    const worst = (a, b) => { let m = 0; for (let i = 0; i < a.length; i++) m = Math.max(m, Math.abs(a[i] - b[i])); return m; };
    const own = renderer.c;
    try {
      for (const name of ['explosion', 'shockwave', 'spellcircle', 'dangersigil', 'godrays', 'prism', 'petals', 'nebula', 'clockwork']) for (const size of [256, 512]) {
        const image = renderer.tint(name, '#9fb6ff', size); if (!image) { out.off.push(`${name}: no picture`); continue; }
        if (renderer.trimmed(name, image)) out.trimmed++;
        for (const [scale, angle] of [[1.6, .7], [.3, 2.1]]) {
          const [plain, trimmed] = [false, true].map(trim => {
            const c = renderer.c = screen(640, 640), s = size * scale; c.globalCompositeOperation = 'lighter'; c.translate(320, 320); c.rotate(angle);
            if (trim) renderer.fxDraw(name, image, -s / 2, -s / 2, s, s); else c.drawImage(image, -s / 2, -s / 2, s, s);
            return c.getImageData(0, 0, 640, 640).data;
          });
          const d = worst(plain, trimmed); if (d > 2) out.off.push(`${name} ${size} x${scale}: off by ${d}`);
        }
      }
      const W = renderer.canvas.width, H = renderer.canvas.height, h = renderer.height;
      for (const base of ['', '#0a0418']) {
        const [plain, strip] = [false, true].map(merged => {
          const c = screen(W, H); c.setTransform(renderer.scaleX, 0, 0, renderer.scaleY, 0, 0);
          const sky = c.createLinearGradient(0, 0, 450, h); sky.addColorStop(0, '#3a6fb0'); sky.addColorStop(1, '#d08a4a'); c.fillStyle = sky; c.fillRect(0, 0, 450, h);
          if (merged) c.drawImage(renderer.overlay(base), 0, 0, 450, h);
          else {
            c.fillStyle = '#050a193e'; c.fillRect(0, 0, 450, h);
            const v = c.createLinearGradient(0, 0, 0, h); v.addColorStop(0, '#06102199'); v.addColorStop(.2, '#06102110'); v.addColorStop(.8, '#080c2010'); v.addColorStop(1, '#080c2099'); c.fillStyle = v; c.fillRect(0, 0, 450, h);
            if (base) { c.fillStyle = 'rgba(10,4,24,.66)'; c.fillRect(0, 0, 450, h); }
          }
          return c.getImageData(0, 0, W, H).data;
        });
        const d = worst(plain, strip); if (d > 3) out.off.push(`screen tint ${base || 'plain'}: off by ${d}`);
      }
    } finally { renderer.c = own; }
    return out;
  });
  assert.deepEqual(same.off, []); assert.ok(same.trimmed >= 12, `only ${same.trimmed} effect pictures were trimmed`);
  // The first bomb of a run must not build pictures mid-fight: the loading step plays one bomb
  // off screen first. After that a real bomb of the same setup adds nothing new, and the warm-up
  // leaves the renderer's own state as it found it.
  const warm = await page.evaluate(async () => {
    const { Game, renderer, art } = __combat, setup = { hero: 3, weapon: 0, stage: 2, height: renderer.height };
    await art.ensureGameplay({ stage: setup.stage, hero: setup.hero, challenge: false });
    const make = (seed, onEvent) => { const g = new Game({ ...setup, seed, onEvent }); g.costumeIndex = -1; return g; };
    const pictures = () => [...renderer.tints.values()].reduce((n, m) => n + [...m.values()].reduce((k, x) => k + x.size, 0), 0) + renderer.fxBoxes.size;
    const state = () => JSON.stringify(['trail', 'trailClock', 'hurt', 'warnBanner', 'cutin', 'declareCut', 'breakFx', 'spellFade', 'spellKey', 'spellBaked', 'slowFrames'].map(k => renderer[k])) + [...renderer.faults.keys()];
    renderer.tints.clear(); renderer.fxBoxes.clear(); // earlier checks drew every bomb already
    renderer.trail.push({ x: 1, y: 2, tilt: 0 }); renderer.hurt = .5; const before = state();
    const drawn = renderer.prewarm(onEvent => make(7, onEvent)), after = state(), warmed = pictures();
    renderer.trail.length = 0; renderer.hurt = 0;
    const g = make(99, e => renderer.feedback(e.type, e));
    for (let i = 0; i < 300 && g.phase === 'intro'; i++) g.update(1 / 60);
    g.bombs = 1; g.player.invincible = 9; g.bomb();
    for (let i = 0; i < 150; i++) { g.player.invincible = 9; g.update(1 / 60); renderer.render(g, 1 / 60); }
    return { drawn, same: before === after, added: pictures() - warmed };
  });
  assert.ok(warm.drawn >= 4, `warm-up drew ${warm.drawn} frames`); assert.ok(warm.same, 'warm-up changed the renderer state'); assert.equal(warm.added, 0, 'the first real bomb still built pictures');
  console.log(JSON.stringify({ checks: ['A warm-up bomb before the run left nothing for the first real bomb to build', `Drew ${result.count.cards} spell cards, ${result.count.sentinels} sentinels, ${result.count.rooms} rooms, ${result.count.weapons} weapons and ${result.count.ultimates} ultimates (${result.count.draws} frames) without an error`] }));
} finally { await browser.close(); }
