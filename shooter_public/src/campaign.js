// What the player owns and what comes next. No days and no weeks: everything here is earned once,
// except the event dungeon, which turns over every hour.
import { HEROES, DUNGEONS, EVENT_DUNGEONS } from '../base/content.js';
import { COLLECTIBLE_ARTIFACTS, COSTUMES } from '../base/meta.js';
import { RELEASE } from './release.js';
import { validCheckpoint } from './game.js';

export const SAVE_KEY = 'astral-bloom-public-v1', SAVE_VERSION = 1;
export const LEVELS = ['normal', 'hard'];
export const JOURNEY = DUNGEONS.filter(d => !d.event && !d.challengeOnly).map(d => d.id);
export const CHALLENGE = 6;
const STARTERS = ['spellbook', 'frozen', 'crystal'];
const relicIds = new Set(COLLECTIBLE_ARTIFACTS.map(a => a.id)), costumeIds = new Set(COSTUMES.map(c => c.id));
const record = v => v !== null && typeof v === 'object' && !Array.isArray(v);
const count = (v, max = 999999) => { const n = Math.floor(Number(v)); return Number.isFinite(n) && n > 0 ? Math.min(n, max) : 0; };
const known = (list, set) => [...new Set((Array.isArray(list) ? list : []).filter(id => set.has(id)))];

export function createProfile(raw = {}) {
  if (!record(raw)) raw = {};
  const clears = { normal: {}, hard: {} };
  for (const level of LEVELS) for (const [id, best] of Object.entries(record(raw.clears?.[level]) ? raw.clears[level] : {})) {
    if (DUNGEONS[id] && record(best)) clears[level][id] = { rank: ['S', 'A', 'B'].includes(best.rank) ? best.rank : 'B', score: count(best.score) };
  }
  const owned = [...new Set([...STARTERS, ...known(raw.owned, relicIds)])], costumesOwned = known(raw.costumesOwned, costumeIds), costumesEquipped = {};
  for (const [hero, id] of Object.entries(record(raw.costumesEquipped) ? raw.costumesEquipped : {})) if (costumesOwned.includes(id) && COSTUMES.some(c => c.id === id && String(c.hero) === hero)) costumesEquipped[hero] = id;
  const losses = {}; for (const [key, n] of Object.entries(record(raw.losses) ? raw.losses : {})) if (/^(normal|hard):\d+$/.test(key) && count(n)) losses[key] = count(n, 99);
  const falls = {}; for (const [key, n] of Object.entries(record(raw.falls) ? raw.falls : {})) if (/^(normal|hard):\d+:[123b]$/.test(key) && DUNGEONS[key.split(':')[1]] && count(n)) falls[key] = count(n, 999);
  const challenge = {}; for (const level of LEVELS) if (record(raw.challenge?.[level])) challenge[level] = { score: count(raw.challenge[level].score, 99999999), sky: Math.min(21, count(raw.challenge[level].sky)), hero: count(raw.challenge[level].hero, 8), weapon: count(raw.challenge[level].weapon, 1), done: raw.challenge[level].done === true };
  return {
    version: SAVE_VERSION, owned,
    equipped: known(raw.equipped ?? STARTERS, new Set(owned)).slice(0, slotsOf({ clears })), autoEquip: raw.autoEquip !== false,
    tickets: count(raw.tickets), drawn: count(raw.drawn), sinceEpic: count(raw.sinceEpic), shards: count(raw.shards),
    clears, losses, falls, challenge,
    event: { hour: typeof raw.event?.hour === 'string' ? raw.event.hour : '', won: known(raw.event?.won, new Set(LEVELS)) },
    costumesOwned, costumesEquipped, met: known(raw.met, new Set(HEROES.map(h => h.id))),
    flights: count(raw.flights), seconds: count(raw.seconds), ended: raw.ended === true, asked: raw.asked === true,
    rankName: typeof raw.rankName === 'string' ? raw.rankName.slice(0, 12) : '', rankKey: /^[0-9a-f]{32}$/.test(raw.rankKey) ? raw.rankKey : ''
  };
}
const validFlight = f => record(f) && validCheckpoint(f.entry) && !!HEROES[f.hero] && [0, 1].includes(f.weapon) && LEVELS.includes(f.level) && Array.isArray(f.artifacts) && !Number.isNaN(Date.parse(f.started))
  && (f.challenge === true ? f.dungeon === 0 && f.entry.stage <= CHALLENGE : f.challenge === false && !!DUNGEONS[f.dungeon] && !DUNGEONS[f.dungeon].challengeOnly && f.entry.stage === f.dungeon);
