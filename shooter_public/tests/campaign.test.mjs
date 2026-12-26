import test from 'node:test';
import assert from 'node:assert/strict';
import { HEROES, DUNGEONS } from '../base/content.js';
import { COLLECTIBLE_ARTIFACTS, COSTUMES } from '../base/meta.js';
import { RELEASE } from '../src/release.js';
import * as c from '../src/campaign.js';
import { PublicGame } from '../src/game.js';

const seeded = seed => () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const win = (p, dungeon, level = 'normal', extra = {}) => c.settle(p, { won: true, level, dungeon, rooms: 3, rank: 'A', score: 100000, ...extra });

test('every first clear gives relics, and the easier road brings a new guardian almost every time', () => {
  const p = c.createProfile(), met = [];
  for (const id of c.JOURNEY) {
    assert.deepEqual(c.nextFlight(p), { dungeon: id, level: 'normal', challenge: false });
    const promised = c.rewardsOf(p, { dungeon: id, level: 'normal', challenge: false }), got = win(p, id);
    assert.equal(got.tickets, 3); assert.equal(promised.tickets, got.tickets); assert.equal(promised.guardian, got.guardian); assert.ok(got.firstClear);
    if (got.guardian !== null) met.push(got.guardian);
  }
  assert.deepEqual(met, RELEASE.guardians.normal.filter(h => h !== null)); assert.equal(p.tickets, 18); assert.ok(p.ended);
  assert.deepEqual(c.nextFlight(p), { dungeon: 0, level: 'normal', challenge: true });
  assert.equal(win(p, 0).tickets, 0, 'the reward is once, not weekly'); assert.equal(win(p, 0).firstClear, false);
  const all = new Set([...RELEASE.guardians.start, ...RELEASE.guardians.normal, ...RELEASE.guardians.hard].filter(h => h !== null)); assert.equal(all.size, HEROES.length, 'every guardian can be met');
});

test('the harder road: five relics, opened by the same dungeon, and it holds the hidden three', () => {
  const p = c.createProfile(); assert.equal(c.dungeonOpen(p, 0, 'hard'), false); win(p, 0); assert.ok(c.dungeonOpen(p, 0, 'hard')); assert.equal(c.dungeonOpen(p, 1, 'hard'), false);
  assert.equal(win(p, 0, 'hard').tickets, 5);
  for (const h of RELEASE.guardians.hard.filter(h => h !== null)) { assert.ok(HEROES[h].hidden); assert.equal(c.guardianSource(h).level, 'hard'); }
});

test('the whole campaign holds enough draws for every relic, and none comes twice', () => {
  const p = c.createProfile();
  for (const level of c.LEVELS) for (const id of c.JOURNEY) win(p, id, level);
  for (const level of c.LEVELS) c.settle(p, { won: true, level, challenge: true, dungeon: 0, rooms: 21, score: 5, sky: 21 });
  const missing = COLLECTIBLE_ARTIFACTS.length - p.owned.length; assert.ok(p.tickets >= missing, `${p.tickets} draws for ${missing} relics`);
  const before = p.tickets, shards = p.shards, out = c.drawAll(p, seeded(9));
  assert.equal(out.results.length, missing); assert.equal(new Set(out.results.map(r => r.id)).size, missing); assert.equal(p.owned.length, COLLECTIBLE_ARTIFACTS.length); assert.equal(p.tickets, 0);
  assert.equal(p.shards - shards, (before - missing) * RELEASE.draw.leftoverShards);
});

test('all at once: the first draw holds a good epic, a handful always a rare or better, the best comes last', () => {
  const order = { normal: 0, rare: 1, epic: 2 };
  for (let seed = 1; seed < 200; seed++) {
    const p = c.createProfile(); p.tickets = 3; const random = seeded(seed * 131), first = c.drawAll(p, random).results;
    assert.equal(first.length, 3); assert.ok(RELEASE.draw.firstEpic.includes(first.at(-1).id) || first.at(-1).rarity === 'epic', first.at(-1).id);
    p.tickets = 3; const second = c.drawAll(p, random).results; assert.ok(second.some(r => r.rarity !== 'normal'));
    for (const list of [first, second]) for (let i = 1; i < list.length; i++) assert.ok(order[list[i].rarity] >= order[list[i - 1].rarity]);
    let dry = 0; for (let i = 0; i < 6; i++) { p.tickets = 3; c.drawAll(p, random); dry = Math.max(dry, p.sinceEpic); } assert.ok(dry < RELEASE.draw.epicEvery);
  }
  assert.equal(c.drawAll(c.createProfile()), null);
});

test('the event turns over every hour and pays again', () => {
  const p = c.createProfile(), at = new Date('2026-12-25T01:59:30Z'), later = new Date('2026-12-25T02:00:10Z');
  assert.equal(c.eventOpen(p), false); win(p, 0); win(p, 1); assert.ok(c.eventOpen(p));
  const id = c.currentEvent(at).id; assert.ok(DUNGEONS[id].event); assert.notEqual(c.currentEvent(later).id, id); assert.equal(c.eventLeft(at), 1); assert.equal(c.eventLeft(later), 60);
  assert.equal(c.settle(p, { won: true, level: 'normal', dungeon: id, started: at }).tickets, 3); assert.equal(c.settle(p, { won: true, level: 'normal', dungeon: id, started: at }).tickets, 0);
  assert.equal(c.settle(p, { won: true, level: 'hard', dungeon: id, started: at }).tickets, 5); assert.ok(c.eventWon(p, 'normal', at)); assert.equal(c.eventWon(p, 'normal', later), false);
  assert.equal(c.settle(p, { won: true, level: 'normal', dungeon: c.currentEvent(later).id, started: later }).tickets, 3);
  assert.equal(new Set(Array.from({ length: 5 }, (_, i) => c.currentEvent(new Date(at.getTime() + i * 3600000)).id)).size, 5, 'five different ones in five hours');
});

