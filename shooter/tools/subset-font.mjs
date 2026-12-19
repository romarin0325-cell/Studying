// Cuts the interface font down to the glyphs this game can show and writes it as WOFF2.
// Usage: node tools/subset-font.mjs [path/to/NotoSansKR-VF.ttf]
//
// The result is committed (assets/fonts/NotoSansKR-ui.woff2), so a build never needs this script or the
// original font. Run it again only when a string uses a character the font does not have yet;
// tests/ui.test.mjs reports that. Everything is done with Node itself: no font package is needed.
import fs from 'node:fs/promises';
import path from 'node:path';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
export const FONT_FILE = path.join(root, 'assets/fonts/NotoSansKR-ui.woff2');
export const COVERAGE_FILE = path.join(root, 'assets/fonts/coverage.json');

// Every character written in the game's own source, plus the 2,350 common Hangul syllables (KS X 1001)
// because the optional AI lesson can answer with any of them.
export async function usedCharacters() {
  const set = new Set();
  for (let code = 32; code < 127; code++) set.add(String.fromCharCode(code));
  for (const file of (await fs.readdir(root)).filter(f => /\.(js|html|css)$/.test(f))) {
    for (const char of await fs.readFile(path.join(root, file), 'utf8')) if (char.codePointAt(0) > 32) set.add(char);
  }
  return set;
}
function commonHangul() {
  const decoder = new TextDecoder('euc-kr'), out = [];
  for (let high = 0xb0; high <= 0xc8; high++) for (let low = 0xa1; low <= 0xfe; low++) {
    const char = decoder.decode(Uint8Array.of(high, low));
    if (char >= '가' && char <= '힣') out.push(char);
  }
  return out;
}

function readFont(buffer) {
  const tables = {}, count = buffer.readUInt16BE(4);
  for (let i = 0; i < count; i++) {
    const at = 12 + i * 16, offset = buffer.readUInt32BE(at + 8);
    tables[buffer.toString('latin1', at, at + 4)] = buffer.subarray(offset, offset + buffer.readUInt32BE(at + 12));
  }
  return tables;
}
function readCmap(cmap) {
  let best = null;
  for (let i = 0; i < cmap.readUInt16BE(2); i++) {
    const offset = cmap.readUInt32BE(4 + i * 8 + 4);
    if (cmap.readUInt16BE(offset) === 12) best = offset;
  }
  if (best === null) throw new Error('The source font has no format 12 character map');
  const groups = cmap.readUInt32BE(best + 12);
  return code => {
    let low = 0, high = groups - 1;
    while (low <= high) {
      const mid = (low + high) >> 1, at = best + 16 + mid * 12;
      if (code < cmap.readUInt32BE(at)) high = mid - 1;
      else if (code > cmap.readUInt32BE(at + 4)) low = mid + 1;
      else return cmap.readUInt32BE(at + 8) + code - cmap.readUInt32BE(at);
    }
    return 0;
  };
}
// The parts of a composite glyph: [position of the glyph number, glyph number].
function components(glyph) {
  if (glyph.length < 10 || glyph.readInt16BE(0) >= 0) return [];
  const out = []; let at = 10, flags;
  do {
    flags = glyph.readUInt16BE(at); out.push([at + 2, glyph.readUInt16BE(at + 2)]);
    at += 4 + (flags & 1 ? 4 : 2) + (flags & 8 ? 2 : flags & 0x40 ? 4 : flags & 0x80 ? 8 : 0);
  } while (flags & 0x20);
  return out;
}
const pad4 = buffer => buffer.length % 4 ? Buffer.concat([buffer, Buffer.alloc(4 - buffer.length % 4)]) : buffer;

