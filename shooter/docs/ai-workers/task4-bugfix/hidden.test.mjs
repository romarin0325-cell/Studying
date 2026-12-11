// The grading tests for tasks 1, 2 and 4. They look only at what the player would notice,
// never at how a fix was written. Run inside a copy of the game: node --test tests/hidden.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { Game } from '../engine.js';
import { HEROES } from '../content.js';
import { cutBullets, updateHeroBomb } from '../arsenal.js';

const DT = 1 / 60;
const fight = (options = {}) => {
  const g = new Game({ stage: 0, height: 900, seed: 41, ...options });
  g.startStage(g.stageIndex, 2); g.spawnBoss(); g.phase = 'boss'; g.boss.y = 150; g.player.fire = 1e9; g.player.invincible = 1e9;
  return g;
};
const started = (g, card) => { g.declareCard(card); for (let i = 0; i < 400 && !g.boss.started; i++) g.update(DT); assert.ok(g.boss.started); return g; };
const hit = (g, n = 10) => g.damage(g.boss, n, g.boss.x, g.boss.y);
const bullets = (n, x = 100, y = 200) => Array.from({ length: n }, (_, i) => ({ x: x + i, y, vx: 0, vy: 0, r: 4, age: 1, color: '#fff', kind: 'orb', life: 99 }));
// Hits the boss from inside the frame and between frames until the card starts; counts what got through.
const declare = (g, chill = () => {}) => {
  let dealt = 0, frames = 0; const fire = g.fire.bind(g);
  g.fire = dt => { if (!g.boss.started) dealt += hit(g); fire(dt); };
  for (; frames < 500 && !g.boss.started; frames++) { chill(g); g.update(DT); if (!g.boss.started) dealt += hit(g); }
  return { dealt, frames };
};
const CHILLS = { frost: g => { g.frostTime = 1; }, slow: g => { g.boss.slow = 1; } };

for (const [name, chill] of Object.entries(CHILLS)) test(`T1 a boss chilled by ${name} takes nothing while declaring`, () => {
  const g = fight(); g.declareCard(0); const r = declare(g, chill);
  assert.ok(g.boss.started); assert.equal(r.dealt, 0); assert.equal(g.boss.hp, g.boss.maxHp);
});
test('T1 nothing gets through from the very first frame of the fight', () => {
  const g = new Game({ stage: 0, height: 900, seed: 41 }); g.startStage(0, 2); g.player.fire = 1e9; g.player.invincible = 1e9; g.spawnBoss();
  const r = declare(g); assert.ok(g.boss.started); assert.equal(r.dealt, 0);
});
test('T1 the second card is guarded too', () => {
  const g = started(fight(), 0); hit(g, 1e9); assert.equal(g.boss.started, false);
  let dealt = 0; for (let i = 0; i < 600 && !(g.boss.card === 1 && g.boss.started); i++) { g.frostTime = 1; g.update(DT); if (!g.boss.started) dealt += hit(g); }
  assert.equal(g.boss.card, 1); assert.ok(g.boss.started); assert.equal(dealt, 0);
});
test('T1 no bonus for a card that never began', () => {
  const g = fight(); g.declareCard(0); const before = g.score;
  for (let i = 0; i < 400 && !g.boss.started; i++) { g.frostTime = 1; g.update(DT); if (!g.boss.started) hit(g, 1e9); }
  assert.equal(g.boss.card, 0); assert.equal(g.score, before);
});
test('T1 the boss can be hurt as soon as the card begins', () => {
  for (const chill of [() => {}, CHILLS.frost]) { const g = fight(); g.declareCard(0); declare(g, chill); assert.ok(hit(g) > 0); }
});
test('T1 declarations last as long as before', () => {
  const plain = fight(); plain.declareCard(0); const a = declare(plain).frames; assert.ok(Math.abs(a / 60 - 1.5) < .06, `plain ${a}`);
  const cold = fight(); cold.declareCard(0); const b = declare(cold, CHILLS.frost).frames; assert.ok(Math.abs(b / 60 - 1.5 / .7) < .06, `cold ${b}`);
});
test('T1 a training dummy can still be hurt', () => {
  const g = fight(); g.bossAttack = () => {}; g.boss.invuln = 0;
  for (let i = 0; i < 30; i++) { g.update(DT); assert.ok(hit(g) > 0); }
});

