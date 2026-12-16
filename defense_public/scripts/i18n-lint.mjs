// Machine checks for the Japanese overlay (src/i18n/ja.json). Empty values are skipped (Korean is shown).
// Usage: node defense_public/scripts/i18n-lint.mjs
// Reads the glossary and voice tables (docs/i18n/GLOSSARY_JA.md, VOICE_JA.md), the Korean worksheets
// (docs/i18n/batches/*.csv) and the font coverage list (docs/i18n/font-charset.txt).
// Errors exit with code 1. "보류" lines need the owner's decision and do not fail the run.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
export const ROOT = path.resolve(HERE, '..');
const DOCS = path.join(ROOT, 'docs', 'i18n');
const FIRST_PERSON = ['わたくし', 'わたし', 'あたし', 'ボク', 'オレ', '僕', '俺', '私', '我', '余', '妾', 'わし'];
const FORCED_SKIP_LENGTH = 2; // one-character Korean words (초, 회) are too common to force

// Markdown table reader: returns [{header: [...], rows: [{col: value}]}] for each table in the text.
export function parseTables(text) {
  const tables = [];
  let current = null;
  for (const line of text.split('\n')) {
    if (!line.startsWith('|')) { current = null; continue; }
    const cells = line.slice(1, line.lastIndexOf('|')).split(/(?<!\\)\|/).map(c => c.replace(/\\\|/g, '|').trim());
    if (cells.every(c => /^-+$/.test(c))) continue;
    if (!current) { current = {header: cells, rows: []}; tables.push(current); continue; }
    const row = {};
    cells.forEach((c, i) => { row[current.header[i] ?? i] = c; });
    current.rows.push(row);
  }
  return tables;
}

// Glossary: forced terms (sections before "## 3.") and the banned list.
export function readGlossary(text) {
  const cut = text.indexOf('\n## 3.');
  const forcedPart = cut > 0 ? text.slice(0, cut) : text;
  const forced = [];
  for (const table of parseTables(forcedPart)) {
    if (!table.header.includes('한국어') || !table.header.includes('추천')) continue;
    for (const row of table.rows) {
      const rec = row['추천'];
      if (!rec || rec === '—') continue;
      const ko = row['한국어'].replace(/\(.*?\)/g, '').trim();
      if ([...ko].length < FORCED_SKIP_LENGTH) continue;
      const allowed = rec === '★' ? ['★', '星'] : [rec];
      forced.push({ko, allowed, rec});
    }
  }
  const banned = [];
  for (const table of parseTables(text)) {
    if (!table.header.includes('금지 표기')) continue;
    for (const row of table.rows) banned.push({term: row['금지 표기'], instead: row['대신']});
  }
  return {forced: forced.sort((a, b) => b.ko.length - a.ko.length), banned};
}

// Voice: id → {name, first: [...], second: [...]}
export function readVoice(text) {
  const voice = new Map();
  for (const table of parseTables(text)) {
    if (!table.header.includes('一人称')) continue;
    for (const row of table.rows) {
      const first = clean(row['一人称']).split(/[,/]/).map(s => s.trim()).filter(Boolean);
      const second = clean(row['주인공 호칭']).split(/[,/]/).map(s => s.trim()).filter(Boolean);
      voice.set(row['id'], {name: row['캐릭터'].replace(/\s*\(.*?\)\s*$/, ''), first, second});
    }
  }
  return voice;
}
const clean = s => String(s ?? '').replace(/\(.*?\)/g, '').trim();

// CSV worksheets (RFC 4180 quoting, BOM tolerated). Returns Map key → {ko, speaker, batch, where}.
export function readWorksheets(dir) {
  const map = new Map();
  for (const file of fs.readdirSync(dir).filter(f => /^B\d\.csv$/.test(f)).sort()) {
    const rows = parseCsv(fs.readFileSync(path.join(dir, file), 'utf8').replace(/^\uFEFF/, '')).slice(1);
    for (const [key, , speaker, where, ko] of rows) {
      if (!key) continue;
      map.set(key, {ko, speaker, batch: file.slice(0, 2), where});
    }
  }
  return map;
}

