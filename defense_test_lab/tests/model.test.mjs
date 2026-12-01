import test from 'node:test';
import assert from 'node:assert/strict';
import {HEROES,EXPECTED_EXPANSION_IDS,CONDITIONS,STATES,buildEvidence,measureHero} from '../src/model.js';
import {verdictIndex} from '../src/verdicts.js';

const byId=Object.fromEntries(HEROES.map(h=>[h.id,h]));
const states=id=>Object.fromEntries(STATES.map(key=>[key,measureHero(byId[id],key)]));
let evidence;const getEvidence=()=>evidence??=buildEvidence();

test('full-roster contract and every expansion condition are explicit',()=>{
  assert.equal(HEROES.length,58);assert.equal(EXPECTED_EXPANSION_IDS.length,16);
  assert.deepEqual(Object.keys(CONDITIONS).sort(),[...EXPECTED_EXPANSION_IDS].sort());
});

test('conditional fixtures expose off, representative and max states',()=>{
  const deep=states('deep_lord');assert.ok(deep.representative.normalDps>deep.off.normalDps*1.5);assert.ok(deep.representative.skill.value>deep.off.skill.value*2);
  const skull=states('skull_dragon');assert.ok(skull.representative.normalDps>skull.off.normalDps*1.7);
  const gale=states('sylphid');assert.ok(gale.representative.normalDps>gale.off.normalDps*1.4);
  // Gumiho must be in its own same-rarity deck, otherwise the cast is refused and the skill reads 0.
  const gumiho=states('gumiho');assert.ok(gumiho.representative.skill.ok);assert.ok(gumiho.max.skill.value>gumiho.representative.skill.value);assert.ok(gumiho.representative.skill.value>gumiho.off.skill.value);
});

test('kill, merge and boss-reaction conditions run through the real engine paths',()=>{
  const mimic=states('mimic');
  assert.deepEqual([mimic.off.event.gold,mimic.representative.event.gold,mimic.max.event.gold],[0,5,10]);assert.equal(mimic.representative.event.kills,5);
  const marsh=states('marshmallow');
  assert.equal(marsh.off.event,null);assert.ok(marsh.representative.event.rate>.4&&marsh.representative.event.rate<.6);
  assert.equal(marsh.max.event.fired,true);assert.ok(marsh.max.normalDps>marsh.off.normalDps,'sunBless speeds Marshmallow up too');assert.ok(marsh.max.event.triggeredWindow>0);
  const librarian=states('silent_librarian');
  assert.equal(librarian.representative.event,null);assert.equal(librarian.max.event.merged,true);assert.ok(librarian.max.event.damage>0);
  const tail=states('blessing_tail');
  assert.equal(tail.max.event.merged,true);assert.ok(tail.max.event.marked>0);assert.ok(tail.max.skill.value>tail.off.skill.value,'merge divine alone boosts the skill');
  const dancer=states('crystal_dancer');
  assert.ok(dancer.max.event.ripostes>=1);assert.ok(dancer.max.event.bossStun>0);assert.equal(dancer.max.event.selfDisabled,0);assert.ok(dancer.max.event.damagePerRiposte>0);
});

test('support formation follows the selected condition and disappears when it is off',()=>{
  for(const id of ['victoria','mad_scientist']){
    const m=states(id);
    assert.equal(m.off.team.placement,0,`${id} off`);assert.equal(m.off.team.beneficiaries,0);
    assert.equal(m.representative.team.beneficiaries,3);assert.equal(m.max.team.beneficiaries,4);
    assert.ok(m.max.team.placement>m.representative.team.placement);
  }
  const angel=states('archangel');assert.equal(angel.off.team.protection,0);assert.ok(angel.representative.team.protection>0);assert.ok(angel.max.team.protection>angel.representative.team.protection);
  const victoria=measureHero(byId.victoria,'representative');assert.equal(victoria.team.delay,5);assert.ok(victoria.team.skillPeak>1);
});

test('status utility comes from what a hero applied, not from statuses its text only mentions',()=>{
  const rows=new Map(getEvidence().rows.map(r=>[r.hero.id,r.hero]));
  assert.deepEqual(rows.get('ancient_soul').skillUtility,[],'"…은 유지됩니다" is not an application');
  assert.ok(!rows.get('mad_scientist').skillUtility.includes('기절'));
  assert.ok(rows.get('sakura').traitUtility.includes('화상')&&rows.get('sakura').traitUtility.includes('성광'));
});

test('complete upgrades need every axis; damage-only wins stay a separate class',()=>{
  const ev=getEvidence(),cmp=new Map(ev.comparisons.map(c=>[c.id,c])),peer=(id,part,other)=>cmp.get(id)[`${part}Peers`].find(p=>p.id===other);
  assert.equal(ev.comparisons.length,58,'every row has a comparison, so the full-roster view can render');
  const ash=peer('marshmallow','attack','ash');
  assert.equal(ash.verdict,'budget');for(const axis of ['사거리','반경','단일 DPS'])assert.ok(ash.weaker.includes(axis),axis);
  const dragon=peer('ancient_soul','attack','red_dragon');
  assert.equal(dragon.verdict,'budget');assert.ok(dragon.weaker.includes('사거리')&&dragon.weaker.includes('반경'));
  assert.equal(peer('ancient_soul','attack','jasmine').verdict,'complete');
  // A unique effect the subject lacks (Santa's kill gold) blocks a complete verdict.
  assert.ok(peer('ancient_soul','attack','santa').missing.includes('처치 골드'));
  // Conditional skills that only win under their condition are not complete upgrades.
  assert.notEqual(peer('deep_lord','skill','lightning_sage').verdict,'complete');
  const index=verdictIndex(ev);
  assert.deepEqual(index.get('jasmine').dominatedBy,[{id:'ancient_soul',part:'attack'}]);
});
