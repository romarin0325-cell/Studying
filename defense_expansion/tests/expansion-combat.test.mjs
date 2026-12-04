import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import * as E from '../src/combat/engine.js';
import {DEFAULT_DECK,HERO} from '../src/content.js';
import {EXPANSION_IDS} from '../src/expansion-companions.js';
import {playerAutoPlay,smartAutoPlay} from '../src/smart-auto.js';

function close(actual,expected,label='numeric contract',epsilon=1e-8){
  assert.ok(Math.abs(actual-expected)<=epsilon*Math.max(1,Math.abs(expected)),`${label}: ${actual} != ${expected}`);
}

function arena(placements,{seed=1234,deck=null,artifacts=[],oaths=[]}={}){
  const ids=[...new Set(placements.map(p=>p.hero))];
  const chosen=deck||[...ids,...DEFAULT_DECK.filter(id=>!ids.includes(id))].slice(0,5);
  const s=E.newRun({deck:chosen,seed,crit:null,artifacts,oaths}),template=s.board.find(Boolean);
  s.board.fill(null);s.events=[];s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=1e6;
  for(const p of placements)s.board[p.index]={
    ...template,uid:s.nextId++,hero:p.hero,rank:p.rank||1,birthWave:s.wave,born:0,
    cooldown:100,windup:0,target:null,attacks:p.attacks||0,harvest:12,disabled:0,
    stunWard:0,riposteAt:0,priority:E.targetingLocked(p.hero)?'random':HERO[p.hero].bossDamage||HERO[p.hero].bossPriority?'boss':'first',
  };
  return s;
}

function enemiesFor(s,specs){
  s.queue=specs.map(p=>({kind:p.kind||'grunt',hp:p.hp||1e6}));
  for(let i=0;i<specs.length;i++){s.spawnIn=0;E.step(s,.001);}
  for(const [i,e] of s.enemies.entries())Object.assign(e,{progress:specs[i].progress??1200,speed:0,skillIn:1e6,shield:0});
  s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=1e6;return s.enemies;
}

function launch(s,u){
  u.cooldown=0;u.windup=0;u.target=null;u.disabled=0;
  for(let i=0;i<8;i++){E.step(s,.05);const shot=s.shots.find(x=>x.source===u.uid&&x.proc!==false);if(shot){u.cooldown=100;return shot;}}
  assert.fail('no basic attack from '+u.hero);
}

function land(s,shot){shot.life=.001;E.step(s,.001);}
function addStatus(s,e,type,{amount=1,duration=8,power=20}={}){e.statusEffects.push({type,source:`test:${type}:${s.nextId++}`,owner:null,amount,until:s.time+duration,...(type==='poison'?{power}:{})});}
function addSlow(s,e,amount=.2,duration=8){e.slowEffects.push({source:`test:slow:${s.nextId++}`,owner:null,amount,until:s.time+duration});}

const advance=(s,seconds)=>{for(let i=0;i<Math.round(seconds/.05);i++)E.step(s,.05);};
const ready=(s,id)=>{s.gauge=120;assert.equal(E.cast(s,id).ok,true,id);return s.events.findLast(e=>e.type==='skill'&&e.hero===id);};
const status=(e,type,owner)=>e.statusEffects.find(effect=>effect.type===type&&effect.owner===owner);

test('Ancient Soul pierces with ordinary burn and divine, and Soul Harvest starts at 4×',()=>{
  const s=arena([{hero:'ancient_soul',index:14}]),u=s.board[14],h=HERO.ancient_soul;
  const [target,inline,off]=enemiesFor(s,[{progress:863},{progress:871},{progress:893}]);
  assert.deepEqual([h.shape,h.radius,h.range,h.damage,h.interval],['beam',24,520,54,1.5]);
  const shot=launch(s,u);shot.target=target.uid;land(s,shot);
  for(const e of [target,inline]){
    close(e.maxHp-e.hp,shot.damage);
    close(e.burnTime,4);close(e.divineTime,7);
    close(status(e,'burn',u.hero).amount,shot.damage*E.BURN.attack);
  }
  assert.equal(off.hp,off.maxHp);assert.equal(off.burnTime,0);assert.equal(off.divineTime,0);
  const follow=launch(s,u);follow.target=target.uid;const hp=target.hp;s.events=[];land(s,follow);
  assert.equal(s.events.find(e=>e.type==='hit'&&e.uid===target.uid).damage,follow.damage,'no marked basic bonus');
  assert.ok(target.hp<hp);
  const before=s.enemies.map(e=>e.hp),receipt=ready(s,u.hero),base=E.combatStats(s,u).damage;
  assert.equal(receipt.targets.find(p=>p.uid===off.uid).factor,4);
  close(before[2]-off.hp,base*4);close(before[0]-target.hp,base*7);
  assert.ok(target.burnTime>0&&target.divineTime>0);
  assert.ok(E.restore(E.serialize(s)));
});

