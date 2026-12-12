import test from 'node:test';
import assert from 'node:assert/strict';
import { Game } from '../engine.js';
import { shoot } from '../danmaku.js';
import { LIMITS } from '../content.js';

test('strict graze, hit and ward boundaries survive the distance prefilter', () => {
  const g = new Game({ hero: 3, weapon: 1 });
  g.phase = 'wave';
  const p = g.player;
  p.invincible = 0;
  const bullet = x => shoot(g, p.x + x, p.y, 0, 0, { r: 5 });
  bullet(22 + p.radius);
  bullet(5 + p.radius);
  const lives = p.lives;
  g.updateBullets(1 / 60);
  assert.deepEqual([p.lives, g.graze], [lives, 1]);
  bullet(5 + p.radius - .01);
  g.updateBullets(1 / 60);
  assert.equal(p.lives, lives - 1);
  Object.assign(g.ws, { ward: 1, wardRadius: 75 });
  bullet(74.99);
  const boundary = bullet(75);
  g.updateBullets(1 / 60);
  assert.deepEqual(g.bullets, [boundary]);
  assert.equal(g.cancels.length, 1);
});

test('equal-distance target ties and exclusion keep their original order', () => {
  const g = new Game();
  const a = { hp: 10, x: 100, y: 200 }, b = { ...a, x: 200 };
  g.enemies.push(a, b);
  assert.equal(g.nearest(150, 200, 50), null);
  assert.equal(g.nearest(150, 200), a);
  assert.equal(g.nearest(150, 200, 51, a), b);
});

test('reused particles and stars reset fully and full buffers still advance FX dice', () => {
  const g = new Game(), reference = new Game();
  g.particlesAt(0, 0, '#fff', LIMITS.particles + 10);
  for (let i = 0; i < (LIMITS.particles + 10) * 4; i++) reference.fxRandom();
  assert.deepEqual([g.seed, g.fxSeed], [reference.seed, reference.fxSeed]);
  g.updateFx(1);
  for (const game of [g, reference]) game.particlesAt(10, 20, '#faf', 10);
  assert.deepEqual(g.particles, reference.particles);
  const star = { x: g.player.x, y: g.player.y, color: '#fff' };
  g.turnToStar(star, star.color, 0, 0);
  g.updatePickups(.3);
  assert.equal(g.cancels.length, 0);
  g.turnToStar(star, '#000', 2, 3);
  assert.deepEqual(g.cancels[0], { ...star, color: '#000', vx: 2, vy: 3, age: 0, value: 10, dead: false });
});
