// How long a sitting is, and where it stalls: bots play the whole campaign with the real rules
// (src/game.js, src/campaign.js), from the first tap to the sixth sky.
//   node shooter_public/tools/tempo.mjs [players] [kinds] [level]     e.g.  tempo.mjs 12 steady,new normal
// Settings can be tried without editing release.js:  TEMPO='{"hard":{"base":"abyss"}}' node …/tempo.mjs 12 new hard
// Bots are a fixed yardstick for comparing two settings. They say nothing about fun.
import os from 'node:os';
import { Worker, parentPort, workerData } from 'node:worker_threads';
import { DUNGEONS, HEROES } from '../base/content.js';
import { RELEASE } from '../src/release.js';
import { PublicGame, rested } from '../src/game.js';
import { JOURNEY, createProfile, settle, drawAll, wearBest, lossesAt, guardians } from '../src/campaign.js';
import { createDodgeBot } from './dodge-bot.mjs';

for (const [id, change] of Object.entries(JSON.parse(process.env.TEMPO || '{}'))) Object.assign(RELEASE.difficulties[id] ?? RELEASE[id], change);

const seeded = seed => () => (seed = (seed * 16807) % 2147483647) / 2147483647;
// Three pairs of hands. The clumsy ones look up only now and then and miss their aim.
export const HANDS = { steady: { every: 1, noise: 0, bombAt: 7 }, new: { every: 10, noise: 26, bombAt: 5 }, clumsy: { every: 15, noise: 38, bombAt: 4 } };
function hands({ every, noise, bombAt }, random) {
  const bot = createDodgeBot(every > 1 ? { margin: 1 } : {}); let n = 0, wait = 0;
  return game => {
    if (n++ % every === 0) { bot(game); if (noise) game.move(game.player.targetX + (random() - .5) * 2 * noise, game.player.targetY + (random() - .5) * 2 * noise); }
    if (--wait <= 0 && game.bombs > 0 && game.player.invincible <= 0) { let near = 0; for (const b of game.bullets) if (Math.hypot(b.x - game.player.x, b.y - game.player.y) < 70) near++; if (near >= bombAt) { game.bomb(); wait = 180; } }
  };
}
export function fly(setup, kind, random, checkpoint = null) {
  const game = new PublicGame({ height: 975, ...setup, checkpoint, seed: 1 + Math.floor(random() * 1e6) }), act = hands(HANDS[kind], random), from = game.realTime;
  let rooms = 0, frames = 0;
  while (frames++ < 60 * 60 * 12) {
    if (game.phase === 'quiz') {
      rooms++;
      if (game.room < 2) { const offer = game.relicChoices(); if (offer.length && game.player.lives > game.maxLife - 2) game.gainRelic(offer[Math.floor(random() * offer.length)]); else game.recover(); }
      game.proceed();
    }
    if (game.phase === 'victory') return { won: true, rooms, seconds: game.realTime - from, game };
    if (game.phase === 'defeat' && game.finished && !game.revive(true)) return { won: false, rooms, seconds: game.realTime - from, game };
    act(game); game.update(1 / 60);
  }
  return { won: false, rooms, seconds: game.realTime - from, game, stuck: true };
}
// One person's sitting. `patience`: how many defeats in one sky before they close the tab.
export function sitting({ kind, seed, level = 'normal', patience = 12 }) {
  const random = seeded(seed), profile = createProfile(), skies = [];
  if (level === 'hard') for (const id of JOURNEY) { profile.clears.normal[id] = { rank: 'B', score: 1 }; profile.tickets += 3; } // someone who has just finished the easier road
  if (profile.tickets) { drawAll(profile, random); wearBest(profile); }
  let left = null;
  for (const dungeon of JOURNEY) {
    const sky = { dungeon, flights: 0, seconds: 0, deaths: [] }; skies.push(sky); let checkpoint = null, artifacts = [...profile.equipped];
    for (;;) {
      // Someone who falls twice in one place tries another guardian, which the defeat screen offers.
      const here = guardians(profile);
      if (!sky.flights || sky.flights % 2 === 0) { sky.hero = here[Math.floor(random() * here.length)]; sky.weapon = Math.floor(random() * 2); }
      const { hero } = sky, setup = { hero, weapon: sky.weapon, stage: dungeon, artifacts, difficulty: level, losses: lossesAt(profile, level, dungeon) };
      const { won, rooms, seconds, game } = fly(setup, kind, random, checkpoint);
      sky.flights++; sky.seconds += seconds;
      settle(profile, { won, level, dungeon, rooms, rank: game.rank, score: game.score, seconds, hero });
      (sky.by ??= []).push(`${HEROES[hero].name} ${HEROES[hero].weapons[sky.weapon].name} ${won ? '승' : '패'}`);
      if (won) break;
      sky.deaths.push(game.room + (game.boss ? .5 : 0));
      if (sky.flights >= patience) { left = dungeon; break; }
      checkpoint = game.entry.room > 0 ? rested(game.entry, { ...setup, losses: lossesAt(profile, level, dungeon) }) : null;
    }
    if (left !== null) break;
    if (profile.tickets) { drawAll(profile, random); wearBest(profile); }
  }
  return { kind, left, skies, seconds: skies.reduce((a, s) => a + s.seconds, 0), flights: skies.reduce((a, s) => a + s.flights, 0), owned: profile.owned.length };
}

