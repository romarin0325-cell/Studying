// Compare two engines under the same bot, spell, bomb and seed schedule.
// node tools/perf/replay.mjs /path/to/previous/shooter
import assert from 'node:assert/strict';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { Game } from '../../engine.js';
import { createDodgeBot } from '../../sim/dodge-bot.mjs';

if (!process.argv[2]) throw new Error('Supply the previous shooter folder');
const previous = file => import(pathToFileURL(resolve(process.argv[2], file)));
const { Game: PreviousGame } = await previous('engine.js');
const { createDodgeBot: previousBot } = await previous('sim/dodge-bot.mjs');

function snapshot(g) {
  return [g.seed, g.fxSeed, g.score, g.graze, g.player.lives, g.player.x, g.player.y,
    g.player.barrier, g.stats.damage, g.bullets.length, g.shots.length, g.fx.sparks.length,
    g.cancels.length, g.boss?.hp, g.phase, g.power, g.bombs];
}

let ticks = 0, choices = 0, oldMs = 0, newMs = 0;
for (let n = 0; n < 36; n++) {
  const stage = n % 12, card = Math.floor(n / 12);
  const setup = { stage, hero: Math.floor(n / 2) % 9, weapon: n % 2, seed: 41 + n, mode: 'hard' };
  const a = new PreviousGame(setup), b = new Game(setup);
  const before = previousBot(), after = createDodgeBot();
  for (const g of [a, b]) {
    g.startStage(stage, 2);
    g.spawnBoss();
    g.phase = 'boss';
    g.boss.y = 150;
    g.declareCard(card);
    g.power = 4;
  }
  for (let i = 0; i < 1200; i++) {
    if (i % 15 === 0) {
      const t = performance.now();
      before(a);
      const middle = performance.now();
      after(b);
      oldMs += middle - t;
      newMs += performance.now() - middle;
      assert.equal(a.player.targetX, b.player.targetX);
      assert.equal(a.player.targetY, b.player.targetY);
      choices++;
    }
    for (const g of [a, b]) {
      g.player.lives = 5;
      if (i === 500) g.bomb();
      g.update(1 / 60);
    }
    assert.deepEqual(snapshot(a), snapshot(b), 'case ' + n + ' frame ' + i);
    ticks++;
  }
}
console.log({ ticks, choices, oldMs, newMs });