test('Victoria command uses training, enhancement and the highest rank in either line',()=>{
  const s=arena([{hero:'victoria',index:10},{hero:'victoria',index:2,rank:3},
    {hero:'behemoth',index:12},{hero:'star_boy',index:14},{hero:'doom',index:6}],{artifacts:['guild'],oaths:['scatter']});
  s.upgrades.victoria=2;s.meta.victoria={special:1.5};
  const power=(.12+.02*2)*1.5*1.4,speed=(.10+.015*2)*1.5*1.4;
  const beast=s.board[12],row=s.board[14],diagonal=s.board[6],guild=1+E.RELIC_VALUES.guild.power;
  assert.equal(s.oathMods.aura,.5);
  assert.ok(E.supportAura(s,12));assert.ok(E.supportAura(s,14));assert.ok(!E.supportAura(s,6));
  close(E.combatStats(s,beast).damage,E.power(s,beast)*(1+power*2*.5)*guild);
  close(E.combatStats(s,beast).cooldown,HERO.behemoth.interval/(1+speed*2*.5));
  close(E.combatStats(s,row).damage,E.power(s,row)*(1+.16*1.5*.5)*guild);
  close(E.combatStats(s,diagonal).damage,E.power(s,diagonal));
  assert.match(E.trainingBonus('victoria',2),/16%.*13%/);
  assert.deepEqual(E.liveTraitTokens(s,s.board[2]),[['12%','33.6%'],['10%','27.3%']]);
  assert.match(E.givenEffects(s,s.board[2],2)[0],/33.6%.*27.3%/);
  s.board[2].cursed=true;
  close(E.combatStats(s,beast).damage,E.power(s,beast)*(1+.16*1.5)*guild);
});

test('Sakura fourth hit applies strong burn and exposure, and Blazing Seal only stuns',()=>{
  const s=arena([{hero:'sakura',index:12,attacks:3}]),u=s.board[12];
  const [target,near,far]=enemiesFor(s,[{progress:1200},{progress:1270},{progress:1450}]);
  const shot=launch(s,u);shot.target=target.uid;land(s,shot);
  for(const e of [target,near]){
    close(e.burnTime,7);close(e.exposeTime,7);close(e.exposed,.10);assert.equal(e.divine,0);
    close(status(e,'burn',u.hero).amount,shot.damage*E.BURN.skill);
  }
  assert.equal(far.burnTime,0);assert.equal(far.exposeTime,0);
  const before=s.enemies.map(e=>e.hp),receipt=ready(s,u.hero),base=E.combatStats(s,u).damage;
  for(const [i,e] of [target,near].entries()){
    close(before[i]-e.hp,base*8*1.10);close(e.stun,2);
    assert.equal(e.statusEffects.filter(x=>x.type==='burn').length,1);
  }
  assert.equal(far.stun,0);assert.equal(far.hp,before[2]);assert.ok(receipt.targets.every(p=>p.stunned));
  assert.ok(E.restore(E.serialize(s)));
  const fresh=arena([{hero:'sakura',index:12,rank:3}]),[plain,boss]=enemiesFor(fresh,[{}, {kind:'boss',progress:1220}]);
  boss.boss='love_iris';fresh.meta.sakura={special:1.5};
  assert.ok(E.castPreview(fresh,'sakura').lines.join(' ').includes('피해를 주고 3.6초간(보스'+String.fromCharCode(160)+'1.8초) 기절'));
  ready(fresh,'sakura');
  close(plain.maxHp-plain.hp,E.combatStats(fresh,fresh.board[12]).damage*8);
  close(plain.stun,3.6);close(boss.stun,1.8);
  assert.equal(plain.burnTime,0);assert.equal(boss.burnTime,0);
  assert.ok(E.castPreview(fresh,'sakura').lines.at(-1).includes('(보스'+String.fromCharCode(160)+'0.9초)'));
});

