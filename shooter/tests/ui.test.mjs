import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import { COVERAGE_FILE, usedCharacters } from '../tools/subset-font.mjs';
import { Game } from '../engine.js';
import { DUNGEONS } from '../content.js';
import { SPELLS } from '../spells.js';
import { MELEE, inMeleeArc, meleeReach } from '../arsenal.js';

const root = new URL('../', import.meta.url);
const tick = (g, seconds) => { for (let i = 0; i < seconds * 60; i++) g.update(1 / 60); };

// The menus and the fight share one embedded typeface that only holds the characters the
// game uses. A new text with a new syllable would otherwise fall back to another font.
test('the embedded typeface covers every character the game can show', async () => {
  const coverage = JSON.parse(await fs.readFile(COVERAGE_FILE, 'utf8')), covered = new Set(coverage.characters + coverage.drawnBySystemFont);
  const missing = [...await usedCharacters()].filter(c => !covered.has(c));
  assert.deepEqual(missing, [], 'run `node tools/subset-font.mjs` after adding texts');
});

// 2026-12-20, owner: phases are called phases again. No chapter titles, no spell-card words.
test('no text on screen speaks of spell bonuses, spell breaks or chapters', async () => {
  for (const cards of SPELLS) for (const card of cards) assert.equal(card.sign, undefined, card.name);
  for (const file of ['app.js', 'menus.js', 'render.js', 'index.html', 'lab/lab.js', 'docs/manual-content.js']) {
    const text = (await fs.readFile(new URL(file, root), 'utf8')).replace(/^\s*\/\/.*$/gm, '');
    assert.doesNotMatch(text, /스펠 ?보너스|스펠 ?브레이크|스펠 ?카드|SPELL BREAK|BONUS FAILED/, file);
  }
  const events = [], g = new Game({ stage: 0, onEvent: e => events.push(e) });
  g.startStage(0, 2); g.spawnBoss(); tick(g, 6);
  const first = events.find(e => e.type === 'spellDeclare');
  assert.equal(first.phase, 0); assert.equal(first.total, 3); assert.equal('sign' in first, false);
});

