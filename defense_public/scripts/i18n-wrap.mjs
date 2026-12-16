// Wraps the display text of src/app.js as a t() call, where tx is t from i18n.js:
//   a plain literal            tx('ui.app.<group>.<n>', {}, '문구')
//   a template with values     tx('ui.app.<group>.<n>', {v1: 식}, `문구 {v1}`)   (or {name} for a plain identifier)
// app.js has many local variables named t, so the import is renamed tx.
// The Korean value does not change: t() returns the literal when the Japanese table has no entry, and fills {name} from vars.
// Literals nested inside a ${} expression are wrapped on the next pass, so the passes repeat until nothing changes.
// Rerunning is a no-op; keys of wrapped calls are kept (see planLiterals). HTML markup and tagged templates are left alone.
// Usage: node defense_public/scripts/i18n-wrap.mjs
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {lexLiterals, planLiterals, placeholderForm} from './i18n-js-scan.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const FILE = path.join(HERE, '..', 'src', 'app.js');
const original = fs.readFileSync(FILE, 'utf8');
const EOL = original.includes('\r\n') ? '\r\n' : '\n';
const IMPORT = `import {t as tx} from './i18n.js';${EOL}`;

// Refuse to run if app.js already uses the name tx, which the import would shadow.
if (!original.startsWith(IMPORT)) {
  const {toks} = lexLiterals(original);
  if (toks.some(k => k.t === 'id' && k.v === 'tx')) throw new Error('app.js already uses the name tx');
}

// One pass: wraps every outer display literal that is not wrapped yet.
function wrapOnce(text) {
  const rows = planLiterals(text);
  const todo = rows.filter(r => r.outer && r.wrappable && !r.alreadyWrapped);
  let out = '';
  let pos = 0;
  for (const r of todo) {
    const form = r.kind === 'tpl' ? placeholderForm(r.raw) : null;
    if (form) {
      // Every {name} in the body must be a key of vars, or t() would leave it unfilled.
      const keys = [...form.vars.matchAll(/([A-Za-z_]\w*)(?=[,:}])/g)].map(m => m[1]);
      for (const m of form.body.matchAll(/\{(\w+)\}/g)) {
        if (!keys.includes(m[1])) throw new Error(`placeholder {${m[1]}} missing in vars at ${r.key}`);
      }
    }
    const call = form
      ? `tx('${r.key}', ${form.vars}, \`${form.body}\`)`
      : `tx('${r.key}', {}, ${r.raw})`;
    out += text.slice(pos, r.s) + call;
    pos = r.e;
  }
  out += text.slice(pos);
  return {text: out, wrapped: todo.length};
}

let text = original;
const counts = [];
for (let pass = 0; pass < 6; pass++) {
  const r = wrapOnce(text);
  counts.push(r.wrapped);
  if (!r.wrapped) break;
  text = r.text;
}
if (text !== original && !text.startsWith(IMPORT)) text = IMPORT + text;
if (text !== original) fs.writeFileSync(FILE, text);
const after = planLiterals(text);
console.log(JSON.stringify({passes: counts, wrappedTotal: counts.reduce((a, b) => a + b, 0), rows: after.length, notYet: after.filter(r => !r.wrappable).length}));