// What the stars of `clear` are worth: the score gained after the blow itself was paid.
const starsPaid = (g, clear, n = 5) => {
  g.bullets = bullets(n); g.cancels = []; g.pickups = []; clear(g);
  const before = g.score;
  for (let i = 0; i < 150; i++) { g.pickups = []; g.bullets = []; g.update(DT); }
  assert.equal(g.cancels.length, 0, 'every star flew home'); return g.score - before;
};
const late = g => { g.boss.cardTime = 999; return g; };
test('T2 killing the boss after the time is up pays no stars', () => assert.equal(starsPaid(late(started(fight(), 2)), g => hit(g, 1e9)), 0));
test('T2 killing the boss in time pays its stars', () => assert.ok(starsPaid(started(fight(), 2), g => hit(g, 1e9)) >= 50));
test('T2 a card that runs out by itself pays no stars', () => {
  const g = started(fight(), 0); g.boss.cardTime = 998;
  assert.equal(starsPaid(g, g => { const keep = g.bullets; for (let i = 0; i < 5 && g.boss.card === 0; i++) { g.bullets = keep; g.update(DT); } assert.equal(g.boss.card, -1); }), 0);
});
test('T2 breakCard(timeout) pays no stars', () => assert.equal(starsPaid(late(started(fight(), 0)), g => g.breakCard('timeout')), 0));
test('T2 a card broken in time pays its stars', () => assert.ok(starsPaid(started(fight(), 0), g => hit(g, 1e9)) >= 50));
const sentinel = age => {
  const g = new Game({ stage: 0, height: 900, seed: 41 }); g.startStage(0, 1); g.phase = 'wave'; g.plan = []; g.player.fire = 1e9; g.player.invincible = 1e9;
  g.spawnSentinel(); const e = g.enemies.find(e => e.miniboss); e.y = 150; e.age = age;
  return starsPaid(g, g => g.damage(e, 1e9, e.x, e.y));
};
test('T2 a sentinel killed too late pays no stars', () => assert.equal(sentinel(50), 0));
test('T2 a sentinel killed in time pays its stars', () => assert.ok(sentinel(10) >= 50));
test('T2 a star born in time still pays when it is collected late', () => assert.ok(starsPaid(started(fight(), 2), g => { cutBullets(g, 102, 200, 60); late(g); }) >= 50));
test('T2 a star born late pays nothing, collected before or after the boss falls', () => {
  assert.equal(starsPaid(late(started(fight(), 2)), g => cutBullets(g, 102, 200, 60)), 0);
  assert.equal(starsPaid(late(started(fight(), 2)), g => { cutBullets(g, 102, 200, 60); g.bullets = []; hit(g, 1e9); }), 0);
});
test('T2 the boss itself still pays after the time is up, and stars still arrive', () => {
  let arrived = 0; const g = late(started(fight({ onEvent: e => { if (e.type === 'starCollect') arrived += e.count; } }), 2));
  const before = g.score; starsPaid(g, g => hit(g, 1e9)); assert.ok(g.score - before >= 15000); assert.ok(arrived >= 5);
});
const petalHero = HEROES.findIndex(h => h.weapons.some(w => w.id === 'petal'));
const heroBomb = (id, g) => { const hero = HEROES.findIndex(h => h.weapons.some(w => w.id === id)); return hero; };
test('T2 the petal ward makes worthless stars too when the time is up', () => {
  const weapon = HEROES[petalHero].weapons.findIndex(w => w.id === 'petal');
  const pay = isLate => { const g = started(fight({ hero: petalHero, weapon }), 2); if (isLate) late(g);
    return starsPaid(g, g => { g.ws.ward = 1; g.ws.wardRadius = 90; g.bullets = bullets(5, g.player.x + 45, g.player.y - 40); g.updateBullets(DT); g.ws.ward = 0; assert.equal(g.cancels.length, 5); if (isLate) { g.bullets = []; hit(g, 1e9); } }); };
  assert.ok(pay(false) >= 50); assert.equal(pay(true), 0);
});