test('Gumiho rolls nine foxfires with replacement, using the run RNG and skipping defeated targets',()=>{
  const solo=arena([{hero:'gumiho',index:12}],{deck:['dainichi_nyorai','gumiho','archangel','sylphid','storm_sage']});
  const [boss]=enemiesFor(solo,[{kind:'boss'}]);
  close(E.personalTrait(solo,solo.board[12]).damageMultiplier,2);
  const base=E.combatStats(solo,solo.board[12]).damage;
  addStatus(solo,boss,'burn',{amount:5});addStatus(solo,boss,'divine');
  const hit=ready(solo,'gumiho');
  assert.deepEqual(hit.foxShots.map(p=>p.uid),Array(9).fill(boss.uid));close(boss.maxHp-boss.hp,base*2*9);
  assert.ok(boss.burnTime>0&&boss.divineTime>0);
  solo.deck[4]='star_boy';close(E.personalTrait(solo,solo.board[12]).damageMultiplier,1);

  const s=arena([{hero:'gumiho',index:12}]),foes=enemiesFor(s,[{hp:1},{},{},{}]),before=E.serialize(s);
  s.gauge=120;const rng={rng:s.rng},pool=[...foes],expected=[];
  for(let i=0;i<9;i++){
    const index=Math.floor(E.random(rng)*pool.length),e=pool[index];expected.push(e.uid);
    if(e===foes[0])pool.splice(index,1);
  }
  assert.ok(expected.includes(foes[0].uid));
  assert.deepEqual(ready(s,'gumiho').foxShots.map(p=>p.uid),expected);assert.equal(s.rng,rng.rng);
  assert.deepEqual(ready(E.restore(before),'gumiho').foxShots.map(p=>p.uid),expected);
});

test('Archangel pierces for 1.5× against divine targets, and Sanctuary dispels and wards allies',()=>{
  const s=arena([{hero:'archangel',index:14},{hero:'star_boy',index:13},{hero:'siren',index:4}]);
  const [plain,marked]=enemiesFor(s,[{progress:863},{progress:871}]),u=s.board[14],ally=s.board[13];
  addStatus(s,marked,'divine');
  const shot=launch(s,u);shot.target=plain.uid;land(s,shot);
  close(plain.maxHp-plain.hp,shot.damage);close(marked.maxHp-marked.hp,shot.damage*1.5);
  assert.equal(plain.divine,0);assert.equal(marked.divine,1);
  assert.equal(E.supportAura(s,13),false);assert.deepEqual(E.givenEffects(s,u,14),[]);
  marked.statusEffects=[];
  ally.disabled=4;ally.cursed=true;s.board[4].disabled=2;
  const receipt=ready(s,'archangel');
  assert.equal(receipt.support,false);
  assert.deepEqual(receipt.freed,[4,13].map(i=>({...E.cellPoint(i),uid:s.board[i].uid})));
  assert.deepEqual(receipt.allies.map(p=>p.uid),s.board.filter(Boolean).map(a=>a.uid));
  assert.ok(receipt.targets.every(p=>s.enemies.some(e=>e.uid===p.uid)));
  assert.equal(ally.disabled,0);assert.equal(ally.cursed,false);close(plain.divineTime,6);close(s.buffs.sanctuary,8);
  assert.equal(E.restore(E.serialize(s)).board[13].stunWardSource,'archangel');
  assert.equal(E.stunUnit(s,13,2),false);assert.equal(s.events.at(-1).hero,'archangel');
  assert.equal(E.stunUnit(s,13,2),true);E.step(s,.05);close(ally.disabled,1.95);
});

test('Succubus fourth hit stuns and slows without moving the target',()=>{
  for(const kind of ['grunt','boss']){
    const s=arena([{hero:'succubus',index:12,attacks:2,rank:3}]),[e]=enemiesFor(s,[{kind}]),u=s.board[12],progress=e.progress;
    if(e.boss)e.boss='love_iris';
    s.meta.succubus={special:1.5};
    land(s,launch(s,u));assert.equal(e.stun,0);assert.equal(e.slowTime,0);
    land(s,launch(s,u));
    // The slow follows the shared enhancement rule like every other slow (0.35 x rank 3 control 1.2 x enhancement 1.5).
    close(e.stun,kind==='boss'?1.2:2.4);close(e.slow,.63);close(e.slowTime,5);close(e.progress,progress);
    assert.deepEqual(E.liveTraitTokens(s,u),[['2초','2.4초'],['35%','63%']]);
  }
});

