import test from 'node:test';
import assert from 'node:assert/strict';
import { Game } from '../engine.js';
import { SENTINEL_SPELLS } from '../spells.js';
import { shoot, laser, stepBullet } from '../danmaku.js';
import { cutBullets } from '../arsenal.js';
import { startCard, waitForCard } from './helpers.mjs';

// Holes found by the read-only audit of 2026-12-11. Each test fails on the code it was found in.
const DT = 1 / 60;

test('a card whose time is up pays nothing for brushing bullets or collecting their stars', () => {
  const g = startCard(Game, { stage: 0 }, 2), p = g.player;
  const collect = () => { for (const s of g.cancels) Object.assign(s, { x: p.x, y: p.y, age: 1 }); g.updatePickups(DT); };
  const gain = () => { const before = g.score; g.brush(); g.bullets = [{ x: 100, y: 100, color: '#fff' }]; cutBullets(g, 100, 100, 20); collect(); return g.score - before; };
  assert.ok(gain() > 0);
  g.boss.cardTime = 999; assert.equal(g.overtime, true); assert.equal(gain(), 0);
  assert.ok(g.graze >= 2, 'brushing still counts for traits and relics');
});

test('a bomb still burning when a phase begins does not cost its perfect bonus', () => {
  const g = new Game({ stage: 1, hero: 0, weapon: 1, height: 900 });
  g.startStage(1, 2); g.player.invincible = 1e9; g.spawnBoss();
  for (let i = 0; i < 900 && !(g.boss.card >= 0); i++) g.update(DT);
  g.bombTime = g.bombDuration = 60; g.bombElapsed = 0; g.bombKind = 'corona';
  assert.ok(waitForCard(g)); assert.equal(g.boss.spellFailed, false);
});

test('a sniper\'s sight never burns, and every sentinel beam warns for nine tenths of a second', () => {
  const g = startCard(Game, { stage: 0 }, 0); g.lasers.length = 0;
  assert.equal(laser(g, 100, 100, 1, { harmless: true, warn: .75, active: .1 }).harmless, true);
  for (const spell of Object.values(SENTINEL_SPELLS)) {
    const state = {}, e = { x: 225, y: 120, r: 38, hp: 1, maxHp: 1 };
    for (let t = 0; t < 8; t += DT) spell.tick(g, e, state, t, DT);
  }
  for (const l of g.lasers) assert.ok(l.harmless || l.warn >= .9, `warns ${l.warn}`);
});

test('a bullet that starts still falls once it accelerates, and one that is still being drawn cannot hurt', () => {
  const g = startCard(Game, { stage: 0 }, 0); g.bullets.length = 0;
  const sword = shoot(g, 200, 34, Math.PI / 2, 0, { kind: 'sword', delay: .95, accel: 520, max: 560, life: 5 });
  for (let i = 0; i < 120; i++) stepBullet(g, sword, DT);
  assert.ok(sword.y > 150, `fell to ${sword.y}`); assert.ok(Math.abs(sword.x - 200) < 1);
  const star = shoot(g, 200, 100, 0, 0, { kind: 'star', delay: .3, stopAt: 0, armAt: 1.25, releaseAt: 1.55, release: 0, releaseSpeed: 90 });
  let armed = null; for (let t = DT; t < 1.5 && armed === null; t += DT) if (stepBullet(g, star, DT)) armed = star.age;
  assert.ok(armed >= 1.24, `armed at ${armed}`);
});

test('a stopped clock holds bullets even while the snow rabbit slows them', () => {
  const g = startCard(Game, { stage: 0 }, 0); g.bullets.length = 0;
  const b = shoot(g, 200, 100, Math.PI / 2, 200); g.timeStop = 1; g.frostTime = 1;
  stepBullet(g, b, DT); assert.equal(b.y, 100);
});