export function readSave(raw) {
  if (!record(raw)) throw new TypeError('Expected a save object');
  if (Number(raw.profile?.version ?? 0) > SAVE_VERSION) throw new RangeError('Unsupported save version');
  const settings = record(raw.settings) ? raw.settings : {}, flight = validFlight(raw.flight) ? raw.flight : null;
  return { settings, flight, profile: createProfile(raw.profile) };
}

// ---------- the road ----------
export const cleared = (profile, level, dungeon) => !!profile.clears[level][dungeon];
export const journeyCount = (profile, level = 'normal') => JOURNEY.filter(id => cleared(profile, level, id)).length;
export const slotsOf = profile => RELEASE.slots.start + RELEASE.slots.more.filter(n => journeyCount(profile) >= n).length;
export function dungeonOpen(profile, dungeon, level = 'normal') {
  const d = DUNGEONS[dungeon];
  if (!d) return false;
  if (d.event) return eventOpen(profile);
  if (d.challengeOnly) return challengeOpen(profile);
  if (level === 'hard') return !RELEASE.hardAfterNormal || cleared(profile, 'normal', dungeon);
  return dungeon === 0 || cleared(profile, 'normal', dungeon - 1) || cleared(profile, 'normal', dungeon);
}
export const challengeOpen = profile => RELEASE.challenge.enabled && journeyCount(profile) >= RELEASE.challenge.unlockAfter;

// ---------- guardians: each first clear brings one ----------
export function guardianReward(dungeon, level) { return DUNGEONS[dungeon]?.event ? null : RELEASE.guardians[level]?.[dungeon] ?? null; }
export function guardians(profile) {
  const list = [...RELEASE.guardians.start];
  for (const level of LEVELS) for (const id of JOURNEY) { const hero = guardianReward(id, level); if (hero !== null && cleared(profile, level, id) && !list.includes(hero)) list.push(hero); }
  return list.sort((a, b) => a - b);
}
// Where a guardian who has not joined yet can be met.
export function guardianSource(hero) {
  for (const level of LEVELS) for (const id of JOURNEY) if (guardianReward(id, level) === hero) return { dungeon: id, level };
  return null;
}

// ---------- the hourly event ----------
const slot = date => Math.floor(date.getTime() / (RELEASE.event.minutes * 60000));
export const eventHour = (date = new Date()) => String(slot(date));
export const currentEvent = (date = new Date()) => EVENT_DUNGEONS[slot(date) % EVENT_DUNGEONS.length];
export const eventLeft = (date = new Date()) => Math.ceil(((slot(date) + 1) * RELEASE.event.minutes * 60000 - date.getTime()) / 60000);
export const eventOpen = profile => RELEASE.event.enabled && journeyCount(profile) >= RELEASE.event.unlockAfter;
export const eventWon = (profile, level, date = new Date()) => profile.event.hour === eventHour(date) && profile.event.won.includes(level);

// ---------- cheer ----------
const lossKey = (level, dungeon) => `${level}:${dungeon}`;
export const lossesAt = (profile, level, dungeon) => profile.losses[lossKey(level, dungeon)] || 0;

