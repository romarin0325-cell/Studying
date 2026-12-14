import test from 'node:test';
import assert from 'node:assert/strict';
import {josa} from '../src/josa.js';

test('hangul pairs', () => {
  assert.equal(josa('책', '이/가'), '책이');
  assert.equal(josa('나무', '이/가'), '나무가');
  assert.equal(josa('책', '을/를'), '책을');
  assert.equal(josa('나무', '을/를'), '나무를');
  assert.equal(josa('책', '은/는'), '책은');
  assert.equal(josa('나무', '은/는'), '나무는');
  assert.equal(josa('책', '과/와'), '책과');
  assert.equal(josa('나무', '과/와'), '나무와');
  assert.equal(josa('책', '이에요/예요'), '책이에요');
  assert.equal(josa('나무', '이에요/예요'), '나무예요');
});

test('numbers', () => {
  const yes = [0, 1, 3, 6, 7, 8];
  const no = [2, 4, 5, 9];
  for (const n of yes) assert.equal(josa(n, '이/가'), `${n}이`);
  for (const n of no) assert.equal(josa(n, '이/가'), `${n}가`);
  for (const n of [10, 20, 100, 1000, 10000]) assert.equal(josa(n, '이/가'), `${n}이`);
  assert.equal(josa('123', '이/가'), '123이');
});

test('trailing marks', () => {
  const marks = [' ', '\t', '\n', ')', ']', '」', '』', '”', '’', '"', "'", '.', '!', '?'];
  for (const m of marks) {
    assert.equal(josa(`책${m}`, '이/가'), `책${m}이`);
    assert.equal(josa(`나무${m}`, '이/가'), `나무${m}가`);
  }
  assert.equal(josa('책)] .!?', '이/가'), '책)] .!?이');
});

test('empty and other', () => {
  assert.equal(josa('', '이/가'), '가');
  assert.equal(josa('   ', '이/가'), '   가');
  assert.equal(josa(')!?', '이/가'), ')!?가');
  assert.equal(josa('A', '이/가'), 'A가');
  assert.equal(josa('cat', '이/가'), 'cat가');
});
