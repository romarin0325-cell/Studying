// node shooter_public/build.mjs            dist/AstralBloomPublic.html, one file that runs offline
// node shooter_public/build.mjs --web      dist-web/, the small page and hashed files for hosting (docs/WEB_RELEASE.md)
// node shooter_public/build.mjs --check    fails when the committed dist does not match the source (CI does this too)
import fs from 'node:fs/promises';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { createArtUrls } from './base/art-manifest.js';
import { bundle } from './tools/bundle.mjs';
import { RELEASE } from './src/release.js';

const root = path.dirname(fileURLToPath(import.meta.url)), at = (...names) => path.join(root, ...names);
const read = file => fs.readFile(at(file), 'utf8').then(text => text.replace(/\r\n/g, '\n'));
export const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');
const FONT = 'url(assets/fonts/NotoSansKR-ui.woff2)';

// Every picture the manifest can name, read from the copied art. Nothing is drawn or converted here.
export async function pictures() {
  const names = new Set(), walk = value => { if (typeof value === 'string') names.add(value); else if (Array.isArray(value)) value.forEach(walk); };
  for (const [key, value] of Object.entries(createArtUrls('assets'))) if (key !== 'urls') walk(value);
  const files = new Map();
  for (const name of [...names].sort()) {
    const bytes = await fs.readFile(at('base/generated-assets', name.slice('assets/'.length)));
    if (bytes.toString('ascii', 0, 4) !== 'RIFF' || bytes.toString('ascii', 8, 12) !== 'WEBP') throw new Error(`${name} is not a WebP picture`);
    files.set(name, bytes);
  }
  return files;
}
const page = async () => (await read('src/index.html')).replaceAll('<!--NAME-->', RELEASE.title.name);
const styles = async () => `${await read('base/style.css')}\n${await read('src/release.css')}`;

async function single() {
  const art = await pictures(), font = await fs.readFile(at('base/assets/fonts/NotoSansKR-ui.woff2'));
  const css = (await styles()).replace(FONT, () => `url(data:font/woff2;base64,${font.toString('base64')})`);
  const embedded = Object.fromEntries([...art].map(([name, bytes]) => [name, `data:image/webp;base64,${bytes.toString('base64')}`]));
  const html = (await page()).replace('<!--STYLE-->', () => `<style>${css}</style>`)
    .replace('<!--SCRIPT-->', () => `<script>globalThis.ASTRAL_EMBEDDED_ASSETS=${JSON.stringify(embedded)};\nglobalThis.ASTRAL_ASSET_ROOT='assets';</script>`)
    .replace('</body>', () => ''); // the game's own script comes last
  const script = await bundle(at('src/app.js'));
  const out = html.replace('</html>', () => `<script>${script}</script>\n</body>\n</html>`);
  if (Buffer.byteLength(out) >= 20 * 1024 * 1024) throw new Error('The single file has grown past 20 MiB');
  return out;
}

