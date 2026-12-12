import { shoot } from '../danmaku.js';
import { readSave } from '../save.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import { Game } from '../engine.js';
import { DIFFICULTIES, ARTIFACTS, createProfile, normalizeDifficulty, recordDungeonClear, claimDungeon } from '../meta.js';
import { EVENT_DUNGEONS } from '../content.js';

const near = (actual, expected, label) => assert.ok(Math.abs(actual - expected) < 1e-8, `${label}: ${actual} !== ${expected}`);
const game = (stage, mode, room = 2) => {
  const g = new Game({ stage, mode, challenge: stage === 6 });
  g.startStage(stage, room);
  g.player.fire = 999;
  g.player.invincible = 999;
  return g;
};

test('abyss is the fourth difficulty and version-six currency, tickets and clears survive reload', () => {
  assert.deepEqual(DIFFICULTIES.map(d => d.id), ['easy', 'normal', 'hard', 'abyss']);
  assert.deepEqual(['easy','normal','hard','abyss','broken'].map(normalizeDifficulty), ['easy','normal','hard','abyss','normal']);
  const abyss = DIFFICULTIES[3], hard = DIFFICULTIES[2];
  assert.deepEqual([abyss.hp,abyss.speed,abyss.interval,abyss.lives,abyss.maxLife,abyss.tickets], [hard.hp,1.27,.74,3,3,2]);
  assert.equal(ARTIFACTS.find(a => a.id === 'dream').name, '꿈의조각');
  const p = readSave({ campaign: { version: 6, dreamShards: 9, tickets: [{ dungeon: 0, difficulty: 'hard' }], clears: { '0:0:hard:0': true } } }).campaign;
  assert.equal(p.version, 8);
  assert.equal(recordDungeonClear(p, 0, 0, 5, 'abyss'), true);
  p.tickets.push({ dungeon: 5, difficulty: 'abyss' });
  const saved = createProfile(JSON.parse(JSON.stringify(p)));
  assert.equal(saved.dreamShards, 12);
  assert.ok(saved.achievementClaims.includes('abyss-5'));
  assert.equal(saved.clears['0:0:hard:0'], true);
  assert.equal(saved.clears['0:0:abyss:5'], true);
  assert.deepEqual(saved.tickets.map(t => t.difficulty), ['hard','abyss']);
});

test('abyss shares each dungeon weekly claim with the other difficulties', () => {
  const date = new Date(2026, 8, 21);
  const hardFirst = createProfile();
  assert.equal(claimDungeon(hardFirst, 0, 'hard', date).count, 2);
  assert.equal(claimDungeon(hardFirst, 0, 'abyss', date), null);
  const abyssFirst = createProfile();
  assert.equal(claimDungeon(abyssFirst, 0, 'abyss', date).count, 2);
  assert.equal(claimDungeon(abyssFirst, 0, 'easy', date), null);
  assert.equal(createProfile(JSON.parse(JSON.stringify(abyssFirst))).tickets.length, 2);
});

test('six dungeon enemy, sentinel and boss HP curves apply once over unchanged hard values', () => {
  const enemy = [1.30,1.26,1.22,1.18,1.14,1.10];
  const sentinel = [1.40,1.36,1.32,1.28,1.24,1.20];
  const boss = [1.60,1.54,1.48,1.42,1.36,1.30];
  for (let stage = 0; stage < 6; stage++) {
    const hard = game(stage, 'hard'), abyss = game(stage, 'abyss');
    for (const data of [{ hp: 100 }, { hp: 100, elite: true }, { hp: 100, special: 3 }, { hp: 100, elite: true, special: 3 }]) {
      hard.spawnEnemy(225, 100, data); abyss.spawnEnemy(225, 100, data);
      near(abyss.enemies.at(-1).maxHp / hard.enemies.at(-1).maxHp, enemy[stage], `enemy ${stage}`);
    }
    hard.spawnSentinel(); abyss.spawnSentinel();
    near(abyss.enemies.at(-1).maxHp / hard.enemies.at(-1).maxHp, sentinel[stage], `sentinel ${stage}`);
    hard.spawnBoss(); abyss.spawnBoss();
    near(abyss.boss.maxHp / hard.boss.maxHp, boss[stage], `boss ${stage}`);
  }
});

test('celestial and event fallbacks use late-game HP curves and ordinary projectiles use 1.27', () => {
  for (const stage of [6, ...EVENT_DUNGEONS.map(d => d.id)]) {
    const hard = game(stage, 'hard'), abyss = game(stage, 'abyss');
    for (const data of [{ hp: 100 }, { hp: 100, elite: true, special: 3 }]) {
      hard.spawnEnemy(225, 100, data); abyss.spawnEnemy(225, 100, data);
      near(abyss.enemies.at(-1).maxHp / hard.enemies.at(-1).maxHp, 1.10, `late enemy ${stage}`);
    }
    hard.spawnSentinel(); abyss.spawnSentinel();
    near(abyss.enemies.at(-1).maxHp / hard.enemies.at(-1).maxHp, 1.20, `late sentinel ${stage}`);
    hard.spawnBoss(); abyss.spawnBoss();
    near(abyss.boss.maxHp / hard.boss.maxHp, 1.30, `late boss ${stage}`);
  }
  const g = game(0, 'abyss'); g.phase = 'wave'; shoot(g, 0,0,0,100);
  near(g.bullets[0].vx, 127, 'ordinary abyss projectile');
});
