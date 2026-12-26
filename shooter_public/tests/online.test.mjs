import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import worker from '../deploy/cloudflare/worker.mjs';
import { localD1, localEnv } from '../tools/local-d1.mjs';
import { createCounts, createNotes, createRanking, newKey, validBoards } from '../src/online.js';
import { cleanEvent, cleanName, cleanNote, cleanRecord, minutesBand, flightsBand, waitBand, EVENTS } from '../src/online-schema.js';

const ORIGIN = 'https://game.test';
const post = (path, body, { method = 'POST', headers = {} } = {}) => new Request(ORIGIN + path, { method, headers: { origin: ORIGIN, 'content-type': 'application/json', ...headers }, body: typeof body === 'string' ? body : JSON.stringify(body) });
const site = (env, seen) => async (path, options) => { const request = new Request(ORIGIN + path, { method: options.method, body: options.body, headers: { ...options.headers, ...(options.method === 'GET' ? {} : { origin: ORIGIN }) } }); seen?.push({ path, options, body: options.body }); return worker.fetch(request, env); };
const record = (score, sky = 5) => ({ score, sky, hero: 0, weapon: 1 });

test('what leaves the device is a short list of fixed words', () => {
  const good = { event: 'flight_end', fields: { place: '3', level: 'normal', result: 'loss', stage: 3, boss: 2, minutes: '3_5m', cheer: 1, revived: true } };
  assert.deepEqual(cleanEvent(good).event, 'flight_end');
  for (const bad of [{ ...good, id: 'me' }, { ...good, fields: { ...good.fields, name: 'x' } }, { ...good, fields: { ...good.fields, place: '홍길동' } }, { event: 'step', fields: { step: 'anything' } }, { event: 'toString', fields: {} }, null]) assert.equal(cleanEvent(bad), null);
  assert.ok(!/user|device|session|email|name/i.test(Object.values(EVENTS).flatMap(e => Object.keys(e)).join()));
  assert.deepEqual([0, 59, 60, 1799, 1800].map(minutesBand), ['under_1m', 'under_1m', '1_3m', '20_30m', 'over_30m']); assert.deepEqual([0, 1, 5, 11].map(flightsBand), ['0', '1', '3_5', 'over_10']); assert.equal(waitBand(61), 'over_1m');
  assert.equal(cleanName(' 별빛_7 '), '별빛_7'); for (const n of ['a', '열세글자가넘는이름은안돼요정말', '<b>x</b>', 'a b', '']) assert.equal(cleanName(n), null);
  assert.equal(cleanRecord({ ...record(5), name: 'x' }), null); assert.equal(cleanRecord(record(0)), null);
  assert.equal(cleanNote({ stop: 'easy', wish: 'a\u0000b\u202e', skies: 3, flights: '1' }).wish, 'a b'); assert.equal(cleanNote({ stop: 'easy', wish: 'x'.repeat(301), skies: 3, flights: '1' }), null); assert.equal(cleanNote({ stop: 'nope', wish: '', skies: 0, flights: '0' }), null);
});

test('everything is silent until its switch is on', async () => {
  let calls = 0; const send = () => { calls++; throw new Error('no'); };
  const counts = createCounts({ enabled: false, send }), ranking = createRanking({ enabled: false, send }), notes = createNotes({ enabled: false, send });
  assert.equal(counts.count('step', { step: 'open' }), false); await counts.flush(); await ranking.load(); await ranking.join({ name: '별빛', key: newKey(), records: { normal: record(5), hard: null } }); await notes.leave({ stop: 'none', wish: '', skies: 0, flights: '0' }); assert.equal(calls, 0);
  assert.equal(createCounts().enabled, false); assert.equal(createRanking().enabled, false); assert.equal(createNotes().enabled, false);
  const { db, DB } = localD1(), off = localEnv(DB, false);
  assert.equal((await worker.fetch(post('/api/event', { events: [{ event: 'step', fields: { step: 'open' } }] }), off)).status, 204); assert.equal((await worker.fetch(post('/api/note', {}), off)).status, 503); assert.equal((await worker.fetch(new Request(ORIGIN + '/api/rank'), off)).status, 503);
  assert.equal(db.prepare('SELECT count(*) AS n FROM daily_counts').get().n, 0); db.close();
});