// ---------- the hosted page ----------
export async function releaseConfig(file = process.env.ASTRAL_RELEASE_CONFIG) {
  const config = file ? JSON.parse(await fs.readFile(path.resolve(file), 'utf8')) : {}, keys = ['ranking', 'analytics', 'feedback'];
  if (typeof config !== 'object' || Array.isArray(config) || !Object.entries(config).every(([k, v]) => keys.includes(k) && typeof v === 'boolean')) throw new Error('release.json may hold ranking, analytics and feedback, each true or false');
  return Object.fromEntries(keys.map(k => [k, config[k] === true]));
}
export const HEADERS = {
  'Content-Security-Policy': "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self'; media-src 'self' blob:; connect-src 'self'; object-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  'X-Content-Type-Options': 'nosniff', 'Referrer-Policy': 'no-referrer', 'X-Frame-Options': 'DENY', 'X-Robots-Tag': 'noindex, nofollow',
  'Permissions-Policy': 'camera=(), microphone=(), geolocation=(), payment=(), usb=()'
};
export async function web({ outdir = at('dist-web'), configFile } = {}) {
  const config = await releaseConfig(configFile), files = new Map(), map = {};
  const put = (ext, bytes) => { const buffer = Buffer.from(bytes), name = `assets/${sha256(buffer).slice(0, 20)}.${ext}`; files.set(name, buffer); return name; };
  for (const [name, bytes] of await pictures()) map[name] = './' + put('webp', bytes);
  const font = put('woff2', await fs.readFile(at('base/assets/fonts/NotoSansKR-ui.woff2')));
  const css = put('css', (await styles()).replace(FONT, () => `url(./${font.slice('assets/'.length)})`));
  const app = put('js', await bundle(at('src/app.js'), { minify: true }));
  // Whole addresses: a relative one inside a CSS variable would be looked up beside the stylesheet, not the page.
  const init = put('js', `globalThis.ASTRAL_EMBEDDED_ASSETS=Object.fromEntries(Object.entries(${JSON.stringify(map)}).map(([k,v])=>[k,new URL(v,document.baseURI).href]));globalThis.ASTRAL_ASSET_ROOT='assets';globalThis.__ASTRAL_RELEASE__=${JSON.stringify(config)};`);
  files.set('index.html', Buffer.from((await page()).replace('<!--STYLE-->', `<meta name="robots" content="noindex,nofollow">\n  <link rel="preload" href="./${font}" as="font" type="font/woff2" crossorigin>\n  <link rel="stylesheet" href="./${css}">`).replace('<!--SCRIPT-->', `<script src="./${init}" defer></script><script src="./${app}" defer></script>`)));
  files.set('THIRD_PARTY_NOTICES.txt', Buffer.from('Noto Sans KR, SIL Open Font License 1.1\n\n' + await read('base/assets/fonts/NotoSansKR-OFL.txt')));
  files.set('robots.txt', Buffer.from('User-agent: *\nDisallow: /\n'));
  files.set('404.html', Buffer.from('<!doctype html><html lang="ko"><meta charset="utf-8"><title>페이지 없음</title><p>찾는 페이지가 없어요. <a href="/">게임으로 가기</a></p></html>'));
  files.set('_headers', Buffer.from(`/*\n${Object.entries(HEADERS).map(([k, v]) => `  ${k}: ${v}`).join('\n')}\n  Cache-Control: no-cache\n/assets/*\n  ! Cache-Control\n  Cache-Control: public, max-age=31536000, immutable\n`));
  const buildId = sha256(JSON.stringify([config, [...files].map(([n, b]) => [n, sha256(b)])])).slice(0, 16);
  // Only the shell and hashed files may be here: no source, no maps, no path of the machine that built it.
  for (const [name, bytes] of files) if (/\.(html|js|css)$/.test(name)) { const text = bytes.toString('utf8'), bad = text.match(/sourceMappingURL|\/(?:Users|home)\/[a-z]|[A-Z]:\\Users|github\.com\/[\w-]+\//); if (bad) throw new Error(`${name} holds ${bad[0]}`); }
  await fs.rm(outdir, { recursive: true, force: true });
  for (const [name, bytes] of files) { const file = path.join(outdir, name); await fs.mkdir(path.dirname(file), { recursive: true }); await fs.writeFile(file, bytes); }
  const total = [...files.values()].reduce((n, b) => n + b.length, 0);
  console.log(`Web ${buildId}: ${files.size} files, ${(total / 1048576).toFixed(2)} MiB, page ${(files.get('index.html').length / 1024).toFixed(1)} KiB; ranking ${config.ranking}, analytics ${config.analytics}, feedback ${config.feedback}`);
  return { buildId, files, config, outdir };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (process.argv.includes('--web')) await web();
  else {
    const file = at('dist/AstralBloomPublic.html'), html = await single(), checking = process.argv.includes('--check') || process.env.CI === 'true';
    // CI leaves its own build here, so a stale file can be replaced by the one it made.
    if (process.env.ASTRAL_BUILD_COPY) { await fs.mkdir(path.dirname(path.resolve(process.env.ASTRAL_BUILD_COPY)), { recursive: true }); await fs.writeFile(process.env.ASTRAL_BUILD_COPY, html); }
    if (checking) { if ((await fs.readFile(file, 'utf8').catch(() => '')).replace(/\r\n/g, '\n') !== html) throw new Error('dist/AstralBloomPublic.html is stale. Run node shooter_public/build.mjs and commit the output.'); }
    else { await fs.mkdir(at('dist'), { recursive: true }); await fs.writeFile(file, html); }
    console.log(`Public shooter ${checking ? 'checked' : 'built'}: ${(Buffer.byteLength(html) / 1048576).toFixed(2)} MiB`);
  }
}
