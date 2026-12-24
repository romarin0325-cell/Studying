import test from 'node:test';
import assert from 'node:assert/strict';
import {createProfile,parseProfile,validateProfile,command,random} from '../src/profile.js';
import {beginnerState,ftueNext,urChoices,tourOpen,TOUR_IDS,FINAL_BEGINNER_STAGE as F} from '../src/beginner.js';
import {drawRelic,drawCharacter,calendar,lateOpen,combatPower,POWER_RARITY,HOUR} from '../src/economy.js';
import {HERO,HEROES,ARTIFACTS,TUNING,MAIN_STAGES} from '../src/content.js';
import {activeEvent,eventOpen,eventWindow,nextEvent,season} from '../src/preview/season.js';
import {autoDeck,autoRelics,autoTwin,oathDeck,ROLE_FLOOR} from '../src/auto-team.js';
import {POWER_FACTOR} from '../src/power-factor.js';
import {ROLES,ROLE_NEEDS,hasRole} from '../src/roles.js';
import {unlockProfile} from '../src/test-unlock.js';
import {oathDeckProblem} from '../src/preview/oath.js';
import {build} from 'esbuild';
import {runInNewContext} from 'node:vm';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

const now=Date.UTC(2026,10,9),day=24*HOUR;
test('new and legacy saves migrate, and invalid beginner shapes are rejected',()=>{
  for(const legacy of [false,true]){const p=createProfile(now);p.cleared=legacy?3:2;for(const k of ['ftue','beginner','firstTen','eventSeen','eventFlip','trial'])delete p[k];const q=parseProfile(p);assert.equal(q.ftue.legacy,legacy);assert.equal(q.firstTen,legacy);assert.equal(q.beginner===null,legacy);}
  const p=createProfile(now);for(const mutate of [q=>q.ftue.done.push('bad'),q=>q.ftue.seen.push('garden','garden'),q=>q.beginner.did.push('bad'),q=>q.beginner.claimed.push(8),q=>q.beginner.count=0,q=>q.eventSeen='x'.repeat(13),q=>q.trial=true,q=>q.beginner.choice='star_boy']){const q=structuredClone(p);mutate(q);assert.equal(validateProfile(q),false);}
});
test('sprout steps open in order after the preceding step pays, regardless of login days',()=>{
  const p=createProfile(now);assert.equal(ftueNext(p),'lobby');
  assert.equal(command(p,'beginnerClaim',{day:1,kind:'login'},now).ok,false);
  assert.equal(command(p,'beginnerClaim',{day:2},now).ok,false);
  const later=now+10*day;command(p,'tick',{},later);assert.equal(beginnerState(p).count,1);
  assert.equal(beginnerState(p).days[1].unlocked,false);
  p.cleared=1;
  assert.deepEqual(beginnerState(p).days[0],{day:1,big:false,unlocked:true,done:true,claimed:false,claimable:true,task:{id:'clear1',text:'스테이지 1 클리어'},reward:{dreams:600}});
  assert.deepEqual(command(p,'beginnerClaim',{day:1,kind:'ignored'},later),{ok:true,reward:{dreams:600,dust:0,bouquet:0}});
  assert.equal(command(p,'beginnerClaim',{day:1},later).ok,false);
  const state=beginnerState(p);assert.equal(state.count,2);assert.equal(state.days[0].claimed,true);
  assert.equal(state.days[1].unlocked,true);assert.equal(state.days[1].claimable,false);
  command(p,'ftue',{skip:true},later);assert.equal(ftueNext(p),null);
  // Skipping covers the feature tours too: later unlocks still announce themselves but never start a tour.
  assert.equal(p.ftue.skipped,true);assert.deepEqual(p.ftue.tours,[...TOUR_IDS]);
  p.cleared=MAIN_STAGES;for(const id of TOUR_IDS)assert.equal(tourOpen(p,id),false,id);
  assert.equal(validateProfile(p),true);assert.deepEqual(parseProfile(JSON.stringify(p)).ftue,p.ftue);
});
test('successful actions and the final sprout clear complete all seven steps and award a single chosen UR',()=>{
  const p=createProfile(now);p.cleared=F-1;p.dreams=10000;p.dust=10000;p.gifts.candy=1;
  const act=(action,args={})=>command(p,action,args,now),claim=(day,choice)=>act('beginnerClaim',{day,choice});
  assert.equal(act('gift',{id:'missing',gift:'candy'}).ok,false);assert.deepEqual(p.beginner.did,[]);
  assert.ok(act('pet').ok);assert.ok(act('bed',{id:'rose'}).ok);
  assert.ok(act('gift',{id:p.partner,gift:'candy'}).ok);assert.ok(act('draw',{banner:'relic',count:1}).ok);
  assert.deepEqual(beginnerState(p).days.map(d=>[d.task.id,d.reward]),[
    ['clear1',{dreams:600}],['greet',{dreams:2100}],['water',{dreams:100,dust:1000}],
    ['gift',{dreams:400,bouquet:2}],['relic',{dreams:900}],['draft',{dreams:200,dust:1500}],[`clear${F}`,{dreams:200,choice:'UR'}]
  ]);
  for(let day=1;day<=5;day++)assert.ok(claim(day).ok);
  const choice=urChoices(p)[0].id;p.heroes[choice].owned=true;
  assert.equal(claim(6).ok,false);assert.equal(claim(7,choice).ok,false);
  assert.ok(act('begin',{mode:'weekly'}).ok);assert.ok(act('settle',{token:p.active.token,round:0,won:false}).ok);
  assert.equal(claim(6).ok,false,'leaving an unfinished draft cannot complete step 6');
  assert.ok(act('begin',{mode:'weekly'}).ok);
  for(let i=0;i<p.deck.length;i++)assert.ok(act('draft',{index:0}).ok);
  assert.equal(claim(6).ok,false);
  assert.ok(act('settle',{token:p.active.token,round:1,won:false}).ok);
  assert.deepEqual(claim(6).reward,{dreams:200,dust:1500,bouquet:0});
  assert.equal(claim(7,choice).ok,false);
  assert.ok(act('begin',{mode:'main',stage:F}).ok);
  assert.ok(act('settle',{token:p.active.token,round:6,won:true}).ok);
  assert.equal(claim(7).ok,false);assert.equal(claim(7,'star_boy').ok,false);
  assert.deepEqual(claim(7,choice),{ok:true,reward:{dreams:200,dust:0,bouquet:0},hero:{id:choice,fresh:false}});
  assert.equal(p.heroes[choice].copies,1);assert.equal(beginnerState(p).choice,choice);
  assert.equal(claim(7,choice).ok,false);assert.equal(p.beginner.closed,true);assert.equal(beginnerState(p).active,false);assert.ok(parseProfile(p));
});
test('old sprout receipts pay only the missing half and preserve an already chosen UR',()=>{
  const p=createProfile(now);p.cleared=15;
  p.beginner.claimed=[1];p.beginner.tasks=[2];
  const loaded=parseProfile(p);assert.ok(loaded);
  assert.equal(beginnerState(loaded).days[0].claimed,false);
  assert.equal(beginnerState(loaded).days[1].unlocked,false);
  assert.deepEqual(command(loaded,'beginnerClaim',{day:1},now).reward,{dreams:100,dust:0,bouquet:0});
  assert.equal(beginnerState(loaded).days[0].claimed,true);
  assert.deepEqual(command(loaded,'beginnerClaim',{day:2},now).reward,{dreams:2000,dust:0,bouquet:0});
  const choice=urChoices(loaded)[0].id;
  loaded.beginner.claimed=[1,2,3,4,5,6,7];loaded.beginner.tasks=[1,2,3,4,5,6];loaded.beginner.choice=choice;
  loaded.heroes[choice].owned=true;
  const saved=parseProfile(loaded);assert.equal(beginnerState(saved).choice,choice);
  assert.equal(command(saved,'beginnerClaim',{day:7},now).ok,false);
  assert.deepEqual(command(saved,'beginnerClaim',{day:7,choice},now),{ok:true,reward:{dreams:200,dust:0,bouquet:0}});
  assert.equal(saved.heroes[choice].copies,0);assert.equal(saved.beginner.closed,true);
});
test('first ten guarantees SR or UR on the tenth pull when needed, with no pity or luck',()=>{
  const c=calendar(now),high=id=>['SR','UR'].includes(HERO[id].rarity);let forced=false,ordinary=false;
  for(let seed=1;seed<=200;seed++){
    const p=createProfile(now);p.rng=seed;p.pity.normal=7;const q={rng:seed};
    const pull=(state,minSR=false)=>drawCharacter(()=>random(state),false,c.guardian,c.pickup,lateOpen(p.cleared),minSR);
    const firstNine=Array.from({length:9},()=>pull(q)),needsGuarantee=!firstNine.some(high),ordinaryTenth=pull({...q}),tenth=pull(q,needsGuarantee);
    const r=command(p,'draw',{banner:'normal',count:10,first:true},now);assert.equal(r.cost,0);assert.equal(p.dreams,600);assert.equal(p.pity.normal,7);
    assert.deepEqual(r.items.map(x=>x.id),[...firstNine,tenth]);assert.equal(p.rng,q.rng);assert.equal(r.lucky,false);assert.deepEqual(r.bonus,[]);
    assert.ok(r.items.every(x=>x.first));assert.equal(command(p,'draw',{banner:'normal',count:10,first:true},now).ok,false);
    assert.ok(r.items.some(x=>high(x.id)));
    if(!high(ordinaryTenth)){if(needsGuarantee)forced||=high(tenth);else ordinary||=ordinaryTenth===tenth;}
  }
  assert.ok(forced&&ordinary);
});
test('relic luck retains ordinary pull RNG and can award bonus pulls',()=>{
  let bonus=false;for(let seed=1;seed<=100;seed++){const p=createProfile(now);p.dreams=100000;p.rng=seed;const q={rng:seed};let draws=p.relicDraws;const pull=()=>drawRelic(()=>random(q),draws++),expected=Array.from({length:10},pull),lucky=random(q)<.1;
    const r=command(p,'draw',{banner:'relic',count:10},now);assert.deepEqual(r.items.map(x=>x.id),expected);assert.equal(r.lucky,lucky);
    assert.deepEqual(r.bonus.map(x=>x.id),lucky?Array.from({length:10},pull):[]);assert.equal(p.rng,q.rng);assert.equal(p.relicDraws,draws);bonus||=lucky;
  }assert.ok(bonus);
});
test('paid hero draws keep their ten-pull RNG sequence before testing luck',()=>{
  for(const banner of ['normal','season'])for(let seed=1;seed<=40;seed++){
    const p=createProfile(now);p.dreams=100000;p.rng=seed;const q={rng:seed},c=calendar(now),pull=()=>drawCharacter(()=>random(q),banner==='season',c.guardian,c.pickup,lateOpen(p.cleared));
    const expected=Array.from({length:10},pull),lucky=random(q)<.1,result=command(p,'draw',{banner,count:10},now);
    assert.deepEqual(result.items.map(x=>x.id),expected);assert.equal(result.lucky,lucky);assert.deepEqual(result.bonus.map(x=>x.id),lucky?Array.from({length:10},pull):[]);assert.equal(p.rng,q.rng);
  }
});
test('four-hour events always alternate and inactive entries are rejected',()=>{
  const start=Date.parse('2026-11-08T15:00:00Z');
  const span=4*HOUR,twin=start+span,next=twin+span,index=(start+9*HOUR)/span;
  assert.equal(activeEvent(start-1),'twin');assert.equal(activeEvent(start),'oath');assert.equal(activeEvent(twin),'twin');assert.equal(activeEvent(next),'oath');
  assert.equal(activeEvent(start,true),'twin');assert.equal(activeEvent(twin,true),'oath');assert.equal(eventOpen('twin',start),false);assert.equal(eventOpen('both',start),false);
  assert.deepEqual(eventWindow(start),{index,id:`W${index}`,start,end:twin,msLeft:span});assert.equal(eventWindow(twin-1).msLeft,1);
  assert.deepEqual(eventWindow(twin),{index:index+1,id:`W${index+1}`,start:twin,end:next,msLeft:span});
  assert.deepEqual(nextEvent(start+HOUR),{kind:'twin',start:twin});assert.deepEqual(nextEvent(twin+HOUR),{kind:'oath',start:next});
  const p=unlockProfile(createProfile(start));assert.match(command(p,'begin',{mode:'twin'},start).message,/이벤트/);assert.equal(command(p,'begin',{mode:'oath',oaths:[]},start).ok,true);const token=p.active.token;assert.ok(parseProfile(p).active);
  assert.equal(command(p,'settle',{token,round:9,won:true},twin).ok,true);assert.match(command(p,'begin',{mode:'oath',oaths:[]},twin).message,/이벤트/);assert.equal(p.oath.period,season(twin).id);assert.equal(command(p,'twinParty',autoTwin(p),twin).ok,true);assert.equal(command(p,'begin',{mode:'twin',side:'left'},twin).ok,true);
});
test('unlocked trial stays a new profile on load and supports test tools',async()=>{
  const src=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../src'),result=await build({stdin:{contents:"export {createProfile,validateProfile,command,ProfileStore} from './profile.js';",resolveDir:src},bundle:true,write:false,format:'cjs',platform:'node',define:{__GARDEN_UNLOCKED__:'true'}}),compiled={exports:{}};runInNewContext(result.outputFiles[0].text,{module:compiled,structuredClone});const api=compiled.exports,p=api.createProfile(now,{trial:true});assert.equal(p.trial,true);assert.equal(p.cleared,0);assert.equal(api.validateProfile(p),true);
  const storage={getItem:()=>JSON.stringify(p)},store=new api.ProfileStore(storage,now);assert.equal(store.value.cleared,0);
  const q=store.value;assert.equal(q.partner,'great_detective');assert.equal(q.idleAt,now-TUNING.idleHours*HOUR);
  q.cleared=1;api.command(q,'pet',{},now);assert.ok(api.command(q,'beginnerClaim',{day:1},now).ok);const sprout=JSON.stringify(q.beginner);
  q.daily.free=true;assert.equal(api.command(q,'testGrant',{kind:'trial-day'},now).ok,true);assert.equal(JSON.stringify(q.beginner),sprout);assert.equal(q.daily.free,false);assert.equal(q.petDay,'');
  const idleAt=q.idleAt;assert.equal(api.command(q,'testGrant',{kind:'time-hour'},now).ok,true);assert.equal(q.idleAt,idleAt-HOUR);assert.equal(api.validateProfile(q),true);
  assert.equal(api.command(q,'testGrant',{kind:'event-flip'},now).ok,true);assert.equal(q.eventFlip,true);assert.equal(api.command(q,'testGrant',{kind:'ftue-reset'},now).ok,true);
});
test('combat power is one formula; auto formation fills the team roles, then takes power, and keeps equals',()=>{
  const p=createProfile(now),entry=e=>({owned:true,enhance:e});
  for(const [id,e] of Object.entries(p.heroes)){e.owned=HERO[id].rarity!=='UR'||['zeke','luna','jasmine','rumi','venom','cherry_prince'].includes(id);e.enhance={C:8,R:6,SR:2,UR:0}[HERO[id].rarity];}
  assert.deepEqual(POWER_RARITY,{C:1,R:1.2,SR:1.4,UR:1.9});
  // Combat power = 500 x rarity x overall factor x growth. Factors are rough grades with mean 1 inside each rarity.
  for(const h of HEROES){assert.ok(POWER_FACTOR[h.id]>=.8&&POWER_FACTOR[h.id]<=1.2,h.id);assert.ok(Array.isArray(ROLES[h.id]),h.id);}
  for(const r of ['C','R','SR','UR']){const xs=HEROES.filter(h=>h.rarity===r).map(h=>POWER_FACTOR[h.id]);assert.ok(Math.abs(xs.reduce((a,b)=>a+b,0)/xs.length-1)<=.03,r);}
  assert.equal(combatPower('zeke',entry(0)),Math.round(950*POWER_FACTOR.zeke));assert.equal(combatPower('star_boy',entry(0)),Math.round(500*POWER_FACTOR.star_boy));
  // Growth multiplies every companion alike (+8 commons: 735 at factor 1).
  for(const id of ['star_boy','snow_rabbit','siren'])assert.ok(Math.abs(combatPower(id,entry(8))-735*POWER_FACTOR[id])<=1,id);
  // Every role the team needs is covered when an available companion of that role is strong enough.
  const power=id=>combatPower(id,p.heroes[id],p.beds),owned=HEROES.filter(h=>p.heroes[h.id].owned).map(h=>h.id).sort((a,b)=>power(b)-power(a)),floor=ROLE_FLOOR*power(owned[4]),deck=autoDeck(p);
  assert.equal(new Set(deck).size,5);
  for(const role of ROLE_NEEDS)if(owned.some(id=>hasRole(id,role)&&power(id)>=floor))assert.ok(deck.some(id=>hasRole(id,role)),role);
  // A weak companion is never forced in for a role: everything picked is at least the floor.
  assert.ok(deck.every(id=>power(id)>=floor));
  // Fill the five available ranged slots ahead of a stronger pulse companion.
  const two=createProfile(now);for(const e of Object.values(two.heroes))e.owned=false;for(const id of ['zeke','luna','cherry_prince','venom','cinderella','star_boy'])two.heroes[id].owned=true;
  assert.equal(autoDeck(two).includes('zeke'),false);
  // A pick that already matches the team never swaps anyone.
  p.deck=[...deck].reverse();assert.deepEqual([...autoDeck(p)].sort(),[...p.deck].sort());
  const fresh=createProfile(now);assert.deepEqual([...autoDeck(fresh)].sort(),[...fresh.deck].sort());
});
test('Royal Crown is equipped by hand only: no auto button picks it, even as the one relic owned',()=>{
  const p=unlockProfile(createProfile(now)),twin=autoTwin(p);
  assert.ok(!autoRelics(p,{count:99}).includes('royal_crown'));assert.ok(![...twin.left.relics,...twin.right.relics].includes('royal_crown'));
  const only=createProfile(now);only.relics.royal_crown.owned=true;assert.deepEqual(autoRelics(only),[]);
  assert.equal(command(only,'relics',{ids:['royal_crown']},now).ok,true);assert.deepEqual(only.equipped,['royal_crown']);
});
test('auto formation includes dispatched heroes and respects ownership, rarity and oath constraints',()=>{
  const p=unlockProfile(createProfile(now));const ids=autoDeck(p,{size:10});assert.equal(ids.length,10);assert.equal(autoDeck(p,{exclude:[ids[0]]}).includes(ids[0]),false);p.dispatches=[{hero:ids[0]}];assert.deepEqual(autoDeck(p,{size:10}),ids);assert.equal(autoDeck(p,{allow:id=>HERO[id].rarity==='C'}).every(id=>HERO[id].rarity==='C'),true);
  const twin=autoTwin(p);assert.equal(new Set([...twin.left.deck,...twin.right.deck]).size,10);assert.equal(new Set([...twin.left.relics,...twin.right.relics]).size,6);assert.equal(autoRelics(p).length,3);
  for(const rules of [['lowstar'],['crownless','nobeam','shapes'],['rabbits','shapes']]){const deck=oathDeck(p,rules);assert.ok(deck);assert.equal(oathDeckProblem(rules,deck),'');}p.heroes.night_rabbit.owned=false;assert.equal(oathDeck(p,['rabbits']),null);
});
