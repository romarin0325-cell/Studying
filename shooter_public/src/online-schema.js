// What may leave the player's device, shared by the page and the server so both refuse the same things.
// Play counts hold no identity, no time of day, no address and no free text. The ranking holds a nickname the
// player typed. A note holds the words they typed and how far they had come.
const bool = v => typeof v === 'boolean', oneOf = (...values) => v => values.includes(v);
const integer = (min, max) => v => Number.isInteger(v) && v >= min && v <= max;
export const exactFields = (obj, keys) => !!obj && typeof obj === 'object' && !Array.isArray(obj) && Object.keys(obj).length === keys.length && keys.every(k => Object.hasOwn(obj, k));

const level = oneOf('normal', 'hard'), place = oneOf('0', '1', '2', '3', '4', '5', 'event', 'challenge'), stage = integer(1, 3), hero = integer(0, 8);
export const minutesBand = seconds => seconds < 60 ? 'under_1m' : seconds < 180 ? '1_3m' : seconds < 300 ? '3_5m' : seconds < 600 ? '5_10m' : seconds < 1200 ? '10_20m' : seconds < 1800 ? '20_30m' : 'over_30m';
export const flightsBand = n => n <= 0 ? '0' : n === 1 ? '1' : n === 2 ? '2' : n <= 5 ? '3_5' : n <= 10 ? '6_10' : 'over_10';
export const waitBand = seconds => seconds < 5 ? 'under_5s' : seconds < 15 ? '5_15s' : seconds < 60 ? '15_60s' : 'over_1m';
const minutes = oneOf('under_1m', '1_3m', '3_5m', '5_10m', '10_20m', '20_30m', 'over_30m'), flights = oneOf('0', '1', '2', '3_5', '6_10', 'over_10');
export const STEPS = Object.freeze(['open', 'first_flight', 'first_move', 'first_stage', 'first_boss', 'first_clear', 'second_flight', 'sky_2', 'sky_3', 'sky_4', 'sky_5', 'sky_6', 'event', 'hard', 'challenge', 'challenge_done']);

export const EVENTS = Object.freeze({
  // Once per save: how many of those who opened the page got this far.
  step: { step: oneOf(...STEPS) },
  flight_start: { place, level, hero, entry: oneOf('first', 'next', 'again', 'checkpoint', 'resume', 'home') },
  flight_end: { place, level, result: oneOf('win', 'loss', 'quit'), stage, boss: integer(0, 3), minutes, cheer: integer(0, 5), revived: bool },
  // The moment that decides: what the last flight gave, and what the player did next.
  after_flight: { place, result: oneOf('win', 'loss'), gift: oneOf('none', 'relics', 'guardian', 'record', 'ending'), next: oneOf('next', 'again', 'checkpoint', 'event', 'challenge', 'home'), wait: oneOf('under_5s', '5_15s', '15_60s', 'over_1m') },
  pick: { kind: oneOf('relic', 'recover', 'life', 'bomb') },
  // The page was put away here, at this dungeon and stage (0 outside a flight), and came back, if it did:
  // people who left for good are away minus back.
  away: { where: oneOf('title', 'home', 'flight', 'pick', 'revive', 'result', 'draw', 'menu'), place: v => v === 'none' || place(v), stage: integer(0, 3), boss: bool, minutes, flights },
  back: { where: oneOf('title', 'home', 'flight', 'pick', 'revive', 'result', 'draw', 'menu'), place: v => v === 'none' || place(v), stage: integer(0, 3), boss: bool },
  trouble: { code: oneOf('save_unavailable', 'art_failed', 'draw_failed', 'uncaught') }
});
export function cleanEvent(event) {
  if (!exactFields(event, ['event', 'fields']) || typeof event.event !== 'string' || !Object.hasOwn(EVENTS, event.event)) return null;
  const schema = EVENTS[event.event], keys = Object.keys(schema);
  if (!exactFields(event.fields, keys) || !keys.every(k => schema[k](event.fields[k]))) return null;
  return { event: event.event, fields: Object.fromEntries(keys.sort().map(k => [k, event.fields[k]])) };
}

// ---------- ranking: the challenge's score, one board per difficulty ----------
export const RANK_REV = 1, BOARDS = Object.freeze(['normal', 'hard']), MAX_SCORE = 9999999, LAST_SKY = 21;
export function cleanName(text) {
  if (typeof text !== 'string') return null;
  const name = text.normalize('NFC').trim();
  return /^[가-힣A-Za-z0-9_]{2,12}$/u.test(name) ? name : null;
}
export const nameKey = name => name.toLowerCase();
export const cleanKey = key => typeof key === 'string' && /^[0-9a-f]{32}$/.test(key) ? key : null;
export function cleanRecord(record) {
  if (!exactFields(record, ['score', 'sky', 'hero', 'weapon'])) return null;
  const { score, sky, hero: who, weapon } = record;
  return integer(1, MAX_SCORE)(score) && integer(1, LAST_SKY)(sky) && hero(who) && integer(0, 1)(weapon) ? { score, sky, hero: who, weapon } : null;
}

// ---------- a note from the player ----------
export const STOPS = Object.freeze({ none: '없었어요', start: '시작하자마자', stuck: '같은 곳에서 계속 질 때', same: '비슷한 전투가 이어질 때', easy: '너무 쉬울 때', between: '전투 사이가 길 때', control: '움직이기 불편할 때' });
export const NOTE_LENGTH = 300;
export function cleanNote(note) {
  if (!exactFields(note, ['stop', 'wish', 'skies', 'flights'])) return null;
  const { stop, wish, skies, flights: band } = note;
  if (!Object.hasOwn(STOPS, stop) || typeof wish !== 'string' || !integer(0, 12)(skies) || !flights(band)) return null;
  const text = wish.normalize('NFC').replace(/[\u0000-\u0009\u000b-\u001f\u007f-\u009f\u200b-\u200f\u202a-\u202e\u2066-\u2069]/g, ' ').trim();
  return text.length <= NOTE_LENGTH ? { stop, wish: text, skies, flights: band } : null;
}