if (workerData?.tempo) parentPort.on('message', job => parentPort.postMessage(sitting(job)));
else if (process.argv[1]?.endsWith('tempo.mjs')) {
  const players = Number(process.argv[2]) || 12, kinds = (process.argv[3] || 'steady,new').split(','), level = process.argv[4] || 'normal';
  const jobs = kinds.flatMap(kind => Array.from({ length: players }, (_, i) => ({ kind, level, seed: 1009 + i * 7919 }))), done = []; let at = 0;
  await Promise.all(Array.from({ length: Math.min(os.availableParallelism(), jobs.length) }, () => new Promise((resolve, reject) => {
    const worker = new Worker(new URL(import.meta.url), { workerData: { tempo: true } }), next = () => { if (at >= jobs.length) { void worker.terminate(); return resolve(); } worker.postMessage(jobs[at++]); };
    worker.on('message', result => { done.push(result); next(); }); worker.on('error', reject); next();
  })));
  const mean = list => list.reduce((a, b) => a + b, 0) / Math.max(1, list.length), middle = list => [...list].sort((a, b) => a - b)[Math.floor(list.length / 2)] ?? 0;
  for (const kind of kinds) {
    const own = done.filter(r => r.kind === kind);
    console.log(`\n${kind} · ${level} · ${own.length}명: 끝까지 ${own.filter(r => r.left === null).length}명, 전투 시간 가운데값 ${(middle(own.map(r => r.seconds)) / 60).toFixed(1)}분, ${middle(own.map(r => r.flights))}판`);
    for (const id of JOURNEY) {
      const sky = own.flatMap(r => r.skies.filter(s => s.dungeon === id)); if (!sky.length) continue;
      const flights = sky.map(s => s.flights), falls = sky.flatMap(s => s.deaths), where = [0, .5, 1, 1.5, 2, 2.5].map(w => falls.filter(f => f === w).length);
      console.log(`  ${id + 1} ${DUNGEONS[id].name.padEnd(6, '　')} 첫 도전 ${String(Math.round(100 * flights.filter(n => n === 1).length / flights.length)).padStart(3)}%  평균 ${mean(flights).toFixed(1)}판(최대 ${Math.max(...flights)})  ${Math.round(mean(sky.map(s => s.seconds)))}초  진 곳 1:${where[0] + where[1]} 2:${where[2] + where[3]} 3:${where[4]} 보스:${where[5]}`);
    }
  }
}
