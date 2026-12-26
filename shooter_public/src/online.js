// The page's side of the three things that need a server. Each stays silent until its switch is on
// (src/release.js), sends no cookies, follows no redirect and never delays the game.
import { online } from './release.js';
import { cleanEvent, cleanName, cleanKey, cleanRecord, cleanNote, exactFields, nameKey, BOARDS, RANK_REV } from './online-schema.js';

async function call(path, method, body, { send = globalThis.fetch, timeout = 6000, keepalive = false } = {}) {
  const controller = new AbortController(), timer = setTimeout(() => controller.abort(), timeout);
  const options = { method, credentials: 'omit', referrerPolicy: 'no-referrer', redirect: 'error', cache: 'no-store', signal: controller.signal };
  if (body) { options.headers = { 'Content-Type': 'application/json' }; options.body = JSON.stringify(body); if (keepalive) options.keepalive = true; }
  try {
    const response = await send(path, options);
    return { status: response.status, data: response.status === 200 || response.status >= 400 ? await response.json().catch(() => null) : null };
  } catch { return { status: 0, data: null }; }
  finally { clearTimeout(timer); }
}

// ---------- play counts ----------
export function createCounts({ enabled = online('analytics'), send, every = 10000 } = {}) {
  let queue = [], sent = 0, busy = false;
  const flush = () => {
    if (!enabled || busy || !queue.length) return Promise.resolve(false);
    const events = queue.splice(0, 8); busy = true;
    // A batch that fails is dropped: nothing is stored, repeated or tied to a device.
    return call('/api/event', 'POST', { events }, { send, timeout: 5000, keepalive: true }).then(r => r.status === 204).finally(() => { busy = false; });
  };
  const timer = enabled && every ? setInterval(flush, every) : null; timer?.unref?.();
  return {
    enabled, flush,
    count(event, fields = {}) {
      if (!enabled || sent >= 600 || queue.length >= 40) return false;
      const item = cleanEvent({ event, fields });
      if (!item) return false;
      sent++; queue.push(item); return true;
    }
  };
}

// ---------- ranking ----------
export const newKey = () => Array.from(crypto.getRandomValues(new Uint8Array(16)), b => b.toString(16).padStart(2, '0')).join('');
const RANK_ERRORS = ['invalid', 'taken', 'gone', 'version', 'busy', 'unavailable', 'forbidden'];
const row = (r, personal) => exactFields(r, personal ? ['rank', 'score', 'sky', 'hero', 'weapon'] : ['rank', 'name', 'score', 'sky', 'hero', 'weapon'])
  && Number.isInteger(r.rank) && r.rank > 0 && (personal || cleanName(r.name) === r.name) && !!cleanRecord({ score: r.score, sky: r.sky, hero: r.hero, weapon: r.weapon });
export function validBoards(data) {
  if (!data || data.rev !== RANK_REV || !exactFields(data.boards, BOARDS)) return false;
  if (!BOARDS.every(b => Array.isArray(data.boards[b]) && data.boards[b].length <= 50 && data.boards[b].every((r, i, all) => row(r) && r.rank === i + 1 && (!i || all[i - 1].score >= r.score)))) return false;
  return data.mine === undefined || exactFields(data.mine, ['name', ...BOARDS]) && !!cleanName(data.mine.name) && BOARDS.every(b => data.mine[b] === null || row(data.mine[b], true));
}
export function createRanking({ enabled = online('ranking'), send } = {}) {
  async function ask(method, body) {
    if (!enabled) return { ok: false, error: 'unavailable' };
    const { status, data } = await call('/api/rank', method, body, { send });
    if (method === 'DELETE' && status === 204) return { ok: true };
    if (status === 200 && validBoards(data) && (!body || nameKey(data.mine?.name ?? '') === nameKey(body.name))) return { ok: true, data };
    return { ok: false, error: RANK_ERRORS.includes(data?.error) ? data.error : 'network' };
  }
  const write = (method, { name, key, records }) => {
    const id = cleanName(name), secret = cleanKey(key), clean = Object.fromEntries(BOARDS.map(b => [b, records?.[b] ? cleanRecord(records[b]) : null]));
    return id && secret && BOARDS.every(b => !records?.[b] || clean[b]) ? ask(method, { rev: RANK_REV, name: id, key: secret, records: clean }) : Promise.resolve({ ok: false, error: 'invalid' });
  };
  return {
    enabled, load: () => ask('GET'), join: input => write('POST', input), update: input => write('PUT', input),
    leave: ({ name, key }) => cleanName(name) && cleanKey(key) ? ask('DELETE', { name, key }) : Promise.resolve({ ok: false, error: 'invalid' })
  };
}

// ---------- notes ----------
export function createNotes({ enabled = online('feedback'), send } = {}) {
  return {
    enabled,
    async leave(note) {
      const clean = cleanNote(note);
      if (!clean) return { ok: false, error: 'invalid' };
      if (!enabled) return { ok: false, error: 'unavailable' };
      const { status } = await call('/api/note', 'POST', clean, { send });
      return status === 204 ? { ok: true } : { ok: false, error: status === 429 ? 'busy' : 'network' };
    }
  };
}
