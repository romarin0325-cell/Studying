import test from 'node:test';
import assert from 'node:assert/strict';
import { Game } from '../engine.js';
import { SENTINEL_SPELLS } from '../spells.js';
import { shoot, laser, stepBullet } from '../danmaku.js';
import { startCard, waitForCard } from './helpers.mjs';

// Holes found by the read-only audit of 2026-12-11. Each test fails on the code it was found in.
const DT = 1 / 60;

test('a card whose time is up pays nothing for brushing bullets or collecting their stars', () => {
  const g = startCard(Game, { stage: 0 }, 2), p = g.player;
  const gain = () => { const before = g.score; g.brush(); g.cancels = [{ x: p.x, y: p.y, vx: 0, vy: 0, age: 1, value: 10, color: '#fff' }]; g.updatePickups(DT); return g.score - before; };
  assert.ok(gain() > 0);
  g.boss.cardTime = 999; assert.equal(g.overtime, true); assert.equal(gain(), 0);
  assert.ok(g.graze >= 2, 'brushing still counts for traits and relics');
});

test('a bomb lit before a card begins spends that card\'s bonus', () => {
  const g = new Game({ stage: 1, hero: 0, weapon: 1, height: 900 });
  g.startStage(1, 2); g.player.invincible = 1e9; g.spawnBoss();
  for (let i = 0; i < 900 && !(g.boss.card >= 0); i++) g.update(DT);
  g.bombTime = g.bombDuration = 60; g.bombElapsed = 0; g.bombKind = 'corona';
  assert.ok(waitForCard(g)); assert.equal(g.boss.spellFailed, true);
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
