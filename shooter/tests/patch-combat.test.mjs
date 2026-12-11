import test from 'node:test';
import assert from 'node:assert/strict';
import {Game} from '../engine.js';
import {EVENT_DUNGEONS} from '../content.js';
import {endWave,startCard} from './helpers.mjs';

const tick = (g, t) => { for (let elapsed = 0; elapsed < t - 1e-9; elapsed += 1 / 60) g.update(1 / 60); };
const offer = (g, id) => { g.phase = 'quiz'; g.room = 2; g.pendingArtifacts = [id]; assert.ok(g.chooseChallengeArtifact(id)); };
function room(stage = 0, roomIndex = 0, challenge = false) {
  const g = new Game({ stage, challenge, height: 900 });
  if (!challenge) g.startStage(stage, roomIndex);
  g.phase = 'wave'; g.player.invincible = 999; g.player.fire = 999; endWave(g);
  return g;
}

test('first room waits for living elites and later rooms keep their gates', () => {
  const first = room();
  first.player.fire = 999;
  first.spawnEnemy(225, 200, { elite: true, hp: 1e9, speed: 80, move: 'dive', r: 20, fire: 999 });
  tick(first, 2);
  assert.equal(first.phase, 'wave');
  assert.ok(first.enemies.some(e => e.elite && e.hp > 0 && e.y <= 280));
  const waves = first.wave;
  tick(first, 8);
  assert.equal(first.wave, waves);
  first.enemies.forEach(e => { e.hp = 0; });
  tick(first, 1 / 60);
  assert.equal(first.phase, 'clear');
  assert.equal(first.roomRecovered, true);
  const ordinary = room();
  ordinary.spawnEnemy(225, 200, { hp: 40, speed: 80, move: 'dive', r: 20, fire: 999 });
  tick(ordinary, 1 / 60);
  assert.equal(ordinary.phase, 'clear');
  const mid = room(0, 1);
  mid.sentinelSpawned = true;
  mid.spawnEnemy(225, 180, { elite: true, miniboss: true, hp: 40, r: 20, speed: 0, fire: 999 });
  tick(mid, 1 / 60);
  assert.equal(mid.phase, 'wave');
  mid.enemies[0].hp = 0;
  tick(mid, 1 / 60);
  assert.equal(mid.phase, 'clear');
  const boss = room(0, 2);
  tick(boss, 1 / 60);
  assert.equal(boss.phase, 'warning');
  const challenge = room(3, 0, true);
  challenge.spawnEnemy(40, 200, { elite: true, hp: 20, r: 20, speed: 0, fire: 999 });
  tick(challenge, 1 / 60);
  assert.equal(challenge.phase, 'wave');
  assert.equal(challenge.stageIndex, 0);
});

test('revival artifacts maximize power once and challenge effects do not retrigger', () => {
  const life = new Game({ artifacts: ['resurgence'] });
  life.phase = 'defeat'; life.finished = true; life.player.lives = 0; life.power = 2; life.powerPoints = 4; life.bombs = 1;
  assert.ok(life.revive(true));
  assert.equal(life.player.lives, life.maxLife);
  assert.equal(life.power, 5);
  assert.equal(life.powerPoints, 0);
  assert.equal(life.bombs, 1);
  const bombs = new Game({ artifacts: ['miracle'] });
  bombs.phase = 'defeat'; bombs.finished = true; bombs.bombs = 0; bombs.power = 5; bombs.powerPoints = 2;
  assert.ok(bombs.revive(true));
  assert.equal(bombs.bombs, 5);
  assert.equal(bombs.power, 5);
  assert.equal(bombs.powerPoints, 0);
  assert.equal(bombs.player.lives, Math.min(2, bombs.maxLife));
  const both = new Game({ artifacts: ['resurgence', 'miracle'] });
  both.phase = 'defeat'; both.finished = true; both.bombs = both.maxBombs - 1; both.power = 1;
  assert.ok(both.revive(true));
  assert.equal(both.player.lives, both.maxLife);
  assert.equal(both.bombs, both.maxBombs);
  assert.equal(both.power, 5);
  both.phase = 'defeat';
  assert.equal(both.revive(true), false);
  const wrong = new Game({ artifacts: ['miracle', 'resurgence'] });
  wrong.phase = 'defeat'; wrong.finished = true; wrong.power = 1; wrong.bombs = 0;
  assert.equal(wrong.revive(false), false);
  assert.equal(wrong.power, 1);
  assert.equal(wrong.bombs, 0);
  const challenge = new Game({ challenge: true, artifacts: ['resurgence', 'miracle'] });
  assert.equal(challenge.power, 5);
  assert.equal(challenge.player.lives, challenge.maxLife);
  challenge.power = 1; challenge.powerPoints = 3; challenge.bombs = 0; challenge.player.lives = 1;
  challenge.phase = 'defeat'; challenge.finished = true;
  assert.ok(challenge.revive(true));
  assert.equal(challenge.power, 1);
  assert.equal(challenge.powerPoints, 3);
  assert.equal(challenge.bombs, 0);
  assert.equal(challenge.player.lives, 2);
  const picked = new Game({ challenge: true });
  picked.power = 1; picked.bombs = 0; picked.player.lives = 1;
  offer(picked, 'miracle');
  assert.equal(picked.power, 5);
  assert.equal(picked.bombs, 5);
  picked.startStage(0, 1);
  assert.equal(picked.power, 5);
  picked.power = 2;
  offer(picked, 'crystal');
  assert.equal(picked.power, 2);
});

test('event bosses mark the ground, hold still while they aim, and a bomb wipes every marked danger', () => {
  for (const d of EVENT_DUNGEONS) {
    let marked = 0;
    for (let card = 0; card < 3; card++) {
      const g = startCard(Game, { stage: d.id }, card);
      for (let i = 0; i < 14 * 60; i++) {
        g.update(1 / 60);
        if (!g.hazards.length && !g.lasers.length) continue;
        marked++;
        assert.ok(g.hazards.length <= 14 && g.lasers.length <= 24);
        assert.equal(g.bomb(), true);
        assert.equal(g.hazards.length + g.lasers.length, 0, `${d.asset} card ${card}`);
        break;
      }
    }
    // Harmonious (hearts, petals) and the Ancient Soul (spirits, spirals) fight with bullets alone.
    if (!['harmonious', 'ancient-soul'].includes(d.asset)) assert.ok(marked > 0, `${d.asset} uses at least one marked danger`);
  }
});
