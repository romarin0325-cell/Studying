import { instrument } from './helpers.mjs';
// Draws every fight for real. Unit tests run the rules without a screen, so a
// wrong effect name or a missing picture only shows up here. The release HTML
// is stepped by hand: any error while updating or drawing fails the run.
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import { chromium } from 'playwright';

const root = new URL('../', import.meta.url);
await fs.mkdir(new URL('artifacts/', root), { recursive: true });
const original = await fs.readFile(new URL('dist/AstralBloom.html', root), 'utf8');
const file = new URL('artifacts/combat-render.html', root);
await fs.writeFile(file, instrument(original, `globalThis.__combat={Game,HEROES,DUNGEONS,COSTUMES,get renderer(){return renderer},get art(){return art},get game(){return game},get paused(){return paused},startGame,resumeGame,stop(){cancelAnimationFrame(raf)}};`));
const browser = await chromium.launch({ headless: true });
try {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } }), errors = [];
  page.on('pageerror', e => errors.push(e.message));
  await page.goto(file.href); await page.waitForFunction(() => astralDiagnostics?.ready);
  await page.evaluate(async () => { await __combat.startGame(0, true); __combat.stop(); });
  // A missing transitive import once broke every hit only in the offline build.
  assert.deepEqual(await page.evaluate(() => {
    const g = new __combat.Game({ hero: 8 });
    g.phase = 'wave';
    g.update(1 / 60);
    const lives = g.player.lives;
    g.player.invincible = 0;
    g.hitPlayer();
    return [g.trait.rewindUsed, g.player.lives === lives];
  }), [true, true]);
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
  // Rumi's sun beam grows out of a faded point: at no power may its foot end in a flat bright edge.
  const foot = await page.evaluate(async () => {
    const { Game, renderer, art } = __combat, own = renderer.c, out = [];
    await art.ensureGameplay({ stage: 1, hero: 0, challenge: false });
    const g = new Game({ hero: 0, weapon: 1, height: renderer.height }), p = g.player;
    const c = renderer.c = Object.assign(document.createElement('canvas'), { width: 450, height: 900 }).getContext('2d', { alpha: false, willReadFrequently: true });
    const bloom = renderer.fxDraw; renderer.fxDraw = () => {}; // the beam itself, without the blossom over it
    try {
      for (const width of [16, 22, 28]) for (const heat of [0, 1]) {
        g.ws.beam = { on: 1, width, heat }; c.globalCompositeOperation = 'source-over'; c.globalAlpha = 1; c.fillStyle = '#000'; c.fillRect(0, 0, 450, 900);
        c.globalCompositeOperation = 'lighter'; renderer.drawSunBeam(g, 0);
        const { data } = c.getImageData(0, 0, 450, 900), x0 = Math.round(p.x); let step = 0, lit = 0;
        for (let x = x0 - 60; x <= x0 + 60; x++) for (let y = Math.round(p.y) - 70; y < Math.round(p.y) + 20; y++) { const a = data[(y * 450 + x) * 4], b = data[((y + 1) * 450 + x) * 4]; lit = Math.max(lit, a); if (Math.abs(x - x0) > 12) step = Math.max(step, a - b); }
        out.push({ width, heat, step, lit });
      }
    } finally { renderer.c = own; renderer.fxDraw = bloom; delete renderer.fxDraw; }
    return out;
  });
  for (const f of foot) { assert.ok(f.lit > 200, JSON.stringify(f)); assert.ok(f.step < 70, `the beam is cut off flat at its foot: ${JSON.stringify(f)}`); }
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
  // of the same setup off screen first (prewarm). That warm-up must leave nothing behind but
  // finished pictures: not the renderer's frame-to-frame state, not the real game's dice, score
  // or rewards, not a single pixel of what the real game then shows.
  const warm = await page.evaluate(async () => {
    const { Game, HEROES, COSTUMES, renderer, art } = __combat, R = renderer.constructor, out = { problems: [], setups: 0 };
    const fail = text => out.problems.push(text);
    // Every renderer field is either frame-to-frame state, a picture cache or canvas setup.
    const kinds = [R.LIVE, R.CACHE, R.SETUP].flat();
    for (const name of Object.keys(renderer)) if (kinds.filter(k => k === name).length !== 1) fail(`renderer field ${name} is not in exactly one of LIVE, CACHE, SETUP`);
    const pictures = () => [...renderer.tints.values()].reduce((n, m) => n + [...m.values()].reduce((k, x) => k + x.size, 0), 0) + renderer.fxBoxes.size + renderer.glows.size;
    // The fields a frame changes, named here as well as in R.LIVE, so a field that slips out of
    // R.LIVE (and so is no longer put back after a warm-up) still fails the checks below.
    const frame = ['trail', 'trailClock', 'cutin', 'declareCut', 'breakFx', 'hurt', 'warnBanner', 'lightTrails', 'ox', 'oy', 'slowFrames', 'spellFade', 'spellKey'];
    for (const k of frame) if (!R.LIVE.includes(k)) fail(`${k} changes every frame but is not put back after a warm-up`);
    const liveState = r => JSON.stringify([...new Set([...frame, ...R.LIVE])].map(k => r[k]));
    const make = (setup, seed, onEvent, costume = -1) => { const g = new Game({ weapon: 0, height: renderer.height, ...setup, seed, onEvent }); g.costumeIndex = costume; return g; };
    // One whole bomb in a real game, drawn every other frame.
    const playBomb = (g, r = renderer) => {
      for (let i = 0; i < 300 && g.phase === 'intro'; i++) g.update(1 / 60);
      g.bombs = Math.max(1, g.bombs); g.player.invincible = 9; g.bomb();
      for (let i = 0; i < 420; i++) { g.player.invincible = 9; g.update(1 / 60); if (i % 2 === 0) r.render(g, 2 / 60); }
    };
    // 1. Every hero, the two relics that replace the hero's bomb, and a costume, on a cold cache.
    renderer.tints.clear(); renderer.fxBoxes.clear(); renderer.glows.clear(); renderer.warmed.clear();
    const setups = [...HEROES.map((_, hero) => ({ hero, stage: hero % 6 })), { hero: 0, stage: 2, artifacts: ['holyflame'] }, { hero: 4, stage: 3, artifacts: ['sun'] }, { hero: 0, stage: 1, weapon: 1 }, { hero: 1, stage: 1, weapon: 1 }];
    const costume = COSTUMES.findIndex(c => c.hero === 0), withCostume = { hero: 0, stage: 1, costume };
    for (const { costume: dress = -1, ...setup } of [...setups, withCostume]) {
      await art.ensureGameplay({ stage: setup.stage, hero: setup.hero, challenge: false, costumeIndex: dress });
      const key = JSON.stringify([setup, dress]);
      // Odd values everywhere the warm-up could leave a mark, including objects it could mutate.
      Object.assign(renderer, { trail: [{ x: 1, y: 2, tilt: 0 }], hurt: .5, ox: 3, oy: 4, declareCut: { t: .2 }, breakFx: { t: .1, bonus: 5, failed: false, timeout: false }, lightTrails: [[[5, 6]], []] });
      const before = liveState(renderer), held = renderer.declareCut;
      const drawn = renderer.prewarm(onEvent => make(setup, 7, onEvent, dress), key);
      if (drawn < 4) fail(`${key}: warm-up drew ${drawn} frames`);
      if (liveState(renderer) !== before || held.t !== .2) fail(`${key}: warm-up changed the renderer's frame state`);
      if (renderer.prewarm(onEvent => make(setup, 7, onEvent, dress), key) !== 0) fail(`${key}: the same setup was warmed twice`);
      Object.assign(renderer, { trail: [], hurt: 0, ox: 0, oy: 0, declareCut: null, breakFx: null, lightTrails: [[], []] });
      const warmed = pictures(); playBomb(make(setup, 99 + out.setups, e => renderer.feedback(e.type, e), dress));
      if (pictures() !== warmed) fail(`${key}: the first real bomb still built ${pictures() - warmed} pictures`);
      out.setups++;
    }
    // 2. Going out again with every setup adds no pictures: the caches do not grow per run.
    const total = pictures();
    for (const { costume: dress = -1, ...setup } of [...setups, withCostume]) { renderer.warmed.clear(); renderer.prewarm(onEvent => make(setup, 7, onEvent, dress)); playBomb(make(setup, 5, e => renderer.feedback(e.type, e), dress)); }
    if (pictures() !== total) fail(`a second round of runs added ${pictures() - total} pictures`);
    out.pictures = total;
    // 3. A warm-up between two identical runs changes nothing in the run: dice, score, rewards.
    const run = () => {
      const events = [], g = make({ hero: 7, stage: 4 }, 2024, e => events.push(e.type));
      for (let i = 0; i < 1500; i++) { if (i % 400 === 200) { g.bombs = 3; g.bomb(); } g.update(1 / 60); }
      return JSON.stringify({ seed: g.seed, fx: g.fxSeed, score: g.score, stats: g.stats, phase: g.phase, power: g.power, lives: g.player.lives, x: g.player.x, enemies: g.enemies.length, bullets: g.bullets.length, pickups: g.pickups.length, events });
    };
    const storage = JSON.stringify({ ...localStorage }), first = run();
    renderer.warmed.clear(); renderer.prewarm(onEvent => make({ hero: 7, stage: 4 }, 2024, onEvent));
    if (run() !== first) fail('a warm-up changed the next run (dice, score, stats or events)');
    if (JSON.stringify({ ...localStorage }) !== storage) fail('a warm-up wrote to saved progress');
    // 4. Pixels: two renderers draw the same run of the two sisters (whose bomb leaves light
    // trails); one was warmed with another bomb first. Every frame must come out the same.
    const host = (w, h) => { const el = Object.assign(document.createElement('canvas'), {}); el.style.cssText = `position:fixed;left:0;top:0;width:${w}px;height:${h}px;visibility:hidden`; document.body.append(el); return el; };
    const [a, b] = [host(390, 844), host(390, 844)].map(el => { const r = new R(el, art); r.resize(); return r; });
    await art.ensureGameplay({ stage: 4, hero: 7, challenge: false });
    b.prewarm(onEvent => make({ hero: 7, stage: 4, height: b.height }, 7, onEvent));
    const ga = make({ hero: 7, stage: 4, height: a.height }, 31, e => a.feedback(e.type, e)), gb = make({ hero: 7, stage: 4, height: b.height }, 31, e => b.feedback(e.type, e));
    let worst = 0;
    for (let i = 0; i < 480; i++) {
      for (const g of [ga, gb]) { if (i === 150) { g.bombs = 3; g.bomb(); } g.player.invincible = 9; g.update(1 / 60); }
      a.render(ga, 1 / 60); b.render(gb, 1 / 60);
      if (i % 30 === 29 || (i > 150 && i < 200)) { // and every frame while the bomb's light trails start
        const [pa, pb] = [a, b].map(r => r.c.getImageData(0, 0, r.canvas.width, r.canvas.height).data); for (let k = 0; k < pa.length; k++) worst = Math.max(worst, Math.abs(pa[k] - pb[k])); }
    }
    if (worst > 0) fail(`a warmed renderer drew the run differently (off by ${worst})`);
    if (liveState(a) !== liveState(b)) fail('a warmed renderer ended the run in a different state');
    a.canvas.remove(); b.canvas.remove();
    return out;
  });
  assert.deepEqual(warm.problems, []); assert.ok(warm.setups >= 11, `checked ${warm.setups} setups`);
  console.log(JSON.stringify({ checks: [`Warm-up bombs for ${warm.setups} setups (every hero, relic bombs, a costume) left nothing for the first real bomb to build, no state, no change to the next run and no pixel difference; caches stay at ${warm.pictures} pictures across runs`, `Drew ${result.count.cards} spell cards, ${result.count.sentinels} sentinels, ${result.count.rooms} rooms, ${result.count.weapons} weapons and ${result.count.ultimates} ultimates (${result.count.draws} frames) without an error`] }));
} finally { await browser.close(); }