// The Assassin, 2026-12-20: a short fan in front of her. What it shows is what it cuts.
function assassin(power = 3) {
  const g = new Game({ hero: 1, weapon: 1, height: 900, seed: 41 });
  g.startStage(0, 0); g.phase = 'wave'; g.plan = []; g.power = power; g.player.invincible = 1e6;
  g.player.x = g.player.targetX = 225; g.player.y = g.player.targetY = 600; return g;
}
const dummy = (g, x, y, r = 20) => g.spawnEnemy(x, y, { hp: 1e9, r, speed: 0, fire: 1e9, image: 0 });
const fly = (g, seconds) => { for (let i = 0; i < seconds * 60; i++) { g.hitstop = 0; g.update(1 / 60); } };
const bullet = (g, x, y, r = 5) => { g.bullets.push({ x, y, vx: 0, vy: 0, r, age: 1, life: 9, color: '#fff', kind: 'orb' }); return g.bullets.at(-1); };
const cuts = g => g.effects.filter(f => f.type === 'slash');
test('the Assassin cuts everything within the fan she shows, and nothing outside it', () => {
  for (const power of [1, 3, 5]) for (const share of [-1, -.6, 0, .5, 1]) for (const [beyond, inside] of [[12, true], [28, false]]) {
    const g = assassin(power), reach = meleeReach(g), a = share * MELEE.half, pivot = 600 + MELEE.back;
    dummy(g, 225, 560); dummy(g, 225 + Math.sin(a) * (reach + beyond), pivot - Math.cos(a) * (reach + beyond)); const e = g.enemies[1];
    fly(g, .1); assert.equal(cuts(g)[0].radius, reach); assert.equal(cuts(g)[0].follow, g.player, 'the blade stays with her while she moves');
    assert.equal(e.hp < e.maxHp, inside, `P${power} at ${share} of the fan, ${beyond} beyond the rim`);
  }
});
test('the two sides of the fan cut only bodies that touch them', () => {
  const side = Math.sin(MELEE.half), ahead = Math.cos(MELEE.half);
  for (const power of [1, 3, 5]) for (const hand of [-1, 1]) for (const r of [8, 12, 40]) for (const along of [.3, .7, .97]) for (const [gap, inside] of [[-1, true], [1, false]]) {
    const g = assassin(power), d = meleeReach(g) * along, away = r + gap, e = { x: 225 + hand * (side * d + ahead * away), y: 600 + MELEE.back - ahead * d + side * away, r };
    assert.equal(inMeleeArc(g, e), inside, `P${power} hand ${hand} r ${r} at ${along} of the side, ${gap} from touching`);
  }
});
test('nothing near: crescents and no blade. An enemy within reach: the blade and no crescents', () => {
  const g = assassin(), e = dummy(g, 225, 250) || g.enemies[0]; fly(g, 1);
  assert.equal(cuts(g).length, 0); assert.ok(g.stats.shots >= 3); const away = bullet(g, 225, 480); fly(g, .5); assert.ok(!away.dead, 'bullets are safe from her while no enemy is near');
  g.enemies[0].y = g.enemies[0].oy = g.enemies[0].ty = 470; fly(g, .1); const thrown = g.stats.shots; fly(g, 2); assert.equal(g.stats.shots, thrown); assert.ok(cuts(g).length > 0); assert.ok(away.dead);
  g.enemies[0].y = g.enemies[0].oy = g.enemies[0].ty = 720; g.effects.length = 0; fly(g, 1); assert.equal(cuts(g).length, 0, 'she never cuts behind her');
});
test('the blade answers only to enemies that can be seen and hurt', () => {
  for (const [what, state] of [['a boss between phases', { invuln: 9 }], ['a child that has just split off', { spawnInvincible: 9 }], ['one still waiting its turn', { age: -9 }], ['one beyond the top', { y: -60, py: 95 }]]) {
    const g = assassin(); dummy(g, 225, 480); const e = g.enemies[0], { py, ...rest } = state; if (py) g.player.y = g.player.targetY = py; Object.assign(e, rest); if (rest.y) e.oy = e.ty = rest.y;
    assert.ok(inMeleeArc(g, e), what); fly(g, 1); assert.equal(cuts(g).length, 0, what); assert.ok(g.stats.shots >= 3, `${what} does not stop her crescents`);
  }
});
test('a bullet that was cut never bursts afterwards', () => {
  const g = assassin(); dummy(g, 225, 500); const b = bullet(g, 225, 470, 8); let cutAt = null; b.split = { at: 99, n: 12, speed: 90 };
  for (let i = 0; i < 12; i++) { g.hitstop = 0; g.update(1 / 60); if (b.dead && cutAt === null) { cutAt = i; b.split && (b.split.at = 0); } }
  assert.notEqual(cutAt, null); assert.equal(g.bullets.length, 0);
});
test('the third cut is the heavy one, and the reach is the same at every beat', () => {
  const g = assassin(), hits = [], damage = g.damage.bind(g); dummy(g, 225, 480); g.damage = (...a) => { hits.push(a[1]); return damage(...a); };
  const seen = new Set(); for (let i = 0; i < 80; i++) { g.hitstop = 0; g.update(1 / 60); cuts(g).forEach(f => seen.add(f)); }
  assert.deepEqual([...seen].slice(0, 3).map(f => f.beat), [0, 1, 2]); assert.equal(new Set([...seen].map(f => f.radius)).size, 1);
  assert.ok(Math.abs(hits[1] / hits[0] - 1) < 1e-9 && Math.abs(hits[2] / hits[0] - MELEE.force[2]) < 1e-9);
});
test('the blade turns only the bullets it touches into stars, and a heavy cut that does so is a step', () => {
  const g = assassin(); dummy(g, 225, 500); const pivot = 600 + MELEE.back, reach = meleeReach(g);
  const inside = bullet(g, 225, pivot - reach + 4), beyond = bullet(g, 225, pivot - reach - 8), beside = bullet(g, 395, 600), behind = bullet(g, 225, 660);
  fly(g, .1); assert.ok(inside.dead); for (const b of [beyond, beside, behind]) assert.ok(!b.dead); assert.equal(g.ws.step || 0, 0, 'a quick cut is no step');
  fly(g, .4); bullet(g, 225, 480); fly(g, .12); assert.equal(g.ws.step, 1);
});
test('moon-shadow steps quicken the Assassin, and five of them send her shadow in while she breathes', () => {
  const beats = steps => { const g = assassin(), at = []; dummy(g, 225, 480); const effect = g.effect.bind(g); let t = 0; g.effect = (type, o) => { if (type === 'slash') at.push({ t, ...o }); return effect(type, o); };
    for (; t < 1.3; t += 1 / 60) { g.ws.step = steps; g.ws.stepTime = 5; g.hitstop = 0; g.update(1 / 60); } return at; };
  const calm = beats(0), quick = beats(5); assert.ok(calm.every(f => !f.shadow)); assert.ok(quick[2].t < calm[2].t);
  const alone = assassin(); dummy(alone, 225, 480); alone.ws.step = 5; alone.ws.stepTime = 5; while (!cuts(alone).some(f => f.beat === 2)) { alone.hitstop = 0; alone.update(1 / 60); }
  alone.enemies.length = 0; alone.ws.stepTime = 5; let late = false; for (let i = 0; i < 60; i++) { alone.hitstop = 0; alone.update(1 / 60); late ||= cuts(alone).some(f => f.shadow); } assert.equal(late, false, 'nobody left: her shadow stays with her');
  assert.equal(quick[3].shadow, true); assert.equal(quick[4].shadow, false); assert.equal(quick[3].radius, quick[2].radius); assert.ok(quick[3].t - quick[2].t > .3 && quick[4].t - quick[3].t > .2);
});
test('power raised while a run is being built announces its own number', () => {
  const powers = []; new Game({ challenge: true, artifacts: ['resurgence'], onEvent: e => { if (e.type === 'powerup') powers.push(e.power); } });
  assert.deepEqual(powers, [5]);
});
test('every boss still names its attacks', () => { assert.equal(SPELLS.length, DUNGEONS.length); });