test('play counts: grouped by day, no cookie, nothing repeated', async () => {
  const { db, DB } = localD1(), seen = [], counts = createCounts({ enabled: true, send: site(localEnv(DB), seen), every: 0 });
  counts.count('step', { step: 'open' }); counts.count('pick', { kind: 'relic' }); counts.count('pick', { kind: 'relic' }); assert.equal(counts.count('pick', { kind: 'secret' }), false);
  assert.equal(await counts.flush(), true); assert.equal(await counts.flush(), false);
  assert.deepEqual(db.prepare('SELECT event,bucket,hits FROM daily_counts ORDER BY event').all().map(r => ({ ...r })), [{ event: 'pick', bucket: '{"kind":"relic"}', hits: 2 }, { event: 'step', bucket: '{"step":"open"}', hits: 1 }]);
  assert.equal(seen[0].options.credentials, 'omit'); assert.equal(seen[0].options.referrerPolicy, 'no-referrer');
  const env = localEnv(DB); for (const [bad, status] of [[post('/api/event', '{'), 400], [post('/api/event', { events: [] }), 400], [post('/api/event', { events: Array(9).fill({ event: 'step', fields: { step: 'open' } }) }), 400], [post('/api/event', { events: [{ event: 'step', fields: { step: 'open' } }] }, { headers: { origin: 'https://other.test' } }), 403], [post('/api/event', 'x'.repeat(9000)), 400], [new Request(ORIGIN + '/api/event'), 405]]) assert.equal((await worker.fetch(bad, env)).status, status);
  assert.equal((await worker.fetch(post('/api/event', { events: [{ event: 'step', fields: { step: 'open' } }] }), localEnv(DB, true, 0))).status, 429);
  db.exec("UPDATE daily_budget SET used=40000 WHERE kind='events'"); assert.equal((await worker.fetch(post('/api/event', { events: [{ event: 'step', fields: { step: 'open' } }] }), env)).status, 429); assert.equal(db.prepare("SELECT hits FROM daily_counts WHERE event='step'").get().hits, 1, 'a full day takes no more'); db.close();
});

test('the report: where people left, how long they played, how fast they went on', async () => {
  const { db, DB } = localD1(), counts = createCounts({ enabled: true, send: site(localEnv(DB)), every: 0 }), at = { where: 'flight', place: '1', stage: 3, boss: true };
  const many = (n, name, fields) => { for (let i = 0; i < n; i++) assert.ok(counts.count(name, fields)); };
  many(5, 'away', { ...at, minutes: '5_10m', flights: '2' }); many(2, 'back', at); many(2, 'away', { where: 'result', place: 'none', stage: 0, boss: false, minutes: '3_5m', flights: '1' }); many(2, 'back', { where: 'result', place: 'none', stage: 0, boss: false });
  many(3, 'after_flight', { place: '0', result: 'win', gift: 'guardian', next: 'next', wait: '5_15s' }); many(1, 'after_flight', { place: '1', result: 'loss', gift: 'none', next: 'home', wait: 'over_1m' });
  assert.equal(counts.count('back', { where: 'flight' }), false, 'half an answer is no answer'); while (await counts.flush());
  const sql = readFileSync(new URL('../deploy/cloudflare/report.sql', import.meta.url), 'utf8').replace(/^--.*$/gm, '').split(';').map(s => s.trim()).filter(Boolean), rows = sql.map(q => db.prepare(q).all().map(r => ({ ...r }))), by = key => rows.find(r => r[0] && key in r[0]);
  assert.equal(sql.length, 7); assert.deepEqual(by('left_for_good'), [{ screen: 'flight', place: '1', stage: 3, boss: 1, left_for_good: 3 }], 'who came back is not gone');
  assert.deepEqual(by('since_open'), [{ since_open: '5_10m', times: 5 }, { since_open: '3_5m', times: 2 }]); assert.deepEqual(by('wait'), [{ result: 'win', gift: 'guardian', wait: '5_15s', times: 3 }]); db.close();
});

