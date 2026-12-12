import { labSources } from '../tools/combat-sources.mjs';
// Measures every hero, weapon and ultimate with the real engine and writes
// lab/lab-data.json for the balance lab page. Run: node lab/measure.mjs
//   --quick  one seed and no battle runs (seconds instead of minutes)
// Heroes are measured in parallel, one worker thread each.
import fs from 'node:fs/promises';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import { Game } from '../engine.js';
import { HEROES } from '../content.js';
import { BOMB_SPECS } from '../arsenal.js';
import { createDodgeBot } from '../sim/dodge-bot.mjs';

const quick = process.argv.includes('--quick'), round = (n, k = 10) => Math.round(n * k) / k;
const DT = 1 / 60, SEEDS = quick ? [41] : [41, 97, 203, 311, 523];
// Three very different cards: straight aim + rings, sweeping lasers, splitting sweets.
// The hero sits where runs are flown; bosses usually hover about 450 px above.
const BASE_Y = 690, GAP = { near: 100, mid: 260, boss: 450 };
const ARENAS = [{ stage: 0, card: 1 }, { stage: 5, card: 1 }, { stage: 7, card: 1 }];

function range(hero, weapon, power, setup, options = {}) {
  const g = new Game({ hero, weapon, height: 900, seed: 41, ...options });
  g.phase = 'boss'; g.power = power; g.player.invincible = 1e6;
  g.player.x = g.player.targetX = 225; g.player.y = g.player.targetY = BASE_Y; setup(g); return g;
}
const dummy = (g, x, y, r = 30) => g.spawnEnemy(x, y, { hp: 1e9, r, speed: 0, fire: 1e9, image: 0 });
function dps(hero, weapon, power, setup, drive = null, seconds = 15) {
  const g = range(hero, weapon, power, setup); let t = 0;
  const run = s => { for (let i = 0; i < s * 60; i++) { t += DT; drive?.(g, t); g.update(DT); } };
  run(3); const before = g.stats.damage; run(seconds); return round((g.stats.damage - before) / seconds);
}
const still = gap => g => dummy(g, 225, BASE_Y - gap, 38);
const crowd = g => { for (const [x, y] of [[85, 420], [155, 350], [225, 400], [295, 340], [365, 430]]) dummy(g, x, y, 22); };
const sway = (g, t) => { const e = g.enemies[0]; e.x = e.ox = e.tx = 225 + Math.sin(t * 1.3) * 130; };

function firstHit(hero, weapon) {
  const g = range(hero, weapon, 3, still(260)); for (let i = 1; i < 240; i++) { g.update(DT); if (g.stats.damage > 0) return round(i * DT, 100); } return null;
}
function ultimate(hero) {
  const total = setup => {
    const g = range(hero, 0, 3, setup), fire = g.fire.bind(g); g.player.invincible = 0;
    g.fire = dt => { if (hero === 8 && g.bombTime > 0) fire(dt); };
    g.bomb(); for (let i = 0; i < (BOMB_SPECS.heroes[hero].duration + 3) * 60; i++) g.update(DT); return Math.round(g.stats.damage);
  };
  const spec = BOMB_SPECS.heroes[hero];
  return { single: total(still(GAP.mid)), crowd: total(crowd), duration: spec.duration, invuln: spec.invuln, motion: spec.motion };
}
// Thirty seconds under an endless spell card, steered by the same cautious bot.
function battle(hero, weapon) {
  const close = ["melee", "orbit"].includes(HEROES[hero].weapons[weapon].id); // these must fly up to the boss
  let damage = 0, hits = 0, graze = 0, cancelled = 0, seconds = 0;
  for (const seed of SEEDS) for (const { stage, card } of ARENAS) {
    const g = new Game({ hero, weapon, stage, height: 900, seed }), bot = createDodgeBot(close ? { preferY: .4 } : {});
    g.startStage(stage, 2); g.spawnBoss(); g.phase = 'boss'; g.power = 3; g.player.invincible = 0; g.declareCard(card);
    g.boss.hp = g.boss.maxHp = 1e9; g.boss.cardHp = g.boss.cardHp.map(() => 1e9);
    while (g.bossElapsed < 2) { g.power = 3; bot(g); g.player.invincible = 1; g.update(DT); }
    const from = { d: g.stats.damage, h: g.stats.deaths, z: g.graze, c: g.stats.cancelled };
    g.player.invincible = 0; const barrier = { last: g.player.barrier, n: 0 };
    for (let i = 0; i < 1800; i++) { g.power = 3; g.player.lives = 3; bot(g); g.update(DT); if (barrier.last && !g.player.barrier) barrier.n++; barrier.last = g.player.barrier; }
    damage += g.stats.damage - from.d; hits += g.stats.deaths - from.h + barrier.n; graze += g.graze - from.z; cancelled += g.stats.cancelled - from.c; seconds += 30;
  }
  return { dps: round(damage / seconds), hits: round(hits / seconds * 60, 100), graze: round(graze / seconds * 60), cancelled: round(cancelled / seconds * 60) };
}

function measureHero(index) {
  const hero = HEROES[index], lines = [];
  const g = new Game({ hero: index });
  const weapons = hero.weapons.map((weapon, w) => {
    const entry = { id: weapon.id, name: weapon.name, tag: weapon.tag, text: weapon.description,
      power: [1, 2, 3, 4, 5].map(p => dps(index, w, p, still(GAP.mid))), near: dps(index, w, 3, still(GAP.near)), mid: dps(index, w, 3, still(GAP.mid)), boss: dps(index, w, 3, still(GAP.boss)),
      moving: dps(index, w, 3, still(GAP.mid), sway), crowd: dps(index, w, 3, crowd), firstHit: firstHit(index, w) };
    if (!quick) entry.battle = battle(index, w);
    lines.push([hero.name, weapon.name, JSON.stringify(entry.power), entry.near, entry.mid, entry.moving, entry.crowd, entry.firstHit, JSON.stringify(entry.battle)].join(' '));
    return entry;
  });
  return { lines, hero: { id: hero.id, name: hero.name, title: hero.title, color: hero.color, hidden: !!hero.hidden, trait: hero.trait, bombName: hero.bomb, bombText: hero.bombInfo,
    radius: hero.radius || 5, speed: hero.speed || 1250, powerNeed: g.powerRequirement, lives: g.player.lives, maxLife: g.maxLife, bombs: g.bombs, ultimate: ultimate(index), weapons } };
}
if (!isMainThread) parentPort.postMessage(measureHero(workerData));
else {
const done = await Promise.all(HEROES.map((_, index) => new Promise((resolve, reject) => new Worker(new URL(import.meta.url), { workerData: index, argv: process.argv.slice(2) }).once('message', resolve).once('error', reject))));
for (const { lines } of done) console.log(lines.join('\n'));
const heroes = done.map(d => d.hero);
if (!quick) {
  const out = new URL('lab-data.json', import.meta.url);
  const text = JSON.stringify({ version: 2, sources: await labSources(), seeds: SEEDS, arenas: ARENAS, heroes }, null, 1) + '\n';
  if (process.argv.includes('--check')) {
    if ((await fs.readFile(out, 'utf8')).replace(/\r\n/g, '\n') !== text) throw new Error('Stale lab measurements');
  } else {
    await fs.writeFile(out, text);
    console.log('wrote lab/lab-data.json');
  }
}
}
