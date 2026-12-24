// base/ is a copy of the original shooter's combat, art and font. This edition never edits it.
//   node shooter_public/tools/base.mjs          what differs from shooter/ now
//   node shooter_public/tools/base.mjs --sync   copy the original's current files here (then run tests, tempo and build)
import fs from 'node:fs/promises';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..'), base = path.join(root, 'base'), original = path.resolve(root, '../shooter');
export const RECORD = path.join(base, 'ORIGIN.json');
const FILES = ['arsenal', 'art-manifest', 'audio', 'content', 'danmaku', 'engine', 'icons', 'meta', 'music', 'render', 'spells', 'spells-event', 'traits', 'waves'].map(n => n + '.js').concat('style.css');
const FOLDERS = ['generated-assets', 'assets/fonts'];
const text = name => /\.(js|css|json|txt)$/.test(name);
const digest = async file => { const bytes = await fs.readFile(file), clean = text(file) ? Buffer.from(bytes.toString('utf8').replace(/\r\n/g, '\n')) : bytes; return createHash('sha256').update(clean).digest('hex').slice(0, 24); };
const list = async folder => (await fs.readdir(folder, { recursive: true, withFileTypes: true }).catch(() => [])).filter(e => e.isFile()).map(e => path.relative(folder, path.join(e.parentPath, e.name)).replaceAll('\\', '/')).sort();
export async function files(from) { const names = [...FILES]; for (const folder of FOLDERS) names.push(...(await list(path.join(from, folder))).map(n => `${folder}/${n}`)); return names; }
export async function hashes(from) { return Object.fromEntries(await Promise.all((await files(from)).map(async name => [name, await digest(path.join(from, name)).catch(() => null)]))); }

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (process.argv.includes('--sync')) {
    for (const name of await files(original)) { await fs.mkdir(path.dirname(path.join(base, name)), { recursive: true }); await fs.copyFile(path.join(original, name), path.join(base, name)); }
    const theirs = await hashes(original);
    for (const name of await files(base)) if (!(name in theirs)) console.log('원본에는 없는 파일(지우지 않음):', name);
    await fs.writeFile(RECORD, JSON.stringify({ from: 'shooter/', files: await hashes(base) }, null, 1) + '\n');
    console.log('원본의 지금 파일을 옮겼어요. 이어서: npm test, npm run tempo, node build.mjs');
  } else {
    const ours = await hashes(base), theirs = await hashes(original), changed = [...new Set([...Object.keys(ours), ...Object.keys(theirs)])].filter(n => ours[n] !== theirs[n]);
    console.log(changed.length ? `원본과 다른 파일 ${changed.length}개\n${changed.map(n => '  ' + n).join('\n')}` : '원본 슈터와 같아요.');
  }
}
