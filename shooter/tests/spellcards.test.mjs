import test from 'node:test';
import assert from 'node:assert/strict';
import { Game } from '../engine.js';
import { DUNGEONS, LIMITS } from '../content.js';
import { SPELLS, SENTINEL_SPELLS, bossCardHp } from '../spells.js';
import { spawnFormation } from '../waves.js';
import { startCard, waitForCard, breakCurrentCard, defeatBoss } from './helpers.mjs';

// The contract of the 2026-12-11 boss overhaul: every boss fights with three
// named phases ("cards"). What a card looks like is free to change; that it warns,
// stays inside the limits and pays its bonus is not.
const stages = DUNGEONS.map(d => d.id);

test('every boss owns three complete spell cards and every dungeon has a sentinel card', () => {
  assert.equal(SPELLS.length, stages.length);
  for (const stage of stages) {
    assert.equal(SPELLS[stage].length, 3);
    for (const card of SPELLS[stage]) {
      for (const key of ['name', 'declare']) assert.ok(card[key]?.length > 1, `${stage} ${card.name} ${key}`);
      assert.equal(typeof card.tick, 'function'); assert.ok((card.time ?? 40) >= 30 && (card.time ?? 40) <= 60);
    }
    assert.equal(new Set(SPELLS[stage].map(c => c.name)).size, 3);
    assert.ok(SENTINEL_SPELLS[stage].name && SENTINEL_SPELLS[stage].declare);
  }
  assert.equal(new Set(SPELLS.flat().map(c => c.name)).size, 36);
});

test('every card in every difficulty stays finite and capped, and warns before anything burns', () => {
  const fired = {};
  for (const mode of ['easy', 'normal', 'hard', 'abyss']) {
    let shots = 0;
    for (const stage of stages) for (let card = 0; card < 3; card++) {
      const g = startCard(Game, { stage, mode }, card), seen = new WeakSet(), label = `${mode} ${stage}-${card}`;
      let danger = 0;
      for (let i = 0; i < 8 * 60; i++) {
        g.update(1 / 60);
        for (const b of g.bullets) if (!seen.has(b)) { seen.add(b); shots++; danger++; }
        for (const h of g.hazards) if (!seen.has(h)) { seen.add(h); danger++; assert.ok(h.warn >= .9, `${label} zone warns ${h.warn}`); }
        for (const l of g.lasers) if (!seen.has(l)) { seen.add(l); if (!l.harmless) { danger++; assert.ok(l.warn >= .9, `${label} laser warns ${l.warn}`); } }
      }
      assert.equal(g.boss.card, card, label); assert.ok(danger > 5, `${label} is an attack`);
      assert.ok(g.stats.maxBullets <= LIMITS.bullets, `${label} ${g.stats.maxBullets}`);
      assert.ok(g.bullets.every(b => [b.x, b.y, b.vx, b.vy].every(Number.isFinite)), label);
    }
    fired[mode] = shots;
  }
  assert.ok(fired.easy < fired.normal && fired.normal < fired.hard && fired.hard < fired.abyss, JSON.stringify(fired));
});

test('a card breaks once, pays its bonus, and a huge hit never skips the next card', () => {
  const events = [], g = new Game({ stage: 0, height: 900, onEvent: e => events.push(e) });
  g.startStage(0, 2); g.player.fire = 1e9; g.player.invincible = 1e9; g.spawnBoss();
  assert.ok(waitForCard(g)); assert.equal(g.boss.card, 0); assert.equal(g.boss.maxHp, bossCardHp(0, 0) * g.difficulty.hp);
  const before = g.score; breakCurrentCard(g);
  assert.equal(g.boss.card, 1); assert.equal(g.boss.hp, g.boss.maxHp); assert.ok(g.score - before >= 4000);
  assert.equal(events.filter(e => e.type === 'spellBreak').length, 1);
  // While the next card is being declared nothing can hurt the boss.
  const hp = g.boss.hp; g.damage(g.boss, 1e6, g.boss.x, g.boss.y); assert.equal(g.boss.hp, hp);
  defeatBoss(g);
  assert.equal(events.filter(e => e.type === 'spellDeclare').length, 3); assert.equal(events.filter(e => e.type === 'bossDefeated').length, 1);
  assert.equal(g.stats.spellsCaptured, 3); assert.equal(g.stats.bossKills, 1);
});

