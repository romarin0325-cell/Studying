// Wraps the display text of src/app.js as tx('ui.app.<group>.<n>', {}, <original literal>), where tx is t from i18n.js.
// app.js has many local variables named t, so the import is renamed tx.
// The Korean value does not change: t() returns the literal when the Japanese table has no entry.
// Rerunning it is a no-op. HTML markup and tagged templates are left alone (listed as "not yet" in the report).
// Usage: node defense_public/scripts/i18n-wrap.mjs
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {lexLiterals, planLiterals} from './i18n-js-scan.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const FILE = path.join(HERE, '..', 'src', 'app.js');
const text = fs.readFileSync(FILE, 'utf8');
const EOL = text.includes('\r\n') ? '\r\n' : '\n';
const IMPORT = `import {t as tx} from './i18n.js';${EOL}`;
const rows = planLiterals(text);
const todo = rows.filter(r => r.wrappable && !r.alreadyWrapped);

// Refuse to run if app.js already uses the name tx, which the import would shadow.
if (!text.startsWith(IMPORT)) {
  const {toks} = lexLiterals(text);
  if (toks.some(k => k.t === 'id' && k.v === 'tx')) throw new Error('app.js already uses the name tx');
}

let out = '';
let pos = 0;
for (const r of todo) {
  out += text.slice(pos, r.s) + `tx('${r.key}', {}, ${r.raw})`;
  pos = r.e;
}
out += text.slice(pos);
if (!out.startsWith(IMPORT)) out = IMPORT + out;
fs.writeFileSync(FILE, out);
console.log(JSON.stringify({wrapped: todo.length, rows: rows.length, notYet: rows.filter(r => !r.wrappable).length}));