test('Skull Dragon gains only 50% in solitude, and saved recoil lasts through the current wave',()=>{
  const s=arena([{hero:'skull_dragon',index:12},{hero:'star_boy',index:0}]);
  const [target]=enemiesFor(s,[{}]),u=s.board[12];
  close(E.combatStats(s,u).damage,45*1.5);close(E.combatStats(s,u).radius,92);
  assert.ok(E.move(s,0,11).ok);close(E.combatStats(s,u).damage,45);
  close(E.combatStats(s,u).radius,92);assert.ok(E.move(s,11,0).ok);
  assert.equal(E.unitStunned(E.restore(E.serialize(s)).board[12]),false,'older save has no recoil flag');
  ready(s,'skull_dragon');close(target.maxHp-target.hp,45*1.5*14);assert.ok(E.unitStunned(u));
  const restored=E.restore(E.serialize(s));assert.ok(restored);const dragon=restored.board[12];
  dragon.cooldown=0;advance(restored,5);assert.ok(E.unitStunned(dragon));assert.equal(dragon.attacks,0);
  restored.queue=[];restored.enemies=[];E.step(restored,.05);
  assert.equal(restored.phase,'reward');assert.equal(E.unitStunned(dragon),false);
  assert.ok(E.chooseReward(restored,restored.reward[0]).ok);advance(restored,2.4);
  assert.equal(restored.wave,2);assert.ok(dragon.attacks>0);
  const bad=JSON.parse(E.serialize(s));bad.board[12].waveStun='true';assert.equal(E.restore(bad),null);
});

test('Skull Breath recoil respects Cure Master and Sanctuary ward protection',()=>{
  const guarded=arena([{hero:'skull_dragon',index:12},{hero:'cure_master',index:13}]);enemiesFor(guarded,[{}]);
  assert.equal(E.castPreview(guarded,'skull_dragon').lines.at(-1),'시전한 스컬드래곤이 이번 웨이브가 끝날 때까지 기절합니다.','protection is stated by its source, as for Toffee Apple and Underdog');
  ready(guarded,'skull_dragon');assert.equal(E.unitStunned(guarded.board[12]),false);
  const warded=arena([{hero:'skull_dragon',index:12},{hero:'archangel',index:13}]);enemiesFor(warded,[{}]);
  ready(warded,'archangel');ready(warded,'skull_dragon');
  assert.equal(warded.board[12].stunWard,0);assert.equal(E.unitStunned(warded.board[12]),false);
  ready(warded,'skull_dragon');assert.ok(E.unitStunned(warded.board[12]));
  assert.deepEqual(ready(warded,'archangel').freed,[{...E.cellPoint(12),uid:warded.board[12].uid}]);
  assert.equal(E.unitStunned(warded.board[12]),false);
});

test('Scientist aura uses the highest uncursed adjacent source and locks the whole hero',()=>{
  const s=arena([{hero:'mad_scientist',index:11},{hero:'mad_scientist',index:13,rank:3},
    {hero:'star_boy',index:12},{hero:'star_boy',index:24,rank:3},{hero:'siren',index:20}]);
  s.upgrades.mad_scientist=2;s.meta.mad_scientist={special:1.5};enemiesFor(s,[{}]);
  const u=s.board[12],stats=()=>E.combatStats(s,u);
  close(stats().damage,E.power(s,u)*(1+.31*1.5*1.4));close(stats().cooldown,HERO.star_boy.interval/(1+.19*1.5*1.4));
  assert.match(E.trainingBonus('mad_scientist',2),/31%.*19%/);
  assert.deepEqual(E.liveTraitTokens(s,s.board[13]),[['25%','65.1%'],['15%','39.9%']]);
  assert.equal(E.bestUnit(s,'star_boy'),s.board[24]);assert.equal(E.castLock(s,'star_boy').kind,'experiment');
  s.gauge=120;const before=E.serialize(s);assert.equal(E.cast(s,'star_boy').kind,'experiment');assert.equal(E.serialize(s),before);
  s.board[13].cursed=true;close(stats().damage,E.power(s,u)*(1+.31*1.5));
  s.board[11].cursed=true;close(stats().damage,E.power(s,u));assert.equal(E.castLock(s,'star_boy'),null);
  assert.equal(E.supportAura(s,12),false);
});

test('Scientist lock survives moves and saves, then expires exactly three seconds after exit',()=>{
  const s=arena([{hero:'mad_scientist',index:11},{hero:'star_boy',index:12},{hero:'siren',index:24}]);
  enemiesFor(s,[{}]);advance(s,4);
  assert.equal(E.castLock(E.restore(E.serialize(s)),'star_boy').inAura,true);
  assert.ok(E.move(s,11,0).ok);assert.equal(E.castLock(s,'star_boy').remaining,3);
  const restored=E.restore(E.serialize(s));assert.ok(restored);advance(restored,2.95);
  close(E.castLock(restored,'star_boy').remaining,.05);
  assert.ok(E.move(restored,12,13).ok);advance(restored,.05);assert.equal(E.castLock(restored,'star_boy'),null);
  ready(restored,'star_boy');
  const bad=JSON.parse(E.serialize(s));bad.board[12].experimentUntil=s.time+4;assert.equal(E.restore(bad),null);
});

