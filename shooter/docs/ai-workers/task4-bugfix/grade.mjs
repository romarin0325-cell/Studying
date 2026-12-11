// Applies one answer to a clean copy of the game and grades it.
// Usage: node grade.mjs <task> <answer file> <box = copy of shooter/ at the base commit> <base = clean sources> [out.json]
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const [taskArg, answerFile, box, base, out] = process.argv.slice(2), task = Number(taskArg), here = import.meta.dirname;
const ALLOWED = { 1: ['engine.js'], 2: ['engine.js', 'arsenal.js'], 3: ['render.js', 'app.js'], 4: ['engine.js', 'arsenal.js'] }[task];
const run = (args, ms = 240000) => { const r = spawnSync(process.execPath, args, { cwd: box, encoding: 'utf8', timeout: ms, windowsHide: true }); return { ok: r.status === 0, text: `${r.stdout || ''}${r.stderr || ''}` }; };
const names = fs.readdirSync(base).filter(f => f.endsWith('.js'));
for (const f of names) fs.copyFileSync(path.join(base, f), path.join(box, f));
for (const f of ['hidden.test.mjs', 'hidden-screen.mjs']) fs.copyFileSync(path.join(here, f), path.join(box, 'tests', f));

const result = { task, answer: path.basename(answerFile), blocks: 0, apply: [], notes: [], hidden: null, screen: null, regression: null, build: null, flight: null, failures: [] };
const files = Object.fromEntries(names.map(f => [f, fs.readFileSync(path.join(base, f), 'utf8').replace(/\r\n/g, '\n')]));
const text = fs.readFileSync(answerFile, 'utf8').replace(/\r\n/g, '\n');
if (/^```/m.test(text)) result.notes.push('코드 울타리(```)를 붙임');
let file = null, named = false, mode = null, from = [], to = [];
for (const line of text.split('\n')) {
  const head = mode === null && /^=== +`?([\w.-]+\.js)`?\s*$/.exec(line);
  if (head) { file = head[1]; named = true; }
  else if (mode === null && /^<{4,}\s*\w*\s*$/.test(line)) { mode = 'from'; from = []; to = []; if (!named) result.notes.push('파일 이름을 빠뜨림'); }
  else if (mode === 'from' && /^={4,}\s*$/.test(line)) mode = 'to';
  else if (mode === 'to' && /^>{4,}\s*\w*\s*$/.test(line)) {
    mode = null; named = false; result.blocks++;
    const a = from.join('\n'), b = to.join('\n'), where = `${result.blocks}번 블록(${file})`;
    if (!ALLOWED.includes(file)) result.apply.push(`${where}: 고치면 안 되는 파일`);
    else if (!a.trim()) result.apply.push(`${where}: 원래 코드가 비어 있음`);
    else { const n = files[file].split(a).length - 1; if (n !== 1) result.apply.push(`${where}: 원래 코드가 파일에 ${n}번 나옴`); else files[file] = files[file].split(a).join(b); }
  }
  else if (mode === 'from') from.push(line); else if (mode === 'to') to.push(line);
}
if (mode) result.apply.push('마지막 블록이 닫히지 않음');
if (!result.blocks) result.apply.push('교체 블록이 없음');
if (!result.apply.length) {
  for (const f of ALLOWED) fs.writeFileSync(path.join(box, f), files[f]);
  for (const f of ALLOWED) { const r = run(['--check', f]); if (!r.ok) result.apply.push(`${f}: 문법 오류 ${r.text.split('\n').slice(0, 5).join(' ').trim()}`); }
}
if (!result.apply.length) {
  const build = run(['build.mjs']); result.build = build.ok; if (!build.ok) result.failures.push(`빌드: ${build.text.slice(0, 400)}`);
  if (task === 3) {
    const r = run(['tests/hidden-screen.mjs'], 400000), m = /T3 screen (\d+)\/(\d+)/.exec(r.text); result.hidden = m ? [+m[1], +m[2]] : [0, 18];
    result.failures.push(...r.text.split('\n').filter(l => l.startsWith('✖')));
  } else {
    const r = run(['--test', '--test-reporter=tap', `--test-name-pattern=^T${task} `, 'tests/hidden.test.mjs']);
    const rows = [...r.text.matchAll(/^ *(not ok|ok) \d+ - (T\d .*)$/gm)].filter(m => !/# SKIP/.test(m[2]));
    result.hidden = [rows.filter(m => m[1] === 'ok').length, rows.length];
    for (const m of rows) if (m[1] === 'not ok') { const tail = r.text.slice(m.index, m.index + 1500), why = /error: (?:\|-\s*\n\s*)?(.*(?:\n\s+.*){0,4}?)\n\s+code:/.exec(tail)?.[1] ?? ''; result.failures.push(`✖ ${m[2]}: ${why.replace(/\s+/g, ' ').slice(0, 200)}`); }
    if (!rows.length) result.failures.push(r.text.slice(0, 500));
  }
  run(['docs/generate-manual.mjs']);
  const list = JSON.parse(fs.readFileSync(path.join(box, 'package.json'), 'utf8')).scripts.test.split(' ').slice(2).filter(f => !f.includes('learning-sync')); // needs files outside shooter/
  const r = run(['--test', '--test-reporter=tap', ...list]), bad = [...r.text.matchAll(/^not ok \d+ - (.*)$/gm)].map(m => m[1]).filter(n => !n.endsWith('.mjs'));
  result.regression = { pass: +(/^# pass (\d+)/m.exec(r.text)?.[1] ?? 0), fail: +(/^# fail (\d+)/m.exec(r.text)?.[1] ?? -1) }; result.failures.push(...bad.map(n => `✖ 기존 시험: ${n}`));
  if (result.build) { const f = run(['tests/combat-render-flow.mjs'], 120000); result.flight = f.ok; if (!f.ok) result.failures.push(`✖ 전투 화면 시험: ${f.text.slice(-400)}`); }
}
result.pass = !result.apply.length && !!result.build && result.hidden[0] === result.hidden[1] && result.hidden[1] > 0 && result.regression.fail === 0 && !!result.flight;
if (!result.apply.length) { const keep = out && out.replace(/\.json$/, ''); if (keep) { fs.mkdirSync(keep, { recursive: true }); for (const f of ALLOWED) fs.writeFileSync(path.join(keep, f), files[f]); } }
if (out) fs.writeFileSync(out, JSON.stringify(result, null, 1));
console.log(`${result.pass ? '합격' : '불합격'} 과제${task} ${result.answer} 블록 ${result.blocks} | 숨은 시험 ${result.hidden?.join('/') ?? '-'} | 기존 ${result.regression ? `${result.regression.pass} 통과 ${result.regression.fail} 실패` : '-'} | 화면 ${result.flight ?? '-'}`);
for (const x of [...result.apply, ...result.failures, ...result.notes]) console.log('   ', x);
