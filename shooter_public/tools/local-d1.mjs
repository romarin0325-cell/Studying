// The migrations of deploy/cloudflare on Node's own SQLite, shaped like Cloudflare D1, for tests and local play.
import { DatabaseSync } from 'node:sqlite';
import { readFileSync, readdirSync } from 'node:fs';

export function localD1() {
  const db = new DatabaseSync(':memory:'), folder = new URL('../deploy/cloudflare/migrations/', import.meta.url);
  db.exec('PRAGMA foreign_keys=ON');
  for (const file of readdirSync(folder).filter(f => f.endsWith('.sql')).sort()) db.exec(readFileSync(new URL(file, folder), 'utf8'));
  const prepare = (sql, values = []) => ({
    bind: (...args) => prepare(sql, args),
    run() { const statement = db.prepare(sql); if (statement.columns().length) return { results: statement.all(...values) }; statement.run(...values); return { results: [] }; }
  });
  // No await between BEGIN and COMMIT, so a second request cannot come in between.
  async function batch(statements) { db.exec('BEGIN'); try { const results = statements.map(s => s.run()); db.exec('COMMIT'); return results; } catch (error) { db.exec('ROLLBACK'); throw error; } }
  return { db, DB: { prepare, batch } };
}
export const localEnv = (DB, on = true, limit = Infinity) => { let used = 0; const flag = String(on); return { DB, ANALYTICS_ENABLED: flag, RANKING_ENABLED: flag, FEEDBACK_ENABLED: flag, LIMITER: { limit: async () => ({ success: ++used <= limit }) } }; };
