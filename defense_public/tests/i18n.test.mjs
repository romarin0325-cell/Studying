import test from 'node:test';
import assert from 'node:assert/strict';
import {createI18n, readLang, writeLang, LANG_KEY} from '../src/i18n.js';
import {josa} from '../src/josa.js';

const memoryStorage = (initial = {}) => {
  const data = {...initial};
  return {getItem: key => (key in data ? data[key] : null), setItem: (key, value) => { data[key] = String(value); }, data};
};

test('Korean is the default and shows the call-site text', () => {
  const i = createI18n({});
  assert.equal(i.lang, 'ko');
  assert.equal(i.t('result.dust', {n: 3}, '별가루 {n}개를 얻었어요'), '별가루 3개를 얻었어요');
});

test('Japanese shows the overlay text, and the Korean text when the overlay is empty', () => {
  const i = createI18n({'result.dust': '星屑を{n}個獲得', 'empty.key': ''});
  i.setLang('ja');
  assert.equal(i.t('result.dust', {n: 3}, '별가루 {n}개를 얻었어요'), '星屑を3個獲得');
  assert.equal(i.t('empty.key', {}, '비어 있음'), '비어 있음');
  assert.equal(i.t('missing.key', {}, '없음'), '없음');
});

test('placeholders with no matching variable stay as written', () => {
  const i = createI18n({'a': '{name}は{n}'});
  i.setLang('ja');
  assert.equal(i.t('a', {name: 'ルミ'}, ''), 'ルミは{n}');
});

test('Japanese skips the Korean particle, Korean keeps it', () => {
  const i = createI18n({});
  assert.equal(i.josa('해바라기', '이/가'), '해바라기가');
  i.setLang('ja');
  assert.equal(i.josa('해바라기', '이/가'), '해바라기');
  assert.equal(josa('해바라기', '이/가'), '해바라기가');
});

test('unknown languages are refused', () => {
  const i = createI18n({});
  assert.throws(() => i.setLang('en'), /Unknown language/);
  assert.throws(() => writeLang('en', memoryStorage()), /Unknown language/);
});

test('the language is read from its own storage key, and a bad value falls back to Korean', () => {
  assert.equal(readLang(memoryStorage()), 'ko');
  assert.equal(readLang(memoryStorage({[LANG_KEY]: 'ja'})), 'ja');
  assert.equal(readLang(memoryStorage({[LANG_KEY]: 'xx'})), 'ko');
  const store = memoryStorage();
  writeLang('ja', store);
  assert.equal(store.data[LANG_KEY], 'ja');
  assert.equal(LANG_KEY, 'astra.star-garden.public.lang.v1');
});