test('a defeat leaves something: the stages cleared and a stronger next try', () => {
  const p = c.createProfile(), lose = () => c.settle(p, { won: false, level: 'normal', dungeon: 1, rooms: 2, score: 10 });
  assert.equal(lose().shards, 2); assert.equal(lose().cheer, 2); assert.equal(c.lossesAt(p, 'normal', 1), 2); assert.equal(p.flights, 2);
  c.settle(p, { won: false, level: 'normal', dungeon: 1, fell: 'b' }); c.settle(p, { won: false, level: 'normal', dungeon: 1, fell: 'b' }); c.settle(p, { won: false, level: 'normal', dungeon: 1, fell: 'b' });
  assert.deepEqual(c.hardestPlace(p), { level: 'normal', dungeon: 1, where: 'b', times: 3 }); assert.equal(c.hardestPlace(c.createProfile()), null);
  for (let i = 0; i < 9; i++) lose(); assert.equal(lose().cheer, RELEASE.cheer.max); win(p, 1); assert.equal(c.lossesAt(p, 'normal', 1), 0);
});

test('the challenge keeps the best score and pays once', () => {
  const p = c.createProfile(), fly = (score, won = false) => c.settle(p, { won, level: 'normal', dungeon: 0, challenge: true, rooms: 4, score, sky: won ? 21 : 5, hero: 2, weapon: 1 });
  assert.ok(fly(500).record); assert.equal(fly(300).record, false); assert.equal(p.challenge.normal.score, 500); assert.equal(fly(200, true).tickets, 3); assert.equal(p.challenge.normal.score, 500); assert.ok(p.challenge.normal.done); assert.equal(fly(900, true).tickets, 0); assert.equal(p.challenge.normal.score, 900);
});

test('costumes: someone who already flies is dressed first', () => {
  const p = c.createProfile(); p.shards = RELEASE.costumeCost - 1; assert.equal(c.buyCostume(p), null);
  p.shards = RELEASE.costumeCost * 99; const own = COSTUMES.filter(x => x.hero === 0).length;
  for (let i = 0; i < own; i++) assert.equal(c.buyCostume(p, seeded(i + 3)).hero, 0);
  while (c.buyCostume(p, seeded(5))) { /* all of them */ } assert.equal(p.costumesOwned.length, COSTUMES.length);
});

test('saves: round trip, damage and strangers', () => {
  const p = c.createProfile(); win(p, 0); c.drawAll(p, seeded(3)); c.wearBest(p); p.shards = 20; c.buyCostume(p, seeded(2)); c.settle(p, { won: false, level: 'normal', dungeon: 1 });
  assert.deepEqual(c.createProfile(JSON.parse(JSON.stringify(p))), p);
  for (const raw of [null, [], 'x', 5, { owned: 'x' }, { clears: { normal: { 0: null, 77: {} } } }, { equipped: ['nothing'], tickets: -4, losses: { 'x:1': 3 } }]) { const q = c.createProfile(raw); assert.ok(q.owned.length >= 3); assert.equal(q.tickets, 0); assert.deepEqual(q.losses, {}); }
  assert.throws(() => c.readSave({ profile: { version: 9 } }), RangeError); assert.throws(() => c.readSave([]), TypeError);
  const game = new PublicGame({ stage: 1, artifacts: p.equipped }), flight = { dungeon: 1, level: 'normal', challenge: false, hero: 0, weapon: 0, artifacts: p.equipped, started: new Date().toISOString(), entry: game.entry };
  assert.ok(c.readSave(JSON.parse(JSON.stringify({ profile: p, flight }))).flight); assert.equal(c.readSave({ flight: { ...flight, hero: 40 } }).flight, null); assert.equal(c.readSave({ flight: { ...flight, entry: { room: 1 } } }).flight, null);
  assert.equal(c.readSave({ flight: { ...flight, dungeon: 5 } }).flight, null, 'a flight whose stage does not fit is dropped'); assert.equal(c.readSave({ flight: { ...flight, artifacts: 'x' } }).flight, null);
});

test('the slots grow on the way, and the save keeps what is worn in them', () => {
  const p = c.createProfile(); assert.equal(c.slotsOf(p), 3); const grown = c.JOURNEY.map(id => win(p, id).slot); assert.deepEqual(grown, [false, false, true, false, true, false]); assert.equal(c.slotsOf(p), 5);
  c.drawAll(p, seeded(4)); c.wearBest(p); assert.equal(p.equipped.length, 5); assert.equal(c.createProfile(JSON.parse(JSON.stringify(p))).equipped.length, 5);
  assert.equal(c.createProfile({ owned: p.owned, equipped: p.owned }).equipped.length, 3, 'a new save holds three');
  const g = new PublicGame({ stage: 5, artifacts: p.equipped }); assert.equal(g.artifacts.size, 5);
});

test('the event says when it opens, a costume is ready when ten crystals are', () => {
  const p = c.createProfile(); assert.equal(win(p, 0).event, false); assert.equal(win(p, 1).event, true); assert.equal(win(p, 2).event, false); assert.ok(c.canDress(p)); assert.equal(c.buyCostume(p, seeded(3), 2).hero, 2, 'the one who is flying is dressed first');
});

test('the best are worn by themselves until the player chooses', () => {
  const p = c.createProfile(); p.owned.push('holysword', 'leaf', 'crown'); assert.deepEqual(c.wearBest(p), ['holysword', 'leaf']); assert.equal(p.equipped.length, 3); for (const a of COLLECTIBLE_ARTIFACTS) assert.ok(a.id in c.RELIC_WORTH, a.id);
});
