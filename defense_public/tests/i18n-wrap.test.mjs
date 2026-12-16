import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {planLiterals, placeholderForm, splitTemplate} from '../scripts/i18n-js-scan.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const APP = path.join(HERE, '..', 'src', 'app.js');
const app = fs.readFileSync(APP, 'utf8');

// The t() call sites of app.js: tx('KEY', vars, `body`) or tx('KEY', {}, 'text').
const CALL = /\btx\('([^']+)', (\{(?:[^{}]|\{[^{}]*\})*\}), (`[^`]*`|'[^']*')\)/g;
const calls = [...app.matchAll(CALL)].map(m => ({key: m[1], vars: m[2], body: m[3]}));

test('splits a template into text and ${} expressions, including nested templates and strings', () => {
  const {parts, exprs} = splitTemplate('`전투력 ${cpOf(id)} · ${a ? `중첩 ${b}` : \'}\'}끝`');
  assert.deepEqual(parts, ['전투력 ', ' · ', '끝']);
  assert.deepEqual(exprs, ['cpOf(id)', "a ? `중첩 ${b}` : '}'"]);
});

test('a value becomes a named placeholder: a plain identifier keeps its name, anything else gets v1, v2', () => {
  assert.deepEqual(placeholderForm('`최고 등급 ${top}`'), {vars: '{top}', body: '최고 등급 {top}'});
  assert.deepEqual(placeholderForm('`프리셋 ${i+1}은 ${i+1}개`'), {vars: '{v1: i+1}', body: '프리셋 {v1}은 {v1}개'});
  assert.deepEqual(placeholderForm('`웨이브 ${run.wave}/6${x ? \' · 보스\' : \'\'}`'),
    {vars: '{v1: run.wave, v2: x ? \' · 보스\' : \'\'}', body: '웨이브 {v1}/6{v2}'});
  assert.equal(placeholderForm('`글자만 있어요`'), null);
});

test('a generated name never collides with an identifier used in the same call', () => {
  const form = placeholderForm('`${v1} 그리고 ${f(x)}`');
  assert.deepEqual(form, {vars: '{v1, v2: f(x)}', body: '{v1} 그리고 {v2}'});
});

test('every converted call has a placeholder for each of its values, and only those', () => {
  const templated = calls.filter(c => c.body.startsWith('`') && /\{[A-Za-z_]\w*\}|\{v\d+\}/.test(c.body));
  assert.ok(templated.length > 0);
  for (const c of templated) {
    const names = [...c.vars.slice(1, -1).matchAll(/([A-Za-z_]\w*)(?=\s*(?:,|:|$))/g)].map(m => m[1]);
    for (const m of c.body.matchAll(/\{(\w+)\}/g)) {
      assert.ok(names.includes(m[1]), `${c.key}: placeholder {${m[1]}} has no value in ${c.vars}`);
    }
  }
});

test('each t() key is used once in app.js, nested calls included', () => {
  const keys = [...app.matchAll(/\btx\('([^']+)'/g)].map(m => m[1]);
  assert.equal(keys.length, new Set(keys).size, 'no key is repeated');
  assert.ok(keys.length > calls.length, 'the nested calls inside values are counted too');
});

test('wrapping again is a no-op: no display literal is left unwrapped where it can be wrapped', () => {
  const rows = planLiterals(app);
  const left = rows.filter(r => r.outer && r.wrappable && !r.alreadyWrapped);
  assert.deepEqual(left.map(r => r.key), []);
});

test('a new display literal after the existing ones gets a key no call uses', () => {
  const marker = 'const modeTitle=(mode,side)=>';
  assert.ok(app.includes(marker));
  const edited = app.replace(marker, marker + "'새 문구'&&");
  const existing = new Set(calls.map(c => c.key));
  const row = planLiterals(edited).find(r => r.raw === "'새 문구'");
  assert.ok(row, 'the new literal is found');
  assert.equal(row.alreadyWrapped, false);
  assert.equal(existing.has(row.key), false, `${row.key} must be a new key`);
});
