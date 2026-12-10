import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { build } from 'esbuild';
import { coreBundle } from '../card_pixel/game/tools/core-bundle.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const read = file => fs.readFile(path.join(root, file), 'utf8');
async function bundle(name, source, resolveDir) {
  const result = await build({ stdin: { contents: source, resolveDir }, bundle: true, write: false,
    format: 'iife', globalName: name, minify: true, charset: 'utf8', target: 'es2022' });
  return result.outputFiles[0].text;
}

// Each classic game core gets its own window and constants. Neither starts a game or opens storage.
const dreamFiles = ['data', 'logic', 'save', 'card_pool_rules', 'progress_transfer'];
const dream = await Promise.all(dreamFiles.map(name => read('card/game/' + name + '.js')));
const dreamScript = await bundle('DreamMigration', ['const window = {};', ...dream,
  'const { GAME_CONSTANTS, CardPoolRules } = window;',
  await read('card/tools/dream-migration.js'), 'export {convert};'].join('\n'), root);

const sprites = JSON.parse(await read('card_pixel/game/assets/sprites.json'));
const idle = Object.fromEntries(Object.entries(sprites).filter(([file]) => file.endsWith('-idle.png'))
  .map(([file, {kind, facing}]) => [file.slice(0, -4), {kind, facing}]));
const relayScript = await bundle('RelayMigration', [
  'const window = {};', coreBundle(), 'const {GAME_CONSTANTS, RelayCore: migrationCore} = window;',
  'const migrationSprites = ' + JSON.stringify(idle) + ';', await read('card/tools/relay-migration.js')
].join('\n'), path.join(root, 'card/tools'));
const script = [dreamScript, relayScript, await read('card/tools/migrator.js')].join('\n').replace(/<\/script/gi, '<\\/script');
const html = (await read('card/tools/migrator.html')).replace('/*__SCRIPT__*/', () => script);
const out = 'card/dist/CardSaveMigrator.html';
if (process.argv.includes('--check') || process.env.CI === 'true') {
  if ((await read(out)).replace(/\r\n/g, '\n') !== html.replace(/\r\n/g, '\n')) throw new Error('CardSaveMigrator.html을 다시 빌드하세요.');
} else await fs.writeFile(path.join(root, out), html);
console.log(out, Buffer.byteLength(html), 'bytes');
