import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {ROOT, loadContext, lintEntry, lintAll, parseTables, readGlossary, readVoice, parseCsv} from '../scripts/i18n-lint.mjs';

const DOCS = path.join(ROOT, 'docs', 'i18n');
const ctx = loadContext(DOCS);
const rumiLine = [...ctx.worksheets.entries()].find(([, v]) => v.batch === 'B3' && v.speaker === 'rumi');

test('the glossary, voice and worksheet files parse into usable tables', () => {
  assert.ok(ctx.forced.length >= 100, 'forced terms');
  assert.ok(ctx.banned.some(b => b.term === '露出'), 'banned list has 露出');
  assert.equal(ctx.voice.size, 42);
  assert.equal(ctx.voice.get('rumi').first.join(), 'ルミ');
  assert.equal(ctx.voice.get('rumi').second.join(), '兄ちゃん');
  assert.ok(ctx.worksheets.size > 3000, 'worksheet keys');
});

test('every Japanese character in the glossary and voice files is in the font coverage list', () => {
  const text = [fs.readFileSync(path.join(DOCS, 'GLOSSARY_JA.md'), 'utf8'), fs.readFileSync(path.join(DOCS, 'VOICE_JA.md'), 'utf8')].join('');
  const japanese = /[\u3000-\u30FF\u3400-\u9FFF\uFF00-\uFFEF\u2000-\u206F\u2600-\u26FF]/;
  const missing = [...new Set([...text].filter(ch => japanese.test(ch) && !ctx.charset.has(ch)))];
  assert.deepEqual(missing, [], 'characters missing from the subset: ' + missing.join(''));
});

test('a value with a Hangul residue, a banned term and a wrong first person is refused', () => {
  const info = {...rumiLine[1], kind: 'text', speakerId: 'rumi'};
  assert.ok(lintEntry(rumiLine[0], 'ルミは 루미', info, ctx).some(i => i.code === 'hangul'));
  assert.ok(lintEntry(rumiLine[0], '僕はね、ルミの星を見たいな', info, ctx).some(i => i.code === 'first-person'));
  const banned = lintEntry('hero.rumi.name', '露出', {ko: '루미', batch: 'B0', speaker: 'rumi', kind: 'ui'}, ctx);
  assert.ok(banned.some(i => i.code === 'banned'));
});

test('a forced glossary term must appear, and the 별빛 form is kept inside 별빛 서약', () => {
  const info = {ko: '별빛 서약', batch: 'B1', speaker: '시스템', kind: 'ui'};
  assert.ok(lintEntry('k', 'スターライトが光る', info, ctx).some(i => i.code === 'glossary'));
  assert.equal(lintEntry('k', 'スターライトの誓約', info, ctx).filter(i => i.code === 'glossary').length, 0);
});

test('UI text longer than 1.5 times the Korean is refused; a short one passes', () => {
  const info = {ko: '확인', batch: 'B1', speaker: '시스템', kind: 'ui'};
  assert.ok(lintEntry('k', 'とても長い確認ボタンの文言です', info, ctx).some(i => i.code === 'length'));
  assert.equal(lintEntry('k', '確認', info, ctx).filter(i => i.code === 'length').length, 0);
});

test('a key with no Korean worksheet row is an error, and an empty value is skipped', () => {
  const report = lintAll({'no.such.key': 'テスト', 'hero.rumi.name': ''}, ctx);
  assert.equal(report.skipped, 1);
  assert.ok(report.issues.some(i => i.code === 'no-ko'));
});

test('the table, voice and csv readers handle escaped pipes and quoted commas', () => {
  const tables = parseTables('| a | b |\n| --- | --- |\n| x\\|y | 1,2 |');
  assert.equal(tables[0].rows[0].a, 'x|y');
  assert.equal(parseCsv('k,"v,1"\n"a""b",c\n')[1][0], 'a"b');
  assert.equal(readGlossary('| 한국어 | 추천 |\n| --- | --- |\n| 소환(뽑기) | 召喚 |').forced[0].ko, '소환');
  assert.equal(readVoice('| id | 캐릭터 | 一人称 | 주인공 호칭 |\n| --- | --- | --- | --- |\n| x | 테스트 (소년) | 我(われ) | お前(親しい人) |').get('x').first[0], '我');
});

