import test from 'node:test';
import assert from 'node:assert/strict';
import { Game } from '../base/engine.js';
import { DUNGEONS } from '../base/content.js';
import { COLLECTIBLE_ARTIFACTS } from '../base/meta.js';
import { RELEASE } from '../src/release.js';
import { PublicGame, rested, validCheckpoint, cheerFor } from '../src/game.js';

const START = ['spellbook', 'frozen', 'crystal'];
const make = options => new PublicGame({ artifacts: START, height: 960, seed: 5, ...options });
const finishRoom = game => { game.phase = 'quiz'; game.pendingRelics = null; };

test('the two difficulties stand on the original ones they name', () => {
  assert.deepEqual(Object.keys(RELEASE.difficulties), ['normal', 'hard']);
  assert.deepEqual(['보통', '어려움'], Object.values(RELEASE.difficulties).map(d => d.name));
  assert.equal(make({ stage: 3 }).mode, 'normal'); assert.equal(make({ stage: 3, difficulty: 'hard' }).mode, 'abyss');
  const plain = new Game({ stage: 3, mode: 'normal', artifacts: START }), ours = make({ stage: 3 }); // no tuning on the fourth sky of the easier road
  assert.equal(ours.difficulty.hp, plain.difficulty.hp); assert.equal(ours.difficulty.speed, plain.difficulty.speed);
  for (const [name, rule] of Object.entries(RELEASE.difficulties)) for (let stage = 0; stage < 6; stage++) {
    const g = make({ stage, difficulty: name }); assert.ok(g.difficulty.hp <= g.ownDifficulty.hp && g.difficulty.hp > .6 * g.ownDifficulty.hp, `${name} ${stage}`); assert.equal(rule.dungeons.length, 7);
  }
});

test('a relic picked up in flight counts exactly like the original challenge reward', () => {
  for (const relic of COLLECTIBLE_ARTIFACTS.filter(a => !START.includes(a.id))) {
    const theirs = new Game({ stage: 0, challenge: true, mode: 'normal', artifacts: START, height: 960, seed: 5 }), ours = make({ challenge: true });
    for (const g of [theirs, ours]) { g.room = 2; g.phase = 'quiz'; g.player.lives = 2; g.bombs = 1; g.power = 3; g.powerPoints = 0; }
    theirs.pendingArtifacts = [relic.id]; theirs.chooseChallengeArtifact(relic.id);
    assert.ok(ours.gainRelic(relic.id)); ours.proceed();
    for (const key of ['maxLife', 'maxBombs', 'bombs', 'power', 'attackBonus', 'stageIndex', 'room']) assert.equal(ours[key], theirs[key], `${relic.id} ${key}`);
    assert.equal(ours.player.lives, theirs.player.lives, relic.id); assert.equal(ours.player.radius, theirs.player.radius, relic.id); assert.equal(!!ours.player.barrier, !!theirs.player.barrier, relic.id);
    assert.deepEqual([...ours.artifacts], [...theirs.artifacts]); assert.equal(ours.reviveRemaining, theirs.reviveRemaining, relic.id);
  }
});

test('between stages: two different relics from the short list, never one already worn', () => {
  for (let seed = 1; seed < 40; seed++) {
    const g = make({ seed }); finishRoom(g); const offer = g.relicChoices();
    assert.equal(offer.length, RELEASE.run.choices); assert.equal(new Set(offer).size, offer.length);
    for (const id of offer) { assert.ok(RELEASE.run.offered.includes(id)); assert.ok(!g.artifacts.has(id)); }
    assert.deepEqual(g.relicChoices(), offer, 'asking twice shows the same two');
  }
  for (const id of RELEASE.run.offered) assert.ok(COLLECTIBLE_ARTIFACTS.some(a => a.id === id), id);
  const full = make({ artifacts: COLLECTIBLE_ARTIFACTS.slice(0, 3).map(a => a.id) }); finishRoom(full);
  for (const a of COLLECTIBLE_ARTIFACTS) full.gainRelic(a.id);
  assert.equal(full.artifacts.size, 9); assert.deepEqual(full.relicChoices(), []);
});

test('the cheer grows with defeats, stops at its limit and stays out of the challenge', () => {
  assert.deepEqual(cheerFor(0), { step: 0, attack: 0, lives: 0 });
  const max = cheerFor(99); assert.equal(max.step, RELEASE.cheer.max); assert.equal(max.lives, RELEASE.cheer.maxLives);
  const plain = make({ stage: 1 }), cheered = make({ stage: 1, losses: 4 });
  assert.ok(Math.abs(cheered.attackBonus - plain.attackBonus - .4) < 1e-9); assert.equal(cheered.maxLife, plain.maxLife + 2); assert.equal(cheered.player.lives, plain.player.lives + 2);
  finishRoom(cheered); cheered.gainRelic('holysword'); assert.ok(cheered.attackBonus >= .4, 'a relic does not wash the cheer off');
  assert.equal(make({ challenge: true, losses: 9 }).cheer.step, 0);
});

