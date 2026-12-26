// Same-origin API for the public shooter: play counts, player notes and the challenge ranking.
// Every part is off until its variable says "true" (wrangler.jsonc).
import { cleanEvent, cleanName, cleanKey, cleanRecord, cleanNote, exactFields, BOARDS, RANK_REV } from '../../src/online-schema.js';

const MAX_BYTES = 8192, CAPS = { events: 40000, notes: 500, names: 500 }, NAMES_TOTAL = 20000, NOTE_DAYS = 180;
const headers = { 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', 'Referrer-Policy': 'no-referrer' };
const reply = (status, data) => data ? Response.json(data, { status, headers }) : new Response(null, { status, headers });
const today = () => new Date().toISOString().slice(0, 10);

function refused(request) {
  const url = new URL(request.url), site = request.headers.get('sec-fetch-site');
  if (url.search || request.headers.get('origin') !== url.origin || site && site !== 'same-origin') return 403;
  if (request.headers.get('content-type')?.split(';')[0] !== 'application/json') return 415;
  return 0;
}
async function readJson(request) {
  if (Number(request.headers.get('content-length')) > MAX_BYTES || !request.body) throw new Error('size');
  const reader = request.body.getReader(), decoder = new TextDecoder(); let size = 0, text = '';
  try {
    for (;;) { const { value, done } = await reader.read(); if (done) break; size += value.byteLength; if (size > MAX_BYTES) throw new Error('size'); text += decoder.decode(value, { stream: true }); }
    return JSON.parse(text + decoder.decode());
  } finally { await reader.cancel().catch(() => {}); }
}
// One shared limit per route, never keyed by address, cookie or person.
const calm = async (env, key) => !!env.LIMITER && (await env.LIMITER.limit({ key })).success;
// The first statement of a batch decides whether today still has room; the rest ask it.
const admit = (db, kind, n) => db.prepare(`INSERT INTO daily_budget(day,kind,used,admitted) VALUES(?,?,?,1)
  ON CONFLICT(day,kind) DO UPDATE SET admitted=CASE WHEN used+excluded.used<=? THEN 1 ELSE 0 END,
  used=CASE WHEN used+excluded.used<=? THEN used+excluded.used ELSE used END RETURNING admitted`).bind(today(), kind, n, CAPS[kind], CAPS[kind]);
const ADMITTED = 'EXISTS(SELECT 1 FROM daily_budget WHERE day=? AND kind=? AND admitted=1)';

export async function countEvents(request, env) {
  if (request.method !== 'POST') return reply(405);
  if (env.ANALYTICS_ENABLED !== 'true') return reply(204);
  const no = refused(request); if (no) return reply(no);
  try {
    if (!await calm(env, 'events')) return reply(429);
    let body; try { body = await readJson(request); } catch { return reply(400); }
    if (!exactFields(body, ['events']) || !Array.isArray(body.events) || !body.events.length || body.events.length > 8) return reply(400);
    const events = body.events.map(cleanEvent); if (events.some(e => !e)) return reply(400);
    const grouped = new Map();
    for (const e of events) { const bucket = JSON.stringify(e.fields), key = e.event + '|' + bucket, item = grouped.get(key) || { event: e.event, bucket, hits: 0 }; item.hits++; grouped.set(key, item); }
    const day = today(), batch = [admit(env.DB, 'events', events.length)];
    for (const item of grouped.values()) batch.push(env.DB.prepare(`INSERT INTO daily_counts(day,event,bucket,hits) SELECT ?,?,?,? WHERE ${ADMITTED}
      ON CONFLICT(day,event,bucket) DO UPDATE SET hits=hits+excluded.hits`).bind(day, item.event, item.bucket, item.hits, day, 'events'));
    const results = await env.DB.batch(batch);
    return reply(results[0].results[0]?.admitted === 1 ? 204 : 429);
  } catch { return reply(503); }
}

export async function takeNote(request, env) {
  if (request.method !== 'POST') return reply(405);
  if (env.FEEDBACK_ENABLED !== 'true') return reply(503);
  const no = refused(request); if (no) return reply(no);
  try {
    if (!await calm(env, 'notes')) return reply(429);
    let note; try { note = cleanNote(await readJson(request)); } catch { return reply(400); }
    if (!note) return reply(400);
    const day = today(), results = await env.DB.batch([admit(env.DB, 'notes', 1),
      env.DB.prepare(`INSERT INTO notes(day,stop,wish,skies,flights) SELECT ?,?,?,?,? WHERE ${ADMITTED}`).bind(day, note.stop, note.wish, note.skies, note.flights, day, 'notes')]);
    return reply(results[0].results[0]?.admitted === 1 ? 204 : 429);
  } catch { return reply(503); }
}

const FIELDS = 'score,sky,hero,weapon';
const TOP = `SELECT name,${FIELDS} FROM rank_scores WHERE rev=? AND board=? AND hidden=0 ORDER BY score DESC,reached_at,name LIMIT 50`;
const MINE = `SELECT board,${FIELDS},1+(SELECT count(*) FROM rank_scores s WHERE s.rev=me.rev AND s.board=me.board AND s.hidden=0
  AND (s.score>me.score OR s.score=me.score AND (s.reached_at<me.reached_at OR s.reached_at=me.reached_at AND s.name<me.name))) AS rank
  FROM rank_scores me WHERE me.name=? AND me.rev=? AND EXISTS(SELECT 1 FROM rank_players WHERE name=me.name AND key_hash=?)`;
const BEST = `INSERT INTO rank_scores(name,hidden,rev,board,${FIELDS},reached_at)
  SELECT name,hidden,?,?,?,?,?,?,? FROM rank_players WHERE name=? AND key_hash=?
  ON CONFLICT(name,rev,board) DO UPDATE SET score=excluded.score,sky=excluded.sky,hero=excluded.hero,weapon=excluded.weapon,reached_at=excluded.reached_at
  WHERE excluded.score>score`;
async function digest(key) {
  return Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(key))), b => b.toString(16).padStart(2, '0')).join('');
}
export async function rank(request, env) {
  const invalid = () => reply(400, { error: 'invalid' }), method = request.method;
  if (env.RANKING_ENABLED !== 'true') return reply(503, { error: 'unavailable' });
  if (!['GET', 'POST', 'PUT', 'DELETE'].includes(method) || (method === 'GET' ? new URL(request.url).search : refused(request))) return invalid();
  try {
    if (!await calm(env, 'rank')) return reply(429, { error: 'busy' });
    const db = env.DB, batch = [], add = (sql, ...args) => batch.push(db.prepare(sql).bind(...args)) - 1;
    let name, owner, personal;
    if (method !== 'GET') {
      let body; try { body = await readJson(request); } catch { return invalid(); }
      if (!exactFields(body, method === 'DELETE' ? ['name', 'key'] : ['rev', 'name', 'key', 'records'])) return invalid();
      name = cleanName(body.name); const key = cleanKey(body.key); if (!name || !key) return invalid();
      const hash = await digest(key);
      if (method === 'DELETE') {
        const [found] = await db.batch([db.prepare('SELECT key_hash=? AS owns FROM rank_players WHERE name=?').bind(hash, name), db.prepare('DELETE FROM rank_players WHERE name=? AND key_hash=?').bind(name, hash)]);
        return !found.results[0] ? reply(404, { error: 'gone' }) : found.results[0].owns ? reply(204) : reply(403, { error: 'forbidden' });
      }
      if (body.rev !== RANK_REV) return reply(409, { error: 'version' });
      if (!exactFields(body.records, BOARDS)) return invalid();
      const records = {}; for (const board of BOARDS) { records[board] = body.records[board] === null ? null : cleanRecord(body.records[board]); if (body.records[board] !== null && !records[board]) return invalid(); }
      // Only POST makes a name, so one that was given up does not come back from another window.
      if (method === 'POST') {
        batch.push(admit(db, 'names', 1));
        add(`INSERT INTO rank_players(name,key_hash) SELECT ?,? WHERE ${ADMITTED} AND (SELECT count(*) FROM rank_players)<? ON CONFLICT(name) DO NOTHING`, name, hash, today(), 'names', NAMES_TOTAL);
      }
      owner = add('SELECT name,key_hash=? AS owns FROM rank_players WHERE name=?', hash, name);
      for (const board of BOARDS) { const r = records[board]; if (r) add(BEST, RANK_REV, board, r.score, r.sky, r.hero, r.weapon, Date.now(), name, hash); }
      personal = add(MINE, name, RANK_REV, hash);
    }
    const tops = BOARDS.map(board => add(TOP, RANK_REV, board)), results = await db.batch(batch);
    const pick = r => ({ score: r.score, sky: r.sky, hero: r.hero, weapon: r.weapon }), data = { rev: RANK_REV, boards: {} };
    if (name) {
      const player = results[owner].results[0];
      if (!player) return method === 'POST' ? reply(429, { error: 'busy' }) : reply(404, { error: 'gone' });
      if (!player.owns) return reply(409, { error: 'taken' });
      data.mine = { name: player.name, normal: null, hard: null };
      for (const r of results[personal].results) data.mine[r.board] = { rank: r.rank, ...pick(r) };
    }
    BOARDS.forEach((board, i) => { data.boards[board] = results[tops[i]].results.map((r, n) => ({ rank: n + 1, name: r.name, ...pick(r) })); });
    return reply(200, data);
  } catch { return reply(503, { error: 'unavailable' }); }
}

export default {
  fetch(request, env) {
    const { pathname } = new URL(request.url);
    if (pathname === '/api/event') return countEvents(request, env);
    if (pathname === '/api/note') return takeNote(request, env);
    if (pathname === '/api/rank') return rank(request, env);
    return pathname.startsWith('/api/') ? reply(404) : env.ASSETS.fetch(request);
  },
  async scheduled(_event, env) {
    await env.DB.batch([
      env.DB.prepare("DELETE FROM daily_counts WHERE day<date('now','-89 days')"),
      env.DB.prepare("DELETE FROM daily_budget WHERE day<date('now','-2 days')"),
      env.DB.prepare(`DELETE FROM notes WHERE day<date('now','-${NOTE_DAYS} days')`)
    ]);
  }
};