test('notes: the words arrive as written and nothing else does', async () => {
  const { db, DB } = localD1(), notes = createNotes({ enabled: true, send: site(localEnv(DB)) });
  assert.deepEqual(await notes.leave({ stop: 'stuck', wish: "보스가 너무 세요'); DROP TABLE notes;--", skies: 2, flights: '3_5' }), { ok: true }); assert.equal((await notes.leave({ stop: 'x', wish: '', skies: 0, flights: '0' })).error, 'invalid');
  const row = db.prepare('SELECT * FROM notes').get(); assert.equal(row.wish, "보스가 너무 세요'); DROP TABLE notes;--"); assert.deepEqual(Object.keys(row), ['id', 'day', 'stop', 'wish', 'skies', 'flights']); db.close();
});

test('ranking: join, climb, keep the best, refuse a stranger, leave', async () => {
  const { db, DB } = localD1(), ranking = createRanking({ enabled: true, send: site(localEnv(DB)) }), key = newKey(), other = newKey();
  assert.deepEqual((await ranking.load()).data.boards, { normal: [], hard: [] });
  let out = await ranking.join({ name: '별빛', key, records: { normal: record(500), hard: null } }); assert.ok(out.ok); assert.equal(out.data.mine.normal.rank, 1); assert.equal(out.data.mine.hard, null);
  assert.equal((await ranking.join({ name: '별빛', key: other, records: { normal: record(900), hard: null } })).error, 'taken');
  assert.ok((await ranking.join({ name: 'Luna', key: other, records: { normal: record(700), hard: record(10, 21) } })).ok); assert.equal((await ranking.join({ name: 'LUNA', key, records: { normal: null, hard: null } })).error, 'taken');
  out = await ranking.update({ name: '별빛', key, records: { normal: record(300), hard: null } }); assert.equal(out.data.mine.normal.score, 500); assert.equal(out.data.mine.normal.rank, 2);
  out = await ranking.update({ name: '별빛', key, records: { normal: record(800), hard: null } }); assert.equal(out.data.mine.normal.rank, 1); assert.deepEqual(out.data.boards.normal.map(r => r.name), ['별빛', 'Luna']); assert.ok(validBoards(out.data));
  assert.equal((await ranking.leave({ name: 'Luna', key })).error, 'forbidden'); assert.ok((await ranking.leave({ name: 'Luna', key: other })).ok); assert.equal((await ranking.update({ name: 'Luna', key: other, records: { normal: record(5), hard: null } })).error, 'gone');
  assert.equal(db.prepare('SELECT count(*) AS n FROM rank_scores').get().n, 1); assert.ok(!JSON.stringify(db.prepare('SELECT * FROM rank_players').all()).includes(key), 'the key itself is never stored');
  db.exec("UPDATE rank_players SET hidden=1 WHERE name='별빛'"); assert.deepEqual((await ranking.load()).data.boards.normal, []); db.close();
});

test('the page refuses an answer that does not look like a board', async () => {
  for (const data of [{}, { rev: 1, boards: { normal: [] } }, { rev: 1, boards: { normal: [{ rank: 1, name: '<img>', score: 5, sky: 1, hero: 0, weapon: 0 }], hard: [] } }, { rev: 1, boards: { normal: [{ rank: 2, name: '별빛', score: 5, sky: 1, hero: 0, weapon: 0 }], hard: [] } }]) assert.equal((await createRanking({ enabled: true, send: async () => Response.json(data) }).load()).error, 'network');
  assert.equal((await createRanking({ enabled: true, send: async () => { throw new Error('offline'); } }).load()).error, 'network');
});

test('the daily sweep keeps recent days only', async () => {
  const { db, DB } = localD1(); db.exec("INSERT INTO daily_counts VALUES('2020-01-01','step','{}',1),(date('now'),'step','{}',1); INSERT INTO notes(day,stop,wish,skies,flights) VALUES('2020-01-01','easy','',0,'0'),(date('now'),'easy','',0,'0')");
  await worker.scheduled(null, localEnv(DB)); assert.equal(db.prepare('SELECT count(*) AS n FROM daily_counts').get().n, 1); assert.equal(db.prepare('SELECT count(*) AS n FROM notes').get().n, 1); db.close();
});
