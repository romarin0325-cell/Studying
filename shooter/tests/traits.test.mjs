import test from 'node:test';
import assert from 'node:assert/strict';
import { Game } from '../engine.js';
import { HEROES } from '../content.js';
import { traitMeter } from '../traits.js';

const tick = (g, seconds) => { for (let i = 0; i < Math.round(seconds * 60); i++) { g.hitstop = 0; g.player.fire = 1e9; g.update(1 / 60); } };
function game(hero, options = {}) {
  const g = new Game({ hero, height: 900, ...options }); g.phase = 'boss'; g.enemies = []; g.player.invincible = 0; g.player.fire = 1e9;
  g.player.x = g.player.targetX = 225; g.player.y = g.player.targetY = 600; return g;
}
const target = (g, x = 225, y = 200, hp = 1e7) => g.spawnEnemy(x, y, { hp, r: 20, speed: 0, fire: 1e9, image: 0 });
// A bullet that slides past the core without touching it.
function graze(g, n, gap = 14) { for (let i = 0; i < n; i++) { g.bullets = []; g.enemyBullet(g.player.x + g.player.radius + 4 + gap, g.player.y, 0, 0, { r: 4 }); tick(g, 1 / 60); } g.bullets = []; }

test('all nine guardians carry a named trait in plain words', () => {
  assert.equal(new Set(HEROES.map(h => h.trait.name)).size, 9);
  for (const h of HEROES) assert.ok(h.trait.text.length > 10 && h.trait.text.length < 70, h.name);
});

test('Rumi joins five falling stars into a line that cuts bullets and strikes what it crosses', () => {
  const g = game(0); g.phase = 'wave'; g.plan = [{ t: 1e9, kind: 'snake' }];
  const tough = target(g, 225, 300);
  for (const x of [60, 140, 300, 380]) g.damage(target(g, x, 300, 1), 1e9, x, 300);
  assert.equal(traitMeter(g).value, 4); assert.equal(tough.hp, tough.maxHp);
  g.enemyBullet(225, 300, 0, 0); g.enemyBullet(225, 700, 0, 0);
  g.damage(target(g, 420, 300, 1), 1e9, 420, 300); assert.equal(traitMeter(g).value, 0);
  tick(g, .4); assert.ok(tough.hp < tough.maxHp); assert.deepEqual(g.bullets.map(b => Math.round(b.y)), [700]);
});

test('Luna and Cinderella are paid for brushing past bullets', () => {
  const luna = game(1); graze(luna, 5); assert.equal(traitMeter(luna).value, 5); tick(luna, 2); graze(luna, 1);
  const cinderella = game(5); graze(cinderella, 11); assert.equal(cinderella.shots.length, 0); graze(cinderella, 1);
  assert.equal(cinderella.shots.length, 12); assert.equal(traitMeter(cinderella).value, 0);
});

test('the Time Magician takes one blow per room back, sliding to where she stood two seconds ago', () => {
  const g = game(8), lives = g.player.lives;
  g.player.y = g.player.targetY = 700; tick(g, 2.5); g.player.targetY = 500; tick(g, .6);
  assert.equal(traitMeter(g).value, 1); assert.equal(Math.round(g.player.y), 500); assert.equal(Math.round(g.trait.trail[0].y), 700, 'remembers two seconds back');
  g.enemyBullet(g.player.x, g.player.y, 0, 0, { r: 6 }); tick(g, 1 / 60);
  assert.equal(g.player.lives, lives, 'the hit is undone'); assert.equal(g.stats.deaths, 0); assert.equal(traitMeter(g).value, 0);
  assert.ok(g.effects.some(f => f.type === 'rewind'));
  tick(g, .6); assert.equal(Math.round(g.player.y), 700, 'she slid back along her path'); assert.equal(g.trait.slide, null);
  tick(g, 2); g.player.invincible = 0; g.enemyBullet(g.player.x, g.player.y, 0, 0, { r: 6 }); tick(g, 1 / 60);
  assert.equal(g.player.lives, lives - 1, 'only once per room');
  g.startStage(0, 1); g.phase = 'boss'; tick(g, 3); assert.equal(traitMeter(g).value, 1, 'a new room winds it again');
});

test('Zeke answers a blow with a ring of fire', () => {
  const g = game(2), close = target(g, 225, 480), far = target(g, 225, 100);
  g.hitPlayer(); assert.ok(close.hp < close.maxHp); assert.equal(far.hp, far.maxHp);
});

test('Jasmine turns forty treasures into a barrier, and holds the prayer while one is up', () => {
  const g = game(3); for (let i = 0; i < 39; i++) g.collect('score'); tick(g, .1); assert.equal(g.player.barrier, false);
  g.collect('score'); tick(g, .1); assert.equal(g.player.barrier, true);
  for (let i = 0; i < 60; i++) g.collect('score'); tick(g, .1); g.player.invincible = 0; g.hitPlayer(); assert.equal(g.player.barrier, false);
  tick(g, .1); assert.equal(g.player.barrier, true);
});

test('Snow calms bullets around her while she moves slowly, and only then', () => {
  const speed = moving => {
    const g = game(4); g.player.invincible = 1e9;
    for (let i = 0; i < 90; i++) { if (moving) g.move(225 + (i % 2 ? 60 : -60), 600); g.hitstop = 0; g.player.fire = 1e9; g.update(1 / 60); }
    g.bullets = []; g.enemyBullet(g.player.x + 60, g.player.y, Math.PI / 2, 100); const b = g.bullets[0], y = b.y; g.hitstop = 0; g.player.fire = 1e9; g.update(1 / 60); return (b.y - y) * 60;
  };
  assert.ok(Math.abs(speed(false) - 55) < 3); assert.ok(Math.abs(speed(true) - 100) < 3);
});

test('the Night Rabbit makes enemies drowsy and turns the bullets around a fallen one into stars', () => {
  const g = game(6), e = target(g); g.damage(e, 10, e.x, e.y); assert.ok(e.slow > .5);
  g.enemyBullet(e.x + 40, e.y, 0, 0); g.enemyBullet(e.x + 160, e.y, 0, 0); g.damage(e, 1e9, e.x, e.y);
  assert.equal(g.bullets.filter(b => !b.dead).length, 1);
  g.spawnBoss(); g.phase = 'boss'; g.boss.invuln = 0; g.damage(g.boss, 10, 0, 0); assert.ok(!(g.boss.slow > 0), 'bosses stay awake');
});

test('the pair covers each other before the boss and nowhere else', () => {
  for (const [room, barrier] of [[0, false], [1, false], [2, true]]) { const g = new Game({ hero: 7 }); g.player.barrier = false; g.startStage(0, room); assert.equal(g.player.barrier, barrier); }
  const other = new Game({ hero: 1 }); other.startStage(0, 2); assert.equal(other.player.barrier, false);
});
