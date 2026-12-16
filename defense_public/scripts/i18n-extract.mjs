// Lists every Korean display string in the public edition into batch worksheets (CSV, one per batch).
// Usage: node defense_public/scripts/i18n-extract.mjs
// Output: defense_public/docs/i18n/batches/B0.csv … B5.csv with columns  키,파일,화자,화면 위치,한국어
//   B0 names and text of heroes, artifacts and bosses (data.js exports, id-based keys)
//   B1 app.js screen text (scanned)            B2 battle and combat files (scanned)
//   B3 companion lobby lines (lines.js)         B4 memorial text (memorial.js)
//   B5 other source files (scanned; beginner.js is the tutorial, so its speaker is 루미)
// app.js strings get keys `ui.app.<group>.<n>` (grouped by top-level declaration); other scanned strings get `ui.<file>.L<line>`.
import fs from 'node:fs';
import path from 'node:path';
import {pathToFileURL, fileURLToPath} from 'node:url';
import {planLiterals} from './i18n-js-scan.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
export const ROOT = path.resolve(HERE, '..');
const SRC = path.join(ROOT, 'src');
const OUT = path.join(ROOT, 'docs', 'i18n', 'batches');
const HANGUL = /[가-힣]/;
const BATCHES = ['B0', 'B1', 'B2', 'B3', 'B4', 'B5'];
const HANDLED = new Set(['data.js', 'lines.js', 'memorial.js']);

const rel = file => path.relative(ROOT, file).split(path.sep).join('/');

function walk(dir, out = []) {
  for (const entry of fs.readdirSync(dir, {withFileTypes: true})) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full, out);
    else if (entry.name.endsWith('.js')) out.push(full);
  }
  return out;
}

// Strings from exported data objects (data.js, lines.js, memorial.js). Keys follow the design: hero.rumi.name, lines.rumi.talk.0.
function collect(value, prefix, speaker, file, batch, out) {
  if (typeof value === 'string') {
    if (HANGUL.test(value)) out.push({key: prefix, file, speaker, where: batch.where, ko: value, batch: batch.id});
    return;
  }
  if (Array.isArray(value)) value.forEach((v, i) => collect(v, `${prefix}.${i}`, speaker, file, batch, out));
  else if (value && typeof value === 'object') {
    for (const [k, v] of Object.entries(value)) collect(v, `${prefix}.${k}`, speaker, file, batch, out);
  }
}

// Hangul string literals in source text. Lines that start a comment are skipped.
const LITERAL = /'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*"|`(?:\\.|[^`\\])*`/g;
function scan(file, batch, speaker, out) {
  const text = fs.readFileSync(file, 'utf8');
  const lines = text.split('\n');
  const starts = [];
  let pos = 0;
  for (const line of lines) { starts.push(pos); pos += line.length + 1; }
  const lineOf = index => {
    let lo = 0, hi = starts.length - 1;
    while (lo < hi) { const mid = (lo + hi + 1) >> 1; if (starts[mid] <= index) lo = mid; else hi = mid - 1; }
    return lo;
  };
  const perLine = new Map();
  for (const m of text.matchAll(LITERAL)) {
    const line = lineOf(m.index);
    const trimmed = lines[line].trimStart();
    if (trimmed.startsWith('//') || trimmed.startsWith('*') || trimmed.startsWith('/*')) continue;
    const body = m[0].slice(1, -1);
    if (!HANGUL.test(body)) continue;
    const n = (perLine.get(line) ?? 0) + 1;
    perLine.set(line, n);
    const key = `ui.${path.basename(file, '.js')}.L${line + 1}` + (n > 1 ? `.${n}` : '');
    out.push({key, file: rel(file), speaker, where: `${rel(file)}:${line + 1}`, ko: body, batch: batch});
  }
}

async function main() {
  const rows = [];
  const data = await import(pathToFileURL(path.join(SRC, 'data.js')).href);
  for (const hero of data.HEROES) collect(hero, `hero.${hero.id}`, hero.id, 'src/data.js', {id: 'B0', where: '영웅 데이터'}, rows);
  for (const artifact of data.ARTIFACTS) collect(artifact, `artifact.${artifact.id}`, '시스템', 'src/data.js', {id: 'B0', where: '유물 데이터'}, rows);
  for (const [id, boss] of Object.entries(data.BOSSES)) collect(boss, `boss.${id}`, id, 'src/data.js', {id: 'B0', where: '보스 데이터'}, rows);
  for (const blessing of data.BLESSINGS) collect(blessing, `blessing.${blessing.id}`, '시스템', 'src/data.js', {id: 'B1', where: '축복 데이터(보상 화면)'}, rows);
  data.STAGE_THEMES.forEach((theme, i) => collect(theme, `stage.theme.${i}`, '시스템', 'src/data.js', {id: 'B1', where: '스테이지 테마(스테이지 목록)'}, rows));

  const lines = await import(pathToFileURL(path.join(SRC, 'lines.js')).href);
  for (const [name, obj] of Object.entries(lines)) {
    if (!obj || typeof obj !== 'object') continue;
    for (const [id, value] of Object.entries(obj)) collect(value, name === 'PARTNER_LINES' ? `lines.${id}` : `lines.${name.toLowerCase()}.${id}`, id, 'src/lines.js', {id: 'B3', where: `동료 대사(${name})`}, rows);
  }

  const memorial = await import(pathToFileURL(path.join(SRC, 'memorial.js')).href);
  for (const [id, story] of Object.entries(memorial.MEMORIAL_STORIES)) collect(story, `memorial.${id}`, id, 'src/memorial.js', {id: 'B4', where: '메모리얼'}, rows);

  for (const file of walk(SRC)) {
    const name = path.basename(file);
    if (HANDLED.has(name) && path.dirname(file) === SRC) continue;
    if (name === 'ja.json' || file.includes(`${path.sep}i18n${path.sep}`) || file.endsWith(`${path.sep}i18n.js`)) continue;
    const batch = name === 'app.js' ? 'B1' : (file.includes(`${path.sep}combat${path.sep}`) || name === 'battle.js') ? 'B2' : 'B5';
    const speaker = name === 'beginner.js' ? 'rumi' : '시스템';
    const found = [];
    if (file === path.join(SRC, 'app.js')) {
      // Screen text of app.js: keys are grouped by the top-level declaration (ui.app.<group>.<n>), see i18n-js-scan.mjs.
      for (const r of planLiterals(fs.readFileSync(file, 'utf8'))) {
        found.push({key: r.key, file: rel(file), speaker, where: `${rel(file)}:${r.line}`, ko: r.body, batch: 'B1'});
      }
    } else {
      scan(file, batch, speaker, found);
    }
    rows.push(...found);
  }

  fs.mkdirSync(OUT, {recursive: true});
  const csv = s => /[",\n]/.test(s) ? `"${String(s).replace(/"/g, '""')}"` : String(s);
  const counts = {};
  for (const batch of BATCHES) {
    const items = rows.filter(r => r.batch === batch);
    counts[batch] = items.length;
    const body = [['키', '파일', '화자', '화면 위치', '한국어'].map(csv).join(','), ...items.map(r => [r.key, r.file, r.speaker, r.where, r.ko].map(csv).join(','))];
    fs.writeFileSync(path.join(OUT, `${batch}.csv`), '\uFEFF' + body.join('\n') + '\n', 'utf8');
  }
  console.log(JSON.stringify({total: rows.length, batches: counts}));
}

if (process.argv[1] && pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url) {
  main().catch(error => { console.error(error); process.exit(1); });
}
