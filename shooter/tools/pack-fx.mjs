// Packs GPT effect images (one 1024x1024 PNG per effect, pure black ground) into the
// 2x2 source sheets that prepare-assets.mjs cuts back into 512px WebP cells. Sheets with no
// picture in the folder are left alone.
// Usage: node tools/pack-fx.mjs <folder with <id>/fx.png> [--record docs/art-20261211/sheets.json]
import fs from 'node:fs/promises';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import sharp from 'sharp';

const root = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
export const FX_SHEETS = {
  'combat-fx': ['explosion', 'hitspark', 'shockwave', 'stardust'],
  'spell-fx': ['spellcircle', 'dangersigil', 'godrays', 'beam'],
  'spell-backdrops': ['prism', 'petals', 'nebula', 'clockwork'],
  'luna-fx': ['slash', 'streak', 'moon', 'shatter'],
  'hero-fx': ['knife', 'sunflare', 'shadowburst', 'eclipse'],
  'night-fx': ['dreamfield', 'moonrabbit', 'quilt', 'dreamburst'],
  'dream-fx': ['dreamseed', 'lullstar', 'sleepmoon', 'sleepmark']
};

const [source, flag, recordPath] = process.argv.slice(2);
if (!source) throw new Error('usage: node tools/pack-fx.mjs <raw folder> [--record file]');
const record = {};
for (const [sheet, ids] of Object.entries(FX_SHEETS)) {
  const present = await Promise.all(ids.map(id => fs.access(path.join(source, id, 'fx.png')).then(() => true, () => false)));
  if (!present.some(Boolean)) continue;
  const cells = [];
  for (const [index, id] of ids.entries()) {
    const file = path.join(source, id, 'fx.png'), raw = await fs.readFile(file), meta = await sharp(raw).metadata();
    record[id] = { sheet, cell: index, raw: { width: meta.width, height: meta.height, bytes: raw.length, sha256: createHash('sha256').update(raw).digest('hex') } };
    const cell = await sharp(raw).removeAlpha().resize(1024, 1024, { fit: 'contain', background: '#000000' }).png().toBuffer();
    cells.push({ input: cell, left: (index % 2) * 1024, top: Math.floor(index / 2) * 1024 });
  }
  const out = path.join(root, 'assets', `${sheet}.png`);
  await sharp({ create: { width: 2048, height: 2048, channels: 3, background: '#000000' } }).composite(cells).png({ compressionLevel: 9 }).toFile(out);
  const bytes = await fs.readFile(out);
  record[sheet] = { file: `assets/${sheet}.png`, bytes: bytes.length, sha256: createHash('sha256').update(bytes).digest('hex') };
  console.log(sheet, bytes.length);
}
if (flag === '--record' && recordPath) await fs.writeFile(path.join(root, recordPath), `${JSON.stringify(record, null, 2)}\n`);