test('a longer glossary phrase consumes the shorter term inside it (동료 소환 requires 配置, not 召喚)', () => {
  const info = {ko: '동료 소환', batch: 'B0', speaker: '시스템', kind: 'ui'};
  assert.equal(lintEntry('hero.santa.role', '仲間の配置', info, ctx).filter(i => i.code === 'glossary').length, 0);
  assert.ok(lintEntry('hero.santa.role', '仲間の召喚', info, ctx).some(i => i.code === 'glossary'));
});

test('quotes inside HTML attributes are markup, not a punctuation error', () => {
  const info = {ko: '<b class="x">루미</b>', batch: 'B1', speaker: '시스템', kind: 'ui'};
  assert.equal(lintEntry('ui.app.L1', '<b class="x">ルミ</b>', info, ctx).filter(i => i.code === 'punct').length, 0);
  assert.ok(lintEntry('ui.app.L2', '「ルミ"です」', {ko: '루미', batch: 'B1', speaker: '시스템', kind: 'ui'}, ctx).some(i => i.code === 'punct'));
});

test('소환 in a battle sentence (웨이브 or 전장) may be placement 配置, the confirmed 동료 소환 term', () => {
  const info = {ko: '소환·합성된 웨이브에는 공격력이 기본의 75%', batch: 'B0', speaker: '시스템', kind: 'ui'};
  const issues = lintEntry('hero.time_ruler.trait.text', '配置・合成されたウェーブでは攻撃力が基本値の75%', info, ctx);
  assert.equal(issues.filter(i => i.code === 'glossary').length, 0);
});

test('소환 in a draw sentence stays 召喚; the battle keys (gift ribbon, twin) must be 配置', () => {
  const glossaryErrors = issues => issues.filter(i => i.code === 'glossary').length;
  const draw = {ko: '소환 확률은 10회마다 올라갑니다.', batch: 'B0', speaker: '시스템', kind: 'ui'};
  assert.equal(glossaryErrors(lintEntry('ui.app.L1416', '召喚確率は10回ごとに上がります。', draw, ctx)), 0);
  assert.ok(glossaryErrors(lintEntry('ui.app.L1416', '配置確率は10回ごとに上がります。', draw, ctx)) > 0, 'the battle form in a draw sentence is refused');
  const ribbon = {ko: '동료를 소환하면 25% 확률로 리본을 단 2성으로 나옵니다.', batch: 'B0', speaker: '시스템', kind: 'ui'};
  assert.equal(glossaryErrors(lintEntry('artifact.gift_ribbon.text', '仲間を配置すると、25%の確率でリボン付きの星2で登場します。', ribbon, ctx)), 0);
  assert.ok(glossaryErrors(lintEntry('artifact.gift_ribbon.text', '仲間を召喚すると、25%の確率でリボン付きの星2で登場します。', ribbon, ctx)) > 0, 'a battle summon in 召喚 is refused');
  const twin = {ko: '필살기 피해가 적중하고 1.5초 뒤 120%로 한 번 더 들어갑니다. 버프와 소환은 반복되지 않습니다.', batch: 'B0', speaker: '시스템', kind: 'ui'};
  assert.equal(glossaryErrors(lintEntry('artifact.twin.text', '必殺技のダメージが命中した1.5秒後、120%のダメージがもう一度入ります。バフと仲間の配置は繰り返されません。', twin, ctx)), 0);
  assert.ok(glossaryErrors(lintEntry('artifact.twin.text', '必殺技のダメージが命中した1.5秒後、120%のダメージがもう一度入ります。バフと召喚は繰り返されません。', twin, ctx)) > 0);
});

test('a long proper name is held for layout review, not refused', () => {
  const info = {ko: '둠', batch: 'B0', speaker: 'doom', kind: 'ui'};
  const issues = lintEntry('hero.doom.name', 'ドゥーム', info, ctx);
  assert.equal(issues.filter(i => i.code === 'length' && i.level === 'error').length, 0);
});