export function subset(source, characters) {
  const t = readFont(source), glyphOf = readCmap(t.cmap);
  const longLoca = t.head.readInt16BE(50) === 1;
  const locaAt = i => longLoca ? t.loca.readUInt32BE(i * 4) : t.loca.readUInt16BE(i * 2) * 2;
  const glyphData = i => t.glyf.subarray(locaAt(i), locaAt(i + 1));
  const codes = [...characters].map(c => c.codePointAt(0)).filter(code => glyphOf(code)).sort((a, b) => a - b);
  const missing = [...characters].filter(c => !glyphOf(c.codePointAt(0)));
  // New numbering: .notdef, one slot per character in order, then the parts composite glyphs need.
  const order = [0], index = new Map([[0, 0]]), map = [];
  for (const code of codes) {
    const old = glyphOf(code); map.push([code, order.length]); if (!index.has(old)) index.set(old, order.length); order.push(old);
  }
  for (let i = 0; i < order.length; i++) for (const [, part] of components(glyphData(order[i]))) if (!index.has(part)) { index.set(part, order.length); order.push(part); }

  const glyphs = order.map(old => {
    const data = Buffer.from(glyphData(old));
    for (const [at, part] of components(data)) data.writeUInt16BE(index.get(part), at);
    return pad4(data);
  });
  const loca = Buffer.alloc((order.length + 1) * 4);
  let total = 0; glyphs.forEach((g, i) => { loca.writeUInt32BE(total, i * 4); total += g.length; }); loca.writeUInt32BE(total, order.length * 4);

  const metrics = t.hhea.readUInt16BE(34), hmtx = Buffer.alloc(order.length * 4);
  order.forEach((old, i) => {
    hmtx.writeUInt16BE(t.hmtx.readUInt16BE(Math.min(old, metrics - 1) * 4), i * 4);
    hmtx.writeInt16BE(old < metrics ? t.hmtx.readInt16BE(old * 4 + 2) : t.hmtx.readInt16BE(metrics * 4 + (old - metrics) * 2), i * 4 + 2);
  });

  // Weight variation data is self-contained per glyph, so it only has to be gathered in the new order.
  const g = t.gvar, longOffsets = g.readUInt16BE(14) & 1, dataStart = g.readUInt32BE(16);
  const varAt = i => dataStart + (longOffsets ? g.readUInt32BE(20 + i * 4) : g.readUInt16BE(20 + i * 2) * 2);
  const sharedStart = g.readUInt32BE(8), shared = g.subarray(sharedStart, sharedStart + g.readUInt16BE(6) * g.readUInt16BE(4) * 2);
  const variations = order.map(old => pad4(g.subarray(varAt(old), varAt(old + 1))));
  const offsets = Buffer.alloc((order.length + 1) * 4); total = 0;
  variations.forEach((v, i) => { offsets.writeUInt32BE(total, i * 4); total += v.length; }); offsets.writeUInt32BE(total, order.length * 4);
  const gvarHead = Buffer.from(g.subarray(0, 20));
  gvarHead.writeUInt16BE(order.length, 12); gvarHead.writeUInt16BE(1, 14);
  gvarHead.writeUInt32BE(20 + offsets.length, 8); gvarHead.writeUInt32BE(20 + offsets.length + shared.length, 16);
  const gvar = Buffer.concat([gvarHead, offsets, shared, ...variations]);

  // Character map: runs of neighbouring characters already have neighbouring numbers.
  const runs = [];
  for (const [code, glyph] of map) { const run = runs.at(-1); if (run && code === run.end + 1) run.end = code; else runs.push({ start: code, end: code, glyph }); }
  const basic = [...runs.filter(r => r.end < 0xffff), { start: 0xffff, end: 0xffff, glyph: 0 }], segments = basic.length;
  const format4 = Buffer.alloc(16 + segments * 8), power = Math.floor(Math.log2(segments));
  [4, format4.length, 0, segments * 2, 2 ** power * 2, power, segments * 2 - 2 ** power * 2].forEach((v, i) => format4.writeUInt16BE(v, i * 2));
  basic.forEach((run, i) => {
    format4.writeUInt16BE(run.end, 14 + i * 2); format4.writeUInt16BE(run.start, 16 + segments * 2 + i * 2);
    format4.writeUInt16BE((run.start === 0xffff ? 1 : run.glyph - run.start) & 0xffff, 16 + segments * 4 + i * 2);
  });
  const format12 = Buffer.alloc(16 + runs.length * 12);
  format12.writeUInt16BE(12, 0); format12.writeUInt32BE(format12.length, 4); format12.writeUInt32BE(runs.length, 12);
  runs.forEach((run, i) => { format12.writeUInt32BE(run.start, 16 + i * 12); format12.writeUInt32BE(run.end, 20 + i * 12); format12.writeUInt32BE(run.glyph, 24 + i * 12); });
  const cmapHead = Buffer.alloc(20); cmapHead.writeUInt16BE(2, 2);
  [[3, 1, 20], [3, 10, 20 + format4.length]].forEach(([platform, encoding, offset], i) => { cmapHead.writeUInt16BE(platform, 4 + i * 8); cmapHead.writeUInt16BE(encoding, 6 + i * 8); cmapHead.writeUInt32BE(offset, 8 + i * 8); });

  const head = Buffer.from(t.head); head.writeInt16BE(1, 50); head.writeUInt32BE(0, 8);
  const hhea = Buffer.from(t.hhea); hhea.writeUInt16BE(order.length, 34);
  const maxp = Buffer.from(t.maxp); maxp.writeUInt16BE(order.length, 4);
  const post = Buffer.from(t.post.subarray(0, 32)); post.writeUInt32BE(0x00030000, 0);
  const out = { cmap: Buffer.concat([cmapHead, format4, format12]), head, hhea, hmtx, maxp, name: t.name, 'OS/2': t['OS/2'], post,
    glyf: Buffer.concat(glyphs), loca, avar: t.avar, fvar: t.fvar, gvar, STAT: t.STAT };
  for (const key of Object.keys(out)) if (!out[key]) delete out[key];
  return { tables: out, covered: codes.map(code => String.fromCodePoint(code)), missing };
}

