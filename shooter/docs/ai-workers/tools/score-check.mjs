// Objective checks for an AI-written SCORES module (task 1). Usage:
//   node score-check.mjs <raw output file> [--write <module path>]
// Extracts the fenced JS, evaluates it as a module, then reports format errors and
// musical measurements per section. Musical judgement still needs ears; these
// numbers only catch broken data and flat, motif-less writing.
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const SCALES = { minor: [0,2,3,5,7,8,10], dorian: [0,2,3,5,7,9,10], phrygian: [0,1,3,5,7,8,10], harmonic: [0,2,3,5,7,8,11], major: [0,2,4,5,7,9,11], mixolydian: [0,2,4,5,7,9,10], lydian: [0,2,4,6,7,9,11] };
const file = process.argv[2], writeIndex = process.argv.indexOf('--write');
const raw = fs.readFileSync(file, 'utf8');
const code = (raw.match(/```(?:js|javascript)?\s*\n([\s\S]*?)```/) || [null, raw])[1];
const tmp = path.join(path.dirname(path.resolve(file)), `.score-${process.pid}.mjs`);
fs.writeFileSync(tmp, code);
let SCORES;
try { ({ SCORES } = await import(pathToFileURL(tmp).href)); } finally { fs.rmSync(tmp, { force: true }); }
if (writeIndex > 0) fs.writeFileSync(process.argv[writeIndex + 1], code);

const errors = [], rows = [];
const mod = (n, m) => ((n % m) + m) % m;
for (let d = 0; d < 12; d++) for (const part of ['stage', 'boss']) {
  const s = SCORES?.[d]?.[part], id = `${d}.${part}`;
  if (!s) { errors.push(`${id}: missing`); continue; }
  const e = msg => errors.push(`${id}: ${msg}`);
  if (!(s.bpm >= 140 && s.bpm <= 184)) e(`bpm ${s.bpm}`);
  if (!SCALES[s.scale]) e(`scale ${s.scale}`);
  if (!Array.isArray(s.chords) || s.chords.length !== 8) e('chords != 8');
  for (const k of ['kick', 'snare', 'hat', 'open', 'crash']) {
    const bars = s.drums?.[k];
    if (!Array.isArray(bars) || bars.length !== 8) { e(`drums.${k} bars`); continue; }
    bars.forEach((b, i) => { if (!/^[xo.]{16}$/.test(b)) e(`drums.${k}[${i}] "${b}"`); });
  }
  const parse = (name) => {
    const bars = s[name];
    if (!Array.isArray(bars) || bars.length !== 8) { e(`${name} bars`); return []; }
    return bars.map((bar, i) => { const t = String(bar).trim().split(/\s+/); if (t.length !== 16 || t.some(x => !/^(-?\d+|-|\.)$/.test(x))) e(`${name}[${i}] has ${t.length} tokens`); return t; });
  };
  const mel = parse('melody'), bass = parse('bassline');
  const scale = SCALES[s.scale] || SCALES.minor;
  let notes = 0, outScale = 0, strong = 0, strongChord = 0, leaps = 0, prev = null;
  const motifs = [];
  mel.forEach((bar, i) => {
    const chord = (s.chords?.[i] || []).map(n => mod(n, 12));
    bar.forEach((tok, j) => {
      if (!/^-?\d+$/.test(tok)) return;
      const n = Number(tok); notes++;
      if (!scale.includes(mod(n, 12))) outScale++;
      if (j % 4 === 0) { strong++; if (chord.includes(mod(n, 12))) strongChord++; }
      if (prev !== null && Math.abs(n - prev) >= 5) leaps++;
      prev = n;
    });
    motifs.push(bar.join(' '));
  });
  // Motif reuse: share of bars whose rhythm (onset pattern) repeats another bar's.
  const rhythm = mel.map(bar => bar.map(t => /^-?\d+$/.test(t) ? 'n' : t === '-' ? '-' : '.').join(''));
  const reused = rhythm.filter((r, i) => rhythm.some((o, j) => j !== i && o === r)).length;
  const kicks = (s.drums?.kick || []).join('').replace(/\./g, '').length, hats = (s.drums?.hat || []).join('').replace(/\./g, '').length;
  rows.push({ id, bpm: s.bpm, root: s.root, scale: s.scale, lead: s.lead?.wave, notes, density: +(notes / 128).toFixed(2), outScale, strongChordPct: strong ? Math.round(100 * strongChord / strong) : 0, leaps, rhythmReusePct: Math.round(100 * reused / 8), kicks, hats });
}
const keyUse = new Set(rows.filter(r => r.id.endsWith('stage')).map(r => `${r.root}/${r.scale}`)).size;
const bossFaster = Array.from({ length: 12 }, (_, d) => (SCORES?.[d]?.boss?.bpm ?? 0) - (SCORES?.[d]?.stage?.bpm ?? 0));
console.log(JSON.stringify({ file: path.basename(file), errors, distinctStageKeys: keyUse, bossMinusStageBpm: bossFaster, rows }, null, 1));
