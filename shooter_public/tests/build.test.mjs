import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import { hashes, RECORD } from '../tools/base.mjs';
import { iga, eul, ro } from '../src/words.js';

const root = new URL('../', import.meta.url), read = name => fs.readFile(new URL(name, root), 'utf8');

test('base/ is exactly what was copied from the original', async () => {
  const { files } = JSON.parse(await fs.readFile(RECORD, 'utf8'));
  assert.deepEqual(await hashes(new URL('base', root).pathname), files, 'base/ is never edited by hand; use tools/base.mjs --sync');
});
test('every letter on the screens is in the font that travels with the page', async () => {
  const { characters, drawnBySystemFont } = JSON.parse(await read('base/assets/fonts/coverage.json')), known = new Set([...characters, ...drawnBySystemFont, '\n', '\r', '\t', '힣' /* only in a pattern */]);
  for (const name of (await fs.readdir(new URL('src', root))).filter(n => /\.(js|html|css)$/.test(n))) {
    const text = (await read('src/' + name)).replace(/^\s*\/\/.*$/gm, '').replace(/\/\*[^]*?\*\//g, ''), missing = [...new Set(text)].filter(ch => !known.has(ch));
    assert.deepEqual(missing, [], name);
  }
});
test('nothing of the lessons, the quizzes or an outside address is in this edition', async () => {
  for (const name of (await fs.readdir(new URL('src', root)))) { const text = await read('src/' + name); assert.ok(!/learning|makeQuestion|tutor|api[_-]?key|https?:\/\//i.test(text), name); }
});
test('Korean particles follow the last sound', () => {
  assert.deepEqual([iga('루나'), iga('자스민'), iga('루나&자스민'), eul('요정의 숲'), eul('해저신전'), eul('어둠'), ro('빛의 신전'), ro('요정의 숲'), ro('천계의 계단'), ro('지크'), ro('일곱 하늘')], ['루나가', '자스민이', '루나&자스민이', '요정의 숲을', '해저신전을', '어둠을', '빛의 신전으로', '요정의 숲으로', '천계의 계단으로', '지크로', '일곱 하늘로']);
});