export function parseCsv(text) {
  const out = [];
  let row = [], field = '', quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c === '"') { if (text[i + 1] === '"') { field += '"'; i++; } else quoted = false; }
      else field += c;
    } else if (c === '"') quoted = true;
    else if (c === ',') { row.push(field); field = ''; }
    else if (c === '\n') { row.push(field); out.push(row); row = []; field = ''; }
    else if (c !== '\r') field += c;
  }
  if (field || row.length) { row.push(field); out.push(row); }
  return out;
}

export function readCharset(text) {
  const chars = new Set();
  for (const line of text.split('\n')) {
    if (line.startsWith('#')) continue;
    for (const ch of line) if (!/\s/.test(ch)) chars.add(ch);
  }
  return chars;
}

const tokens = s => [...new Set([...String(s).matchAll(/\{\w+\}|<\/?[a-zA-Z][^>]*>/g)].map(m => m[0]))].sort();
const normalizeKo = s => String(s).replace(/\$\{(\w+)\}/g, '{$1}');

// Battle summons whose sentence has no 웨이브·전장, checked in the code (defense_public/src/combat/engine.js):
// - artifact.gift_ribbon: summon() places a companion only in combat or intermission, and rolls the ribbon on that companion.
// - artifact.twin: the twin echo repeats damage only; the buff and santa's ultimate placement (gift → place) are not repeated.
const BATTLE_SUMMON_KEYS = new Set(['artifact.gift_ribbon.text', 'artifact.twin.text']);