test('warming a diver with the sun lance does not break its dive', () => {
  const g = new Game({ stage: 1, hero: 0, weapon: 1, height: 900 });
  g.startStage(1, 0); g.plan = []; g.enemies.length = 0; g.player.invincible = 1e9;
  const e = g.spawnEnemy(225, 120, { hp: 1e9, r: 18, speed: 0, fire: 1e9, image: 0, move: 'diver', kind: 'diver' });
  Object.assign(e, { age: 0, ox: 225, oy: 120, tx: 225, ty: 160, enterT: .3, hoverT: 1.2 });
  for (let i = 0; i < 240 && !e.diving; i++) g.update(DT);
  assert.equal(e.diving, true); assert.ok([e.vx, e.vy].every(Number.isFinite)); assert.ok(e.lock > 0, 'the lance did warm it');
});

test('brushing a beam counts for the glass slipper like brushing a bullet', () => {
  const g = startCard(Game, { stage: 0, artifacts: ['slipper'] }, 0);
  g.player.barrier = false; g.graze = 19; g.brush(); assert.ok(g.player.barrier);
});

// Found by the review of PR 733.
const fight = (options = {}) => {
  const g = new Game({ stage: 0, height: 900, seed: 41, ...options });
  g.startStage(g.stageIndex, 2); g.spawnBoss(); g.phase = 'boss'; g.boss.y = 150; g.player.fire = 1e9; g.player.invincible = 1e9;
  return g;
};

test('a chilled boss cannot be hurt while it is still declaring its card', () => {
  for (const chill of [g => { g.frostTime = 1; }, g => { g.boss.slow = 1; }]) {
    const g = fight(); g.declareCard(0);
    let dealt = 0;
    for (let i = 0; i < 400 && !g.boss.started; i++) { chill(g); g.update(DT); if (!g.boss.started) dealt += g.damage(g.boss, 10, g.boss.x, g.boss.y); }
    assert.equal(g.boss.started, true); assert.equal(dealt, 0); assert.equal(g.boss.hp, g.boss.maxHp);
    assert.ok(g.damage(g.boss, 10, g.boss.x, g.boss.y) > 0, 'and can be hurt once it starts');
  }
});

test('the boss is guarded from the first frame of the fight', () => {
  const g = new Game({ stage: 0, height: 900, seed: 41 });
  g.startStage(0, 2); g.player.fire = 1e9; g.player.invincible = 1e9; g.spawnBoss();
  let dealt = 0; g.fire = () => { if (!g.boss.started) dealt += g.damage(g.boss, 10, g.boss.x, g.boss.y); }; // a shot that lands inside the frame itself
  for (let i = 0; i < 900 && !g.boss.started; i++) g.update(DT);
  assert.equal(dealt, 0);
  assert.equal(g.boss.started, true);
});

test('bullets cleared after the time is up are worth nothing, even when the boss falls', () => {
  const worth = (card, late) => {
    const g = startCard(Game, { stage: 0 }, card); g.boss.invuln = 0; g.bullets = [{ x: 100, y: 100, r: 4, color: '#fff' }]; g.cancels = [];
    if (late) g.boss.cardTime = 999;
    if (late && card < 2) g.breakCard('timeout'); else g.damage(g.boss, 1e9, g.boss.x, g.boss.y);
    assert.equal(g.cancels.length, 1); return g.cancels[0].value;
  };
  assert.deepEqual([worth(2, false), worth(2, true), worth(0, false), worth(0, true)], [10, 0, 10, 0]);
});

test('a bullet that was already cut does not turn into a second star', () => {
  const g = startCard(Game, { stage: 0 }, 0); g.cancels = []; g.stats.cancelled = 0;
  g.bullets = [{ x: 200, y: 200, r: 4, color: '#fff' }];
  cutBullets(g, 200, 200, 60); g.cancelBullets(true);
  assert.equal(g.cancels.length, 1); assert.equal(g.stats.cancelled, 1);
});
