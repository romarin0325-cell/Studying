import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {HEROES,HERO,ARTIFACTS} from '../src/content.js';
import {ATTACK_TYPES,heroTags} from '../src/roles.js';
import {oathDeckProblem,OATH_RULES} from '../src/preview/oath.js';

test('every companion card reads as one job and one attack type',()=>{
  const types=Object.values(ATTACK_TYPES);
  for(const h of HEROES){
    const [job,type]=heroTags(h.id);
    assert.equal(type,ATTACK_TYPES[h.shape],h.name);assert.ok(type,h.name);
    assert.ok(job&&job.length<=6&&!job.includes('·'),`${h.name}: ${job}`);
    // The attack type has its own tag, and the rarity names players see are 커먼/레어/슈퍼레어/UR.
    assert.ok(!types.some(t=>job.split(' ').includes(t))&&!job.includes('노멀'),`${h.name}: ${job}`);
  }
});
test('a hop to a second enemy is called a chain everywhere and the prism names each companion it helps',()=>{
  const prism=ARTIFACTS.find(a=>a.id==='prism').text;
  for(const h of HEROES){
    const chains=h.trait.text.includes('연쇄되어');
    if(h.shape==='chain')assert.ok(chains,h.name);
    assert.equal(prism.includes(h.name),chains,h.name);
    assert.doesNotMatch(h.trait.text+h.skill.text,/도탄|튑니다/,h.name);
  }
  assert.doesNotMatch(fs.readFileSync(new URL('../src/app.js',import.meta.url),'utf8'),/도탄/);
});
test('oath records keep the attack types of their own rules version',()=>{
  // Night Rabbit and Lightning Sage counted as two types until v5, so this team was legal only before it.
  const deck=['night_rabbit','lightning_sage','star_boy','underdog','siren'];
  assert.equal(new Set(deck.map(id=>HERO[id].shape)).size,3);
  for(const rules of [1,2,3,4])assert.equal(oathDeckProblem(['shapes'],deck,rules),'');
  assert.match(oathDeckProblem(['shapes'],deck,OATH_RULES),/4종/);assert.match(oathDeckProblem(['shapes'],deck),/4종/);
});
