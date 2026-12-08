import test from 'node:test';
import assert from 'node:assert/strict';
import {createProfile,parseProfile,ProfileStore,SAVE_KEY,validateProfile,command} from '../src/profile.js';
import {createBattle} from '../src/battle.js';
import {serialize} from '../src/combat/engine.js';

const NOW=Date.UTC(2026,11,8,12);
test('historical conversions share one boundary, preserve the source and run once',()=>{
  const old=createProfile(NOW);delete old.schemaRevision;
  delete old.beds;delete old.bedRev;old.garden=11;
  delete old.pity;delete old.weeklyRuns;delete old.weeklyBest;
  delete old.gifts;delete old.basket;delete old.study;delete old.settings.cutin;
  old.daily={day:old.daily.day,combat:true,claimed:['combat','draw']};
  for(const hero of Object.values(old.heroes))delete hero.bondXp;
  const before=structuredClone(old),notes={},moved=parseProfile(old,notes);
  assert.ok(validateProfile(moved));assert.equal(notes.migrated,true);
  assert.deepEqual(old,before,'conversion must not change the input');
  assert.equal(moved.beds.rose,40);assert.equal(moved.dreams,old.dreams);assert.equal(moved.dust,old.dust);
  assert.deepEqual(moved.daily.claimed,['combat']);
  const again={};assert.deepEqual(parseProfile(moved,again),moved);assert.equal(again.migrated,undefined);
  const data=new Map(),store=new ProfileStore({getItem:k=>data.get(k)??null,setItem:(k,v)=>data.set(k,v)},NOW);
  assert.equal(store.import(JSON.stringify(moved)).ok,true);
  assert.deepEqual(JSON.parse(data.get(SAVE_KEY)),moved);
});

test('only an incompatible run is restarted; malformed profiles and future revisions stay rejected',()=>{
  const p=createProfile(NOW);assert.ok(command(p,'begin',{mode:'main',stage:1},NOW).ok);
  p.active.run=serialize(createBattle(p));
  const current=parseProfile(p);assert.equal(current.active.run,p.active.run);
  const bad=structuredClone(p);bad.active.run='{"version":"future"}';
  const notes={},restarted=parseProfile(bad,notes);
  assert.equal(notes.runDropped,true);assert.equal(restarted.active.run,null);
  assert.equal(restarted.active.token,p.active.token);assert.equal(restarted.dreams,p.dreams);
  bad.dreams=-1;assert.equal(parseProfile(bad),null);
  for(const schemaRevision of [2,-1,'1'])assert.equal(parseProfile({...p,schemaRevision}),null);
});

test('unbounded corrupt pre-garden levels fail without a long migration loop',()=>{
  const p=createProfile(NOW);delete p.schemaRevision;delete p.beds;delete p.bedRev;
  p.heroes.star_boy.level=Number.MAX_SAFE_INTEGER;
  assert.equal(parseProfile(p),null);
});

test('new roster entries are added without granting an unearned companion',()=>{
  const p=createProfile(NOW);delete p.schemaRevision;p.cleared=54;delete p.heroes.behemoth;
  const moved=parseProfile(p);assert.ok(moved);assert.equal(moved.heroes.behemoth.owned,false);assert.equal(moved.heroes.behemoth.level,1);
  assert.deepEqual(parseProfile(moved),moved);
});