// Checks one Japanese value. Returns issues: {level: 'error' | 'hold', code, message}.
export function lintEntry(key, ja, info, ctx) {
  const issues = [];
  const add = (level, code, message) => issues.push({level, code, message, key});
  const ko = normalizeKo(info.ko);
  if (/[가-힣]/.test(ja)) add('error', 'hangul', '일본어 값에 한글이 남아 있음');
  if (tokens(ko).join('|') !== tokens(ja).join('|')) add('error', 'tokens', `변수·태그가 다름: 원문 ${tokens(ko).join(' ') || '없음'} / 일본어 ${tokens(ja).join(' ') || '없음'}`);
  for (const b of ctx.banned) if (b.term && ja.includes(b.term)) add('error', 'banned', `금지 표기 "${b.term}" (대신 ${b.instead})`);
  // A longer glossary phrase consumes the shorter terms inside it (동료 소환 must not also require 소환 → 召喚).
  const matched = ctx.forced.filter(t => ko.includes(t.ko));
  const active = matched.filter(t => !matched.some(u => u !== t && u.ko.length > t.ko.length && u.ko.includes(t.ko)));
  for (const term of active) {
    // 소환 in a battle sentence is the placement of a companion: 配置, the confirmed 동료 소환(전투) term.
    // A battle sentence names 웨이브 or 전장, or its key is listed in BATTLE_SUMMON_KEYS. The draw 소환(뽑기) stays 召喚 elsewhere.
    if (term.ko === '소환' && (/웨이브|전장/.test(info.ko) || BATTLE_SUMMON_KEYS.has(key))) {
      const placement = ctx.forced.find(t => t.ko === '동료 소환');
      if (!placement || !placement.allowed.some(a => ja.includes(a))) add('error', 'glossary', '전투 중 소환은 동료 소환(전투) 용어 "配置"를 써야 함');
      continue;
    }
    if (term.allowed.some(a => ja.includes(a))) continue;
    add('error', 'glossary', `용어 "${term.ko}"는 "${term.rec}"를 써야 함`);
  }
  if (info.batch === 'B3' && ctx.voice.has(info.speakerId)) {
    const v = ctx.voice.get(info.speakerId);
    const bare = ja.replace(new RegExp([...v.second, ...[...ctx.voice.values()].flatMap(x => x.second)].sort((a, b) => b.length - a.length).map(s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('|') || '(?!)', 'g'), '');
    for (const f of FIRST_PERSON) {
      if (bare.includes(f) && !v.first.some(x => x.includes(f))) add('error', 'first-person', `${v.name}의 一人称은 ${v.first.join('/')}인데 "${f}"가 쓰임`);
    }
    const others = [...ctx.voice.entries()].filter(([id]) => id !== info.speakerId).flatMap(([, x]) => x.second).filter(s => !v.second.includes(s) && s.length > 1);
    for (const s of new Set(others)) if (ja.includes(s)) add('hold', 'second-person', `${v.name}의 호칭이 아닌 "${s}"가 있음 (효식님 확인)`);
  }
  if (info.kind === 'ui' && [...ko].length > 0 && [...ja].length / [...ko].length > 1.5) add(key.endsWith('.name') ? 'hold' : 'error', 'length', `UI 길이 ${(([...ja].length / [...ko].length)).toFixed(2)}배 (상한 1.5)`);
  // Quotes inside HTML tags are markup, not prose; only check the text outside tags.
  if (ja.replace(/<[^>]*>/g, '').includes('"')) add('error', 'punct', 'ASCII 큰따옴표 대신 「」를 씀');
  if (/[!?]/.test(ja)) add('hold', 'punct', 'ASCII 느낌표·물음표 대신 全角(！？)를 확인');
  const missing = [...new Set([...ja].filter(ch => !/\s/.test(ch) && !ctx.charset.has(ch)))];
  if (missing.length) add('error', 'font', `글꼴 범위 밖 글자: ${missing.join('')} (scripts/i18n-font-subset.py 다시 실행)`);
  return issues;
}

export function lintAll(ja, ctx) {
  const report = {checked: 0, skipped: 0, missingKo: 0, issues: []};
  for (const [key, value] of Object.entries(ja)) {
    if (!value) { report.skipped++; continue; }
    const info = ctx.worksheets.get(key);
    if (!info) { report.missingKo++; report.issues.push({level: 'error', code: 'no-ko', key, message: '대조표(한국어)에 없는 키'}); continue; }
    report.checked++;
    const kind = info.speaker === '시스템' || ['B0', 'B1', 'B2'].includes(info.batch) ? 'ui' : 'text';
    const speakerId = info.speaker !== '시스템' && ctx.voice.has(info.speaker) ? info.speaker : null;
    report.issues.push(...lintEntry(key, value, {...info, kind, speakerId}, ctx));
  }
  return report;
}

export function loadContext(dir = DOCS) {
  const glossary = readGlossary(fs.readFileSync(path.join(dir, 'GLOSSARY_JA.md'), 'utf8'));
  return {
    forced: glossary.forced,
    banned: glossary.banned,
    voice: readVoice(fs.readFileSync(path.join(dir, 'VOICE_JA.md'), 'utf8')),
    worksheets: readWorksheets(path.join(dir, 'batches')),
    charset: readCharset(fs.readFileSync(path.join(dir, 'font-charset.txt'), 'utf8')),
  };
}

function main() {
  const jaFile = path.join(ROOT, 'src', 'i18n', 'ja.json');
  const ja = JSON.parse(fs.readFileSync(jaFile, 'utf8'));
  const ctx = loadContext();
  const report = lintAll(ja, ctx);
  const errors = report.issues.filter(i => i.level === 'error');
  const holds = report.issues.filter(i => i.level === 'hold');
  console.log(`checked ${report.checked}, skipped (Korean shown) ${report.skipped}, errors ${errors.length}, 보류 ${holds.length}`);
  for (const i of report.issues) console.log(`${i.level === 'error' ? 'ERROR' : '보류 '} ${i.key}: [${i.code}] ${i.message}`);
  process.exitCode = errors.length ? 1 : 0;
}

if (process.argv[1] && pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url) main();