const KNOWN = { cmap: 0, head: 1, hhea: 2, hmtx: 3, maxp: 4, name: 5, 'OS/2': 6, post: 7, glyf: 10, loca: 11, avar: 39, fvar: 47, gvar: 48 };
const base128 = value => { const bytes = [value & 127]; while (value >>>= 7) bytes.unshift(value & 127 | 128); return bytes; };
export function woff2(tables) {
  const names = Object.keys(tables), directory = [];
  for (const name of names) {
    const known = KNOWN[name], plain = name === 'glyf' || name === 'loca' ? 3 << 6 : 0; // version 3: stored without the glyph transform
    directory.push(plain | (known ?? 63)); if (known === undefined) directory.push(...Buffer.from(name, 'latin1'));
    directory.push(...base128(tables[name].length));
  }
  const body = Buffer.concat(names.map(name => tables[name]));
  const packed = zlib.brotliCompressSync(body, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 11, [zlib.constants.BROTLI_PARAM_MODE]: zlib.constants.BROTLI_MODE_FONT, [zlib.constants.BROTLI_PARAM_LGWIN]: 22, [zlib.constants.BROTLI_PARAM_SIZE_HINT]: body.length } });
  const header = Buffer.alloc(48), file = pad4(Buffer.concat([header, Buffer.from(directory), packed]));
  file.write('wOF2', 0, 'latin1'); file.writeUInt32BE(0x00010000, 4); file.writeUInt32BE(file.length, 8); file.writeUInt16BE(names.length, 12);
  file.writeUInt32BE(12 + names.length * 16 + names.reduce((sum, name) => sum + Math.ceil(tables[name].length / 4) * 4, 0), 16);
  file.writeUInt32BE(packed.length, 20); file.writeUInt16BE(1, 24);
  return file;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const source = process.argv[2] || 'C:/Windows/Fonts/NotoSansKR-VF.ttf';
  const wanted = await usedCharacters(); for (const char of commonHangul()) wanted.add(char);
  const { tables, covered, missing } = subset(await fs.readFile(source), wanted), file = woff2(tables);
  await fs.mkdir(path.dirname(FONT_FILE), { recursive: true });
  await fs.writeFile(FONT_FILE, file);
  await fs.writeFile(COVERAGE_FILE, `${JSON.stringify({ source: path.basename(source), glyphs: covered.length, drawnBySystemFont: missing.join(''), characters: covered.join('') }, null, 1)}\n`);
  console.log(`${covered.length} glyphs, ${(file.length / 1024).toFixed(0)} KiB. Not in the font: ${missing.join('') || 'none'}`);
}
