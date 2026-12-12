import test from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { readSave, convertSave } from '../save.js';
import { PROFILE_VERSION } from '../meta.js';

const old = {
  settings: { mode: 'relaxed', sound: false, hero: 6 }, tutorial: true,
  best: { 'hard-3': 51, 'easy-3': 20, 'normal-1': 9 },
  campaign: {
    version: 2, dreamShards: 2, achievementClaims: ['abyss-0'],
    owned: ['dream'], equipped: ['dream'], unlocks: { 4: '2026-12-12' },
    learning: { total: 12, correct: 11, mistakes: [{ id: 'vocab:1' }], read: [1] },
    costumesOwned: ['night-pajama'], costumesEquipped: { 6: 'night-pajama' },
    tickets: [{ difficulty: 'hard', dungeon: 3 }, { source: 'shop', kind: 'artifact' }],
    claims: { 'week:3': 'hard' }, clears: { '0:0:abyss:0': true, '1:0:abyss:1': true },
    randomDraws: { date: '2026-12-12', count: 2 }
  }
};

test('the converter and storage boundary agree without mutating the source', () => {
  const backup = structuredClone(old);
  const result = convertSave(old);
  assert.deepEqual(result, readSave(old));
  assert.deepEqual(old, backup);
  assert.deepEqual(result.best, { 'hard-5': 51, 'easy-5': 20, 'normal-1': 9 });
  assert.deepEqual(result.settings, { ...old.settings, mode: 'easy' });
  const p = result.campaign;
  assert.equal(p.version, PROFILE_VERSION);
  assert.equal(p.dreamShards, 5);
  assert.deepEqual(p.achievementClaims, ['abyss-0', 'abyss-1']);
  assert.deepEqual(p.claims, { 'week:5': 'hard' });
  assert.deepEqual(p.tickets, [{ difficulty: 'hard', dungeon: 5 }, old.campaign.tickets[1]]);
  for (const key of ['equipped','unlocks','learning','costumesOwned','costumesEquipped','randomDraws','clears']) {
    assert.deepEqual(p[key], old.campaign[key]);
  }
  assert.ok(p.owned.includes('dream'));
  assert.deepEqual(readSave(JSON.parse(JSON.stringify(result))), result);
  assert.equal(readSave({ settings: old.settings }).settings.mode, 'easy');
});

test('v3 keeps the forest at index 3. Current data skips even unclaimed retroactive rewards', () => {
  for (const version of [3, 4, 5, 6, 7, PROFILE_VERSION]) {
    const raw = { ...old, campaign: { ...old.campaign, version } };
    const result = readSave(raw);
    assert.deepEqual(result.best, old.best);
    assert.deepEqual(result.campaign.tickets, old.campaign.tickets);
    assert.deepEqual(result.campaign.claims, old.campaign.claims);
    assert.equal(result.campaign.dreamShards, version < 8 ? 5 : 2);
    if (version === PROFILE_VERSION) assert.strictEqual(convertSave(raw), raw);
  }
  assert.throws(() => readSave({ campaign: { version: PROFILE_VERSION + 1 } }), RangeError);
  assert.throws(() => readSave({ campaign: 'damaged' }), TypeError);
  assert.throws(() => convertSave({ campaign: [] }), TypeError);
  assert.throws(() => convertSave(old.campaign), TypeError);
});

test('CLI writes a separate file and rejects an existing destination', async t => {
  const dir = await mkdtemp(join(tmpdir(), 'astral-'));
  t.after(() => rm(dir, { recursive: true, force: true }));
  const input = join(dir, 'source.json'), output = join(dir, 'converted.json');
  await writeFile(input, JSON.stringify(old));
  const run = dest => execFileSync(process.execPath, [
    fileURLToPath(new URL('../tools/migrate-save.mjs', import.meta.url)), input, dest
  ], { stdio: 'pipe' });
  run(output);
  assert.deepEqual(JSON.parse(await readFile(output)), convertSave(old));
  assert.throws(() => run(input), /EEXIST/);
  assert.deepEqual(JSON.parse(await readFile(input)), old);
});