test('a boss curse removes the Scientist aura and leaves only the existing recipients’ cooldown',()=>{
  const s=arena([{hero:'mad_scientist',index:11},{hero:'star_boy',index:12}]);
  const [boss]=enemiesFor(s,[{kind:'boss'}]);boss.boss='curse_iris';boss.skillIn=0;s.rng=1;
  assert.equal(E.castLock(s,'star_boy').inAura,true);
  E.step(s,.05);assert.equal(s.board[11].cursed,true);assert.equal(E.supportAura(s,12),false);
  const lock=E.castLock(s,'star_boy');assert.equal(lock.inAura,undefined);close(lock.remaining,3);
  advance(s,3);assert.equal(E.castLock(s,'star_boy'),null);
});

test('both auto modes skip a locked ultimate and cast an available one',()=>{
  for(const autoplay of [playerAutoPlay,smartAutoPlay]){
    const s=arena([{hero:'mad_scientist',index:11},{hero:'star_boy',index:12,rank:5},{hero:'siren',index:24}]);
    enemiesFor(s,[{}]);s.gauge=120;
    assert.ok(E.castLock(s,'star_boy'));autoplay(s);assert.equal(s.stats.skills,1);
    assert.equal(s.events.find(e=>e.type==='skill').hero,'siren');
  }
});

test('Blessing Tail merges into map-wide divine and deals 6× or 12× without adding divine',()=>{
  const s=arena([{hero:'blessing_tail',index:14},{hero:'rumi',index:13}]);
  const [target,far,plain]=enemiesFor(s,[{progress:863},{progress:50},{progress:1800}]),u=s.board[14];
  assert.deepEqual([HERO.blessing_tail.damage,HERO.blessing_tail.interval],[26,1.05]);
  const shot=launch(s,u);shot.target=target.uid;land(s,shot);assert.equal(target.divine,0);
  assert.ok(E.move(s,14,13).merged);assert.equal(s.board[13].hero,'blessing_tail');
  for(const e of [target,far,plain]){assert.equal(e.divine,1);close(e.divineTime,8);}
  assert.deepEqual(s.events.find(e=>e.type==='mergeStatus').targets.map(p=>p.uid),[target.uid,far.uid,plain.uid]);
  plain.statusEffects=[];const base=E.combatStats(s,s.board[13]).damage,hps=s.enemies.map(e=>e.hp);
  ready(s,'blessing_tail');close(hps[0]-target.hp,base*12);close(hps[1]-far.hp,base*12);close(hps[2]-plain.hp,base*6);
  assert.equal(plain.divine,0);assert.equal(target.divine,1);
});

test('Marshmallow pierces with four-second burn and keeps its seeded merge blessing',()=>{
  const s=arena([{hero:'marshmallow',index:14},{hero:'marshmallow',index:13}]);
  const [target,inline,off]=enemiesFor(s,[{progress:863},{progress:873},{progress:875}]);
  const h=HERO.marshmallow;assert.deepEqual([h.shape,h.radius,h.damage,h.interval],['beam',22,20,.9]);
  const shot=launch(s,s.board[14]);shot.target=target.uid;land(s,shot);
  for(const e of [target,inline]){close(e.maxHp-e.hp,shot.damage);close(e.burnTime,4);close(status(e,'burn',h.id).amount,shot.damage*E.BURN.attack);}
  assert.equal(off.hp,off.maxHp);assert.equal(off.burnTime,0);
  s.rng=1;assert.ok(E.move(s,14,13).merged);close(s.buffs.sunBless,8);
});

test('old in-flight splash shots restore with the new beam widths',()=>{
  for(const hero of ['ancient_soul','marshmallow']){
    const s=arena([{hero,index:14}]),[target,off]=enemiesFor(s,[{progress:863},{progress:890}]);
    const shot=launch(s,s.board[14]);shot.target=target.uid;shot.radius=62;
    const restored=E.restore(E.serialize(s));assert.ok(restored);
    assert.equal(restored.shots[0].radius,HERO[hero].radius);
    land(restored,restored.shots[0]);
    close(restored.enemies[0].maxHp-restored.enemies[0].hp,shot.damage);
    assert.equal(restored.enemies[1].hp,off.maxHp);
  }
});