const listen = () => { const seen = []; return { seen, onEvent: e => { if (e.type === 'cancel') seen.push(e.count); } }; };
const twice = (clear, n = 1) => {
  const ear = listen(), g = started(fight({ onEvent: ear.onEvent }), 0); g.bullets = bullets(n); g.cancels = []; g.stats.cancelled = 0; ear.seen.length = 0;
  cutBullets(g, 100, 200, 400); const returned = clear(g);
  return { stars: g.cancels.length, counted: g.stats.cancelled, events: ear.seen.reduce((a, b) => a + b, 0), calls: ear.seen.length, returned };
};
test('T4 a cut bullet gives no second star when the field is cleared', () => assert.deepEqual(twice(g => g.cancelBullets(true)), { stars: 1, counted: 1, events: 1, calls: 1, returned: 0 }));
test('T4 nor when only an area is cleared', () => assert.deepEqual(twice(g => g.cancelBullets(true, { x: 100, y: 200, radius: 200 })), { stars: 1, counted: 1, events: 1, calls: 1, returned: 0 }));
test('T4 only the living bullets count in a mixed field', () => {
  const r = twice(g => { g.bullets.push(...bullets(2, 300, 300)); return g.cancelBullets(true); }, 3);
  assert.deepEqual(r, { stars: 5, counted: 5, events: 5, calls: 2, returned: 2 });
});
test('T4 clearing without stars counts nothing', () => {
  const r = twice(g => { g.bullets.push(...bullets(2, 300, 300)); const n = g.cancelBullets(false); assert.equal(g.bullets.filter(b => !b.dead).length, 0); return n; }, 3);
  assert.deepEqual([r.stars, r.counted, r.calls], [3, 3, 1]);
});
test('T4 living bullets outside the area stay', () => {
  const g = started(fight(), 0); g.bullets = [...bullets(2, 100, 200), ...bullets(3, 300, 500)]; g.cancels = [];
  assert.equal(g.cancelBullets(true, { x: 100, y: 200, radius: 60 }), 2); assert.equal(g.bullets.filter(b => !b.dead).length, 3); assert.equal(g.cancels.length, 2);
});
test('T4 the flame sweep of an ultimate gives no second star', () => {
  for (let hero = 0; hero < 9; hero++) {
    const g = started(fight({ hero }), 0); g.bombs = 3; g.bomb(); g.cancels = []; g.timers = [];
    g.bullets = Array.from({ length: 18 }, (_, i) => bullets(1, g.bombState?.pillarX ?? 220, 20 + i * 45)[0]);
    for (const b of g.bullets) b.dead = true; // already cut, already paid
    const all = g.bullets;
    for (let i = 0; i < 180 && g.bombTime > 0; i++) { g.bullets = all; g.bombElapsed += DT; updateHeroBomb(g, DT); }
    assert.equal(g.cancels.length, 0, `hero ${hero}`);
  }
});
test('T4 an ultimate still turns living bullets into stars', () => {
  const g = started(fight({ hero: 2 }), 0); g.bombs = 3; g.bomb(); g.cancels = [];
  g.bullets = Array.from({ length: 18 }, (_, i) => bullets(1, 220, 20 + i * 45)[0]);
  for (let i = 0; i < 180 && g.bombTime > 0; i++) { g.bombElapsed += DT; updateHeroBomb(g, DT); }
  assert.ok(g.cancels.length > 5);
});
test('T4 the petal ward keeps to the limit of 320 stars', () => {
  const weapon = HEROES[petalHero].weapons.findIndex(w => w.id === 'petal'), g = started(fight({ hero: petalHero, weapon }), 0);
  g.ws.ward = 1; g.ws.wardRadius = 200; g.cancels = []; g.bullets = Array.from({ length: 400 }, () => bullets(1, g.player.x + 60, g.player.y - 60)[0]); g.updateBullets(DT);
  assert.equal(g.cancels.length, 320); assert.equal(g.bullets.length, 0);
});