test('a flight can be put down at any stage door and picked up again', () => {
  const g = make({ stage: 2, losses: 1 }); g.score = 5000; g.player.lives = 2; finishRoom(g); g.gainRelic('chocolate'); g.proceed();
  assert.equal(g.room, 1); const entry = JSON.parse(JSON.stringify(g.entry)); assert.ok(validCheckpoint(entry));
  const back = make({ stage: 2, losses: 1, checkpoint: entry });
  for (const key of ['room', 'stageIndex', 'score', 'maxLife', 'bombs', 'power', 'attackBonus']) assert.equal(back[key], g[key], key);
  assert.equal(back.player.lives, g.player.lives); assert.deepEqual([...back.artifacts], [...g.artifacts]); assert.deepEqual(back.runRelics, ['chocolate']);
  const again = rested(entry, { stage: 2, artifacts: START, height: 960, losses: 2 }), stood = make({ stage: 2, losses: 2, checkpoint: again });
  assert.ok(stood.player.lives >= make({ stage: 2 }).player.lives); assert.equal(stood.reviveRemaining, 1); assert.equal(stood.room, 1);
  const other = make({ hero: 4, stage: 2, losses: 2, checkpoint: rested(entry, { hero: 4, stage: 2, artifacts: START, height: 960, losses: 2 }) });
  assert.ok(other.player.lives <= other.maxLife && other.bombs <= other.maxBombs, 'another guardian can take over');
  for (const bad of [null, {}, { ...entry, room: 3 }, { ...entry, lives: 'a' }, { ...entry, artifacts: null }]) assert.equal(validCheckpoint(bad), false);
});

test('more than three relics count like the original counts them', () => {
  const ids = ['frozen', 'origin', 'clover', 'holy', 'dream'], theirs = new Game({ challenge: true, mode: 'normal', artifacts: ids.slice(0, 3), height: 960, seed: 5 });
  theirs.room = 2; theirs.phase = 'quiz'; theirs.pendingArtifacts = [ids[3]]; theirs.chooseChallengeArtifact(ids[3]); theirs.room = 2; theirs.phase = 'quiz'; theirs.pendingArtifacts = [ids[4]]; theirs.chooseChallengeArtifact(ids[4]);
  const ours = make({ artifacts: ids }); assert.equal(ours.artifacts.size, 5); assert.equal(ours.maxLife, theirs.maxLife); assert.equal(ours.maxBombs, theirs.maxBombs); assert.equal(ours.attackBonus, theirs.attackBonus); assert.ok(ours.player.barrier); assert.equal(ours.power, 2); assert.ok(ours.player.lives <= ours.maxLife && ours.player.lives > 3);
});

test('one free revival, and it needs no quiz', () => {
  const g = make({}); assert.equal(g.reviveRemaining, 1); g.phase = 'defeat'; g.finished = true;
  assert.ok(g.revive(true)); assert.equal(g.reviveRemaining, 0); assert.ok(g.player.lives >= 1 && !g.finished);
  g.phase = 'defeat'; g.finished = true; assert.equal(g.revive(true), false);
});

test('the event dungeon is as deep as the settings say', () => {
  for (const d of DUNGEONS.filter(d => d.event)) { const g = make({ stage: d.id }); assert.equal(g.level, RELEASE.difficulties.normal.event.level); assert.equal(g.tuning, RELEASE.difficulties.normal.event); }
});

test('the next formation comes as soon as the sky is empty, and none is left out', () => {
  const fly = quick => {
    const keep = RELEASE.run.emptySky; RELEASE.run.emptySky = quick ? keep : null;
    try {
      const seen = new Set(), g = make({ stage: 0 }); let frames = 0, empty = 0, waves = 0;
      while (g.phase !== 'quiz' && frames++ < 60 * 120) { g.player.invincible = 9; for (const e of g.enemies) { seen.add(e); if (e.hp > 0 && e.y > 40) g.damage(e, e.hp + 1e6, e.x, e.y); } g.update(1 / 60); if (g.phase === 'wave' && !g.enemies.length) empty++; waves = Math.max(waves, g.planIndex); }
      return { enemies: seen.size, empty: empty / 60, seconds: frames / 60, waves };
    } finally { RELEASE.run.emptySky = keep; }
  };
  const slow = fly(false), quick = fly(true);
  assert.equal(quick.enemies, slow.enemies); assert.equal(quick.waves, slow.waves); assert.ok(quick.empty < slow.empty / 2, `${quick.empty} ${slow.empty}`); assert.ok(quick.seconds < slow.seconds - 5);
});