test('Mimic pays boss loot once for the highest uncursed rank, regardless of who lands the kill',()=>{
  const s=arena([{hero:'mimic',index:14,rank:2},{hero:'mimic',index:11,rank:4},
    {hero:'mimic',index:10,rank:5},{hero:'star_boy',index:12}]);
  const [boss,ordinary]=enemiesFor(s,[{kind:'boss',hp:1,progress:1200},{hp:1,progress:863}]);
  s.board[10].cursed=true;const shot=launch(s,s.board[14]);shot.target=ordinary.uid;land(s,shot);
  assert.ok(ordinary.hp<=0);assert.equal(s.stats.income['미믹 전리품'],undefined);
  ready(s,'star_boy');advance(s,.5);
  assert.ok(boss.hp<=0);assert.equal(s.stats.income['미믹 전리품'],35);
  const solo=arena([{hero:'mimic',index:12},{hero:'star_boy',index:0}]);
  const [first,second]=enemiesFor(solo,[{kind:'boss',hp:1},{kind:'boss',hp:1,progress:1300}]);
  const firstShot=launch(solo,solo.board[12]);firstShot.target=first.uid;land(solo,firstShot);
  assert.equal(solo.stats.income['미믹 전리품'],20);
  solo.board[12].cursed=true;ready(solo,'star_boy');advance(solo,.5);
  assert.ok(second.hp<=0);assert.equal(solo.stats.income['미믹 전리품'],20);
});

test('Mimic Treasure Chest pays seeded integer gold without hitting enemies and costs 65 starlight',()=>{
  const s=arena([{hero:'mimic',index:12}]),[target]=enemiesFor(s,[{}]);
  assert.match(E.castPreview(s,'mimic').lines[0],/10~30G/);
  s.mimicGold=10;assert.ok(E.restore(E.serialize(s)),'old capped loot field restores');
  const seen=new Set(),rng={rng:s.rng};let total=0;
  for(let i=0;i<64;i++){
    const expected=10+Math.floor(E.random(rng)*21),gold=s.gold;seen.add(expected);
    const receipt=ready(s,'mimic');assert.equal(s.gauge,55);
    assert.equal(s.gold-gold,expected);assert.equal(receipt.gold,expected);assert.deepEqual(receipt.targets,[]);
    total+=expected;
  }
  assert.ok(seen.has(10)&&seen.has(30));assert.equal(s.stats.income['미믹 보물상자'],total);
  assert.equal(target.hp,target.maxHp);assert.equal(s.stats.damage,0);assert.equal(s.rng,rng.rng);
});

test('Librarian merge applies map-wide exposure without damage, and Silence adds stronger stun',()=>{
  const s=arena([{hero:'silent_librarian',index:14,attacks:4},{hero:'silent_librarian',index:13}]);
  const [target,far]=enemiesFor(s,[{progress:863},{progress:50}]);
  const shot=launch(s,s.board[14]);shot.target=target.uid;land(s,shot);assert.equal(target.exposeTime,0);
  const hps=s.enemies.map(e=>e.hp);assert.ok(E.move(s,14,13).merged);
  assert.deepEqual(s.enemies.map(e=>e.hp),hps);
  for(const e of [target,far]){close(e.exposed,.20);close(e.exposeTime,7);}
  assert.deepEqual(s.events.find(e=>e.type==='mergeStatus').targets.map(p=>p.uid),[target.uid,far.uid]);
  const restored=E.restore(E.serialize(s));
  assert.ok(restored);assert.ok(restored.enemies.every(e=>e.exposed===.20&&e.exposeTime===7));
  far.statusEffects=[];const u=s.board[13],base=E.combatStats(s,u).damage,scale=E.rankControl(u.rank);
  ready(s,u.hero);close(hps[0]-target.hp,base*2*1.2);close(hps[1]-far.hp,base*2);
  for(const e of [target,far]){
    const effect=e.statusEffects.find(effect=>effect.type==='exposure'&&effect.source.startsWith('skill:'));
    close(effect.amount,.20*scale);close(effect.until-s.time,6);close(e.stun,2*scale);
  }
});

test('exposure descriptions and previews agree with real cast values and the cap',()=>{
  for(const [hero,base] of [['succubus',.15],['mad_scientist',.15],['silent_librarian',.20]])for(const [rank,special] of [[1,1],[3,1.5],[5,10]]){
    const s=arena([{hero,index:12,rank}]),[enemy]=enemiesFor(s,[{}]);s.meta[hero]={special};
    const expected=Math.min(E.DAMAGE_TAKEN_CAP,base*special*E.rankControl(rank));
    assert.ok(E.castPreview(s,hero).lines.join(' ').includes('노출(받는 피해 +'+Math.round(expected*100)+'%)'));
    ready(s,hero);close(E.statusState(s,enemy).exposure,expected);
    assert.ok(E.scaledTokens(hero,special).skill.some(([source,result])=>source===base*100+'%'&&result===Number((Math.min(E.DAMAGE_TAKEN_CAP,base*special)*100).toFixed(1))+'%'));
  }
});