// ---------- what a finished flight leaves behind ----------
// `started` is when the flight left, so an event cleared a minute after the hour still counts.
export function settle(profile, { won, level, dungeon, challenge = false, rooms = 0, rank = 'B', score = 0, sky = 1, hero = 0, weapon = 0, seconds = 0, fell = '1', started = new Date() }) {
  const before = guardians(profile), slots = slotsOf(profile), event = eventOpen(profile), s = RELEASE.shards;
  const result = { tickets: 0, shards: rooms * s.perRoom, guardian: null, firstClear: false, record: false, ended: false, cheer: 0, slot: false, event: false };
  if (!won) { const key = `${level}:${dungeon}:${fell}`; profile.falls[key] = (profile.falls[key] || 0) + 1; }
  profile.flights++; profile.seconds += Math.round(seconds);
  if (won) result.shards += s.clear + (level === 'hard' ? s.hardClear : 0) + (rank === 'S' ? s.rankS : 0);
  const tickets = RELEASE.difficulties[level].tickets;
  if (challenge) {
    const old = profile.challenge[level];
    result.record = score > (old?.score || 0);
    if (won && !old?.done) { result.tickets = tickets; result.firstClear = true; }
    profile.challenge[level] = { ...(result.record ? { score: Math.round(score), sky, hero, weapon } : old), done: !!old?.done || won };
  } else if (DUNGEONS[dungeon].event) {
    if (won) {
      const hour = eventHour(started);
      if (profile.event.hour !== hour) profile.event = { hour, won: [] };
      if (!profile.event.won.includes(level)) { profile.event.won.push(level); result.tickets = tickets; result.firstClear = true; }
    }
  } else if (won) {
    result.firstClear = !cleared(profile, level, dungeon);
    if (result.firstClear) result.tickets = tickets;
  }
  if (!challenge) {
    if (won) {
      const old = profile.clears[level][dungeon], order = 'BAS';
      result.record = Math.round(score) > (old?.score || 0);
      profile.clears[level][dungeon] = { score: Math.max(old?.score || 0, Math.round(score)), rank: order.indexOf(rank) > order.indexOf(old?.rank ?? 'B') ? rank : old?.rank ?? rank };
      delete profile.losses[lossKey(level, dungeon)];
    } else { profile.losses[lossKey(level, dungeon)] = Math.min(99, lossesAt(profile, level, dungeon) + 1); result.cheer = Math.min(RELEASE.cheer.max, lossesAt(profile, level, dungeon)); }
  }
  result.slot = slotsOf(profile) > slots; result.event = !event && eventOpen(profile);
  result.guardian = guardians(profile).find(h => !before.includes(h)) ?? null;
  if (!profile.ended && journeyCount(profile) === JOURNEY.length) { profile.ended = true; result.ended = true; }
  profile.tickets += result.tickets; profile.shards += result.shards;
  return result;
}

// Where this player fell most often: '1', '2', '3' for a stage, 'b' for the boss.
export function hardestPlace(profile) {
  const [key, times] = Object.entries(profile.falls).sort((a, b) => b[1] - a[1])[0] ?? [];
  if (!key) return null;
  const [level, dungeon, where] = key.split(':'); return { level, dungeon: Number(dungeon), where, times };
}

// ---------- drawing everything at once ----------
const ORDER = { normal: 0, rare: 1, epic: 2 };
const at = (list, random) => list[Math.min(list.length - 1, Math.floor(Math.max(0, random()) * list.length))];
export function drawAll(profile, random = Math.random) {
  const rule = RELEASE.draw, batch = profile.tickets, results = [], fresh = [];
  if (!batch) return null;
  for (let i = 0; i < batch; i++) {
    const pool = rule.noDuplicates ? COLLECTIBLE_ARTIFACTS.filter(a => !profile.owned.includes(a.id)) : COLLECTIBLE_ARTIFACTS;
    if (!pool.length) break;
    const last = i === batch - 1, needRare = rule.rarePerBatch && last && batch >= 3 && !results.some(r => r.rarity !== 'normal');
    const first = profile.drawn === 0, needEpic = (first && rule.firstEpic.length && i === batch - 1 && !results.some(r => r.rarity === 'epic')) || profile.sinceEpic + 1 >= rule.epicEvery;
    let roll = random(), rarity = roll < rule.rates.epic ? 'epic' : roll < rule.rates.epic + rule.rates.rare ? 'rare' : 'normal';
    if (needEpic) rarity = 'epic'; else if (needRare && rarity === 'normal') rarity = 'rare';
    // A grade that is complete hands over to the nearest one that is not.
    const has = r => pool.some(a => a.rarity === r);
    if (!has(rarity)) rarity = (rarity === 'epic' ? ['rare', 'normal'] : rarity === 'rare' ? ['epic', 'normal'] : ['rare', 'epic']).find(has);
    let from = pool.filter(a => a.rarity === rarity);
    if (first && rarity === 'epic') { const gentle = from.filter(a => rule.firstEpic.includes(a.id)); if (gentle.length) from = gentle; }
    const artifact = at(from, random), duplicate = profile.owned.includes(artifact.id);
    if (!duplicate) { profile.owned.push(artifact.id); fresh.push(artifact.id); }
    profile.sinceEpic = rarity === 'epic' ? 0 : profile.sinceEpic + 1;
    results.push({ id: artifact.id, rarity, duplicate });
  }
  profile.drawn += results.length;
  const left = batch - results.length, shards = left * rule.leftoverShards;
  profile.tickets = 0; profile.shards += shards;
  results.sort((a, b) => ORDER[a.rarity] - ORDER[b.rarity]);
  return { results, shards, left, fresh };
}

