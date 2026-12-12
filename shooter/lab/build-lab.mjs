import { labSources } from '../tools/combat-sources.mjs';
// node lab/build-lab.mjs  (after `node build.mjs`; run lab/measure.mjs first when numbers changed)
import fs from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';
import { bundle, publish } from '../tools/build-output.mjs';

const root = new URL('../', import.meta.url);
const data = JSON.parse(await fs.readFile(new URL('lab/lab-data.json', root), 'utf8'));
if (data.version !== 2 || JSON.stringify(data.sources) !== JSON.stringify(await labSources())) {
  throw new Error('Balance lab data is stale. Run node shooter/lab/measure.mjs.');
}
const release = await fs.readFile(new URL('dist/AstralBloom.html', root), 'utf8');
const found = release.match(/globalThis\.ASTRAL_EMBEDDED_ASSETS\s*=\s*(\{[\s\S]*?\});/);
if (!found) throw new Error('Embedded assets not found in dist/AstralBloom.html');
const embedded = JSON.parse(found[1]);
// Only battle art: menus, relics, costumes and shop pictures are left out.
for (const key of Object.keys(embedded)) if (/(relics|costumes|costume-tickets|shop-items|wardrobe-veil)\//.test(key)) delete embedded[key];
// The game before the overhaul, straight from git, for the before/after tab.
const BASE = 'ad9ba240ba8370674fce95af403a58ef14dfeb99', base = new URL('artifacts/base-src/', root), top = fileURLToPath(new URL('../', root));
await fs.mkdir(base, { recursive: true });
for (const name of ['engine', 'render', 'content', 'meta', 'audio', 'art-manifest']) await fs.writeFile(new URL(`${name}.js`, base), execFileSync('git', ['show', `${BASE}:shooter/${name}.js`], { cwd: top, maxBuffer: 1 << 26 }));
const script = await bundle('lab/lab.js', { alias: { base: fileURLToPath(base).slice(0, -1) }, minify: true });
const page = (await fs.readFile(new URL('lab/lab.html', root), 'utf8')).replace('<!--SCRIPT-->', () => `<script>globalThis.ASTRAL_EMBEDDED_ASSETS=${JSON.stringify(embedded)};globalThis.ASTRAL_ASSET_ROOT='assets';</script><script>${script}</script>`);
await publish('AstralBloomBalanceLab.html', page);
console.log(`dist/AstralBloomBalanceLab.html ${(Buffer.byteLength(page) / 1048576).toFixed(2)} MiB, ${Object.keys(embedded).length} assets`);