test('unchanged Deep Lord, Dainichi and Sylphid keep their status and timing rules',()=>{
  const deep=arena([{hero:'deep_lord',index:12}]),[plain,loaded]=enemiesFor(deep,[{progress:1100},{progress:1300}]);
  for(const type of ['divine','stun','freeze'])addStatus(deep,loaded,type);
  const abyss=E.combatStats(deep,deep.board[12]).damage,progress=loaded.progress;ready(deep,'deep_lord');
  close(plain.maxHp-plain.hp,abyss*3);close(loaded.maxHp-loaded.hp,abyss*9);assert.ok(loaded.progress<progress&&loaded.stun>0);
  const sun=arena([{hero:'dainichi_nyorai',index:12}]);sun.buffs.haste=4;sun.buffs.awaken=4;
  close(E.personalTrait(sun,sun.board[12]).damageMultiplier,1.16);
  const wind=arena([{hero:'sylphid',index:12}]),[victim]=enemiesFor(wind,[{hp:1}]);land(wind,launch(wind,wind.board[12]));
  assert.ok(victim.hp<=0);close(wind.sylphidExtension,.5);
  wind.waveTime=10.25;assert.equal(E.personalTrait(wind,wind.board[12]).active,true);
  wind.waveTime=10.51;assert.equal(E.personalTrait(wind,wind.board[12]).active,false);
});

test('Crystal Dancer deterministically ripostes one boss stun per ten seconds and the state restores',()=>{
  const s=arena([{hero:'crystal_dancer',index:12}]),[boss]=enemiesFor(s,[{kind:'boss',hp:1e6,progress:900}]),u=s.board[12];boss.boss='thor';const hp=boss.hp,hit=E.combatStats(s,u,12).damage*E.EXPANSION_RULES.crystalDancer.reflectFactor;
  assert.equal(E.stunUnit(s,12,2,{boss}),false);close(hp-boss.hp,hit);assert.equal(u.disabled,0);assert.ok(boss.stun>0);assert.equal(E.stunUnit(s,12,2,{boss}),true);assert.equal(u.disabled,2);assert.ok(E.restore(E.serialize(s)),'riposte cooldown and stun restore');
});

test('a cursed Crystal Dancer takes the boss stun without dodging or riposting',()=>{
  const s=arena([{hero:'crystal_dancer',index:12}]),[boss]=enemiesFor(s,[{kind:'boss',hp:1e6,progress:900}]),u=s.board[12];
  boss.boss='love_iris';u.cursed=true;const hp=boss.hp,damage=s.stats.damage;
  assert.equal(E.stunUnit(s,12,2,{boss}),true);assert.equal(u.disabled,2);assert.equal(u.riposteAt,0);
  assert.equal(boss.hp,hp);assert.equal(s.stats.damage,damage);assert.equal(boss.stun,0);assert.equal(s.events.some(e=>e.type==='crystalRiposte'),false);
  u.cursed=false;u.disabled=0;assert.equal(E.stunUnit(s,12,2,{boss}),false,'counter remains available after curse ends');
});

test('Heartbreaker extends the longest stun with boss and consecutive ultimate control rules',()=>{
  const normal=arena([{hero:'crystal_dancer',index:12}]),[grunt]=enemiesFor(normal,[{}]);
  addStatus(normal,grunt,'stun',{duration:2});addStatus(normal,grunt,'stun',{duration:4});E.statusState(normal,grunt);
  const before=grunt.statusEffects.filter(e=>e.type==='stun').map(e=>({...e}));normal.gauge=120;assert.ok(E.cast(normal,'crystal_dancer').ok);
  const after=grunt.statusEffects.filter(e=>e.type==='stun');close(after[0].until,before[0].until);close(after[1].until,before[1].until+1);assert.equal(after[1].source,before[1].source);assert.equal(after[1].owner,before[1].owner);

  const first=arena([{hero:'crystal_dancer',index:12}]),[boss]=enemiesFor(first,[{kind:'boss'}]);boss.boss='love_iris';
  addStatus(first,boss,'stun',{duration:2});boss.statusEffects[0].source='legacy:stun';E.statusState(first,boss);const oldUntil=boss.statusEffects[0].until;first.gauge=120;assert.ok(E.cast(first,'crystal_dancer').ok);
  close(boss.statusEffects[0].until,oldUntil+.5,'first ultimate extension on boss');close(boss.ccImmune,oldUntil+.5+E.BOSS_CONTROL_IMMUNITY);close(boss.ultControl,boss.ccImmune);assert.ok(E.restore(E.serialize(first)));

  const chained=arena([{hero:'guardian',index:11},{hero:'crystal_dancer',index:12}]),[target]=enemiesFor(chained,[{kind:'boss'}]);target.boss='love_iris';chained.gauge=120;assert.ok(E.cast(chained,'guardian').ok);close(target.stun,.75);
  const prior=target.statusEffects.find(e=>e.type==='stun'),source=prior.source,until=prior.until;chained.gauge=120;assert.ok(E.cast(chained,'crystal_dancer').ok);
  close(prior.until,until+.25,'chained ultimate extension on boss');close(target.stun,1);assert.equal(prior.source,source);close(target.ultControl,prior.until+E.BOSS_CONTROL_IMMUNITY);close(target.ccImmune,target.ultControl);assert.ok(E.restore(E.serialize(chained)));
});

