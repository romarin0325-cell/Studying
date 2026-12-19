import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import { COVERAGE_FILE, usedCharacters } from '../tools/subset-font.mjs';
import { Game } from '../engine.js';
import { DUNGEONS } from '../content.js';
import { SPELLS } from '../spells.js';
import { MELEE, inMeleeArc, meleeReach, meleeGuard } from '../arsenal.js';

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

// What the Assassin's arc shows is what it cuts, whether enemies are near or far.
function assassin(power = 3) {
  const g = new Game({ hero: 1, weapon: 1, height: 900, seed: 41 });
  g.startStage(0, 0); g.phase = 'wave'; g.plan = []; g.power = power; g.player.invincible = 1e6;
  g.player.x = g.player.targetX = 225; g.player.y = g.player.targetY = 600; return g;
}
const dummy = (g, x, y, r = 20) => g.spawnEnemy(x, y, { hp: 1e9, r, speed: 0, fire: 1e9, image: 0 });
const swing = g => { const from = g.effects.length; g.player.fire = 0; g.fire(1 / 60); const arc = g.effects.slice(from).find(f => f.type === 'slash'); g.shots.length = 0; g.player.fire = 99; for (let i = 0; i < 5; i++) { g.hitstop = 0; g.update(1 / 60); g.shots.length = 0; } return arc; };
test('the Assassin cuts everything inside the arc she shows, and nothing outside it', () => {
  for (const power of [1, 3, 5]) for (const degrees of [-100, -60, 0, 45, 100]) {
    const a = degrees * Math.PI / 180, g = assassin(power), reach = meleeReach(g);
    const at = d => [225 + Math.sin(a) * d, 600 - MELEE.ahead - Math.cos(a) * d];
    for (const [distance, inside] of [[reach + 12, true], [reach + 28, false]]) {
      const h = assassin(power); h.enemies.length = 0; dummy(h, ...at(distance)); const e = h.enemies[0];
      const arc = swing(h);
      assert.equal(arc.radius, reach); assert.equal(arc.follow, h.player, 'the arc stays on her while she moves');
      assert.equal(e.hp < e.maxHp, inside, `P${power} ${degrees}° at ${distance - reach} from the edge`);
    }
  }
});
test('the two lower ends of the arc cut only bodies that touch them', () => {
  // The drawn end is a line from the centre of the arc, MELEE.below down for each step out.
  const k = Math.hypot(1, MELEE.below), out = [MELEE.below / k, -1 / k];
  for (const power of [1, 3, 5]) for (const side of [-1, 1]) for (const r of [8, 12, 40]) for (const along of [.3, .7, .97]) for (const [gap, inside] of [[-1, true], [1, false]]) {
    const g = assassin(power), d = meleeReach(g) * along, away = r + gap;
    dummy(g, 225 + side * (d / k - out[0] * away), 600 - MELEE.ahead + d * MELEE.below / k - out[1] * away, r); const e = g.enemies[0];
    swing(g); assert.equal(e.hp < e.maxHp, inside, `P${power} side ${side} r ${r} at ${along} of the edge, ${gap} from touching`);
  }
});
test('power raised while a run is being built announces its own number', () => {
  const powers = []; new Game({ challenge: true, artifacts: ['resurgence'], onEvent: e => { if (e.type === 'powerup') powers.push(e.power); } });
  assert.deepEqual(powers, [5]);
});
test('an enemy coming close never shrinks the Assassin\'s reach', () => {
  const g = assassin(); dummy(g, 225, 600 - MELEE.ahead - meleeReach(g) + 10); const far = g.enemies[0];
  const alone = swing(g); const first = far.maxHp - far.hp; assert.ok(first > 0);
  dummy(g, 225, 520); const close = g.enemies[1], before = far.hp, arc = swing(g);
  assert.equal(arc.radius, alone.radius); assert.ok(Math.abs((before - far.hp) - first) < 1e-9, 'the far enemy is cut exactly as before');
  assert.ok(Math.abs((close.maxHp - close.hp) / first - 1.35) < 1e-9, 'the close one is cut deeper');
  assert.equal(g.effects.filter(f => f.type === 'wound' && f.follow === close).length, 1); assert.equal(g.effects.some(f => f.type === 'lunge'), false);
  const behind = assassin(); dummy(behind, 225, 700); swing(behind); assert.equal(behind.enemies[0].hp, behind.enemies[0].maxHp, 'nothing behind her is cut');
});
test('her guard cuts bullets only in front of her, inside the small arc', () => {
  const g = assassin(), guard = meleeGuard(g), put = (x, y) => { g.bullets.push({ x, y, vx: 0, vy: 0, r: 5, age: 1, life: 9, color: '#fff', kind: 'orb' }); return g.bullets.at(-1); };
  const inside = put(225, 600 - guard + 8), outside = put(225, 600 - guard - 12), behind = put(225, 640);
  g.player.fire = 0; g.fire(1 / 60); tick(g, .07);
  assert.ok(inside.dead || !g.bullets.includes(inside)); for (const b of [outside, behind]) assert.ok(g.bullets.includes(b) && !b.dead);
});
test('moon-shadow steps quicken the Assassin, and five of them bring her shadow along', () => {
  const g = assassin(); dummy(g, 225, 450); g.player.fire = 0; g.fire(1 / 60); assert.ok(Math.abs(g.player.fire - MELEE.swing) < 1e-9);
  const s = assassin(); dummy(s, 225, 450); for (let i = 0; i < 5; i++) s.ws.step = i + 1; s.ws.stepTime = 5;
  s.player.fire = 0; s.fire(1 / 60); assert.ok(Math.abs(s.player.fire - MELEE.swing * .8) < 1e-9); s.player.fire = 99; tick(s, .4);
  const arcs = s.effects.filter(f => f.type === 'slash'); assert.ok(arcs.some(f => f.shadow) && arcs.every(f => f.radius === meleeReach(s)));
  assert.ok(inMeleeArc(s, s.enemies[0]));
});
test('every boss still names its attacks', () => { assert.equal(SPELLS.length, DUNGEONS.length); });
