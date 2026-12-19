import { MANUAL_BALANCE } from './docs/manual-data.js';
import { combatSources } from './tools/combat-sources.mjs';
import { bundle, publish } from './tools/build-output.mjs';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { prepareAssets } from './prepare-assets.mjs';
import { createArtUrls } from './art-manifest.js';

const root = path.dirname(fileURLToPath(import.meta.url));
const dist = path.join(root, 'dist');
const generatedAssets = path.join(root, 'generated-assets');

const manualSources = await combatSources('docs/generate-manual.mjs', 'docs/manual-content.js');
if (JSON.stringify(MANUAL_BALANCE.sources) !== JSON.stringify(manualSources)) {
  throw new Error('Manual data is stale. Run node shooter/docs/generate-manual.mjs.');
}

// 1. Reuse the committed WebP cache when source images and processor logic match.
const assetReport = await prepareAssets({ outputDirectory: generatedAssets, writeReport: false });

// 2. Check the manifest against the preprocessed images.
const manifest = createArtUrls('assets');
const requiredUrls = new Set();
for (const [key, val] of Object.entries(manifest)) {
  if (key === 'urls') continue;
  if (Array.isArray(val)) {
    for (const item of val) requiredUrls.add(item);
  } else if (typeof val === 'string') {
    requiredUrls.add(val);
  }
}

if (requiredUrls.size !== 149) {
  throw new Error(`Manifest mismatch: expected 149 unique URLs, got ${requiredUrls.size}`);
}

const embeddedMap = {};
for (const fileInfo of assetReport.output.files) {
  const normFile = fileInfo.file.replace(/\\/g, '/');
  const logicalPath = `assets/${normFile}`;
  if (!requiredUrls.has(logicalPath)) {
    throw new Error(`Generated asset not present in manifest: ${logicalPath}`);
  }
  const filePath = path.join(generatedAssets, fileInfo.file);
  const data = await fs.readFile(filePath);

  // Validate that the file is strictly WebP format (RIFF....WEBP).
  if (data.length < 12 || data.toString('ascii', 0, 4) !== 'RIFF' || data.toString('ascii', 8, 12) !== 'WEBP') {
    throw new Error(`Asset ${normFile} is not a valid WebP image`);
  }

  const b64 = data.toString('base64');
  const dataUrl = `data:image/webp;base64,${b64}`;
  // Store each asset exactly once.
  embeddedMap[logicalPath] = dataUrl;
}

if (Object.keys(embeddedMap).length !== 149) {
  throw new Error(`Expected exactly 149 embedded assets, but got ${Object.keys(embeddedMap).length}`);
}

for (const url of requiredUrls) {
  if (!embeddedMap[url]) {
    throw new Error(`Missing embedded mapping for required manifest URL: ${url}`);
  }
}

// 3. Serialize embedded asset map.
const embeddedAssetsScript = `globalThis.ASTRAL_EMBEDDED_ASSETS=${JSON.stringify(embeddedMap)};\n`;

// 4. Resolve imports exactly as the source game does, including transitive dependencies.
// Keep multiline learning text escaped so checkout line endings cannot touch it.
const script = await bundle('app.js', { supported: { 'template-literal': false } });

// 5. Assemble single-file HTML document.
let html = await fs.readFile(path.join(root, 'index.html'), 'utf8');
const fontFile = await fs.readFile(path.join(root, 'assets/fonts/NotoSansKR-ui.woff2'));
const css = (await fs.readFile(path.join(root, 'style.css'), 'utf8')).replace('url(assets/fonts/NotoSansKR-ui.woff2)', () => 'url(data:font/woff2;base64,' + fontFile.toString('base64') + ')');
if (!css.includes('data:font/woff2')) throw new Error('The interface font was not embedded');
html = html.replace('<link rel="stylesheet" href="style.css">', () => `<style>${css}</style>`)
  .replace('<script type="module" src="app.js"></script>', () => `<script>${embeddedAssetsScript}globalThis.ASTRAL_ASSET_ROOT='assets';</script><script>${script}</script>`);

// Verify no raw PNG images leaked into the distribution build.
if (html.includes('data:image/png')) {
  throw new Error('Detected unoptimized PNG data URL in distribution HTML');
}

const htmlBytes = Buffer.byteLength(html, 'utf8');
const maxBytes = 20 * 1024 * 1024; // 20 MiB limit
if (htmlBytes >= maxBytes) {
  throw new Error(`Distribution HTML (${(htmlBytes / 1024 / 1024).toFixed(2)} MiB) exceeds the 20 MiB limit!`);
}

// 6. Produce all offline entry points.
await fs.mkdir(dist, { recursive: true });
await publish('AstralBloom.html', html);
const converter = await fs.readFile(path.join(root, 'tools/save-converter.html'), 'utf8');
const standalone = await bundle('tools/save-converter.js');
await publish('AstralBloomSaveMigrator.html', converter.replace('<!--SCRIPT-->', () => `<script>${standalone}</script>`));
console.log(`Offline game and save converter built (${requiredUrls.size} assets, cache ${assetReport.cache.hit ? 'hit' : 'regenerated'})`);
await import('./lab/build-lab.mjs');