test('Heartbreaker does not extend stun under an active boss stun-immunity aura',()=>{
  const s=arena([{hero:'crystal_dancer',index:12}]),[foe,protector]=enemiesFor(s,[{progress:1000},{kind:'boss',progress:1000}]);
  protector.boss='artificial_demon';addStatus(s,foe,'stun',{duration:4});E.statusState(s,foe);const until=foe.statusEffects[0].until;
  s.gauge=120;assert.ok(E.cast(s,'crystal_dancer').ok);close(foe.statusEffects[0].until,until);assert.equal(foe.ultControl,0);
});

test('repeated stun extensions remain restorable at the save deadline',()=>{
  for(const kind of ['grunt','boss']){
    const s=arena([{hero:'crystal_dancer',index:12}]),[foe]=enemiesFor(s,[{kind}]);if(kind==='boss')foe.boss='love_iris';
    addStatus(s,foe,'stun',{duration:kind==='boss'?27.9:29.9});foe.statusEffects[0].source='legacy:stun';E.statusState(s,foe);
    s.gauge=120;assert.ok(E.cast(s,'crystal_dancer').ok);
    close(foe.statusEffects[0].until,s.time+(kind==='boss'?28:30));if(kind==='boss'){close(foe.ultControl,s.time+30);close(foe.ccImmune,s.time+30);}
    s.gauge=120;assert.ok(E.cast(s,'crystal_dancer').ok);assert.ok(E.restore(E.serialize(s)),kind+' extended status restores');
  }
});

test('all sixteen skill previews are side-effect free and every cast produces a restorable run',()=>{
  for(const id of EXPANSION_IDS){
    const s=arena([{hero:id,index:12}]);enemiesFor(s,[{progress:1200,hp:1e9},{progress:1250,hp:1e9}]);s.gauge=120;
    const before=E.serialize(s),preview=E.castPreview(s,id);assert.ok(preview?.lines?.length,id+' preview');assert.equal(E.serialize(s),before,id+' preview mutation');
    assert.ok(E.cast(s,id).ok,id+' cast');assert.ok(E.restore(E.serialize(s)),id+' cast restore');
  }
});

test('original-only decks retain their pre-patch seeded event and state replay',()=>{
  const cases=[
    [20261202,DEFAULT_DECK,'847fb0aca3d629a468877fa1d349caa69b57761a96e05b2d30a9815a0a5babfd'],
    [314159,['jasmine','behemoth','ancient_dragon','cure_master','toffee_apple'],'0e70ab2f7384250fe822b81abe8a55d508a492145717fb7510e0fced909a1c5d'],
    [70231,['rumi','demon_king','gold_dragon','cinderella','venom'],'77fbfd95daa9800f8453cebd3c4dcc9b93842fc359a867df5b9d65538654178c'],
  ];
  for(const [seed,deck,expected] of cases){
    const s=E.newRun({seed,deck,artifacts:['guild','twin','ember']}),hash=createHash('sha256');
    assert.deepEqual(s.deck,deck);
    for(let frame=0;frame<4800;frame++){
      smartAutoPlay(s);E.step(s,.05);
      if(s.events.length){hash.update(JSON.stringify(s.events));s.events=[];}
      if(frame%200===0)hash.update(E.serialize(s));
      if(['victory','defeat'].includes(s.phase))break;
    }
    hash.update(E.serialize(s));
    assert.equal(s.phase,'victory');assert.equal(hash.digest('hex'),expected,`seed ${seed}`);
  }
});