// ---------- equipment ----------
// How often a clumsy bot cleared a dungeon wearing only this relic, in percent (60 flights each, 7 with none:
// docs/TEMPO.md). The best ones are worn by themselves until the player chooses their own.
export const RELIC_WORTH = {
  holysword: 47, leaf: 45, chocolate: 43, blessing: 37, slipper: 35, kaleidoscope: 35, mirror: 33, dew: 32,
  moonlight: 28, fairycloak: 28, steelshield: 28, startboost: 23, pendant: 22, crystal: 20, origin: 20, rainbowring: 20,
  dream: 18, witch: 18, silver: 18, eye: 18, holy: 17, magnet: 17, boots: 17, clover: 17,
  burningcore: 15, dragon: 13, core: 13, nail: 12, cloak: 12, frozen: 10, shield: 10, will: 10,
  sun: 10, bigbang: 8, chaoscarnival: 8, mask: 7, hourglass: 7, resurgence: 7, miracle: 7, starpowder: 7,
  goldcoin: 7, forgetmenot: 7, holyflame: 7, crown: 3, cursedsword: 3, spellbook: 2, supernova: 2, phoenixfeather: 0
};
export function recommended(owned, slots = RELEASE.slots.start) { return [...owned].filter(id => relicIds.has(id)).sort((a, b) => (RELIC_WORTH[b] ?? 0) - (RELIC_WORTH[a] ?? 0)).slice(0, slots); }
export function wearBest(profile) {
  const before = profile.equipped;
  profile.equipped = recommended(profile.owned, slotsOf(profile));
  return profile.equipped.filter(id => !before.includes(id));
}

// ---------- costumes ----------
export const canDress = profile => profile.costumesOwned.length < COSTUMES.length && profile.shards >= RELEASE.costumeCost;
export function buyCostume(profile, random = Math.random, first = null) {
  const left = COSTUMES.filter(c => !profile.costumesOwned.includes(c.id));
  if (!left.length || profile.shards < RELEASE.costumeCost) return null;
  // Someone who already flies comes first, so the new clothes can be worn right away.
  const here = guardians(profile), own = left.filter(c => c.hero === first), near = left.filter(c => here.includes(c.hero)), costume = at(own.length ? own : near.length ? near : left, random);
  profile.shards -= RELEASE.costumeCost; profile.costumesOwned.push(costume.id); profile.costumesEquipped[costume.hero] = costume.id;
  return costume;
}

// ---------- the next reason ----------
// One place to go, always. The first sky not yet won back; then the seventh sky; then the harder road.
export function nextFlight(profile) {
  const road = JOURNEY.find(id => !cleared(profile, 'normal', id));
  if (road !== undefined) return { dungeon: road, level: 'normal', challenge: false };
  if (challengeOpen(profile) && !profile.challenge.normal) return { dungeon: 0, level: 'normal', challenge: true };
  const hard = JOURNEY.find(id => !cleared(profile, 'hard', id));
  if (hard !== undefined) return { dungeon: hard, level: 'hard', challenge: false };
  return { dungeon: 0, level: profile.challenge.normal?.done ? 'hard' : 'normal', challenge: true };
}
export function rewardsOf(profile, { dungeon, level, challenge }, date = new Date()) {
  const event = !challenge && !!DUNGEONS[dungeon].event, taken = challenge ? !!profile.challenge[level]?.done : event ? eventWon(profile, level, date) : cleared(profile, level, dungeon);
  const guardian = challenge || event ? null : guardianReward(dungeon, level);
  return { taken, tickets: taken ? 0 : RELEASE.difficulties[level].tickets, guardian: guardian !== null && !guardians(profile).includes(guardian) ? guardian : null };
}