test('a phase passed unhurt pays the perfect bonus, with or without a bomb; a hit or the clock loses it', () => {
  const hurt = startCard(Game, { stage: 0 }, 0);
  hurt.player.invincible = 0; hurt.hitPlayer(); hurt.player.invincible = 1e9;
  assert.equal(hurt.boss.spellFailed, true); breakCurrentCard(hurt); assert.equal(hurt.spellBonusTotal, 0);
  for (const artifacts of [[], ['sun'], ['holyflame']]) {
    const g = startCard(Game, { stage: 0, artifacts }, 0);
    assert.ok(g.bomb()); assert.equal(g.boss.spellFailed, false, `bomb ${artifacts}`);
    if (g.boss.card === 0) breakCurrentCard(g);
    assert.ok(g.spellBonusTotal >= 4000, `bomb ${artifacts} keeps the bonus`); assert.equal(g.stats.spellsCaptured, 1);
  }
  const late = startCard(Game, { stage: 0 }, 0); late.boss.cardTime = 39.99;
  for (let i = 0; i < 240 && late.boss.card !== 1; i++) { late.player.fire = 1e9; late.update(1 / 60); }
  assert.equal(late.boss.card, 1); assert.equal(late.spellBonusTotal, 0);
  const last = startCard(Game, { stage: 0 }, 2); last.boss.cardTime = 1e3;
  for (let i = 0; i < 120; i++) { last.player.fire = 1e9; last.update(1 / 60); }
  assert.equal(last.boss.card, 2); assert.equal(last.bossDefeated, false); assert.equal(last.boss.spellFailed, true);
});

test('abyss declares the same cards, only denser and tougher', () => {
  for (const stage of stages.filter(s => s !== 6)) {
    const normal = startCard(Game, { stage, mode: 'normal' }, 0), abyss = startCard(Game, { stage, mode: 'abyss' }, 0);
    assert.deepEqual(abyss.stageSpells.map(c => c.name), normal.stageSpells.map(c => c.name));
    assert.ok(abyss.boss.maxHp > normal.boss.maxHp * 1.5);
  }
});

test('sentinels declare a card of their own and can be beaten', () => {
  for (const stage of stages) {
    const events = [], g = new Game({ stage, height: 900, challenge: stage === 6, onEvent: e => events.push(e) });
    g.startStage(stage, 1); g.phase = 'wave'; g.player.fire = 1e9; g.player.invincible = 1e9; g.plan = []; g.spawnSentinel();
    let danger = 0; for (let i = 0; i < 9 * 60; i++) { g.player.fire = 1e9; g.update(1 / 60); danger += g.bullets.length + g.lasers.length + g.hazards.length; }
    assert.ok(danger > 100, `stage ${stage}`); assert.equal(g.phase, 'wave', 'the room waits for its sentinel');
    const e = g.enemies.find(e => e.miniboss); g.damage(e, 1e9, e.x, e.y);
    assert.ok(events.some(e => e.type === 'sentinel')); assert.ok(events.some(e => e.type === 'sentinelDefeated'));
  }
});

test('scripted rooms enter in order, finish on time and keep the power budget even across dungeons', () => {
  for (const stage of stages.filter(s => s !== 6)) for (const room of [0, 1]) {
    const g = new Game({ stage, height: 900, seed: 7 }); g.startStage(stage, room);
    let power = 0; const drop = g.drop.bind(g); g.drop = (x, y, type) => { if (type === 'power') power++; return drop(x, y, type); };
    let frames = 0;
    while (!['clear', 'quiz'].includes(g.phase) && frames++ < 60 * 90) {
      g.player.fire = 1e9; g.player.invincible = 1e9;
      for (const e of [...g.enemies]) if (e.hp > 0 && e.y > 40) { e.spawnInvincible = 0; g.damage(e, 1e9, e.x, e.y); }
      g.update(1 / 60); assert.ok(g.enemies.length <= LIMITS.enemies);
    }
    assert.equal(g.phase, 'clear', `stage ${stage} room ${room}`); assert.ok(frames < 60 * 50);
    assert.ok(power >= 8 && power <= 18, `stage ${stage} room ${room}: ${power} power items`);
  }
});

test('every named formation spawns enemies that know how to move and leave', () => {
  for (const kind of ['snake', 'vee', 'column', 'loop', 'pincer', 'divers', 'sniper', 'turret', 'carrier', 'special']) {
    const g = new Game({ stage: 2, height: 900 }); g.startStage(2, 0); g.phase = 'wave'; g.plan = [{ t: 1e9, kind: 'snake' }]; g.player.invincible = 1e9;
    spawnFormation(g, { kind }); assert.ok(g.enemies.length > 0, kind);
    for (let i = 0; i < 60 * 60 && g.enemies.length; i++) { g.player.fire = 1e9; g.update(1 / 60); }
    assert.equal(g.enemies.length, 0, `${kind} leaves the screen`);
  }
});
