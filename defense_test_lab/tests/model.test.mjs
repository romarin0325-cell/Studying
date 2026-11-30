import test from 'node:test';
import assert from 'node:assert/strict';
import {HEROES,EXPECTED_EXPANSION_IDS,CONDITIONS,buildEvidence,measureHero} from '../src/model.js';

test('full-roster contract and every expansion condition are explicit',()=>{
  assert.equal(HEROES.length,58);assert.equal(EXPECTED_EXPANSION_IDS.length,16);
  assert.deepEqual(Object.keys(CONDITIONS).sort(),[...EXPECTED_EXPANSION_IDS].sort());
});

test('conditional fixtures expose off, representative and max states',()=>{
  const byId=Object.fromEntries(HEROES.map(h=>[h.id,h]));
  const deepOff=measureHero(byId.deep_lord,'off'),deepOn=measureHero(byId.deep_lord,'representative');
  assert.ok(deepOn.normalDps>deepOff.normalDps*1.5);assert.ok(deepOn.skillValue>deepOff.skillValue*2);
  const skullOff=measureHero(byId.skull_dragon,'off'),skullOn=measureHero(byId.skull_dragon,'representative');
  assert.ok(skullOn.normalDps>skullOff.normalDps*1.7);
  const galeOff=measureHero(byId.sylphid,'off'),galeOn=measureHero(byId.sylphid,'representative');
  assert.ok(galeOn.normalDps>galeOff.normalDps*1.4);
});

test('team support is measured separately from personal damage',()=>{
  const byId=Object.fromEntries(HEROES.map(h=>[h.id,h]));
  const victoria=measureHero(byId.victoria,'representative');
  const scientist=measureHero(byId.mad_scientist,'representative');
  assert.ok(victoria.team.placement>.15);assert.ok(victoria.team.skill>.5);assert.equal(victoria.team.delay,5.05);
  assert.ok(scientist.team.placement>.1);assert.equal(scientist.team.skill,0);
});

test('evidence compares attack and skill peers with rarity budgets',()=>{
  const evidence=buildEvidence();assert.equal(evidence.rows.length,58);assert.equal(evidence.comparisons.length,16);
  const ancient=evidence.comparisons.find(x=>x.id==='ancient_soul');
  assert.ok(ancient.attackPeers.some(x=>x.id==='jasmine'));
  assert.equal(evidence.method.budgets.UR,1.5);
});
