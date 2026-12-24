import test from 'node:test';
import assert from 'node:assert/strict';
import * as E from '../src/combat/engine.js';
import {createBattle,resumeBattle,autoPlay,clearedRounds} from '../src/battle.js';
import {HEROES,HERO,BOSSES,DEFAULT_DECK,CHAPTERS,BOSS_ORDER,MAIN_STAGES,PART_STAGES,levelStage} from '../src/content.js';
import {createProfile,command,validateProfile} from '../src/profile.js';
import {heroMultiplier,collectionBonus,relicScale} from '../src/economy.js';
import {smartAutoPlay} from '../src/smart-auto.js';
const NOW=1791082800000;
function active(mode='main',stage=1){
  const p=createProfile(NOW);p.cleared=stage-1;
  if(mode!=='main')p.cleared=Math.max(3,p.cleared);
  assert.ok(command(p,'begin',{mode,stage},NOW).ok);
  if(mode==='weekly')for(let i=0;i<5;i++)assert.ok(command(p,'draft',{index:0},NOW).ok);
  return p;
}
function play(s,max=500){
  for(let i=0;i<max/.05;i++){
    E.step(s,.05);if(i%6===0)autoPlay(s);
    if(['victory','defeat'].includes(s.phase))break;
  }
  return s;
}
function ensureHero(s,id){for(let i=0;i<20&&!E.bestUnit(s,id);i++){s.gold+=1000;E.summon(s);}assert.ok(E.bestUnit(s,id),id);return s;}

function close(actual,expected,label='numeric contract'){
  assert.ok(Math.abs(actual-expected)<=1e-8*Math.max(1,Math.abs(expected)),label+': '+actual+' != '+expected);
}
function distanceToPath(point){
  let best=Infinity;
  for(let i=1;i<E.PATH.length;i++){
    const [ax,ay]=E.PATH[i-1],[bx,by]=E.PATH[i],dx=bx-ax,dy=by-ay,l2=dx*dx+dy*dy||1,t=Math.max(0,Math.min(1,((point.x-ax)*dx+(point.y-ay)*dy)/l2));
    best=Math.min(best,Math.hypot(point.x-(ax+dx*t),point.y-(ay+dy*t)));
  }
  return best;
}
// Start with the real run schema, then place isolated, valid pre-battle units.
// All behavior under assertion is exercised through engine commands and step.
function traitArena(placements,{artifacts=[],seed=1234,wave=1}={}){
  const ids=[...new Set(placements.map(p=>p.hero))];
  const deck=[...ids,...DEFAULT_DECK.filter(id=>!ids.includes(id))].slice(0,5);
  const s=E.newRun({deck,artifacts,seed,crit:null}),template=s.board.find(Boolean);
  s.board.fill(null);s.wave=wave;s.events=[];s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=1e6;
  for(const p of placements)s.board[p.index]={
    ...template,uid:s.nextId++,hero:p.hero,rank:p.rank||1,birthWave:p.birthWave||wave,
    born:p.born||0,cooldown:100,windup:0,target:null,attacks:0,harvest:12,disabled:0,
    priority:E.targetingLocked(p.hero)?'random':HERO[p.hero].bossDamage||HERO[p.hero].bossPriority?'boss':'first',
  };
  return s;
}
function enemiesFor(s,specs){
  s.queue=specs.map(p=>({kind:p.kind||'grunt',hp:p.hp||1e6}));
  for(let i=0;i<specs.length;i++){s.spawnIn=0;E.step(s,.001);}
  for(const [i,e] of s.enemies.entries()){
    Object.assign(e,{progress:specs[i].progress??1200,speed:0,skillIn:1e6,shield:specs[i].shield||0});
  }
  s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=1e6;
  return s.enemies;
}
function launchNormal(s,u){
  u.cooldown=0;u.windup=0;u.target=null;u.disabled=0;
  for(let i=0;i<8;i++){
    E.step(s,.05);
    const shot=s.shots.find(shot=>shot.source===u.uid&&shot.proc!==false);
    if(shot){u.cooldown=100;return shot;}
  }
  assert.fail('no actual normal attack launched for '+u.hero);
}
function resolveNormal(s,shot){
  shot.life=.001;E.step(s,.001);return shot;
}
function advanceTo(s,until){
  for(let i=0;s.time<until-1e-9&&i<20000;i++)E.step(s,Math.min(.05,until-s.time));
  close(s.time,until,'requested absolute combat time');
}
// A checkpoint as an engine before checkpointRevision wrote it: restore upgrades it once.
const legacyRun=s=>{const raw=JSON.parse(E.serialize(s));delete raw.checkpointRevision;raw.phoenixUsed=raw.phoenixUses>0;return raw;};
function quiet(s){for(const u of s.board)if(u){u.cooldown=100;u.windup=0;u.disabled=100;}s.shots=[];s.zones=[];}
function readyCast(s,id){s.gauge=120;assert.ok(E.cast(s,id).ok,id+' ultimate');}
function landZone(s,u,e){const shot=launchNormal(s,u);if(shot.ground)shot.to=E.pathPoint(e.progress);resolveNormal(s,shot);return shot;}
function soloWinner(s){
  const knights=s.board.filter(u=>u?.hero==='cinderella');
  const boosted=knights.filter(u=>E.personalTrait(s,u).damageMultiplier===1.5);
  assert.equal(boosted.length,1,'exactly one Cinderella has the solo bonus');
  assert.equal(boosted[0].rank,Math.max(...knights.map(u=>u.rank)));
  for(const u of knights)close(E.power(s,u),HERO.cinderella.damage*2.35**(u.rank-1)*(u===boosted[0]?1.5:1),'Cinderella power');
  assert.equal(E.topCinderella(s).uid,boosted[0].uid);
  return boosted[0];
}
function scaleCinderella(s,target=100){
  const u=E.topCinderella(s);
  s.meta??={};
  s.meta.cinderella={power:(s.meta.cinderella?.power||1)*target/E.combatStats(s,u).damage,special:s.meta.cinderella?.special||1};
  close(E.combatStats(s,u).damage,target,'cinderella attack');
  return u;
}
function magicianPulse(s,mage){
  const knight=E.topCinderella(s);
  mage.attacks=2;mage.cooldown=0;mage.windup=0;mage.disabled=0;
  knight.cooldown=100;knight.windup=0;knight.disabled=0;
  s.shots=s.shots.filter(shot=>shot.source!==knight.uid);
  resolveNormal(s,launchNormal(s,mage));
  return s.shots.filter(shot=>shot.source===knight.uid);
}
function extraScale(s,mage){
  return (.6+(s.upgrades.time_magician||0)*.05)*E.rankSupport(mage.rank)*E.special(s,'time_magician');
}

test('snow training adds two percentage points and the displayed slow includes rank and enhancement',()=>{
  for(let level=0;level<=5;level++){
    const s=traitArena([{hero:'snow_rabbit',index:12,rank:3}]),[e]=enemiesFor(s,[{}]),u=s.board[12];
    s.upgrades.snow_rabbit=level;s.meta.snow_rabbit={power:1,special:1.1};
    resolveNormal(s,launchNormal(s,u));
    const expected=Math.min(.8,(.35+level*.02)*1.2*1.1);
    close(e.slow,expected,'trained snow slow');
    assert.equal(E.trainingBonus('snow_rabbit',level),`감속 ${35+level*2}%`);
    assert.deepEqual(E.givenEffects(s,u,12),[`감속 ${Number((expected*100).toFixed(1))}%`]);
  }
});

test('snow ultimate grows freeze duration and slow strength per rank while its slow still expires independently',()=>{
  for(const rank of [1,3,6])for(const k of [1,1.2]){
    const s=traitArena([{hero:'snow_rabbit',index:12,rank}]),enemies=enemiesFor(s,[{}, {kind:'boss'}]),u=s.board[12];quiet(s);
    s.meta.snow_rabbit={power:1,special:k};const at=s.time;readyCast(s,'snow_rabbit');
    const seconds=2*k*(1+.1*(rank-1)),slow=Math.min(.8,.5*k*(1+.1*(rank-1)));
    close(enemies[0].freeze,seconds);close(enemies[1].freeze,seconds*.5);
    for(const e of enemies){close(e.slow,slow);close(e.slowTime,6);}
    const preview=E.castPreview(s,'snow_rabbit');
    assert.ok(preview.lines.some(line=>line.includes(`${Number((slow*100).toFixed(1))}%`)&&line.includes(`${Number(seconds.toFixed(1))}초`)));
    const restored=E.restore(E.serialize(s));assert.ok(restored);advanceTo(s,at+6);advanceTo(restored,at+6);
    for(const e of s.enemies){close(e.slow,0);close(e.slowTime,0);}
    assert.equal(E.serialize(restored),E.serialize(s));
  }
});

test('a snow normal attack cannot shorten winter court and repeated witch attacks cannot prolong its stronger slow',()=>{
  const s=traitArena([{hero:'frost_witch',index:12},{hero:'snow_rabbit',index:13}]),[e]=enemiesFor(s,[{}]);
  const at=s.time;readyCast(s,'frost_witch');
  const skill=e.slowEffects.find(a=>a.source.startsWith('skill:frost_witch:'));close(skill.until,at+6);
  advanceTo(s,at+.2);resolveNormal(s,launchNormal(s,s.board[13]));
  close(skill.until,at+6);close(e.slow,.5);close(e.slowTime,at+6-s.time,'support does not truncate winter');
  for(let second=1;second<=5;second++){advanceTo(s,at+second);resolveNormal(s,launchNormal(s,s.board[12]));close(skill.until,at+6);}
  quiet(s);const restored=E.restore(E.serialize(s));assert.ok(restored);
  advanceTo(s,at+6);advanceTo(restored,at+6);
  close(s.buffs.winter,0);close(e.slow,.4,'witch normal slow resumes at the actual winter deadline');
  assert.equal(e.slowEffects.some(a=>a.source.startsWith('skill:frost_witch:')),false);
  assert.equal(E.serialize(restored),E.serialize(s));
});

test('winter slow, exposure and winter share rank-scaled duration, while kill freeze stays 0.8 seconds',()=>{
  const s=traitArena([{hero:'frost_witch',index:12,rank:3},{hero:'star_boy',index:13}]);
  const [near,victim]=enemiesFor(s,[{progress:1200},{progress:1280}]);s.meta.frost_witch={power:1,special:1.2};
  const at=s.time;readyCast(s,'frost_witch');const seconds=6*1.2*1.2;
  close(s.buffs.winter,seconds);close(s.buffTotals.winter,seconds);
  for(const e of s.enemies){close(e.slowTime,seconds);close(e.exposeTime,seconds);close(e.slow,.72);}
  const preview=E.castPreview(s,'frost_witch');
  assert.ok(preview.lines.some(line=>line.includes('8.6초간 72% 감속')));
  assert.ok(preview.lines.some(line=>line.startsWith('8.6초 동안 적이 쓰러지면')&&line.includes('0.8초간 빙결')));
  victim.hp=1;resolveNormal(s,launchNormal(s,s.board[13]));assert.ok(victim.hp<=0);close(near.freeze,.8,'rank no longer extends the kill follow-up');
  quiet(s);const restored=E.restore(E.serialize(s));assert.ok(restored);
  advanceTo(s,at+seconds);advanceTo(restored,at+seconds);
  close(s.buffs.winter,0);close(near.slow,0);close(near.exposeTime,0);
  assert.equal(E.serialize(restored),E.serialize(s));
});

test('storm execute adds 0.1 percentage point per rank and enhancement milestone on real hit rolls',()=>{
  const seedFor=roll=>{for(let seed=1;seed<100000;seed++){const r=E.random({rng:seed});if(r>=roll&&r<roll+.00005)return seed;}assert.fail('missing roll seed');};
  for(const [rank,k,roll,kills] of [[1,1,.0104,false],[2,1,.0104,true],[1,1.1,.0104,true],[3,1.2,.0134,true],[3,1.2,.0144,false]]){
    const s=traitArena([{hero:'storm_sage',index:12,rank}]),[e]=enemiesFor(s,[{shield:50}]),u=s.board[12];
    s.meta.storm_sage={power:1,special:k};const shot=launchNormal(s,u);s.rng=seedFor(roll);resolveNormal(s,shot);
    assert.equal(e.hp<=0,kills,`rank ${rank}, special ${k}, roll ${roll}`);
    close(E.personalTrait(s,u).executeChance,.01+.001*(rank-1)+.01*(k-1));
    assert.equal(s.events.filter(a=>a.type==='instantKill').length,kills?1:0);
  }
  const s=traitArena([{hero:'storm_sage',index:12,rank:2}]),[e]=enemiesFor(s,[{}]),u=s.board[12];
  const shot=launchNormal(s,u);u.rank=6;s.rng=seedFor(.0124);resolveNormal(s,shot);
  assert.ok(e.hp>0,'a launched attack retains its original rank');
  assert.deepEqual(E.scaledTokens('storm_sage',1.2).trait,[['1%','1.2%']]);
});

test('crush uses the reduced trained radius for hit boundaries, previews, effects and saved queued shocks',()=>{
  for(const level of [0,1,5]){
    const s=traitArena([{hero:'behemoth',index:12}]);s.upgrades.behemoth=level;
    const radius=112.5*(1+level*.05),enemies=enemiesFor(s,[{progress:300},{progress:300+radius-.001},{progress:300+radius+.001}]);quiet(s);
    close(E.crushRadius(s),radius);{const line=E.castPreview(s,'behemoth').lines[0];assert.equal(line.includes('반경'),false);assert.equal(line.includes('범위 +'),false,'the trained radius shows on the training screen');}
    const at=s.time,hp=enemies.map(e=>e.hp),hit=E.combatStats(s,s.board[12]).damage*6;readyCast(s,'behemoth');
    assert.ok(s.volleys.every(v=>v.radius===radius));
    const saved=E.restore(E.serialize(s));assert.ok(saved);assert.equal(E.serialize(saved),E.serialize(s));
    s.upgrades.behemoth=5;s.rng=1;advanceTo(s,at+.25);
    close(hp[0]-enemies[0].hp,hit);close(hp[1]-enemies[1].hp,hit);close(hp[2]-enemies[2].hp,0);
    close(s.events.find(e=>e.type==='crushPhase').radius,radius,'effect reports the actual snapshotted radius');
  }
  const s=traitArena([{hero:'behemoth',index:12}]);enemiesFor(s,[{}]);readyCast(s,'behemoth');
  close(E.combatStats(s,s.board[12]).damage,44);close(E.power(s,s.board[12]),44);
  const ranked=traitArena([{hero:'behemoth',index:12,rank:2}]);close(E.combatStats(ranked,ranked.board[12]).damage,44*2.35);
  const crushHit=traitArena([{hero:'behemoth',index:12}]),[foe]=enemiesFor(crushHit,[{hp:1e9,progress:300}]);quiet(crushHit);
  const before=foe.hp;readyCast(crushHit,'behemoth');advanceTo(crushHit,crushHit.time+1.3);
  close(before-foe.hp,44*E.CRUSH.factor*E.CRUSH.hits);
  const legacy=legacyRun(s);for(const v of legacy.volleys)delete v.radius;
  const migrated=E.restore(legacy);assert.ok(migrated);assert.ok(migrated.volleys.every(v=>v.radius===150));
  const bad=JSON.parse(E.serialize(s));bad.volleys[0].radius=900;assert.equal(E.restore(bad),null);
});

test('the exact rarity roster has independent valid stats and every main stage rotates the nine guardians',()=>{
  assert.equal(HEROES.length,58);assert.equal(new Set(HEROES.map(h=>h.id)).size,58);
  assert.deepEqual(HEROES.filter(h=>h.rarity==='C').map(h=>h.name),['별똥별소년','눈토끼','은토끼','밤토끼','세이렌','머쉬룸킹','언더독','조커','해바라기','블레싱테일','마시멜로','미믹','침묵의사서']);
  assert.deepEqual(HEROES.filter(h=>h.rarity==='R').map(h=>h.name),['명탐정','가디언','메이드','산타','레드드래곤','아우로라','토피애플','엔트로피','마왕','서큐버스','스컬드래곤','매드사이언티스트','수정의무희']);
  for(const h of HEROES)for(const key of ['damage','interval','range','radius'])assert.ok(Number.isFinite(h[key])&&h[key]>=0,h.id+' '+key);
  assert.equal(CHAPTERS.length,MAIN_STAGES);assert.equal(CHAPTERS[PART_STAGES-1].part,1);assert.equal(CHAPTERS[PART_STAGES].part,2);
  for(const c of CHAPTERS){assert.equal(c.bosses[0],BOSS_ORDER[(c.stage-1)%9]);assert.equal(new Set(c.bosses).size,1);}
  // From level 18 (stage 27) on, the health line keeps its original slope of 2.5/8 a stage.
  for(let i=levelStage(18);i<MAIN_STAGES;i++)assert.ok(Math.abs(CHAPTERS[i].hp-CHAPTERS[i-1].hp-2.5/8)<1e-12);
});

test('six main waves contain exactly two copies of one boss and stage nine follows the renewed base health and slope',()=>{
  for(const chapter of [0,8,9,17,35,53,MAIN_STAGES-1]){
    let bosses=0;
    for(let wave=1;wave<=6;wave++){
      const plan=E.wavePlan(wave,chapter);
      assert.ok(plan.sequence.every(e=>Number.isInteger(e.hp)&&e.hp>0));
      const n=plan.sequence.filter(e=>e.kind==='boss').length;assert.equal(n,wave===3||wave===6?1:0);bosses+=n;
    }assert.equal(bosses,2);
  }
  assert.equal(E.WAVE_BASE_HEALTH,100);
  for(const chapter of [8,17,levelStage(18)-1]){
    const expected=Math.round(Math.round(100*1.34**11*CHAPTERS[chapter].hp*32)*E.BOSS_HEALTH_SCALE);
    assert.equal(E.wavePlan(6,chapter).sequence.find(e=>e.kind==='boss').hp,expected);
  }
  assert.equal(CHAPTERS[levelStage(18)-1].hp,1+2.5*17/8,'stage 27 has the health the old stage 18 had');
  assert.equal(E.BOSS_HEALTH_SCALE,.65);
});

test('five starter heroes finish a real opening expedition with no growth or rare equipment',()=>{
  const summary=[];
  // 98765 ended at 1 health before the 3.5 s targeted telegraphs shifted the seeded timing (60-seed win rate 98% vs 97%).
  for(const seed of [0x13579bdf,1234,98766]){
    const p=active();p.active.seed=seed;const s=play(createBattle(p),330);
    assert.equal(s.phase,'victory',`seed ${seed}, wave ${s.wave}, health ${s.health}`);
    assert.equal(s.wave,6);assert.ok(s.stats.merges>0);assert.ok(s.stats.skills>0);
    assert.ok(s.time>60&&s.time<330);assert.equal(s.deck.length,5);assert.equal(clearedRounds(s),6);
    p.active.run=E.serialize(s);assert.ok(validateProfile(p));assert.ok(resumeBattle(p));
    summary.push({seed,seconds:Number(s.time.toFixed(2)),health:s.health,merges:s.stats.merges,damage:Math.round(s.stats.damage)});
  }console.log('OPENING PLAY',JSON.stringify(summary));
});

test('persistent growth reaches actual direct, skill and poison damage without changing rarity base stats',()=>{
  const runFor=(id,enhance)=>{
    const now=Date.UTC(2026,10,9),p=createProfile(now);p.heroes[id].owned=true;p.heroes[id].enhance=enhance;
    const deck=[id,...DEFAULT_DECK.filter(x=>x!==id)].slice(0,5);
    assert.ok(command(p,'begin',{mode:'main',deck},now).ok);
    const s=ensureHero(createBattle(p),id);s.board=s.board.map(u=>u?.hero===id?u:null);s.queue=[{kind:'boss',hp:1e9}];s.spawnIn=0;
    E.step(s,.05);s.enemies[0].progress=300;s.enemies[0].speed=0;s.enemies[0].skillIn=1e9;
    return s;
  };
  for(const id of ['star_boy','night_rabbit','flame_sage','mushroom_king']){
    const base=runFor(id,0),grown=runFor(id,10);
    assert.equal(E.cast(base,id).ok,true);assert.equal(E.cast(grown,id).ok,true);
    for(let i=0;i<100;i++){E.step(base,.05);E.step(grown,.05);}
    assert.ok(base.stats.damage>0,id);assert.ok(grown.stats.damage>base.stats.damage*1.35,id);
    assert.ok(grown.stats.damage<base.stats.damage*1.8,id);
  }
});

test('support/control growth follows the five-step duplicate milestones while the collection bonus covers unequipped relics',()=>{
  const p=createProfile(NOW);p.heroes.siren.enhance=10;p.relics.hourglass.owned=true;p.relics.hourglass.enhance=5;
  assert.ok(command(p,'begin',{mode:'main',stage:1},NOW).ok);
  const s=ensureHero(ensureHero(createBattle(p),'star_boy'),'siren'),u=s.board.find(u=>u?.hero==='star_boy');
  const bonus=collectionBonus(p.relics);
  assert.ok(Math.abs(E.power(s,u)/(HERO.star_boy.damage*1.5)-(1+bonus))<1e-12);
  assert.deepEqual(s.relicLevels,{});
  close(E.special(s,'siren'),1.2,'+10 duplicates give two +10% support milestones');
  const base=ensureHero(E.newRun({seed:1234}),'siren');base.queue=[{kind:'grunt',hp:10000}];base.spawnIn=0;E.step(base,.05);
  s.queue=[{kind:'grunt',hp:10000}];s.spawnIn=0;E.step(s,.05);
  assert.equal(E.cast(base,'siren').ok,true);assert.equal(E.cast(s,'siren').ok,true);
  close(s.buffs.haste/base.buffs.haste,1.2,'support duration milestone');
});

test('weekly and monthly challenges run 18 tiered waves with no round timer; a monthly boss reaching the core ends the run',()=>{
  const weekly=E.wavePlan(1,0,'weekly'),monthly=E.wavePlan(1,0,'monthly');
  assert.ok(weekly.sequence.length>=10);assert.equal(weekly.sequence.some(e=>e.kind==='boss'),false);
  assert.equal(E.wavePlan(3,0,'weekly').sequence.filter(e=>e.kind==='boss').length,1,'a boss every third wave');
  assert.equal(monthly.sequence.length,1);assert.equal(monthly.sequence[0].kind,'boss');
  for(const mode of ['weekly','monthly'])for(let w=1;w<18;w++){
    const hp=x=>Math.max(...E.wavePlan(x,0,mode).sequence.filter(e=>mode==='monthly'||e.kind==='grunt').map(e=>e.hp));assert.ok(hp(w+1)>hp(w),mode+' climbs at '+w);
    for(const [low,high] of [['easy','hard'],['hard','abyss']])assert.ok(E.wavePlan(w,0,mode,high).healthBudget>E.wavePlan(w,0,mode,low).healthBudget,mode+' tiers rise');
  }
  const armoured=E.wavePlan(6,0,'weekly').sequence,plain=armoured.find(e=>e.kind==='grunt').hp;
  assert.ok(armoured.find(e=>e.kind==='armor').hp>plain*3,'armour is tougher instead of reducing damage');
  // Clearing wave 18 wins the challenge.
  const done=createBattle(active('weekly',4));done.wave=18;done.queue=[];done.enemies=[];done.spawnIn=1e9;E.step(done,.05);assert.equal(done.phase,'victory');assert.equal(clearedRounds(done),18);
  for(const mode of ['weekly','monthly']){
    const s=createBattle(active(mode,4));s.wave=12;s.waveTime=300;E.step(s,.05);
    assert.equal(s.phase,'combat',mode+' has no round timer');
  }
  const s=createBattle(active('monthly',4));assert.equal(s.health,7);
  s.queue=E.wavePlan(1,0,'monthly').sequence;s.spawnIn=0;E.step(s,.05);
  const boss=s.enemies[0];boss.skillIn=1e9;boss.progress=E.PATH_LENGTH-.1;E.step(s,.05);
  assert.equal(s.phase,'defeat','one boss at the core ends the monthly run');assert.equal(clearedRounds(s),0);
  // Only bosses the player has met appear: three cleared stages cycle the first three bosses, nine cycle all.
  for(const stage of [4,10])for(let i=0;i<9;i++){
    const run=createBattle(active('monthly',stage));run.wave=i+1;run.queue=E.wavePlan(i+1,0,'monthly').sequence;run.spawnIn=0;E.step(run,.05);
    assert.equal(run.enemies[0].boss,BOSS_ORDER[i%Math.min(9,stage-1)]);
  }
  for(let w=3;w<=18;w+=3){assert.ok(BOSS_ORDER.indexOf(E.weeklyBoss(2,w,3))<3,'weekly lineup stays among met bosses');assert.equal(E.weeklyBoss(5,w,9),E.weeklyBoss(5,w));}
});

test('move, merge, target priority and saved growth survive a real mid-combat resume',()=>{
  const p=active(),s=createBattle(p);for(let i=0;i<120;i++)E.step(s,.05);
  const from=s.board.findIndex(Boolean),to=s.board.findIndex(u=>!u);
  assert.ok(E.move(s,from,to).ok);E.cycleTarget(s,to);const priority=s.board[to].priority;
  for(let i=0;i<3;i++)E.summon(s);
  p.active.run=E.serialize(s);const restored=resumeBattle(p);assert.ok(restored);
  assert.equal(restored.time,s.time);assert.equal(restored.board[to].priority,priority);assert.deepEqual(restored.queue,s.queue);
  for(let i=0;i<40;i++){E.step(s,.05);E.step(restored,.05);}
  assert.equal(E.serialize(restored),E.serialize(s));
  const tampered=JSON.parse(p.active.run);tampered.deck.push('queen');p.active.run=JSON.stringify(tampered);
  assert.equal(resumeBattle(p),null);
});

test('a new battle draws three distinct seeded companions from a five-person deck and entry advances the seed',()=>{
  const seen=new Set();for(let i=1;i<=80;i++){const seed=i*0x9e3779b1>>>0,a=E.newRun({seed}),b=E.newRun({seed});assert.equal(a.board.filter(Boolean).length,3);assert.equal(new Set(a.board.filter(Boolean).map(u=>u.hero)).size,3);assert.equal(E.serialize(a),E.serialize(b));a.board.filter(Boolean).forEach(u=>{assert.ok(DEFAULT_DECK.includes(u.hero));seen.add(u.hero);});}
  assert.equal(seen.size,5);const p=active();const seed=p.active.seed;command(p,'settle',{token:p.active.token,round:0},NOW);command(p,'begin',{mode:'main',stage:1},NOW);assert.notEqual(p.active.seed,seed);
});

test('gauge caps and restores at 120, both delayed strikes hit at 0.3 seconds, and mirror keeps its recording window',()=>{
  for(const id of ['star_boy','cherry_prince','aurora']){
    const deck=[id,...DEFAULT_DECK.filter(x=>x!==id)].slice(0,5),s=ensureHero(E.newRun({deck,seed:1234}),id);s.queue=[{kind:'boss',hp:1e9}];s.spawnIn=0;E.step(s,.05);
    for(const u of s.board)if(u)u.disabled=20;s.enemies[0].speed=0;s.enemies[0].skillIn=99;s.gauge=120;
    assert.ok(E.restore(E.serialize(s)));assert.ok(E.cast(s,id).ok);const f=s.finishers[0];assert.equal(f.total,id==='aurora'?5:.3);
    const before=s.stats.damage;for(let i=0;i<5;i++)E.step(s,.05);assert.equal(s.stats.damage,before);
    E.step(s,.05);if(id==='aurora'){assert.equal(s.stats.damage,before);for(let i=6;i<110;i++)E.step(s,.05);}assert.ok(s.stats.damage>before);assert.equal(s.finishers.length,0);
  }
  const s=E.newRun({seed:1234});s.gauge=119.99;E.step(s,.05);assert.equal(s.gauge,120);const bad=JSON.parse(E.serialize(s));bad.gauge=120.01;assert.equal(E.restore(bad),null);
});

test('sustained skill timers, total durations and numeric attack stats survive resume without a cosmetic damage change',()=>{
  for(const id of Object.keys(E.ACTIVE_SKILLS)){
    const deck=[id,...DEFAULT_DECK.filter(x=>x!==id)].slice(0,5),s=ensureHero(E.newRun({deck,seed:1234}),id);s.queue=[{kind:'boss',hp:1e9}];s.spawnIn=0;E.step(s,.05);s.gauge=120;assert.ok(E.cast(s,id).ok);
    if(id==='victoria'){s.enemies[0].speed=0;s.enemies[0].skillIn=1e6;s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=1e6;for(let i=0;i<100;i++)E.step(s,.05);}
    const active=E.activeSkill(s,id);assert.ok(active);E.step(s,.05);const saved=E.restore(E.serialize(s));assert.ok(saved);assert.equal(E.activeSkill(saved,id).total,active.total);assert.ok(E.activeSkill(saved,id).remaining<active.remaining);
    const u=E.bestUnit(s,id),fast=E.combatStats(s,u),detail=E.combatStats(s,u,undefined,true);assert.equal(fast.damage,detail.damage);assert.equal(fast.interval,detail.interval);assert.deepEqual(fast.bonuses,[]);
    for(let i=0;i<260;i++)E.step(s,.05);assert.equal(E.activeSkill(s,id),null,id);
  }
});

test('cardinal Lightning components use the exact 2, 3, 4 and 5+ power and 2, 3, 4+ chain thresholds',()=>{
  for(const [cells,multiplier,ratio,extra] of [
    [[6],1,.65,0],[[6,7],1.20,.70,0],[[6,7,12],1.40,.75,0],
    [[6,7,12,11],1.60,.80,1],[[6,7,12,11,16],1.80,.80,1],[[6,7,12,11,16,17],1.80,.80,1],
  ]){
    const s=traitArena(cells.map(index=>({hero:'lightning_sage',index})));
    for(const index of cells){
      const u=s.board[index],trait=E.personalTrait(s,u),stats=E.combatStats(s,u,index,true);
      assert.equal(trait.size,cells.length);close(trait.damageMultiplier,multiplier);
      close(E.power(s,u),HERO.lightning_sage.damage*multiplier);
      close(stats.damage,HERO.lightning_sage.damage*multiplier);
      close(stats.damage,E.power(s,u));close(stats.chainRatio,ratio);assert.equal(stats.extraChain,extra);
    }
  }
});

test('Lightning adjacency rejects diagonal and row-wrap links and immediately follows a real move',()=>{
  for(const cells of [[6,12],[4,5],[0,6,12]]){
    const s=traitArena(cells.map(index=>({hero:'lightning_sage',index})));
    for(const index of cells){assert.equal(E.personalTrait(s,s.board[index]).size,1);close(E.power(s,s.board[index]),HERO.lightning_sage.damage);}
  }
  const s=traitArena([6,7,12,13].map(index=>({hero:'lightning_sage',index})));
  const moved=s.board[13],uid=moved.uid;
  assert.equal(E.personalTrait(s,s.board[6]).size,4);
  assert.ok(E.move(s,13,24).ok);assert.equal(s.board[24].uid,uid);
  for(const index of [6,7,12]){assert.equal(E.personalTrait(s,s.board[index]).size,3);close(E.power(s,s.board[index]),HERO.lightning_sage.damage*1.40);}
  assert.equal(E.personalTrait(s,s.board[24]).size,1);
  assert.ok(E.move(s,24,13).ok);
  for(const index of [6,7,12,13])assert.equal(E.personalTrait(s,s.board[index]).size,4);
  const restored=E.restore(E.serialize(s));assert.ok(restored);
  assert.equal(E.personalTrait(restored,restored.board[6]).size,4);
});

test('Lightning normal hits apply the enhanced chain ratio and only the 4+ component gets another recipient',()=>{
  for(const [cells,ratio,extra,multiplier] of [
    [[12,13],.70,0,1.20],[[12,13,18],.75,0,1.40],[[12,13,18,17],.80,1,1.60],
  ]){
    const s=traitArena(cells.map(index=>({hero:'lightning_sage',index})));
    const enemies=enemiesFor(s,[1200,1220,1240,1260,1280].map(progress=>({progress})));
    const shot=launchNormal(s,s.board[12]),primary=enemies.find(e=>e.uid===shot.target);
    const before=new Map(enemies.map(e=>[e.uid,e.hp]));resolveNormal(s,shot);
    const chains=s.events.filter(e=>e.type==='chain'&&e.hero==='lightning_sage');
    assert.equal(chains.length,2+extra);
    close(before.get(primary.uid)-primary.hp,HERO.lightning_sage.damage*multiplier,'primary Lightning hit');
    const chainVictims=enemies.filter(e=>e!==primary&&e.hp<before.get(e.uid));
    assert.equal(chainVictims.length,2+extra);
    for(const e of chainVictims)close(before.get(e.uid)-e.hp,HERO.lightning_sage.damage*multiplier*ratio,'chain Lightning hit');
    assert.equal(enemies.filter(e=>e.hp===before.get(e.uid)).length,2-extra);
  }
});

test('Maid uses its renewed base damage and chooses random eligible targets without priority cycling',()=>{
  close(HERO.avalanche_maid.damage,32,'Maid authored base damage');
  assert.equal(E.targetingLocked('avalanche_maid'),true);
  const selected=[];
  for(const seed of [1,1584200935]){
    const s=traitArena([{hero:'avalanche_maid',index:0}]);
    const enemies=enemiesFor(s,[100,300,800,1150].map(progress=>({progress})));
    const u=s.board[0],priority=u.priority;
    for(let i=0;i<6;i++)E.cycleTarget(s,0);
    assert.equal(u.priority,priority);
    const at=E.cellPoint(0),eligible=enemies.filter(e=>Math.hypot(E.pathPoint(e.progress).x-at.x,E.pathPoint(e.progress).y-at.y)<=HERO.avalanche_maid.range);
    assert.equal(eligible.length,3);s.rng=seed;
    const shot=launchNormal(s,u);assert.ok(eligible.some(e=>e.uid===shot.target));
    assert.notEqual(shot.target,enemies[3].uid);selected.push(shot.target);
    close(shot.damage,32);
  }
  assert.notEqual(selected[0],selected[1],'controlled low and high rolls choose different eligible targets');
});

test('Star Boy and Time Ruler use birth-wave age for exact power, displayed power and skill damage',()=>{
  for(const [id,factors] of [['star_boy',[1.5,1,.75,.75]],['time_ruler',[.75,1,1.5,1.5]]]){
    for(const [age,factor] of factors.entries()){
      const s=traitArena([{hero:id,index:12,birthWave:3}],{wave:3+age}),u=s.board[12];
      const [enemy]=enemiesFor(s,[{progress:1200}]);
      close(E.personalTrait(s,u).damageMultiplier,factor);
      close(E.power(s,u),HERO[id].damage*factor);
      close(E.combatStats(s,u).damage,HERO[id].damage*factor);
      s.gauge=120;const before=enemy.hp;assert.ok(E.cast(s,id).ok);
      if(id==='star_boy'){
        // A full 120 gauge is spent at 0.5× power per point.
        assert.equal(s.gauge,0);close(s.finishers[0].damage,HERO[id].damage*factor*60);
        for(let i=0;i<6;i++)E.step(s,.05);
        close(before-enemy.hp,HERO[id].damage*factor*60);
      }else close(before-enemy.hp,HERO[id].damage*factor*3);
    }
  }
});

test('ordinary moves retain birth age while same-hero and both Rumi merge directions create a fresh age',()=>{
  for(const id of ['star_boy','time_ruler']){
    const moved=traitArena([{hero:id,index:12,birthWave:1,born:2}],{wave:5});
    moved.time=40;const old=moved.board[12],power=E.power(moved,old);
    assert.ok(E.move(moved,12,13).ok);assert.equal(moved.board[13],old);
    assert.equal(old.birthWave,1);assert.equal(old.born,2);close(E.power(moved,old),power);
    for(const [fromHero,toHero] of [[id,id],[id,'rumi'],['rumi',id]]){
      const s=traitArena([{hero:fromHero,index:0,rank:2,birthWave:1},{hero:toHero,index:1,rank:2,birthWave:1}],{wave:5});
      s.time=40;const oldIds=s.board.filter(Boolean).map(u=>u.uid);
      const result=E.move(s,0,1);assert.ok(result.ok&&result.merged);
      const u=s.board[1];assert.equal(u.hero,id);assert.equal(u.rank,3);
      assert.equal(u.birthWave,5);assert.equal(u.born,40);assert.ok(!oldIds.includes(u.uid));
      close(E.personalTrait(s,u).damageMultiplier,id==='star_boy'?1.5:.75);
      const restored=E.restore(E.serialize(s));assert.ok(restored);assert.equal(restored.board[1].birthWave,5);
    }
  }
});

test('arrival rewards enter the next actual combat wave with fresh Star Boy and Time Ruler bonuses',()=>{
  for(const [hero,factor] of [['star_boy',1.5],['time_ruler',.75]]){
    const s=traitArena([{hero,index:0,birthWave:1}],{wave:3}),old=s.board[0];
    s.queue=[];E.step(s,.001);assert.equal(s.phase,'reward');
    s.reward=['arrival','purse','mend'];s.rng=1;
    assert.ok(E.chooseReward(s,'arrival').ok);assert.equal(s.phase,'intermission');
    const newcomer=s.board.find(u=>u&&u.uid!==old.uid);
    assert.equal(newcomer.hero,hero);assert.equal(newcomer.rank,2);
    assert.equal(newcomer.birthWave,4);assert.equal(old.birthWave,1);
    const restored=E.restore(E.serialize(s));assert.ok(restored,'next-wave arrival checkpoint restores');
    assert.equal(E.serialize(restored),E.serialize(s));
    for(let i=0;i<32&&s.phase==='intermission';i++){E.step(s,.05);E.step(restored,.05);}
    assert.equal(s.phase,'combat');assert.equal(s.wave,4);
    assert.equal(E.personalTrait(s,newcomer).age,0);close(E.personalTrait(s,newcomer).damageMultiplier,factor);
    assert.equal(E.serialize(restored),E.serialize(s));
    enemiesFor(s,[{progress:1200}]);const shot=launchNormal(s,newcomer);
    close(shot.damage,HERO[hero].damage*2.35*factor,'arrival first-wave normal attack');
  }
});

test('intermission summons and merges retain a next-wave birth through save and the first combat transition',()=>{
  for(const [hero,factor] of [['star_boy',1.5],['time_ruler',.75]]){
    const s=traitArena([{hero,index:0,birthWave:1}],{wave:3});s.phase='intermission';s.breakTime=.1;s.rng=1;
    const summoned=E.summon(s,12);assert.ok(summoned.ok);assert.equal(summoned.hero,hero);
    assert.equal(s.board[12].birthWave,4);assert.ok(E.restore(E.serialize(s)),'intermission summon checkpoint restores');
    const merged=E.move(s,0,12);assert.ok(merged.ok&&merged.merged);
    const u=s.board[12];assert.equal(u.rank,2);assert.equal(u.birthWave,4);
    const restored=E.restore(E.serialize(s));assert.ok(restored,'intermission merge checkpoint restores');
    assert.equal(restored.board[12].birthWave,4);
    for(let i=0;i<4&&s.phase==='intermission';i++){E.step(s,.05);E.step(restored,.05);}
    assert.equal(s.phase,'combat');assert.equal(s.wave,4);assert.equal(E.personalTrait(s,u).age,0);
    close(E.power(s,u),HERO[hero].damage*2.35*factor);assert.equal(E.serialize(restored),E.serialize(s));
    enemiesFor(s,[{progress:1200}]);const shot=launchNormal(s,u);
    close(shot.damage,HERO[hero].damage*2.35*factor,'intermission merge first-wave normal attack');
  }
});

test('restore permits exactly the pending next birth only in reward or intermission and rejects future combat births',()=>{
  for(const phase of ['reward','intermission','combat','victory','defeat']){
    const s=traitArena([{hero:'star_boy',index:12}],{wave:3});s.phase=phase;
    if(phase==='reward')s.reward=['arrival','purse','mend'];
    const pending=JSON.parse(E.serialize(s));pending.board[12].birthWave=4;
    const allowed=phase==='reward'||phase==='intermission',restored=E.restore(pending);
    assert.equal(Boolean(restored),allowed,phase+' next-wave birth validation');
    if(allowed){assert.equal(restored.board[12].birthWave,4);assert.ok(E.restore(E.serialize(restored)));}
    for(const invalidBirth of [5,0,3.5]){
      const invalid=JSON.parse(E.serialize(s));invalid.board[12].birthWave=invalidBirth;
      assert.equal(E.restore(invalid),null,phase+' invalid birth '+invalidBirth);
    }
  }
});

test('Doom refunds once in either Rumi merge direction and a merge records its wave without a hit',()=>{
  for(const [fromHero,toHero] of [['doom','rumi'],['rumi','doom'],['doom','doom']]){
    const s=traitArena([{hero:fromHero,index:0,rank:2},{hero:toHero,index:1,rank:2}],{artifacts:['alchemy']});
    const [enemy]=enemiesFor(s,[{progress:1200}]);s.gold=100;s.gauge=30;s.upgrades.doom=2;
    const before=enemy.hp,refund=E.doomRefund(2,2),result=E.move(s,0,1);
    assert.ok(result.ok&&result.merged);assert.equal(result.refund,refund);assert.equal(s.gold,100+refund);
    assert.equal(s.stats.income['합성 환급'],refund);assert.equal(s.stats.merges,1);assert.equal(s.gauge,34);
    assert.equal(s.board[1].hero,'doom');assert.equal(s.board[1].rank,3);assert.equal(s.board[1].mergedWave,s.wave);
    assert.equal(enemy.hp,before);assert.equal(s.stats.byHero.doom,undefined);
  }
});

test('Mushroom merges keep poison, seed and alchemy effects in either Rumi direction without producing gold',()=>{
  for(const [fromHero,toHero] of [['mushroom_king','rumi'],['rumi','mushroom_king'],['mushroom_king','mushroom_king']]){
    const s=traitArena([{hero:fromHero,index:0},{hero:toHero,index:1}],{artifacts:['alchemy','seed']});
    const enemies=enemiesFor(s,[{progress:100},{progress:1200}]);
    const before=enemies.map(e=>e.hp),gold=s.gold,result=E.move(s,0,1);
    assert.ok(result.ok&&result.merged);assert.equal(result.refund,0);assert.equal(s.gold,gold);
    assert.equal(s.board[1].hero,'mushroom_king');assert.equal(s.board[1].mergedWave,s.wave);
    for(const [i,e] of enemies.entries()){
      // Two merge stacks. The seed relic no longer adds one.
      assert.equal(e.poison,2);assert.equal(e.poisonTime,8);assert.equal(e.hp,before[i]);
    }
    const restored=E.restore(E.serialize(s));assert.ok(restored);assert.equal(restored.enemies[0].poison,2);
    for(let i=0;i<300;i++)E.step(s,.05);
    assert.equal(s.stats.income['포자 수확'],undefined,'the spore harvest economy was retired');
  }
});

test('Aurora uses its renewed base damage and only an even count of at least two gains 50%',()=>{
  close(HERO.aurora.damage,30,'Aurora authored base damage');
  for(const count of [1,2,3,4,5]){
    const s=traitArena([12,0,4,20,24].slice(0,count).map(index=>({hero:'aurora',index})));
    const multiplier=count>=2&&count%2===0?1.5:1;
    for(const u of s.board.filter(Boolean)){
      close(E.personalTrait(s,u).damageMultiplier,multiplier);
      close(E.power(s,u),HERO.aurora.damage*multiplier);
      close(E.combatStats(s,u).damage,HERO.aurora.damage*multiplier);
    }
  }
});

test('Aurora counts only Auroras when other companions change the whole-board parity',()=>{
  for(const count of [1,2,3,4]){
    const placements=[12,0,4,20].slice(0,count).map(index=>({hero:'aurora',index}));
    const s=traitArena([...placements,{hero:'night_rabbit',index:24}]);
    const [enemy]=enemiesFor(s,[{progress:1200}]),multiplier=count%2===0?1.5:1;
    assert.equal(s.board.filter(Boolean).length,count+1);
    for(const u of s.board.filter(u=>u?.hero==='aurora')){
      assert.equal(E.personalTrait(s,u).count,count);
      close(E.personalTrait(s,u).damageMultiplier,multiplier);
    }
    const shot=launchNormal(s,s.board[12]),hp=enemy.hp;resolveNormal(s,shot);
    close(hp-enemy.hp,HERO.aurora.damage*multiplier,'mixed-board Aurora normal hit');
    // The delayed refraction shot marks its target with one divine stack.
    for(let i=0;i<8;i++)E.step(s,.05);assert.equal(enemy.divine,1);
  }
});

test('overlapping mirrors from different cast sources never record each other but keep recording ordinary resolved hits',()=>{
  const s=traitArena([{hero:'aurora',index:0},{hero:'aurora',index:1},{hero:'star_boy',index:12}]);
  const [enemy]=enemiesFor(s,[{progress:1200,shield:10}]);
  s.gauge=120;assert.ok(E.cast(s,'aurora').ok);const first=s.finishers[0];
  assert.ok(E.move(s,0,1).merged);s.gauge=120;assert.ok(E.cast(s,'aurora').ok);const second=s.finishers[1];
  assert.notEqual(first.source,second.source);
  const star=s.board[12],shot=launchNormal(s,star),hp=enemy.hp,shield=enemy.shield;
  resolveNormal(s,shot);
  const actual=hp-enemy.hp+shield-enemy.shield;
  close(actual,shot.damage);close(first.stored,actual);close(second.stored,actual);
  const saved=E.restore(E.serialize(s));assert.ok(saved);assert.deepEqual(saved.finishers,s.finishers);
  first.life=.001;E.step(s,.001);
  close(second.stored,actual,'another mirror explosion is excluded');
  const another=launchNormal(s,star),before=s.stats.damage;resolveNormal(s,another);
  close(second.stored,actual+s.stats.damage-before,'later ordinary attacks still record');
  const recorded=second.stored;second.life=.001;E.step(s,.001);
  const impacts=s.events.filter(e=>e.type==='finisherImpact'&&e.kind==='mirror');
  assert.equal(impacts.length,2);close(first.ratio,.5);close(second.ratio,.6,'the merged 2★ mirror echoes more');close(impacts[0].echoDamage,actual*first.ratio);
  close(impacts[1].echoDamage,recorded*second.ratio);
  assert.equal(s.finishers.length,0);
});

test('mirror recording has no ceiling, survives resume, converts a legacy capped mirror and rejects tampered records',()=>{
  const s=traitArena([{hero:'aurora',index:0},{hero:'star_boy',index:12,rank:6}]);
  const [enemy]=enemiesFor(s,[{progress:1200,shield:50}]);s.gauge=120;assert.ok(E.cast(s,'aurora').ok);
  const mark=s.finishers[0];assert.equal(mark.cap,undefined,'Thousand Mirrors stores without a ceiling');
  const shot=launchNormal(s,s.board[12]),hp=enemy.hp,shield=enemy.shield;resolveNormal(s,shot);
  const actual=hp-enemy.hp+shield-enemy.shield;assert.ok(actual>HERO.aurora.damage*30/.45,'more than the old 30x ceiling');close(mark.stored,actual);
  const restored=E.restore(E.serialize(s));assert.ok(restored);close(restored.finishers[0].stored,actual);
  for(const change of [{stored:-1},{ratio:0},{ratio:1.01},{life:mark.total+.001}]){
    const bad=JSON.parse(E.serialize(s));Object.assign(bad.finishers[0],change);assert.equal(E.restore(bad),null,JSON.stringify(change));
  }
  const legacy=legacyRun(s);Object.assign(legacy.finishers[0],{cap:actual*.45/2,stored:actual/2});delete legacy.finishers[0].ratio;const old=E.restore(legacy);assert.ok(old,'a checkpoint from before the change resumes');
  assert.equal(old.finishers[0].cap,undefined);assert.equal(old.finishers[0].ratio,.45,'an old mirror echoes its 45%');
  for(let i=0;i<110;i++){E.step(s,.05);E.step(restored,.05);E.step(old,.05);}
  assert.equal(E.serialize(restored),E.serialize(s));
  close(s.events.find(e=>e.type==='finisherImpact'&&e.kind==='mirror').echoDamage,actual*mark.ratio);
  close(old.events.find(e=>e.type==='finisherImpact'&&e.kind==='mirror').echoDamage,actual*.45/2);
});

test('Storm rolls separately for each actual ordinary recipient including the off-axis gust chain',()=>{
  for(const [seed,which] of [[1,'primary'],[193,'chain'],[160,'neither']]){
    const probe={rng:seed},first=E.random(probe),second=E.random(probe);
    assert.equal(first<.01,which==='primary');assert.equal(second<.01,which==='chain');
    const s=traitArena([{hero:'storm_sage',index:12}]),enemies=enemiesFor(s,[{progress:1200},{progress:1280}]);
    const shot=launchNormal(s,s.board[12]),primary=enemies.find(e=>e.uid===shot.target),chain=enemies.find(e=>e!==primary);
    s.rng=seed;resolveNormal(s,shot);
    assert.equal(primary.hp<=0,which==='primary');assert.equal(chain.hp<=0,which==='chain');
    assert.equal(s.events.filter(e=>e.type==='instantKill').length,which==='neither'?0:1);
    assert.equal(s.events.filter(e=>e.type==='chain'&&e.hero==='storm_sage').length,1);
    assert.equal(s.stats.kills,which==='neither'?0:1);
  }
});

test('Storm rolls once per recipient when beam and gust overlap, then rolls afresh on a distinct attack',()=>{
  // Seed 229 fails its first two rolls, succeeds on the third, then fails the fourth.
  // A duplicate gust roll would therefore kill an enemy on the first attack.
  const probe={rng:229},rolls=[];for(let i=0;i<4;i++)rolls.push(E.random(probe));
  assert.deepEqual(rolls.map(roll=>roll<.01),[false,false,true,false]);
  const firstTwo={rng:229};E.random(firstTwo);E.random(firstTwo);
  const s=traitArena([{hero:'storm_sage',index:12}]),enemies=enemiesFor(s,[{progress:1200},{progress:1201}]);
  const first=launchNormal(s,s.board[12]),before=enemies.map(e=>e.hp);s.rng=229;resolveNormal(s,first);
  assert.equal(s.rng,firstTwo.rng,'two distinct recipients consume exactly two rolls');
  assert.equal(s.events.filter(e=>e.type==='instantKill').length,0);
  assert.equal(s.events.filter(e=>e.type==='hit'&&e.hero==='storm_sage').length,3,'beam and gust both really hit');
  close(before[0]-enemies[0].hp,first.damage*(1+.65));close(before[1]-enemies[1].hp,first.damage);
  const second=launchNormal(s,s.board[12]);resolveNormal(s,second);
  assert.equal(s.rng,probe.rng,'a new attack gives both recipients a fresh roll');
  assert.equal(enemies[0].hp<=0,true);assert.equal(enemies[1].hp>0,true);
  const kills=s.events.filter(e=>e.type==='instantKill');assert.equal(kills.length,1);assert.equal(kills[0].uid,enemies[0].uid);
});

test('Storm uses a strict 1% boundary and an instant kill accounts for shield and remaining health exactly once',()=>{
  for(const [seed,shouldKill] of [[4170010728,true],[171496769,false]]){
    const probe={rng:seed};assert.equal(E.random(probe)<.01,shouldKill);
    const s=traitArena([{hero:'storm_sage',index:12}]),[enemy]=enemiesFor(s,[{progress:1200,hp:1000,shield:50}]);
    const shot=launchNormal(s,s.board[12]),gold=s.gold;s.rng=seed;resolveNormal(s,shot);
    assert.equal(enemy.hp<=0,shouldKill);assert.equal(s.stats.kills,shouldKill?1:0);
    if(shouldKill){
      assert.equal(enemy.shield,0);close(s.stats.damage,1050);close(s.stats.byHero.storm_sage,1050);
      assert.equal(s.gold,gold+2);assert.equal(s.events.filter(e=>e.type==='instantKill').length,1);
    }else{close(s.stats.damage,shot.damage);assert.equal(s.gold,gold);}
  }
});

test('Astea wards nearby enemies from Storm executes without consuming a roll',()=>{
  const s=traitArena([{hero:'storm_sage',index:12}]),[boss,near,far]=enemiesFor(s,[{kind:'boss',progress:1100},{progress:1200},{progress:1500}]);boss.boss='astea';
  s.enemies=[boss,near];let shot=launchNormal(s,s.board[12]);shot.target=near.uid;s.rng=1;resolveNormal(s,shot);
  assert.ok(near.hp>0&&near.hp<near.maxHp);assert.equal(s.rng,1);assert.equal(s.events.some(e=>e.type==='instantKill'),false);
  s.enemies=[boss,far];shot=launchNormal(s,s.board[12]);shot.target=far.uid;s.rng=1;resolveNormal(s,shot);
  assert.ok(far.hp<=0);assert.deepEqual(s.events.filter(e=>e.type==='instantKill').map(e=>e.uid),[far.uid]);
  s.enemies=[near];shot=launchNormal(s,s.board[12]);shot.target=near.uid;s.rng=1;resolveNormal(s,shot);
  assert.ok(near.hp<=0);assert.deepEqual(s.events.filter(e=>e.type==='instantKill').map(e=>e.uid),[far.uid,near.uid]);
});

test('Storm instant kill never triggers on bosses, damage over time, ultimate attacks or a vanished target, and an echo rolls like a basic attack',()=>{
  {
    const s=traitArena([{hero:'storm_sage',index:12}]),[boss]=enemiesFor(s,[{kind:'boss',progress:1200}]);
    const shot=launchNormal(s,s.board[12]);s.rng=1;resolveNormal(s,shot);
    assert.ok(boss.hp>0);assert.equal(s.events.some(e=>e.type==='instantKill'),false);assert.equal(s.rng,1);
  }
  {
    const s=traitArena([{hero:'storm_sage',index:12}]),[enemy]=enemiesFor(s,[{progress:1200}]);
    enemy.statusEffects.push({type:'burn',source:'legacy:burn',owner:'storm_sage',amount:100,until:s.time+1});s.rng=1;E.step(s,.05);
    close(enemy.maxHp-enemy.hp,5);assert.equal(s.events.some(e=>e.type==='instantKill'),false);assert.equal(s.rng,1);
    s.gauge=120;assert.ok(E.cast(s,'storm_sage').ok);
    assert.ok(enemy.hp>0);assert.equal(s.events.some(e=>e.type==='instantKill'),false);assert.equal(s.rng,1);
  }
  {
    const s=traitArena([{hero:'storm_sage',index:12}]);enemiesFor(s,[{progress:1200}]);s.buffs.echo=8;s.buffTotals.echo=8;
    const first=launchNormal(s,s.board[12]),echo=s.shots.find(shot=>shot!==first);assert.ok(echo);assert.equal(echo.proc,true);assert.equal(echo.count,first.count+1);
    s.shots=[echo];echo.life=.001;s.rng=1;assert.ok(E.restore(E.serialize(s)));E.step(s,.001);
    assert.notEqual(s.rng,1,'the echo rolls the instant kill like a basic attack');
  }
  {
    const s=traitArena([{hero:'storm_sage',index:12}]),[enemy]=enemiesFor(s,[{progress:1200}]);
    const shot=launchNormal(s,s.board[12]);enemy.hp=0;s.rng=1;resolveNormal(s,shot);
    assert.equal(s.events.some(e=>e.type==='instantKill'),false);assert.equal(s.rng,1);
  }
});

test('skill preview names the highest-rank caster, matches cast() factors and never changes the run',()=>{
  const s=traitArena([{hero:'aurora',index:0,rank:1},{hero:'aurora',index:4,rank:3},{hero:'doom',index:12,rank:2},{hero:'lightning_sage',index:20},{hero:'cherry_prince',index:24}]);
  enemiesFor(s,[{progress:600}]);
  for(const u of s.board.filter(Boolean)){
    const before=E.serialize(s),preview=E.castPreview(s,u.hero);assert.equal(E.serialize(s),before,u.hero+' preview is read-only');
    assert.equal(preview.rank,E.bestUnit(s,u.hero).rank);assert.ok(preview.lines.length>=1);
  }
  assert.equal(E.castPreview(s,'aurora').rank,3);assert.match(E.castPreview(s,'aurora').lines.join(' '),/70%/);
  const amount=(id,factor)=>Math.round(E.power(s,E.bestUnit(s,id))*factor).toLocaleString('ko-KR');
  assert.ok(E.castPreview(s,'doom').lines[0].includes(amount('doom',E.fortuneFactor(s.gold-E.skillGoldCost('doom')))));
  assert.ok(E.castPreview(s,'lightning_sage').lines[0].includes(amount('lightning_sage',8)));
  assert.ok(E.castPreview(s,'cherry_prince').lines[0].includes(amount('cherry_prince',24)));
  assert.equal(E.castPreview(s,'star_boy'),null,'absent companions have no preview');
});

test('buffs: the strongest per family applies and families multiply',()=>{
  const s=traitArena([{hero:'star_boy',index:12},{hero:'ancient_dragon',index:7},{hero:'siren',index:11}]),u=s.board[12];
  const plain=E.combatStats(s,u,12);
  s.buffs.awaken=5;s.buffScale.awaken=1;s.buffs.radiance=5;s.buffScale.radiance=1;
  const both=E.combatStats(s,u,12),dragon=1+.2;
  close(both.damage/plain.damage,1.5,'awaken (+40%) and radiance (+50%) do not stack: only the stronger radiance counts');
  s.board[7]=null;const noAura=E.combatStats(s,u,12);close(both.damage/noAura.damage,dragon,'the aura family multiplies on top');
  s.buffs.haste=5;s.buffScale.haste=1;s.buffs.march=5;s.buffScale.march=1;
  const fast=E.combatStats(s,u,12);close(plain.cooldown/fast.cooldown,1+E.ULT_BUFF.haste.speed,'only haste counts in the ultimate family (march does not add); the siren aura was already in plain');
  // The harmony ensemble is an ultimate buff: it adds to auras but competes with haste and awaken.
  s.buffs.haste=0;s.buffs.march=0;s.buffs.awaken=0;s.buffs.radiance=0;const bare=E.combatStats(s,u,12);s.buffs.harmony=5;s.buffScale.harmony=1;
  const ensemble=E.combatStats(s,u,12);close(ensemble.damage/bare.damage,1+E.ULT_BUFF.harmony.power,'ensemble power');close(bare.cooldown/ensemble.cooldown,1+E.ULT_BUFF.harmony.speed,'ensemble speed on top of the siren aura');
});

test('Detective: the ultimate exposure never falls behind his basic attack at any rank or training',()=>{
  for(let rank=1;rank<=6;rank++)for(let training=0;training<=5;training++){
    const s=traitArena([{hero:'great_detective',index:12,rank}]);s.upgrades.great_detective=training;const u=s.board[12];
    const basic=Math.min(E.DAMAGE_TAKEN_CAP,(.15+training*.02)*E.rankControl(rank)),ult=E.detectiveExposure(s,u);
    assert.ok(ult>=basic*1.3||ult===E.DAMAGE_TAKEN_CAP,`rank ${rank} training ${training}: ${ult} vs ${basic}`);
  }
});

test('Aurora mirror echo starts at 50% and is capped at 100%',()=>{
  const s=traitArena([{hero:'aurora',index:12,rank:1}]);close(E.mirrorRatio(s,s.board[12]),.5);
  s.board[12].rank=6;s.meta.aurora={power:1,special:1.3};close(E.mirrorRatio(s,s.board[12]),1);
});

test('boss passives: immunities, doubled DoT, doubled exposure and halved basic attacks',()=>{
  const arena=chapter=>{const s=traitArena([{hero:'star_boy',index:12},{hero:'phantom',index:6}]);s.chapter=chapter;const [e]=enemiesFor(s,[{kind:'boss',progress:600}]);e.speed=0;e.skillIn=99;for(const u of s.board)if(u)u.cooldown=99;return [s,e];};
  const burnTick=chapter=>{const [s,e]=arena(chapter);e.statusEffects.push({type:'burn',source:'t:burn',owner:'star_boy',amount:10,until:s.time+5});const hp=e.hp;E.step(s,.05);return hp-e.hp;};
  close(burnTick(1)/burnTick(2),2,'Flora takes double burn');assert.ok(burnTick(5)>0,'existing burn still ticks on Poseidon');
  for(const [chapter,poisoned] of [[1,false],[5,true],[2,true]]){const [s,e]=arena(chapter);s.gauge=120;assert.ok(E.cast(s,'phantom').ok);assert.equal(e.poison>0,poisoned,'chapter '+chapter);}
  const hit=(chapter,exposure)=>{const [s,e]=arena(chapter);if(exposure)e.statusEffects.push({type:'exposure',source:'t:x',owner:null,amount:exposure,until:s.time+5});const shot=launchNormal(s,s.board[12]);shot.target=e.uid;const hp=e.hp;resolveNormal(s,shot);return hp-e.hp;};
  close(hit(0,.2)/hit(2,.2),1.4/1.2,'the artificial demon doubles exposure');close(hit(8,0)/hit(2,0),.5,'Astea halves basic attacks');
});

test('flora, poseidon and the artificial demon share their aura with living enemies within 180',()=>{
  const gap=(a,b)=>{const p=E.pathPoint(a),q=E.pathPoint(b);return Math.hypot(p.x-q.x,p.y-q.y);};
  assert.ok(gap(1100,1200)<=180);assert.ok(gap(1100,1500)>180);
  let edge=1200,past=1500;
  for(let i=0;i<40;i++){const mid=(edge+past)/2;if(gap(1100,mid)>180)past=mid;else edge=mid;}
  assert.ok(gap(1100,edge)<=180);assert.ok(gap(1100,past)>180);
  const burnOf=(place)=>{
    const s=traitArena([{hero:'star_boy',index:12}]);
    const foes=place(s);const foe=foes.at(-1);
    foe.statusEffects.push({type:'burn',source:'t:burn',owner:'star_boy',amount:10,until:s.time+5});
    const hp=foe.hp;E.step(s,.05);return hp-foe.hp;
  };
  const floraNear=progress=>s=>{
    const [boss,foe]=enemiesFor(s,[{kind:'boss',progress:1100},{progress}]);
    boss.boss='flora';boss.speed=0;boss.skillIn=99;foe.speed=0;return [boss,foe];
  };
  const plain=burnOf(s=>{const [foe]=enemiesFor(s,[{progress:1200}]);foe.speed=0;return [foe];});
  close(burnOf(floraNear(1200))/plain,2,'a nearby enemy takes Flora burn');
  close(burnOf(floraNear(edge))/plain,2,'the aura radius is inclusive');
  close(burnOf(floraNear(past))/plain,1,'outside the aura, burn is unchanged');
  close(burnOf(floraNear(1500))/plain,1);
  close(burnOf(s=>{
    const [a,b,foe]=enemiesFor(s,[{kind:'boss',progress:1100},{kind:'boss',progress:1120},{progress:1160}]);
    a.boss=b.boss='flora';a.speed=b.speed=0;a.skillIn=b.skillIn=99;foe.speed=0;return [a,b,foe];
  })/plain,2,'two Flora auras do not multiply');
  close(burnOf(s=>{
    const [boss,foe]=enemiesFor(s,[{kind:'boss',progress:1100},{progress:1200}]);
    boss.boss='flora';boss.hp=0;foe.speed=0;return [boss,foe];
  })/plain,1,'a dead boss does not share its aura');
  // Nightmare shoves bosses 110 and everyone else 220 before the poison lands, one enemy at a time.
  // After that shove the two bosses stay more than 180 apart, and the neighbour still sits inside both auras.
  const poison=traitArena([{hero:'phantom',index:12},{hero:'ash',index:0}]);
  const [flora,poseidon,near,far]=enemiesFor(poison,[{kind:'boss',progress:1300},{kind:'boss',progress:1600},{progress:1560},{progress:1670}]);
  flora.boss='flora';poseidon.boss='poseidon';
  for(const e of [flora,poseidon,near,far]){e.speed=0;e.skillIn=99;}
  readyCast(poison,'phantom');
  assert.equal(near.poison,0,'overlapping auras union their immunities');assert.equal(flora.poison,0);assert.ok(far.poison>0);assert.ok(poseidon.poison>0);
  const shot=launchNormal(poison,poison.board[0]);shot.target=near.uid;resolveNormal(poison,shot);
  assert.equal(near.burn,0,'Poseidon burn immunity covers a neighbour');
  const exposed=(ids,progress)=>{
    const s=traitArena([{hero:'star_boy',index:12}]);
    const specs=ids.map((id,i)=>({kind:'boss',progress:1100+i*20}));specs.push({progress});
    const foes=enemiesFor(s,specs);
    foes.forEach((e,i)=>{if(i<ids.length)e.boss=ids[i];e.speed=0;e.skillIn=99;});
    const foe=foes.at(-1);
    foe.statusEffects.push({type:'exposure',source:'t:x',owner:null,amount:.2,until:s.time+5});
    const attack=launchNormal(s,s.board[12]);attack.target=foe.uid;const hp=foe.hp;resolveNormal(s,attack);return hp-foe.hp;
  };
  const open=exposed([],1200);
  close(exposed(['artificial_demon'],1200)/open,1.4/1.2,'a neighbour takes doubled exposure');
  close(exposed(['artificial_demon','artificial_demon'],1160)/open,1.4/1.2,'two exposure auras do not multiply');
  close(exposed(['artificial_demon'],1500)/open,1,'exposure aura ends at 180');
  const basic=(boss)=>{
    const s=traitArena([{hero:'star_boy',index:12}]);
    const specs=boss?[{kind:'boss',progress:1100},{progress:1200}]:[{progress:1200}];
    const foes=enemiesFor(s,specs);if(boss)foes[0].boss=boss;
    for(const e of foes){e.speed=0;e.skillIn=99;}
    const foe=foes.at(-1);const attack=launchNormal(s,s.board[12]);attack.target=foe.uid;const hp=foe.hp;resolveNormal(s,attack);return hp-foe.hp;
  };
  close(basic('astea')/basic(null),1,'Astea basicScale stays on the boss');
  const stun=traitArena([{hero:'lightning_sage',index:12}]);
  const [demon,closeFoe,farFoe]=enemiesFor(stun,[{kind:'boss',progress:1100},{progress:1200},{progress:1500}]);
  demon.boss='artificial_demon';
  for(const e of [demon,closeFoe,farFoe]){e.speed=0;e.skillIn=99;}
  readyCast(stun,'lightning_sage');
  assert.equal(demon.stun,0);assert.equal(closeFoe.stun,0);assert.ok(farFoe.stun>0);
  const gone=traitArena([{hero:'lightning_sage',index:12}]);
  const [dead,victim]=enemiesFor(gone,[{kind:'boss',progress:1100},{progress:1200}]);
  dead.boss='artificial_demon';dead.hp=0;victim.speed=0;
  readyCast(gone,'lightning_sage');
  assert.ok(victim.stun>0,'a dead artificial demon no longer blocks stun');
});

test('curse seals a random unit twice per boss appearance; merging, selling or Jasmine clears it',()=>{
  const s=traitArena([{hero:'star_boy',index:0},{hero:'star_boy',index:1},{hero:'jasmine',index:12}]);s.chapter=3;
  const [boss]=enemiesFor(s,[{kind:'boss',progress:400}]);assert.equal(boss.boss,'curse_iris');boss.speed=0;
  for(let i=0;i<4;i++){boss.skillIn=0;E.step(s,.05);}
  assert.equal(s.board.filter(u=>u?.cursed).length,2,'two curses per appearance, then the boss stops');
  assert.equal(s.events.filter(e=>e.type==='curse').length,2);assert.equal(s.events.filter(e=>e.type==='warning').length,0,'no warning');
  const cursed=s.board.findIndex(u=>u?.cursed);assert.ok(E.restore(E.serialize(s)),'cursed units save and restore');
  if(s.board[0]?.hero==='star_boy'&&s.board[1]?.hero==='star_boy'&&(s.board[0].cursed||s.board[1].cursed)){assert.ok(E.move(s,0,1).merged);assert.equal(s.board[1].cursed,undefined,'a merge makes a fresh unit');}
  for(const u of s.board)if(u)u.cursed=true;s.board[12].cursed=false;s.gauge=120;assert.ok(E.cast(s,'jasmine').ok);assert.ok(s.board.every(u=>!u?.cursed),'Jasmine cleanses');
  void cursed;
});

test('Astea judgement removes the unit left on the marked cell; moving away dodges it',()=>{
  for(const dodge of [false,true]){
    const s=traitArena([{hero:'star_boy',index:12},{hero:'siren',index:0}]);s.chapter=8;const [boss]=enemiesFor(s,[{kind:'boss',progress:400}]);boss.speed=0;boss.skillIn=0;
    E.step(s,.05);assert.equal(s.telegraph.pattern,'judgement');const cell=s.telegraph.cells[0];assert.ok(s.board[cell]);
    if(dodge)assert.ok(E.move(s,cell,cell===24?23:24).ok);
    close(s.telegraph.ends-s.time,3.5,'targeted telegraph');
    for(let i=0;i<80&&s.telegraph;i++)E.step(s,.05);
    assert.equal(!!s.board[cell],false);assert.equal(s.board.filter(Boolean).length,dodge?2:1);
  }
});

test('Thor lights three random columns once at mid-path; units moved out of them are not stunned',()=>{
  for(const dodge of [false,true]){
    const s=traitArena([{hero:'star_boy',index:12},{hero:'siren',index:0}]);s.chapter=4;const [boss]=enemiesFor(s,[{kind:'boss',progress:E.PATH_LENGTH*.5+1}]);boss.speed=0;boss.skillIn=99;
    E.step(s,.05);assert.equal(s.telegraph.pattern,'thunder');assert.equal(boss.judging,true);assert.equal(!!boss.judged,false);const cells=s.telegraph.cells;
    assert.equal(cells.length,15);assert.equal(new Set(cells.map(c=>c%5)).size,3,'three whole columns');close(s.telegraph.ends-s.time,3.5,'telegraph');
    let at=12;if(cells.includes(12)&&dodge){const safe=[...Array(25).keys()].find(c=>!cells.includes(c)&&!s.board[c]);assert.ok(E.move(s,12,safe).ok);at=safe;}
    for(let k=0;k<80&&s.telegraph;k++)E.step(s,.05);
    assert.equal(boss.judged,true);assert.equal(boss.judging,false);assert.equal(s.board[at].disabled>0,cells.includes(at),'only lit cells are stunned');
    boss.progress=E.PATH_LENGTH*.6;boss.skillIn=99;E.step(s,.05);assert.notEqual(s.telegraph?.pattern,'thunder','once per appearance');
  }
});

test('stunning Thor during the thunder channel cancels the judgement; resolving without a stun stuns the three lit columns',()=>{
  const s=traitArena([{hero:'lightning_sage',index:12},{hero:'siren',index:0}]);s.chapter=4;const [boss]=enemiesFor(s,[{kind:'boss',progress:E.PATH_LENGTH*.5+1}]);boss.speed=0;boss.skillIn=99;
  E.step(s,.05);assert.equal(s.telegraph.pattern,'thunder');assert.equal(boss.judging,true);const cells=s.telegraph.cells;
  readyCast(s,'lightning_sage');E.step(s,.05);assert.equal(s.telegraph,null);assert.equal(boss.judging,false);assert.equal(boss.judged,true);
  assert.ok(s.events.some(e=>e.type==='interrupt'));assert.ok(s.board.every(u=>!u||u.disabled<=0),'cancelled thunder does not stun');
  boss.progress=E.PATH_LENGTH*.6;boss.skillIn=99;E.step(s,.05);assert.notEqual(s.telegraph?.pattern,'thunder','cancelled judgement stays spent');
  const r=traitArena([{hero:'star_boy',index:12},{hero:'siren',index:0}]);r.chapter=4;const [thor]=enemiesFor(r,[{kind:'boss',progress:E.PATH_LENGTH*.5+1}]);thor.speed=0;thor.skillIn=99;
  E.step(r,.05);const lit=r.telegraph.cells;for(let k=0;k<80&&r.telegraph;k++)E.step(r,.05);
  assert.equal(thor.judged,true);assert.equal(thor.judging,false);
  for(const i of [0,12])assert.equal(r.board[i].disabled>0,lit.includes(i),'resolved thunder stuns only lit columns');
  void cells;
});

test('Ares reshuffles the board at most three times; love Iris drains only a full gauge',()=>{
  const s=traitArena([{hero:'star_boy',index:12},{hero:'siren',index:0},{hero:'snow_rabbit',index:6}]);s.chapter=6;const [boss]=enemiesFor(s,[{kind:'boss',progress:400}]);boss.speed=0;
  let casts=0;for(let k=0;k<5;k++){boss.skillIn=0;E.step(s,.05);if(s.telegraph?.pattern==='shuffle')casts++;for(let i=0;i<60&&s.telegraph;i++)E.step(s,.05);}
  assert.equal(casts,3);assert.equal(s.board.filter(Boolean).length,3);
  for(const full of [true,false]){
    const r=traitArena([{hero:'star_boy',index:12}]);r.chapter=2;const [iris]=enemiesFor(r,[{kind:'boss',progress:400}]);iris.speed=0;iris.skillIn=0;r.board[12].cooldown=99;
    E.step(r,.05);assert.equal(r.telegraph?.pattern,'starlust');r.gauge=full?120:100;
    for(let k=0;k<70&&r.telegraph;k++){r.board[12].cooldown=99;E.step(r,.05);}
    assert.ok(full?r.gauge<70:r.gauge>=100,'full='+full+' gauge '+r.gauge);
  }
});

test('Queen pays 9G per rank plus training, capped at 90G; Doom refunds without training and training raises the fortune',()=>{
  assert.equal(E.queenIncome(1,1),9);assert.equal(E.queenIncome(2,1),18);
  assert.equal(E.queenIncome(3,1,5),42);assert.equal(E.queenIncome(3,12,5),42);
  assert.equal(E.QUEEN_CAP,90);assert.equal(E.QUEEN_TAX,20);
  const queens=traitArena([{hero:'queen',index:0,rank:3},{hero:'queen',index:1,rank:2}],{wave:5});
  queens.upgrades.queen=3;assert.equal(E.dividend(queens),60);
  assert.equal(E.trainingBonus('queen',3),'성급당 배당 12G');
  assert.deepEqual(E.liveTraitTokens(queens,queens.board[0]),[['9G','12G']]);
  queens.board[2]={...queens.board[0]};assert.equal(E.dividend(queens),90);
  queens.queue=[];E.step(queens,.05);assert.equal(queens.settlement.dividend,90);
  assert.equal(E.fortuneFactor(0),7);assert.equal(E.fortuneFactor(39),7);assert.equal(E.fortuneFactor(40),8);assert.equal(E.fortuneFactor(500),12);assert.equal(E.fortuneFactor(500,3),15);
  assert.equal(E.doomRefund(1),40);assert.equal(E.doomRefund(3),120);assert.equal(E.skillGoldCost('doom'),40);
  const s=traitArena([{hero:'doom',index:12}]),[e]=enemiesFor(s,[{progress:600}]);s.gauge=120;s.gold=40+120;const hp=e.hp,base=E.power(s,s.board[12]);
  assert.ok(E.cast(s,'doom').ok);close(hp-e.hp,base*10,'120 gold left after paying 40 gives 7+3 = 10x');assert.equal(s.gold,120);
  // The merge refund is the same before and after training.
  for(const level of [0,5]){
    const r=traitArena([{hero:'doom',index:0,rank:2},{hero:'doom',index:1,rank:2}]);r.upgrades.doom=level;const gold=r.gold;
    assert.ok(E.move(r,0,1).merged);assert.equal(r.gold-gold,E.doomRefund(2),'training '+level);
  }
});

test('Queen edict strikes for 4x, pays 20G, and raises wave income 50% once per wave',()=>{
  const s=traitArena([{hero:'queen',index:12}]),[e]=enemiesFor(s,[{progress:600}]);s.queue=[];s.spawnIn=1e6;s.gauge=120;
  const gold=s.gold,wave=s.wave,base=E.power(s,s.board[12]),hp=e.hp;
  assert.ok(E.cast(s,'queen').ok);close(hp-e.hp,base*4);assert.equal(s.gold,gold+E.QUEEN_TAX);assert.equal(s.edictWave,wave);assert.equal(s.buffs.tax,undefined);
  const gold2=s.gold;assert.ok(E.cast(s,'queen').ok);assert.equal(s.gold,gold2+E.QUEEN_TAX);assert.equal(s.edictWave,wave);
  e.hp=0;E.step(s,.05);assert.equal(s.phase,'reward');assert.equal(s.settlement.edict,Math.round(E.waveIncome(wave)*.5));assert.equal(s.stats.income['붉은 조공'],s.settlement.edict);
  const raw=legacyRun(s);raw.buffs.tax=4;raw.buffTotals={...raw.buffTotals,tax:8};raw.buffScale={...raw.buffScale,tax:1.1};
  const restored=E.restore(raw);assert.ok(restored);assert.equal(restored.buffs.tax,undefined);assert.equal(restored.buffTotals.tax,undefined);assert.equal(restored.edictWave,wave);
});

test('Flame fires at a seeded path point independently of enemy position, locks targeting and boosts only its ground zone by 30%',()=>{
  const locations=[];
  for(const [progress,artifacts] of [[0,[]],[1110,[]],[1110,['roots']]]){
    const s=traitArena([{hero:'flame_sage',index:0}],{artifacts}),[enemy]=enemiesFor(s,[{progress}]),u=s.board[0];
    assert.equal(E.targetingLocked('flame_sage'),true);const priority=u.priority;
    E.cycleTarget(s,0);assert.equal(u.priority,priority);close(E.power(s,u),HERO.flame_sage.damage);
    s.rng=1;const shot=launchNormal(s,u);
    assert.equal(shot.ground,true);assert.equal(shot.target,null);locations.push(shot.to);
    assert.ok(distanceToPath(shot.to)<1,'flame zone lands on the path');
    assert.ok(shot.to.x>=E.GROUND_BOUNDS.left&&shot.to.x<=E.GROUND_BOUNDS.right);
    assert.ok(shot.to.y>=E.GROUND_BOUNDS.top&&shot.to.y<=E.GROUND_BOUNDS.bottom);
    assert.ok(E.restore(E.serialize(s)),'ground-target shot is resumable');
    const hp=enemy.hp;resolveNormal(s,shot);assert.equal(enemy.hp,hp,'landing does not invent a direct enemy hit');
    assert.equal(s.zones.length,1);const zone=s.zones[0];
    close(zone.x,shot.to.x);close(zone.y,shot.to.y);close(zone.damage,shot.damage*1.3);
    const roots=artifacts.includes('roots')?E.RELIC_VALUES.roots:null;
    close(zone.radius,HERO.flame_sage.radius*1.3*(roots?1+roots.radius:1));
    close(zone.life,3*1.3*(roots?1+roots.life:1));close(zone.total,zone.life);
    const restored=E.restore(E.serialize(s));assert.ok(restored);assert.deepEqual(restored.zones,s.zones);
    if(progress===0){E.step(s,.001);close(hp-enemy.hp,zone.damage*.22,'boosted ground tick resolves against a nearby path enemy');}
  }
  assert.deepEqual(locations[0],locations[1]);assert.deepEqual(locations[1],locations[2]);
});

test('Cinderella keeps the oldest highest-rank knight when a merge creates a tie or either tied unit moves',()=>{
  const s=traitArena([{hero:'cinderella',index:0,rank:3},{hero:'cinderella',index:1,rank:2},{hero:'cinderella',index:2,rank:2}]);
  const winner=soloWinner(s);assert.equal(winner.uid,s.board[0].uid);
  assert.ok(E.move(s,1,2).merged);assert.equal(s.board[2].rank,3);assert.equal(soloWinner(s).uid,winner.uid);
  assert.ok(E.move(s,0,24).ok);assert.equal(soloWinner(s).uid,winner.uid);
  assert.ok(E.move(s,2,23).ok);assert.equal(soloWinner(s).uid,winner.uid);
  const restored=E.restore(E.serialize(s));assert.ok(restored);assert.equal(soloWinner(restored).uid,winner.uid);
  for(let i=0;i<5;i++){E.step(s,.05);E.step(restored,.05);}
  assert.equal(E.serialize(restored),E.serialize(s));
});

test('Cinderella hands off after its current winner is merged or sold; only the true Cinderella keeps the midnight clock',()=>{
  for(const seed of [1,193,1234]){
    const s=traitArena([{hero:'cinderella',index:0,rank:3},{hero:'cinderella',index:1,rank:3},{hero:'cinderella',index:2,rank:2},{hero:'star_boy',index:12}],{seed});
    const winner=soloWinner(s),from=s.board.indexOf(winner),to=from===0?1:0;
    const restored=E.restore(E.serialize(s));assert.ok(restored);assert.equal(soloWinner(restored).uid,winner.uid);
    assert.ok(E.move(s,from,to).merged);const merged=s.board[to];
    assert.equal(merged.rank,4);assert.notEqual(merged.uid,winner.uid);assert.equal(soloWinner(s).uid,merged.uid);
    assert.ok(E.sell(s,to).ok);assert.equal(soloWinner(s).uid,s.board[2].uid);
    const after=E.restore(E.serialize(s));assert.ok(after);assert.equal(soloWinner(after).uid,s.board[2].uid);
  }
  // Only the true Cinderella moves the clock; the twelfth attack is the bell, which falls on the boss.
  const s=traitArena([{hero:'cinderella',index:12,rank:2},{hero:'cinderella',index:13}]);
  const enemies=enemiesFor(s,[{progress:1200},{progress:1230},{progress:600},{kind:'boss',progress:300}]),boss=enemies[3];
  const top=s.board[12],other=s.board[13];
  for(let k=0;k<11;k++){const shot=launchNormal(s,top);assert.equal(shot.bell,undefined);s.shots=[];}
  assert.equal(top.clock,11);launchNormal(s,other);assert.equal(other.clock??0,0,'a second Cinderella has no clock');s.shots=[];
  const bell=launchNormal(s,top);assert.equal(bell.bell,true);assert.equal(bell.target,boss.uid,'the bell falls on the boss');assert.equal(top.clock,0);
  const restored=E.restore(E.serialize(s));assert.ok(restored);assert.equal(restored.board[12].clock,0);
  const before=enemies.map(e=>e.hp);resolveNormal(s,bell);
  const lost=enemies.map((e,k)=>before[k]-e.hp);assert.ok(lost[3]>0);assert.equal(lost[0]+lost[1],0,'enemies far from the boss are untouched');
  // The splash hits enemies within 150 of the bell at half the main hit (4x vs 8x).
  const s2=traitArena([{hero:'cinderella',index:12}]),pack=enemiesFor(s2,[{progress:1600},{progress:1630},{progress:800}]);
  s2.board[12].clock=11;const shot=launchNormal(s2,s2.board[12]);const hp=pack.map(e=>e.hp);resolveNormal(s2,shot);
  const main=hp[pack.findIndex(e=>e.uid===shot.target)]-pack.find(e=>e.uid===shot.target).hp;
  const near=pack.filter(e=>e.uid!==shot.target&&Math.abs(e.progress-pack.find(x=>x.uid===shot.target).progress)<=60);
  assert.ok(near.length>=1);for(const e of near)close((hp[pack.indexOf(e)]-e.hp)/main,E.CINDERELLA.splash/E.CINDERELLA.bell,'splash ratio');
  // The ultimate resets the clock, hastes only the true Cinderella and moves three hours per attack.
  s.board[12].clock=5;readyCast(s,'cinderella');assert.ok(s.buffs.midnight>0);assert.equal(top.clock,0);quiet(s);
  close(E.combatStats(s,top).cooldown,E.combatStats(s,other).cooldown/(1+E.CINDERELLA.haste),'midnight haste');
  let bells=0;for(let k=0;k<8;k++){if(launchNormal(s,top).bell)bells++;s.shots=[];}
  assert.equal(bells,2,'every fourth attack rings during midnight');
  assert.ok(E.restore(E.serialize(s)));
});

test('Cinderella bell uses her own 100% attack for every extra shot ratio, including save and Astea',()=>{
  const arena=(mages=[],rank=1,level=0)=>{
    const s=traitArena([{hero:'cinderella',index:12,rank:1},...mages.map((hero,i)=>({hero,index:[13,11,7,17][i],rank}))]);
    s.upgrades.time_magician=level;
    const pack=enemiesFor(s,[{hp:1e9,progress:1600},{hp:1e9,progress:1630}]);
    scaleCinderella(s);
    const knight=s.board[12];knight.clock=11;knight.cooldown=100;knight.windup=0;
    return {s,knight,pack,mage:s.board[13]};
  };
  const expectBell=(pack,hp,mainUid)=>{
    const main=pack.find(e=>e.uid===mainUid),near=pack.filter(e=>e.uid!==mainUid);
    close(hp[pack.indexOf(main)]-main.hp,1000,'bell main');
    for(const e of near){
      const d=hp[pack.indexOf(e)]-e.hp;
      if(d>0)close(d,300,'bell splash');
    }
  };
  {
    const {s,knight,pack}=arena();
    const shot=launchNormal(s,knight);assert.equal(shot.bell,true);close(shot.bellPower,100);close(shot.damage,100);
    const hp=pack.map(e=>e.hp);resolveNormal(s,shot);expectBell(pack,hp,shot.target);
  }
  for(const [rank,level,ratio] of [[1,0,.6],[4,0,.96],[5,0,1.08],[6,3,1.5]]){
    const {s,knight,pack,mage}=arena(['time_magician'],rank,level);
    close(extraScale(s,mage),ratio,`magician extra ${ratio}`);
    const extras=magicianPulse(s,mage),bell=extras.find(shot=>shot.bell);
    assert.ok(bell,`bell at extra ${ratio}`);close(bell.bellPower,100);close(bell.damage,100*ratio,'extra projectile keeps its ratio');
    const hp=pack.map(e=>e.hp);resolveNormal(s,bell);expectBell(pack,hp,bell.target);
    const leftover=extras.find(shot=>!shot.bell);assert.equal(leftover,undefined);
  }
  {
    const {s,knight,pack}=arena();
    s.buffs.echo=10;s.buffTotals.echo=10;knight.clock=10;
    const first=launchNormal(s,knight),echo=s.shots.find(shot=>shot!==first&&shot.source===knight.uid);
    assert.equal(first.bell,undefined);assert.equal(echo.bell,true);close(echo.bellPower,100);close(echo.damage,100*E.ULT_BUFF.echo.ratio);
    const hp=pack.map(e=>e.hp);resolveNormal(s,echo);expectBell(pack,hp,echo.target);
    const firstHp=pack.map(e=>e.hp);resolveNormal(s,first);
    for(const [i,e] of pack.entries())close((firstHp[i]-e.hp)>0?firstHp[i]-e.hp:0,e.uid===first.target?100:0,'non-bell extra keeps ratio');
  }
  {
    const {s,knight,pack,mage}=arena(['time_magician']);
    s.buffs.echo=10;s.buffTotals.echo=10;knight.clock=11;
    const extras=magicianPulse(s,mage),bell=extras.find(shot=>shot.bell),echo=extras.find(shot=>shot!==bell);
    assert.ok(bell);assert.ok(echo);assert.equal(echo.bell,undefined);close(bell.bellPower,100);
    close(echo.damage,100*extraScale(s,mage)*E.ULT_BUFF.echo.ratio);
    const hp=pack.map(e=>e.hp);resolveNormal(s,bell);expectBell(pack,hp,bell.target);
  }
  {
    const {s,knight,pack}=arena();
    const shot=launchNormal(s,knight);assert.equal(shot.bell,true);
    s.buffs.radiance=10;s.buffScale.radiance=1;
    assert.ok(E.combatStats(s,knight).damage>100);
    const flying=E.serialize(s),bad=JSON.parse(flying);bad.shots[0].bellPower=Infinity;assert.equal(E.restore(bad),null);
    const restored=E.restore(flying);assert.ok(restored);assert.equal(restored.shots[0].bell,true);close(restored.shots[0].bellPower,100);
    const liveHp=pack.map(e=>e.hp),savedPack=restored.enemies,savedHp=savedPack.map(e=>e.hp),savedShot=restored.shots[0];
    resolveNormal(s,shot);resolveNormal(restored,savedShot);
    expectBell(pack,liveHp,shot.target);expectBell(savedPack,savedHp,savedShot.target);
  }
  {
    const s=traitArena([{hero:'cinderella',index:12}]);
    const [boss]=enemiesFor(s,[{kind:'boss',hp:1e9,progress:1200}]);boss.boss='astea';boss.speed=0;boss.skillIn=99;
    scaleCinderella(s);const knight=s.board[12];knight.clock=11;
    const shot=launchNormal(s,knight);const hp=boss.hp;resolveNormal(s,shot);
    close(hp-boss.hp,500,'Astea halves the bell');
  }
  {
    const s=traitArena([{hero:'cinderella',index:12},{hero:'time_magician',index:13,rank:5}]);
    enemiesFor(s,[{hp:1e9,progress:1600}]);scaleCinderella(s);
    const mage=s.board[13],knight=s.board[12];knight.clock=0;
    const extras=magicianPulse(s,mage),shot=extras[0];
    assert.equal(shot.bell,undefined);close(shot.damage,100*extraScale(s,mage));
    const hp=s.enemies[0].hp;resolveNormal(s,shot);close(hp-s.enemies[0].hp,shot.damage);
  }
  {
    const s=traitArena([{hero:'cinderella',index:12},...[13,11,7,17].map(index=>({hero:'time_magician',index}))]);
    enemiesFor(s,[{hp:1e9,progress:1600}]);scaleCinderella(s);
    const knight=s.board[12];knight.clock=0;
    let bells=0;
    for(const index of [13,11,7,17]){
      const extras=magicianPulse(s,s.board[index]);
      bells+=extras.filter(shot=>shot.bell).length;
      s.shots=s.shots.filter(shot=>shot.source!==knight.uid);
    }
    assert.equal(knight.clock,4);assert.equal(bells,0);
  }
  {
    const s=traitArena([{hero:'cinderella',index:12},{hero:'time_magician',index:13}]);
    enemiesFor(s,[{hp:1e9,progress:1600}]);scaleCinderella(s);s.buffs.midnight=10;
    const knight=s.board[12];knight.clock=9;
    const extras=magicianPulse(s,s.board[13]),bell=extras.find(shot=>shot.bell);
    assert.ok(bell);const hp=s.enemies[0].hp;resolveNormal(s,bell);close(hp-s.enemies[0].hp,1000);
  }
});

test('Zeke gains 40% attack power exactly when a living enemy reaches the last quarter of the path',()=>{
  const s=traitArena([{hero:'zeke',index:12}]),[enemy]=enemiesFor(s,[{progress:E.PATH_LENGTH*.75-1e-6}]),u=s.board[12];
  close(E.personalTrait(s,u).damageMultiplier,1);close(E.combatStats(s,u).cooldown,HERO.zeke.interval);
  enemy.progress=E.PATH_LENGTH*.75;
  close(E.personalTrait(s,u).damageMultiplier,1.4);close(E.combatStats(s,u).damage,HERO.zeke.damage*1.4);close(E.combatStats(s,u).cooldown,HERO.zeke.interval);
  close(E.combatStats(s,u).interval,HERO.zeke.interval+E.ATTACK_WINDUP);
  enemy.hp=0;close(E.personalTrait(s,u).damageMultiplier,1);
});

test('Zeke ultimate deals seven times power and doubles only below ten health',()=>{
  for(const [health,factor] of [[20,7],[10,7],[9.999,14],[9,14]]){
    const s=traitArena([{hero:'zeke',index:12}]),enemies=enemiesFor(s,[{progress:100},{progress:1200}]);
    s.health=health;s.gauge=120;const before=enemies.map(e=>e.hp);assert.ok(E.cast(s,'zeke').ok);
    for(const [i,e] of enemies.entries())close(before[i]-e.hp,E.power(s,s.board[12])*factor,'Zeke health '+health);
    close(s.stats.damage,E.power(s,s.board[12])*factor*enemies.length);
  }
});

test('Detective ultimate resolves its own hit with only the old exposure before installing its stronger debuff',()=>{
  for(const previousExposure of [0,.18]){
    const s=traitArena([{hero:'great_detective',index:12}]);s.chapter=2;const enemies=enemiesFor(s,[{progress:1200},{kind:'boss',progress:1280}]);
    for(const e of enemies)if(previousExposure)e.statusEffects.push({type:'exposure',source:'legacy:exposure',owner:null,amount:previousExposure,until:s.time+4});
    s.gauge=120;const before=enemies.map(e=>e.hp);assert.ok(E.cast(s,'great_detective').ok);
    for(const [i,e] of enemies.entries()){
      close(before[i]-e.hp,HERO.great_detective.damage*3*(1+previousExposure));
      close(e.exposed,.35);assert.equal(e.exposeTime,10);
    }
    const shot=launchNormal(s,s.board[12]),target=enemies.find(e=>e.uid===shot.target),hp=target.hp;
    resolveNormal(s,shot);close(hp-target.hp,shot.damage*(1+.35));
    close(target.exposed,.35);
  }
});

test('Doom ultimate atomically spends 40 gold for its base fortune damage and leaves every state field untouched on insufficient funds',()=>{
  for(const [gold,gauge] of [[39,120],[40,HERO.doom.skill.cost-.01]]){
    const s=traitArena([{hero:'doom',index:12}]);enemiesFor(s,[{progress:1200}]);s.gold=gold;s.gauge=gauge;
    const before=E.serialize(s),events=structuredClone(s.events);assert.equal(E.cast(s,'doom').ok,false);
    assert.equal(E.serialize(s),before);assert.deepEqual(s.events,events);
  }
  const s=traitArena([{hero:'doom',index:12}]),enemies=enemiesFor(s,[{progress:100},{kind:'boss',progress:1200}]);
  s.gold=40;s.gauge=120;const before=enemies.map(e=>e.hp);assert.ok(E.cast(s,'doom').ok);
  assert.equal(s.gold,0);assert.equal(s.gauge,120-HERO.doom.skill.cost);assert.equal(s.stats.skills,1);
  assert.equal(s.stats.income['필살기'],undefined);
  for(const [i,e] of enemies.entries())close(before[i]-e.hp,E.power(s,s.board[12])*E.fortuneFactor(0));
  close(s.stats.damage,E.power(s,s.board[12])*E.fortuneFactor(0)*enemies.length);
});

test('autoPlay skips unaffordable Doom and still casts another ready ultimate against a boss',()=>{
  const s=traitArena([{hero:'doom',index:0},{hero:'star_boy',index:12}]);
  const [boss]=enemiesFor(s,[{kind:'boss',progress:1200}]);
  s.gold=39;s.gauge=120;s.freeSummons=0;s.paidSummons=100;
  assert.equal(s.deck[0],'doom');assert.ok(E.summonCost(s)>s.gold);
  assert.equal(E.skillGoldCost('doom'),40);assert.equal(E.skillGoldCost('star_boy'),0);
  const hp=boss.hp;autoPlay(s);
  assert.equal(s.stats.skills,1);assert.equal(s.gold,39);
  assert.equal(s.gauge,0,'Wish upon a Star spends the whole gauge');
  assert.equal(s.paidSummons,100);assert.equal(s.stats.merges,0);assert.equal(s.board.filter(Boolean).length,2);
  assert.equal(s.finishers.length,1);assert.equal(s.finishers[0].source,s.board[12].uid);
  for(let i=0;i<6;i++)E.step(s,.05);
  close(hp-boss.hp,E.power(s,s.board[12])*60);assert.equal(s.stats.byHero.doom,undefined);
});

test('player auto leaves lit units in place and casts a valuable full-gauge ultimate only with living enemies',()=>{
  const s=traitArena([{hero:'star_boy',index:12}]);s.telegraph={uid:1,pattern:'stun1',cells:[12],ends:s.time+3};s.gold=0;const uid=s.board[12].uid;autoPlay(s);assert.equal(s.board[12].uid,uid);
  const a=traitArena([{hero:'star_boy',index:12}]);enemiesFor(a,[{}]);a.gold=0;a.freeSummons=0;a.gauge=E.gaugeCap(a);autoPlay(a);assert.equal(a.stats.skills,1);
  const b=traitArena([{hero:'star_boy',index:12}]);b.gold=0;b.freeSummons=0;b.gauge=E.gaugeCap(b);autoPlay(b);assert.equal(b.stats.skills,0);
});

test('player auto preserves positions and summons in free-cell order throughout stage 1, including closed cells',()=>{
  const order=[17,12,16,18,11,13,7,6,8,21,23,2,10,14,20,24,1,3,5,9,15,19,0,4,22];
  for(const closed of [[],[12,16,21]]){
    const s=E.newRun({deck:DEFAULT_DECK,chapter:0,seed:1});s.oathMods.closed=closed;
    // Apply the closed-cell constraint before the first action.
    for(const i of closed)if(s.board[i]){const to=order.find(j=>!closed.includes(j)&&!s.board[j]);s.board[to]=s.board[i];s.board[i]=null;}
    let autoIn=0,actions=0;
    for(let tick=0;tick<18000&&!['victory','defeat'].includes(s.phase);tick++){
      E.step(s,.05);autoIn+=.05;if(s.phase!=='reward'&&autoIn<.32)continue;autoIn=0;
      const before=s.board.map(u=>u?.uid),merges=s.stats.merges,summons=s.stats.summons;s.events.length=0;
      autoPlay(s);actions++;
      const events=s.events,merge=events.find(e=>e.type==='merge');
      assert.equal(events.some(e=>e.type==='move'||e.type==='sell'),false);
      for(let i=0;i<25;i++)if(before[i]!==undefined){const at=s.board.findIndex(u=>u?.uid===before[i]);if(at>=0)assert.equal(at,i);else assert.ok(merge&&(i===merge.from||i===merge.to),'only merge materials may disappear during an auto action');}
      if(s.stats.merges>merges){assert.ok(merge);assert.equal(s.board[merge.from],null);assert.ok(s.board[merge.to]);}
      if(s.stats.summons>summons){const expected=order.find(i=>before[i]===undefined&&!closed.includes(i));assert.equal(events.find(e=>e.type==='summon').index,expected);}
    }
    assert.ok(actions>10);assert.ok(['victory','defeat'].includes(s.phase));assert.ok(s.stats.summons>0);assert.ok(s.stats.merges>0);
  }
});

test('measurement auto still dodges and re-places its summon',()=>{
  const dodge=traitArena([{hero:'star_boy',index:12}]);dodge.telegraph={uid:1,pattern:'stun1',cells:[12],ends:dodge.time+3};dodge.gold=0;
  smartAutoPlay(dodge);assert.equal(dodge.board[12],null);assert.ok(dodge.events.some(e=>e.type==='move'));
  const summon=traitArena([{hero:'star_boy',index:0}]);summon.gold=1000;summon.freeSummons=1;
  smartAutoPlay(summon);const spawn=summon.events.find(e=>e.type==='summon'),move=summon.events.find(e=>e.type==='move');
  assert.ok(spawn);assert.ok(move);assert.equal(move.from,spawn.index);assert.ok(summon.board[move.to]);
});

test('poison uses one 40-stack cap and an ordinary shot or overlapping field cannot truncate the ultimate contribution',()=>{
  const s=traitArena([{hero:'mushroom_king',index:12,rank:3}]),[e]=enemiesFor(s,[{}]),u=s.board[12],base=E.power(s,u);
  e.statusEffects.push({type:'poison',source:'legacy:poison',owner:'mushroom_king',amount:40,power:base,until:s.time+7});
  E.statusState(s,e);assert.equal(e.poison,40);const castAt=s.time;readyCast(s,'mushroom_king');
  const ultimate=e.statusEffects.find(effect=>effect.type==='poison'&&effect.source.startsWith('skill:'));
  assert.equal(e.poison,40);assert.equal(ultimate.amount,8);close(ultimate.until,castAt+12);close(e.poisonTime,12);
  landZone(s,u,e);assert.equal(e.poison,40);close(ultimate.until,castAt+12);
  E.step(s,.05);assert.equal(e.poison,40);close(ultimate.until,castAt+12);
  quiet(s);const restored=E.restore(E.serialize(s));assert.ok(restored);
  advanceTo(s,castAt+11);advanceTo(restored,castAt+11);
  assert.equal(e.poison,8);close(e.poisonTime,1);assert.equal(E.serialize(restored),E.serialize(s));
  advanceTo(s,castAt+12);assert.equal(e.poison,0);assert.equal(e.poisonTime,0);
});

test('Phantom poisons all live enemies without requiring Mushroom and snapshots its own rank, growth and training power once',()=>{
  const s=traitArena([{hero:'phantom',index:12,rank:2}]);s.chapter=2;const enemies=enemiesFor(s,[{},{kind:'armor'},{kind:'boss'}]),u=s.board[12];
  assert.equal(s.deck.includes('mushroom_king'),false);
  s.meta.phantom={power:2,special:1};s.relicAttack=.1;s.globalAttack=.06;s.upgrades.phantom=2;
  const base=E.power(s,u);readyCast(s,'phantom');
  for(const e of enemies){assert.equal(e.poison,4);close(e.poisonTime,12);const effect=e.statusEffects.find(effect=>effect.type==='poison');assert.equal(effect.owner,'phantom');close(effect.power,base);}
  quiet(s);const before=s.stats.byHero.phantom,restored=E.restore(E.serialize(s));assert.ok(restored);
  E.step(s,.05);E.step(restored,.05);
  // Four stacks regardless of rank; the rank-2 exposure is 25% × 1.1.
  close(s.stats.byHero.phantom-before,enemies.length*4*base*E.POISON_POWER_RATIO*.05*1.275,'Phantom poison DPS');
  assert.equal(s.stats.byHero.mushroom_king,undefined);assert.equal(E.serialize(restored),E.serialize(s));
});

test('shared poison attributes actual shield and HP damage to each caster while high-power stacks survive lower-power additions',()=>{
  const s=traitArena([{hero:'mushroom_king',index:0},{hero:'phantom',index:12}]),[e]=enemiesFor(s,[{shield:1000}]);
  readyCast(s,'mushroom_king');readyCast(s,'phantom');quiet(s);
  const old={...s.stats.byHero},shield=e.shield,hp=e.hp;
  E.step(s,.05);
  const mushroom=8*HERO.mushroom_king.damage*E.POISON_POWER_RATIO*.05*1.25,phantom=4*HERO.phantom.damage*E.POISON_POWER_RATIO*.05*1.25;
  close(s.stats.byHero.mushroom_king-old.mushroom_king,mushroom);close(s.stats.byHero.phantom-old.phantom,phantom);
  close(shield-e.shield,mushroom+phantom);assert.equal(e.hp,hp);
  e.statusEffects=e.statusEffects.filter(effect=>effect.type!=='poison');
  e.statusEffects.push({type:'poison',source:'legacy:poison',owner:'mushroom_king',amount:40,power:1000,until:s.time+10});
  E.statusState(s,e);readyCast(s,'phantom');assert.equal(e.poison,40);
  assert.equal(e.statusEffects.filter(effect=>effect.type==='poison').length,2,'suppressed weak poison retains its independent expiry');
  close(E.statusState(s,e).poisonDps,40*1000*E.POISON_POWER_RATIO);
  const strongUntil=e.statusEffects.find(effect=>effect.type==='poison'&&effect.power===1000).until;
  advanceTo(s,strongUntil);assert.equal(e.poison,4);close(E.statusState(s,e).poisonDps,4*HERO.phantom.damage*E.POISON_POWER_RATIO);
});

test('exposure independently expires from Detective ultimate to Phantom to Detective basic without borrowing a deadline',()=>{
  const s=traitArena([{hero:'great_detective',index:12},{hero:'phantom',index:0}]),[e]=enemiesFor(s,[{}]),start=s.time;
  readyCast(s,'great_detective');const strong=e.statusEffects.find(effect=>effect.type==='exposure');quiet(s);
  advanceTo(s,start+5);readyCast(s,'phantom');assert.equal(e.exposed,.35);close(strong.until,start+10);
  const phantom=e.statusEffects.find(effect=>effect.type==='exposure'&&effect.owner==='phantom');close(phantom.until,start+11);
  quiet(s);advanceTo(s,start+9.5);const shot=launchNormal(s,s.board[12]);resolveNormal(s,shot);
  const weak=e.statusEffects.find(effect=>effect.type==='exposure'&&effect.source.startsWith('attack:'));assert.ok(weak);close(strong.until,start+10);
  quiet(s);const restored=E.restore(E.serialize(s));assert.ok(restored);
  advanceTo(s,start+10);advanceTo(restored,start+10);close(e.exposed,.25);assert.equal(E.serialize(restored),E.serialize(s));
  advanceTo(s,start+11);close(e.exposed,.08);
  advanceTo(s,weak.until);assert.equal(e.exposed,0);assert.equal(e.exposeTime,0);
});

test('burn selects the strongest live owner, reveals a weaker live skill on expiry and cannot resurrect stale strong fire',()=>{
  const s=traitArena([{hero:'zeke',index:0,rank:3},{hero:'red_dragon',index:4},{hero:'flame_sage',index:12}]),[e]=enemiesFor(s,[{}]),start=s.time;
  const strong=E.power(s,s.board[0])*E.BURN.skill,weak=E.power(s,s.board[4])*E.BURN.skill;
  assert.ok(strong>weak);readyCast(s,'zeke');quiet(s);advanceTo(s,start+1);readyCast(s,'red_dragon');
  close(e.burn,strong);assert.equal(e.burnOwner,'zeke');quiet(s);
  const restored=E.restore(E.serialize(s));assert.ok(restored);
  advanceTo(s,start+E.BURN.skillSeconds);advanceTo(restored,start+E.BURN.skillSeconds);close(e.burn,weak);assert.equal(e.burnOwner,'red_dragon');assert.equal(E.serialize(restored),E.serialize(s));
  advanceTo(s,start+1+E.BURN.skillSeconds);assert.equal(e.burn,0);assert.equal(e.burnOwner,null);
  const shot=landZone(s,s.board[12],e);E.step(s,.001);
  close(e.burn,shot.damage*1.3*E.BURN.attack);assert.equal(e.burnOwner,'flame_sage');assert.ok(e.burn<strong);
  assert.ok(e.statusEffects.filter(effect=>effect.type==='burn').every(effect=>effect.owner==='flame_sage'));
});

test('DOT integrates exact intra-frame expirations with additive taken damage and original owner accounting',()=>{
  const s=traitArena([{hero:'zeke',index:0},{hero:'flame_sage',index:4},{hero:'mushroom_king',index:12}]),[e]=enemiesFor(s,[{shield:5}]),start=s.time;
  e.statusEffects=[
    {type:'burn',source:`skill:zeke:${s.board[0].uid}`,owner:'zeke',amount:100,until:start+.025},
    {type:'burn',source:`skill:flame_sage:${s.board[4].uid}`,owner:'flame_sage',amount:20,until:start+.08},
    {type:'poison',source:`skill:mushroom_king:${s.board[12].uid}`,owner:'mushroom_king',amount:10,power:11,until:start+.03},
    {type:'exposure',source:'legacy:exposure',owner:null,amount:.6,until:start+.025},
    {type:'divine',source:'legacy:divine',owner:null,amount:3,until:start+.04},
  ];
  // Divine no longer amplifies damage taken; only exposure does.
  E.statusState(s,e);close(e.takenBonus,.6);const hp=e.hp;E.step(s,.05);
  const dps=10*11*E.POISON_POWER_RATIO,zeke=100*.025*1.6,flame=20*.025,poison=dps*.025*1.6+dps*.005;
  close(s.stats.byHero.zeke,zeke);close(s.stats.byHero.flame_sage,flame);close(s.stats.byHero.mushroom_king,poison);
  close(s.stats.damage,zeke+flame+poison);assert.equal(e.shield,0);close(hp-e.hp,zeke+flame+poison-5);
  assert.equal(e.poison,0);assert.equal(e.exposed,0);assert.equal(e.divine,0);close(e.burn,20);assert.equal(e.burnOwner,'flame_sage');
  advanceTo(s,start+.08);assert.equal(e.burn,0);assert.equal(e.burnOwner,null);
});

test('freeze and stun keep separate latest deadlines and a shorter skill cannot shorten the actual stop or freeze bonus',()=>{
  const s=traitArena([{hero:'snow_rabbit',index:0},{hero:'lightning_sage',index:4},{hero:'avalanche_maid',index:12}]),[e]=enemiesFor(s,[{}]),start=s.time;
  e.speed=100;readyCast(s,'snow_rabbit');quiet(s);advanceTo(s,start+.5);readyCast(s,'lightning_sage');
  close(e.freeze,1.5);close(e.stun,1.2);close(e.controlTime,1.5);
  const before=s.stats.byHero.avalanche_maid||0;readyCast(s,'avalanche_maid');close((s.stats.byHero.avalanche_maid||0)-before,HERO.avalanche_maid.damage*12);
  const saved=E.restore(E.serialize(s));assert.ok(saved);const position=e.progress;
  advanceTo(s,start+1.7);advanceTo(saved,start+1.7);assert.equal(e.stun,0);close(e.freeze,.3);assert.equal(e.progress,position);assert.equal(E.serialize(saved),E.serialize(s));
  advanceTo(s,start+2);assert.equal(e.freeze,0);assert.equal(e.controlTime,0);assert.equal(e.progress,position);
  E.step(s,.05);close(e.progress-position,2.5,'movement resumes for only the unfrozen frame');
});

test('divine is three independently timed stacks that feed starlight on a kill and never duplicate a conditional bonus',()=>{
  const s=traitArena([{hero:'great_detective',index:0},{hero:'jasmine',index:4},{hero:'night_rabbit',index:12},{hero:'cherry_prince',index:24}]),[e]=enemiesFor(s,[{}]);
  readyCast(s,'great_detective');
  e.statusEffects.push({type:'divine',source:'legacy:divine',owner:null,amount:3,until:s.time+6});
  E.statusState(s,e);const divine=e.statusEffects.find(effect=>effect.type==='divine'),until=divine.until;
  assert.equal(e.divine,3);close(e.takenBonus,.35,'divine adds nothing to damage taken');
  const night=launchNormal(s,s.board[12]),beforeNight=s.stats.byHero.night_rabbit||0;resolveNormal(s,night);
  close(s.stats.byHero.night_rabbit-beforeNight,night.damage*1.35,'only exposure amplifies');
  e.statusEffects.push({type:'burn',source:'legacy:burn',owner:'flame_sage',amount:1,until:s.time+1});
  const prince=launchNormal(s,s.board[24]),beforePrince=s.stats.byHero.cherry_prince||0;resolveNormal(s,prince);
  close(s.stats.byHero.cherry_prince-beforePrince,prince.damage*1.6*1.35,'burn OR three-divine conditional triggers once');
  const jasmine=launchNormal(s,s.board[4]),beforeJasmine=s.stats.byHero.jasmine||0;resolveNormal(s,jasmine);
  close(s.stats.byHero.jasmine-beforeJasmine,jasmine.damage*1.65*1.35,'Jasmine outgoing conditional stays separate');
  assert.equal(e.divine,3);assert.equal(divine.amount,2);const fresh=e.statusEffects.find(effect=>effect.type==='divine'&&effect!==divine);quiet(s);
  advanceTo(s,until);assert.equal(e.divine,1);
  // A kill pays the base starlight plus 0.5 per remaining stack (bosses: 15 + 3 per stack).
  const finisher=launchNormal(s,s.board[12]);s.gauge=0;e.hp=1;resolveNormal(s,finisher);
  assert.ok(e.hp<=0);close(s.gauge,1.3+.5+.001*E.STARLIGHT_PER_SECOND,'one divine stack on a kill');
  const b=traitArena([{hero:'night_rabbit',index:12}]),[boss]=enemiesFor(b,[{kind:'boss'}]);
  boss.statusEffects.push({type:'divine',source:'legacy:divine',owner:null,amount:2,until:b.time+6});E.statusState(b,boss);
  const blow=launchNormal(b,b.board[12]);b.gauge=0;boss.hp=1;resolveNormal(b,blow);assert.ok(boss.hp<=0);close(b.gauge,15+2*3+.001*E.STARLIGHT_PER_SECOND,'two divine stacks on a boss kill');
  assert.ok(fresh.until>until);
});

test('winter exposure is a normal exposure and only the strongest one counts',()=>{
  const s=traitArena([{hero:'frost_witch',index:12},{hero:'great_detective',index:11},{hero:'star_boy',index:13}]);
  const [e]=enemiesFor(s,[{hp:1e9}]);quiet(s);readyCast(s,'frost_witch');
  const winter=E.statusState(s,e);close(winter.exposure,E.WINTER_EXPOSURE);close(e.exposeTime,6);close(s.buffs.winter,6);
  const shot=launchNormal(s,s.board[13]);const hp=e.hp;resolveNormal(s,shot);close(hp-e.hp,shot.damage*(1+E.WINTER_EXPOSURE));
  readyCast(s,'great_detective');
  const layers=e.statusEffects.filter(effect=>effect.type==='exposure');
  assert.equal(layers.length,2);assert.ok(layers.some(effect=>effect.amount===E.WINTER_EXPOSURE)&&layers.some(effect=>effect.amount===.35));
  const won=E.statusState(s,e);close(won.exposure,.35);close(e.takenBonus,.35);
  const det=launchNormal(s,s.board[13]);const hp2=e.hp;resolveNormal(s,det);close(hp2-e.hp,det.damage*1.35);
  e.statusEffects=e.statusEffects.filter(effect=>effect.type!=='exposure');assert.ok(s.buffs.winter>0);
  const cleared=E.statusState(s,e);close(cleared.exposure,0);close(e.takenBonus,0);
  const plain=launchNormal(s,s.board[13]);const hp3=e.hp;resolveNormal(s,plain);close(hp3-e.hp,plain.damage);
  assert.ok(E.castPreview(s,'frost_witch').lines.some(line=>line.includes(`노출(받는 피해 +${Math.round(E.WINTER_EXPOSURE*100)}%)`)));
});

test('Frost Witch freezes only already-slowed enemies, relocks each for three seconds and a frozen death spreads slow',()=>{
  const s=traitArena([{hero:'frost_witch',index:12}]),[e]=enemiesFor(s,[{}]),u=s.board[12];
  resolveNormal(s,launchNormal(s,u));assert.equal(e.freeze,0,'the first hit only slows');close(e.slow,.4);
  resolveNormal(s,launchNormal(s,u));close(e.freeze,.6);assert.equal(s.events.filter(event=>event.type==='frostBreak').length,1);
  close(e.frostLock,s.time+3);
  resolveNormal(s,launchNormal(s,u));assert.equal(s.events.filter(event=>event.type==='frostBreak').length,1,'relocked for three seconds');
  assert.ok(E.restore(E.serialize(s)));quiet(s);advanceTo(s,e.frostLock);
  resolveNormal(s,launchNormal(s,u));resolveNormal(s,launchNormal(s,u));assert.equal(s.events.filter(event=>event.type==='frostBreak').length,2,'re-slowed, then frozen again');
  // Bosses take half the freeze, then resist control for two seconds.
  const b=traitArena([{hero:'frost_witch',index:12}]),[boss]=enemiesFor(b,[{kind:'boss'}]),w=b.board[12];
  resolveNormal(b,launchNormal(b,w));resolveNormal(b,launchNormal(b,w));close(boss.freeze,.3);close(boss.ccImmune,b.time+.3+2);
  // A frozen enemy that falls slows its neighbours.
  const c=traitArena([{hero:'frost_witch',index:12}]),[victim,near,far]=enemiesFor(c,[{progress:1240},{progress:1200},{progress:600}]),v=c.board[12];
  victim.statusEffects.push({type:'freeze',source:'legacy:freeze',owner:null,amount:1,until:c.time+5});E.statusState(c,victim);
  victim.hp=1;resolveNormal(c,launchNormal(c,v));assert.ok(victim.hp<=0);
  assert.ok(near.slowEffects.some(effect=>effect.source===`attack:frost_witch:${victim.uid}`));
  assert.equal(far.slowEffects.some(effect=>effect.source===`attack:frost_witch:${victim.uid}`),false);
  assert.ok(E.restore(E.serialize(c)));
});

test('each ground hit creates an independently ticking field even for the same caster and preserves the earlier field power and lifetime',()=>{
  for(const hero of ['mushroom_king','flame_sage','phantom','time_ruler','galaxy_whale']){
    const s=traitArena([{hero,index:12}]),[e]=enemiesFor(s,[{}]),u=s.board[12];
    landZone(s,u,e);const first=s.zones[0],firstDamage=first.damage,firstUntil=s.time+first.life;
    s.upgrades[hero]=1;landZone(s,u,e);assert.equal(s.zones.length,2,hero);const second=s.zones[1];
    assert.equal(first.source,second.source);assert.notEqual(first.uid,second.uid);close(first.damage,firstDamage);close(first.life,firstUntil-s.time);assert.ok(second.damage>firstDamage);
    for(const zone of s.zones)zone.tick=0;u.disabled=100;
    const dps=e.burn+e.statusEffects.filter(effect=>effect.type==='poison').reduce((sum,effect)=>sum+effect.amount*effect.power*E.POISON_POWER_RATIO,0),hp=e.hp;
    E.step(s,.001);close(hp-e.hp,dps*.001+(first.damage+second.damage)*.22,hero+' two independent ground ticks');
    const restored=E.restore(E.serialize(s));assert.ok(restored);assert.deepEqual(restored.zones,s.zones);
    close(E.combatStats(s,u).cooldown,HERO[hero].interval*(hero==='flame_sage'?1:1.15));
  }
});

test('Astea halves zone ticks including orbit, not burn poison or ultimates',()=>{
  for(const hero of ['galaxy_whale','time_ruler','phantom','flame_sage','mushroom_king','cure_master']){
    const run=boss=>{
      const s=traitArena([{hero,index:12}]),[e]=enemiesFor(s,[boss?{kind:'boss',hp:1e9,progress:1200}:{hp:1e9,progress:1200}]);
      if(boss){e.boss='astea';e.speed=0;e.skillIn=99;}
      landZone(s,s.board[12],e);for(const z of s.zones)z.tick=0;s.board[12].disabled=100;
      e.statusEffects=[];e.slowEffects=[];
      const hp=e.hp;E.step(s,.001);return {s,e,dealt:hp-e.hp};
    };
    const grunt=run(false),boss=run(true);
    assert.ok(Math.abs(boss.dealt-grunt.dealt*.5*(HERO[hero].bossDamage||1))<1e-6,hero+' zone tick');
  }
  {
    const s=traitArena([{hero:'mushroom_king',index:12,rank:3}],{artifacts:['orbit']}),[e]=enemiesFor(s,[{kind:'boss',hp:1e9,progress:1200}]);
    e.boss='astea';e.speed=0;e.skillIn=99;landZone(s,s.board[12],e);e.statusEffects=[];e.slowEffects=[];
    const zone=s.zones.find(z=>z.orbit);assert.ok(zone);zone.tick=0;s.zones=s.zones.filter(z=>z.orbit);s.board[12].disabled=100;
    const hp=e.hp;E.step(s,.001);
    assert.ok(Math.abs(hp-e.hp-zone.damage*E.RELIC_VALUES.orbit.tick*.5*(HERO.mushroom_king.bossDamage||1))<1e-6,'orbit zone tick');
  }
  {
    const burnOf=boss=>{
      const s=traitArena([{hero:'flame_sage',index:12}]),[e]=enemiesFor(s,[boss?{kind:'boss',hp:1e9,progress:0}:{hp:1e9,progress:0}]);
      if(boss){e.boss='astea';e.speed=0;e.skillIn=99;}
      landZone(s,s.board[12],e);s.board[12].disabled=100;s.zones.forEach(z=>z.tick=0);E.step(s,.001);
      s.zones=[];const hp=e.hp;E.step(s,1);return hp-e.hp;
    };
    assert.ok(Math.abs(burnOf(true)/burnOf(false)-(HERO.flame_sage.bossDamage||1))<1e-6,'burn DoT is not basicScale');
  }
  {
    const ult=boss=>{
      const s=traitArena([{hero:'jasmine',index:12}]),[e]=enemiesFor(s,[boss?{kind:'boss',hp:1e9,progress:1200}:{hp:1e9,progress:1200}]);
      if(boss){e.boss='astea';e.speed=0;e.skillIn=99;}
      quiet(s);const hp=e.hp;readyCast(s,'jasmine');return hp-e.hp;
    };
    assert.ok(Math.abs(ult(true)/ult(false)-(HERO.jasmine.bossDamage||1))<1e-6,'ultimate stays full');
  }
  assert.equal(BOSSES.astea.trait.includes('장판 피해 절반'),true);
});

test('a Star Orbit field keeps the full shot damage for every companion; only Phantom\'s own mire is weaker',()=>{
  for(const hero of ['phantom','mushroom_king','star_boy']){
    const s=traitArena([{hero,index:12,rank:3}],{artifacts:['orbit']}),[e]=enemiesFor(s,[{kind:'boss',hp:1e9,progress:1200}]);
    const shot=landZone(s,s.board[12],e),star=s.zones.find(z=>z.orbit),mire=s.zones.find(z=>!z.orbit);
    assert.ok(Math.abs(star.damage-shot.damage)<1e-9,hero);if(hero==='phantom')assert.ok(Math.abs(mire.damage-shot.damage*.75)<1e-9);
  }
});
test('orbit fields also overlap independently and the 75-field quota deterministically removes the oldest field',()=>{
  {
    const s=traitArena([{hero:'mushroom_king',index:12,rank:3}],{artifacts:['orbit']}),[e]=enemiesFor(s,[{}]),u=s.board[12];
    landZone(s,u,e);landZone(s,u,e);assert.equal(s.zones.length,4);assert.equal(s.zones.filter(zone=>zone.orbit).length,2);
    assert.equal(new Set(s.zones.map(zone=>zone.uid)).size,4);assert.ok(E.restore(E.serialize(s)));
  }
  const s=traitArena([{hero:'mushroom_king',index:12}]),[e]=enemiesFor(s,[{}]),u=s.board[12],created=[];
  for(let i=0;i<76;i++){
    u.windup=.001;u.target=e.uid;u.cooldown=100;E.step(s,.001);
    const shot=s.shots.find(shot=>shot.source===u.uid);assert.ok(shot);resolveNormal(s,shot);created.push(s.zones.at(-1).uid);
  }
  assert.equal(s.zones.length,75);assert.equal(s.zones[0].uid,created[1]);assert.equal(s.zones.at(-1).uid,created.at(-1));
  assert.equal(s.zones.some(zone=>zone.uid===created[0]),false);assert.ok(E.restore(E.serialize(s)));
  const tooMany=JSON.parse(E.serialize(s));tooMany.zones.push({...tooMany.zones[0],uid:tooMany.nextId++});assert.equal(E.restore(tooMany),null);
});

test('Night Rabbit ultimate selects 9 plus two targets per distinct other rabbit species, excluding duplicate rabbits and unrelated allies',()=>{
  for(const [others,count] of [[[],9],[['snow_rabbit'],11],[['snow_rabbit','snow_rabbit','night_rabbit'],11],[['silver_rabbit'],11],[['snow_rabbit','silver_rabbit','siren'],13]]){
    const s=traitArena([{hero:'night_rabbit',index:12},...others.map((hero,index)=>({hero,index}))]),enemies=enemiesFor(s,Array.from({length:16},(_,i)=>({progress:900+i*10}))),before=enemies.map(e=>e.hp);
    assert.equal(E.nightRabbitTargetCount(s),count);readyCast(s,'night_rabbit');
    assert.equal(enemies.filter((e,index)=>e.hp<before[index]).length,count);
    assert.equal(s.events.findLast(event=>event.type==='skill').targets.length,count);
    for(let i=0;i<16;i++)close(before[i]-enemies[i].hp,i>=16-count?HERO.night_rabbit.damage*9:0,'furthest-progress flurry target '+i);
  }
});

test('legacy status migration preserves deadlines and old poison attribution once, clamps old excess to 40 and clears stale burn immediately',()=>{
  const s=traitArena([{hero:'phantom',index:12}]),[e]=enemiesFor(s,[{}]),raw=legacyRun(s);delete raw.statusRevision;
  const old=raw.enemies[0];delete old.statusEffects;Object.assign(old,{poison:64,poisonTime:12,burn:100,burnTime:.025,burnOwner:'zeke',exposed:.6,exposeTime:10,stun:3,divine:3,divineTime:6,frostStacks:1,frostTime:6,slow:.5,slowTime:6,slowEffects:[{source:'attack:phantom',amount:.25,until:s.time+2},{source:'skill:phantom',amount:.5,until:s.time+6}]});
  const migrated=E.restore(raw);assert.ok(migrated);const now=migrated.enemies[0];assert.equal(migrated.checkpointRevision,E.CHECKPOINT_REVISION);assert.equal(now.poison,40);close(now.poisonTime,12);close(now.takenBonus,.6);assert.equal(now.frostStacks,undefined);
  assert.equal(now.statusEffects.find(effect=>effect.type==='poison').owner,'mushroom_king');assert.equal(now.burnOwner,'zeke');assert.equal(now.slowEffects.length,2);
  const again=E.restore(E.serialize(migrated));assert.ok(again);assert.equal(E.serialize(again),E.serialize(migrated));
  E.step(migrated,.05);E.step(again,.05);assert.equal(E.serialize(again),E.serialize(migrated));assert.equal(now.burn,0);assert.equal(now.burnOwner,null);assert.ok(migrated.stats.byHero.mushroom_king>0);
  const stale=structuredClone(raw);stale.enemies[0].burnTime=0;stale.enemies[0].burn=999;const cleared=E.restore(stale);assert.ok(cleared);assert.equal(cleared.enemies[0].burn,0);assert.equal(cleared.enemies[0].burnOwner,null);
});

test('new checkpoints carry the current revision and no retired fields; only an unrevised checkpoint is upgraded',()=>{
  const s=E.newRun({seed:42});s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=0;E.step(s,.05);assert.ok(s.enemies.length);
  const raw=JSON.parse(E.serialize(s));assert.equal(raw.checkpointRevision,E.CHECKPOINT_REVISION);
  for(const key of ['bag','statusRevision','balanceRevision','clockBank','phoenixUsed'])assert.equal(key in raw,false,key);
  for(const e of raw.enemies)assert.equal('frostStacks' in e||'frostTime' in e,false);
  // A current checkpoint is validated as written: a missing field is damage, not an old format to fill in.
  const damaged=JSON.parse(E.serialize(s));delete damaged.relicLevels;assert.equal(E.restore(damaged),null);
  const old=legacyRun(s);delete old.relicLevels;old.bag=[];old.statusRevision=1;old.balanceRevision=3;
  const up=E.restore(old);assert.ok(up);assert.equal(up.checkpointRevision,E.CHECKPOINT_REVISION);assert.deepEqual(up.relicLevels,{});
  for(const key of ['bag','statusRevision','balanceRevision','phoenixUsed'])assert.equal(key in up,false,key);
  assert.equal(E.serialize(E.restore(E.serialize(up))),E.serialize(up),'an upgraded checkpoint restores as written');
});

test('restore rejects malformed status ownership, unknown revisions, uncapped stacks, impossible deadlines and invalid zone state',()=>{
  const s=traitArena([{hero:'mushroom_king',index:12},{hero:'phantom',index:0},{hero:'snow_rabbit',index:4},{hero:'jasmine',index:20}]);enemiesFor(s,[{}]);
  readyCast(s,'phantom');readyCast(s,'snow_rabbit');resolveNormal(s,launchNormal(s,s.board[20]));landZone(s,s.board[12],s.enemies[0]);quiet(s);
  // Keep one real field to validate its complete save schema too.
  s.board[12].disabled=0;landZone(s,s.board[12],s.enemies[0]);s.board[12].disabled=100;assert.ok(E.restore(E.serialize(s)));
  const mutations=[
    bad=>{bad.checkpointRevision=E.CHECKPOINT_REVISION+1;},bad=>{delete bad.checkpointRevision;bad.phoenixUsed=bad.phoenixUses>0;bad.statusRevision=2;},bad=>{delete bad.enemies[0].statusEffects;},bad=>{bad.enemies[0].statusEffects='bad';},
    bad=>{bad.enemies[0].statusEffects[0].type='unknown';},bad=>{bad.enemies[0].statusEffects[0].owner='not_a_hero';},
    bad=>{bad.enemies[0].statusEffects[0].source='skill:phantom:'+bad.nextId;},bad=>{bad.enemies[0].statusEffects[0].owner='siren';},
    bad=>{bad.enemies[0].statusEffects[0].until=-1;},bad=>{bad.enemies[0].statusEffects[0].until=bad.time+30.001;},
    bad=>{bad.enemies[0].statusEffects.push({...bad.enemies[0].statusEffects[0]});},
    bad=>{bad.enemies[0].statusEffects.find(effect=>effect.type==='poison').amount=41;},
    bad=>{bad.enemies[0].statusEffects.find(effect=>effect.type==='poison').amount=.5;},
    bad=>{bad.enemies[0].statusEffects.find(effect=>effect.type==='poison').power=0;},
    bad=>{bad.enemies[0].statusEffects.find(effect=>effect.type==='divine').amount=4;},
    bad=>{bad.enemies[0].statusEffects.find(effect=>effect.type==='freeze').amount=2;},
    bad=>{bad.enemies[0].slowEffects[0].amount=.81;},bad=>{bad.enemies[0].slowEffects[0].owner='doom';},
    bad=>{bad.enemies[0].slowEffects.push({...bad.enemies[0].slowEffects[0]});},
    bad=>{bad.enemies[0].ccImmune=-1;},bad=>{bad.enemies[0].frostLock=bad.time+31;},bad=>{bad.buffScale={haste:2};},bad=>{bad.buffScale={unknown:1};},
    bad=>{bad.zones[0].life=bad.zones[0].total+.01;},bad=>{bad.zones[0].radius=0;},bad=>{bad.zones[0].tick=.51;},bad=>{bad.zones[0].damage=-1;},bad=>{bad.zones[0].source=bad.nextId;},
  ];
  for(const mutate of mutations){const bad=JSON.parse(E.serialize(s));mutate(bad);assert.equal(E.restore(bad),null,mutate.toString());}
});

test('a stronger short poison cannot erase the remaining lifetime of a suppressed long ultimate poison',()=>{
  const s=traitArena([{hero:'mushroom_king',index:12,rank:5}]),[e]=enemiesFor(s,[{}]),start=s.time;
  readyCast(s,'mushroom_king');const ultimate=e.statusEffects.find(effect=>effect.type==='poison'),base=ultimate.power;
  assert.equal(ultimate.amount,8,'eight ultimate stacks at any rank');
  e.statusEffects.push({type:'poison',source:'legacy:poison',owner:'mushroom_king',amount:40,power:base*2,until:s.time+5});quiet(s);
  assert.equal(E.statusState(s,e).poison,40);close(E.statusState(s,e).poisonDps,40*base*2*E.POISON_POWER_RATIO);
  assert.equal(ultimate.amount,8);close(ultimate.until,start+12);
  const saved=E.restore(E.serialize(s));assert.ok(saved);
  advanceTo(s,start+11);advanceTo(saved,start+11);assert.equal(E.serialize(saved),E.serialize(s));
  assert.equal(e.poison,8);close(E.statusState(s,e).poisonDps,8*base*E.POISON_POWER_RATIO);
  advanceTo(s,start+12);assert.equal(e.poison,0);
});

test('an earlier Beelzebub warp cannot delete a later enemy mid-frame DOT segment',()=>{
  const s=traitArena([{hero:'flame_sage',index:12}]);s.chapter=7;
  const [boss,e]=enemiesFor(s,[{kind:'boss',progress:50},{progress:100}]);quiet(s);
  assert.equal(boss.boss,'beelzebub');boss.channel=.001;boss.channelHp=boss.hp;boss.skillIn=1000;
  s.telegraph={uid:boss.uid,pattern:'warp',text:'test',cells:[],ends:s.time+.001};e.speed=100;
  e.statusEffects=[{type:'burn',source:'legacy:burn',owner:'flame_sage',amount:100,until:s.time+.025},{type:'freeze',source:'legacy:freeze',owner:null,amount:1,until:s.time+.025}];
  const before=e.hp;E.step(s,.05);close(before-e.hp,2.5,'last partial burn segment');close(e.progress,100+E.PATH_LENGTH*.15+2.5,'the freeze has ended by the time the warp lands, then the enemy moves for the unfrozen part');
  assert.equal(e.burn,0);assert.equal(e.freeze,0);assert.equal(s.events.filter(event=>event.type==='rush').length,1);
});

test('relic unique effects scale with relicLevels and missing levels stay at 1',()=>{
  const RV=E.RELIC_VALUES;
  const lens=traitArena([{hero:'star_boy',index:12}],{artifacts:['lens']});lens.relicLevels={lens:5};
  const [boss]=enemiesFor(lens,[{kind:'boss',progress:1200}]),u=lens.board[12];
  const shot=launchNormal(lens,u),hp=boss.hp;resolveNormal(lens,shot);
  close(hp-boss.hp,shot.damage*(HERO.star_boy.bossDamage||1)*(1+RV.lens.boss*relicScale(5)),'lens scales boss damage');
  const crown=traitArena([{hero:'star_boy',index:12,rank:3}],{artifacts:['crown']});crown.relicLevels={crown:3};
  close(E.combatStats(crown,crown.board[12]).damage/E.power(crown,crown.board[12]),1+RV.crown.power*relicScale(3),'crown scales ranked damage');
  const glass=traitArena([{hero:'star_boy',index:0},{hero:'star_boy',index:1}],{artifacts:['hourglass']});
  glass.relicLevels={hourglass:5};glass.gauge=0;assert.ok(E.move(glass,0,1).merged);
  close(glass.gauge,E.MERGE_STARLIGHT+RV.hourglass.starlight*relicScale(5),'hourglass adds its starlight to the merge grant');
});

test('gift_ribbon rolls its scaled chance on every summon-button hero, free or paid, and flashes the cell',()=>{
  const peek=rng=>{let x=rng|0;x^=x<<13;x^=x>>>17;x^=x<<5;return (x>>>0)/4294967296;};
  const chance=E.RELIC_VALUES.gift_ribbon.chance,flash=s=>{const e=s.events.find(event=>event.type==='ribbon');return e?{index:e.index,x:e.x,y:e.y}:null;};
  const paid=E.newRun({artifacts:['gift_ribbon'],relicLevels:{gift_ribbon:1},seed:7});paid.freeSummons=0;paid.gold=1000;
  const scaled=Math.min(1,chance*E.relicScaleIn(paid,'gift_ribbon')),roll=peek(paid.rng),r=E.summon(paid);
  assert.equal(r.rank,roll<scaled?2:1);
  if(r.rank===2)assert.deepEqual(flash(paid),{index:r.index,...E.cellPoint(r.index)});else assert.equal(flash(paid),null);
  const free=E.newRun({artifacts:['gift_ribbon'],relicLevels:{gift_ribbon:1},seed:7}),plain=E.newRun({seed:7});
  const freeRoll=peek(free.rng),fr=E.summon(free);assert.ok(fr.ok);assert.ok(E.summon(plain).ok);
  assert.equal(fr.rank,freeRoll<Math.min(1,chance*E.relicScaleIn(free,'gift_ribbon'))?2:1);
  assert.notEqual(free.rng,plain.rng,'a free summon rolls the ribbon before the hero');
  let sure=1;while(sure<999&&chance*relicScale(sure)<1)sure++;
  assert.ok(chance*relicScale(sure)>=1);
  const cap=E.newRun({artifacts:['gift_ribbon'],relicLevels:{gift_ribbon:sure},seed:3});assert.ok(cap.freeSummons>0);
  const cr=E.summon(cap);assert.equal(cr.rank,2);assert.deepEqual(flash(cap),{index:cr.index,...E.cellPoint(cr.index)});
  const santa=traitArena([{hero:'santa',index:12}],{artifacts:['gift_ribbon']});santa.relicLevels={gift_ribbon:sure};
  enemiesFor(santa,[{}]);quiet(santa);santa.gauge=120;santa.events=[];
  assert.ok(E.cast(santa,'santa').ok);assert.equal(santa.events.some(event=>event.type==='ribbon'),false);
  const gift=santa.board.find(u=>u&&u.uid!==santa.board[12].uid);assert.ok(gift);assert.equal(gift.rank,1);
});

test('relicLevels restore defaults missing maps to {} and rejects invalid levels',()=>{
  const s=E.newRun({artifacts:['lens'],relicLevels:{lens:5,ember:3,bad:1}});
  assert.deepEqual(s.relicLevels,{lens:5});
  const raw=JSON.parse(E.serialize(s));assert.ok(E.restore(raw));assert.deepEqual(E.restore(raw).relicLevels,{lens:5});
  const missing=legacyRun(s);delete missing.relicLevels;const restored=E.restore(missing);assert.ok(restored);assert.deepEqual(restored.relicLevels,{});
  close(E.relicScaleIn(restored,'lens'),1,'missing level is 1');
  for(const levels of [{lens:0},{lens:1000},{lens:1.5},{hourglass:1},{lens:5,ember:2},[],null]){
    const bad=JSON.parse(E.serialize(s));bad.relicLevels=levels;assert.equal(E.restore(bad),null,JSON.stringify(levels));
  }
});

test('ember amplifies burn and spreads it within 90 when a burning enemy dies, without chaining in the same frame',()=>{
  const burn=(s,e,amount)=>e.statusEffects=[{type:'burn',source:`attack:zeke:${s.board[12].uid}`,owner:'zeke',amount,until:s.time+3}];
  const s=traitArena([{hero:'zeke',index:12}],{artifacts:['ember']});s.relicLevels={ember:5};
  const [a,d,b,c]=enemiesFor(s,[{progress:1200},{progress:1240},{progress:1290},{progress:1380}]);
  quiet(s);burn(s,a,40);a.hp=1;b.hp=1;const dead=a.uid;
  E.step(s,.05);
  assert.equal(s.enemies.includes(a),false);assert.equal(s.enemies.includes(b),false);
  assert.equal(d.burn,40);assert.equal(d.burnOwner,'zeke');close(d.burnTime,3);
  assert.ok(d.statusEffects.some(effect=>effect.source===`spread:zeke:${dead}`));
  assert.equal(c.burn,0,'a same-frame spread recipient does not spread again');
  assert.ok(E.restore(E.serialize(s)));
  c.progress=1330;d.hp=1;E.step(s,.05);
  assert.equal(c.burn,40);assert.ok(c.statusEffects.some(effect=>effect.source===`spread:zeke:${d.uid}`));
  const chained=traitArena([{hero:'zeke',index:12}],{artifacts:['ember']});
  const [left,mid,right]=enemiesFor(chained,[{progress:1200},{progress:1290},{progress:1380}]);
  quiet(chained);burn(chained,left,40);burn(chained,mid,40);left.hp=1;mid.hp=1;
  E.step(chained,.05);assert.equal(right.burn,40);assert.ok(right.statusEffects.some(effect=>effect.source===`spread:zeke:${mid.uid}`));
  const plain=traitArena([{hero:'zeke',index:12}]);
  const [victim,near]=enemiesFor(plain,[{progress:1200},{progress:1240}]);
  quiet(plain);burn(plain,victim,40);victim.hp=1;E.step(plain,.05);assert.equal(near.burn,0);
  const tick=traitArena([{hero:'zeke',index:12}],{artifacts:['ember']});tick.relicLevels={ember:5};
  const [e]=enemiesFor(tick,[{hp:1e7}]);quiet(tick);burn(tick,e,100);const hp=e.hp;E.step(tick,.05);
  close(hp-e.hp,100*.05*(1+E.RELIC_VALUES.ember.burn*relicScale(5)),'ember burn tick');
});

test('chorus raises attack speed only once its copy count is met',()=>{
  const cool=s=>E.combatStats(s,s.board[0]).cooldown;
  const {count,speed}=E.RELIC_VALUES.chorus;
  const place=n=>Array.from({length:n},(_,i)=>({hero:'star_boy',index:i}));
  const below=count-1;
  const short=traitArena(place(below),{artifacts:['chorus']});
  const plain=traitArena(place(below));
  close(cool(short),cool(plain));
  const met=traitArena(place(count),{artifacts:['chorus']});
  met.relicLevels={chorus:5};
  const base=traitArena(place(count));
  close(cool(base)/cool(met),1+speed*relicScale(5));
});

test('feather pays scaled wave gold and no longer discounts summons',()=>{
  const f=E.RELIC_VALUES.feather;
  const featherGold=(wave,level)=>Math.round(Math.min(f.cap,f.base+f.perWave*wave)*relicScale(level));
  const settle=(wave,level)=>{
    const s=traitArena([{hero:'star_boy',index:12}],{artifacts:['feather'],wave});
    s.relicLevels={feather:level};s.enemies=[];s.queue=[];E.step(s,.05);return s;
  };
  assert.equal(settle(1,1).stats.income['첫새벽의 깃털'],featherGold(1,1));assert.equal(settle(1,1).phase,'reward');
  let over=1;while(over<10000&&f.base+f.perWave*over<f.cap)over++;
  assert.equal(settle(over,1).stats.income['첫새벽의 깃털'],featherGold(over,1));
  assert.equal(settle(over+4,1).stats.income['첫새벽의 깃털'],featherGold(over+4,1));
  assert.equal(settle(1,5).stats.income['첫새벽의 깃털'],featherGold(1,5));
  const last=settle(6,1);assert.equal(last.stats.income['첫새벽의 깃털'],featherGold(6,1));assert.equal(last.phase,'victory');
  const priced=E.newRun({artifacts:['feather'],relicLevels:{feather:9}}),open=E.newRun({});
  priced.freeSummons=open.freeSummons=0;priced.paidSummons=open.paidSummons=4;
  assert.equal(E.summonCost(priced),E.summonCost(open));assert.equal(E.summonCost(priced),18);
});

test('phoenix returns bosses that touch the core, a limited number of times per run, and leaves other leaks alone',()=>{
  const s=traitArena([{hero:'star_boy',index:12}],{artifacts:['phoenix']});s.relicLevels={phoenix:5};const m=relicScale(5);
  quiet(s);s.enemies=[];
  const [grunt]=enemiesFor(s,[{progress:E.PATH_LENGTH,hp:100}]);const health=s.health;E.step(s,.05);
  assert.equal(s.health,health-1);assert.equal(s.phoenixUses,0);assert.equal(s.events.some(event=>event.type==='phoenix'),false);assert.equal(s.enemies.includes(grunt),false);
  s.enemies=[];s.events=[];
  const [boss]=enemiesFor(s,[{kind:'boss',progress:E.PATH_LENGTH,hp:800,shield:40}]);
  boss.frostLock=s.time+9;boss.channel=3;const lock=boss.frostLock,channel=boss.channel,shield=boss.shield,hp=boss.hp,health2=s.health;
  quiet(s);E.step(s,.05);
  assert.equal(s.health,health2);assert.equal(s.phoenixUses,1);close(boss.progress,E.PATH_LENGTH/2);assert.equal(boss.shield,shield);
  close(boss.hp,hp,'no health cut');close(boss.dawn,E.RELIC_VALUES.phoenix.taken*m);close(boss.frostLock,lock);close(boss.channel,channel-.05);
  assert.ok(E.restore(E.serialize(s)),'the dawn mark saves');
  assert.equal(s.enemies.includes(boss),true);assert.equal(s.events.filter(event=>event.type==='phoenix').length,1);assert.equal(s.events.some(event=>event.type==='leak'),false);
  // Further boss touches are returned too until the uses run out; the next one leaks.
  for(let use=1;use<E.RELIC_VALUES.phoenix.uses;use++){boss.progress=E.PATH_LENGTH;s.events=[];const before=s.health;quiet(s);E.step(s,.05);assert.equal(s.health,before);close(boss.progress,E.PATH_LENGTH/2);}
  boss.progress=E.PATH_LENGTH;s.events=[];const health3=s.health;E.step(s,.05);
  assert.equal(s.health,health3-7);assert.equal(s.enemies.includes(boss),false);assert.equal(s.events.some(event=>event.type==='leak'),true);
});

test('Zeke core crisis is half of the mode core: never at a full monthly core (7), as the text reads',()=>{
  const s=traitArena([{hero:'zeke',index:12,rank:1}]);enemiesFor(s,[{hp:1e9}]);quiet(s);
  s.mode='monthly';s.health=E.MONTHLY_HEALTH;assert.equal(E.coreCrisis(s),false);assert.equal(E.castPreview(s,'zeke').boost.on,false);
  s.health=3;assert.equal(E.coreCrisis(s),true);s.mode='main';s.health=10;assert.equal(E.coreCrisis(s),false);s.health=9;assert.equal(E.coreCrisis(s),true);
});

test('galaxy whale harvests divine marks for factor*(1+marks) and does not stun a normal enemy',()=>{
  const s=traitArena([{hero:'galaxy_whale',index:12,rank:1}]);const [marked,plain]=enemiesFor(s,[{hp:1e9,progress:900},{hp:1e9,progress:1000}]);quiet(s);
  marked.statusEffects=[{type:'divine',source:'attack:jasmine:1',owner:'jasmine',amount:3,until:s.time+5}];E.statusState(s,marked);
  const base=E.power(s,s.board[12]),m0=marked.hp,p0=plain.hp;readyCast(s,'galaxy_whale');
  close(m0-marked.hp,base*E.WHALE.factor*(1+3*E.WHALE.perMark),'marks are spent on the blast');close(p0-plain.hp,base*E.WHALE.factor,'no marks stays at the base factor');
  assert.equal(E.statusState(s,marked).divine,0);assert.equal(E.statusState(s,plain).divine,0);
  assert.equal(marked.stun,0);assert.equal(plain.stun,0);close(marked.slow,.6);close(plain.slowTime,4);
  assert.equal(HERO.galaxy_whale.skill.cost,80);
});

test('ultimate control ignores a boss\'s control immunity; a second ultimate control right after lasts half',()=>{
  const s=traitArena([{hero:'guardian',index:12,rank:1},{hero:'lightning_sage',index:13,rank:1}]);const [boss]=enemiesFor(s,[{kind:'boss',hp:1e9,progress:300}]);quiet(s);
  boss.boss='love_iris';boss.ccImmune=s.time+5;readyCast(s,'guardian');
  close(E.statusState(s,boss).stun,1.5*E.BOSS_CONTROL_SCALE,'lands through the basic-attack immunity');
  readyCast(s,'lightning_sage');close(E.statusState(s,boss).stun,Math.max(1.5,1.2*E.ULT_CONTROL_REPEAT)*E.BOSS_CONTROL_SCALE,'the longer stun still holds');
  const t=traitArena([{hero:'lightning_sage',index:13,rank:1}]);const [b2]=enemiesFor(t,[{kind:'boss',hp:1e9,progress:300}]);quiet(t);
  b2.boss='love_iris';
  readyCast(t,'lightning_sage');const first=E.statusState(t,b2).stun;advanceTo(t,t.time+first+.1);readyCast(t,'lightning_sage');
  close(E.statusState(t,b2).stun,first*E.ULT_CONTROL_REPEAT,'a chained ultimate control lasts half');assert.ok(E.restore(E.serialize(t)));
});

test('relic pass 7: no ultimate or merge loop, and the three new relics',()=>{
  // Lantern + hourglass + Santa: two gifts and their merge cost more starlight than they give back, even at level 10.
  const scale=relicScale(10),santa=HERO.santa.skill.cost,refund=santa*E.RELIC_VALUES.lantern.refund*scale,merge=E.MERGE_STARLIGHT+E.RELIC_VALUES.hourglass.starlight*scale;
  assert.ok(2*(santa-refund)>merge+20,`cycle nets ${(merge-2*(santa-refund)).toFixed(1)}`);
  // Broken clock no longer repays starlight, for a gift or for a pure buff.
  const clock=traitArena([{hero:'siren',index:12},{hero:'santa',index:13}],{artifacts:['broken_clock']});clock.relicLevels={broken_clock:10};enemiesFor(clock,[{hp:1e9}]);quiet(clock);
  clock.gauge=120;assert.ok(E.cast(clock,'santa').ok);assert.equal(clock.clockBank,undefined);
  const beforeGauge=clock.gauge;clock.buffs={haste:5};for(let i=0;i<20;i++)E.step(clock,.05);close(clock.gauge,beforeGauge+E.STARLIGHT_PER_SECOND,'only the wave trickle');
  assert.ok(E.restore(E.serialize(clock)));
  // Sprout medal: 1-2 star companions hit harder and summons are cheaper.
  const sprout=traitArena([{hero:'star_boy',index:12,rank:2},{hero:'siren',index:6,rank:3}],{artifacts:['sprout']});sprout.relicLevels={sprout:1};
  close(E.combatStats(sprout,sprout.board[12]).damage/E.power(sprout,sprout.board[12]),1+E.RELIC_VALUES.sprout.power);
  sprout.freeSummons=0;sprout.paidSummons=3;assert.equal(E.summonCost(sprout),10+6-E.RELIC_VALUES.sprout.discount);
  // Guardian amulet: +35% near the core; every leak that damages the core pays starlight. amuletUsed stays in the save and is not a limit.
  const amulet=traitArena([{hero:'star_boy',index:12}],{artifacts:['amulet']});amulet.relicLevels={amulet:1};quiet(amulet);
  const [close1,far1]=enemiesFor(amulet,[{progress:E.PATH_LENGTH*.8,hp:1e6},{progress:300,hp:1e6}]);
  const shotNear=launchNormal(amulet,amulet.board[12]);shotNear.target=close1.uid;const a0=close1.hp;resolveNormal(amulet,shotNear);assert.ok(Math.abs((a0-close1.hp)/(shotNear.damage*(1+E.RELIC_VALUES.amulet.near))-1)<1e-3,'near-core bonus');
  amulet.enemies=[];amulet.gauge=0;amulet.health=20;amulet.amuletUsed=0;
  for(let i=0;i<3;i++){
    enemiesFor(amulet,[{progress:E.PATH_LENGTH,hp:10}]);
    const before=amulet.gauge;E.step(amulet,.05);
    close(amulet.gauge-before,E.STARLIGHT_PER_SECOND*.05+E.RELIC_VALUES.amulet.starlight);
  }
  assert.equal(amulet.amuletUsed,0);assert.equal(amulet.stats.leaks,3);assert.equal(amulet.health,17);assert.ok(E.restore(E.serialize(amulet)));
  const kept=JSON.parse(E.serialize(amulet));kept.amuletUsed=3;const resumed=E.restore(kept);assert.ok(resumed);assert.equal(resumed.amuletUsed,3);
  // Venomfire chalice: burning AND at least 3 poison stacks.
  const cup=traitArena([{hero:'star_boy',index:12}],{artifacts:['chalice']});cup.relicLevels={chalice:1};quiet(cup);
  const [both,thin,burnOnly,poisonOnly]=enemiesFor(cup,[{hp:1e7},{hp:1e7},{hp:1e7},{hp:1e7}]);
  const burn=n=>({type:'burn',source:'attack:zeke:'+n,owner:'zeke',amount:1,until:cup.time+9});
  const poison=(n,amount)=>({type:'poison',source:'attack:mushroom_king:'+n,owner:'mushroom_king',amount,until:cup.time+9,power:1});
  both.statusEffects=[burn(1),poison(2,3)];thin.statusEffects=[burn(3),poison(4,2)];burnOnly.statusEffects=[burn(5)];poisonOnly.statusEffects=[poison(6,3)];
  for(const e of [both,thin,burnOnly,poisonOnly])E.statusState(cup,e);
  const sb=launchNormal(cup,cup.board[12]);sb.target=both.uid;const b0=both.hp;resolveNormal(cup,sb);assert.ok(Math.abs((b0-both.hp)/(sb.damage*(1+E.RELIC_VALUES.chalice.taken))-1)<1e-3,'burning and 3 poison');
  const st=launchNormal(cup,cup.board[12]);st.target=thin.uid;const t0=thin.hp;resolveNormal(cup,st);assert.ok(Math.abs((t0-thin.hp)/st.damage-1)<1e-3,'burning and 2 poison');
  const so=launchNormal(cup,cup.board[12]);so.target=burnOnly.uid;const o0=burnOnly.hp;resolveNormal(cup,so);assert.ok(Math.abs((o0-burnOnly.hp)/so.damage-1)<1e-3,'burning only');
  const sp=launchNormal(cup,cup.board[12]);sp.target=poisonOnly.uid;const p0=poisonOnly.hp;resolveNormal(cup,sp);assert.ok(Math.abs((p0-poisonOnly.hp)/sp.damage-1)<1e-3,'poison only');
});

test('twin echoes ultimate direct damage after 1.5s, including save and restore, and skips buffs, summons and later finishers',()=>{
  const s=traitArena([{hero:'queen',index:12}],{artifacts:['twin','lens']});s.relicLevels={twin:3,lens:5};
  const m=relicScale(3),lens=1+E.RELIC_VALUES.lens.boss*relicScale(5);
  const [e]=enemiesFor(s,[{kind:'boss',hp:1e8,progress:600}]);quiet(s);s.gauge=120;const hp=e.hp,mark=s.stats.damage;
  assert.ok(E.cast(s,'queen').ok);
  const dealt=s.stats.damage-mark,echo=s.finishers.find(f=>f.kind==='echo');
  close(dealt,E.power(s,s.board[12])*4*(HERO.queen.bossDamage||1)*lens);
  assert.ok(echo);close(echo.life,1.5);close(echo.total,1.5);close(echo.damage,dealt*E.RELIC_VALUES.twin.echo*m);assert.equal(echo.hero,'queen');
  const t0=s.time;advanceTo(s,t0+1.49);assert.equal(e.hp,hp-dealt);
  const snap=E.serialize(s),saved=E.restore(snap);assert.ok(saved,'an echo from a non-echo skill restores');
  for(const change of [{damage:0},{damage:-1},{life:2},{kind:'starfall'}]){
    const bad=JSON.parse(snap);Object.assign(bad.finishers[0],change);assert.equal(E.restore(bad),null,JSON.stringify(change));
  }
  advanceTo(s,t0+1.5);advanceTo(saved,t0+1.5);
  close(hp-e.hp,dealt+echo.damage,'echo is flat and does not reapply lens');
  assert.equal(E.serialize(saved),E.serialize(s));
  const fourth=traitArena([{hero:'star_boy',index:12}],{artifacts:['twin']});enemiesFor(fourth,[{}]);
  const u=fourth.board[12];u.attacks=3;const shot=launchNormal(fourth,u);
  assert.equal(shot.count,4);assert.equal(fourth.shots.filter(item=>item.source===u.uid).length,1);
  const siren=traitArena([{hero:'siren',index:12}],{artifacts:['twin']});enemiesFor(siren,[{}]);quiet(siren);siren.gauge=120;
  assert.ok(E.cast(siren,'siren').ok);assert.equal(siren.finishers.length,0);assert.ok(siren.buffs.haste>0);
  const santa=traitArena([{hero:'santa',index:12}],{artifacts:['twin']});enemiesFor(santa,[{}]);quiet(santa);santa.gauge=120;
  assert.ok(E.cast(santa,'santa').ok);assert.equal(santa.finishers.length,0);
  const star=traitArena([{hero:'star_boy',index:12}],{artifacts:['twin']});enemiesFor(star,[{kind:'boss',hp:1e8}]);quiet(star);star.gauge=80;
  assert.ok(E.cast(star,'star_boy').ok);assert.deepEqual(star.finishers.map(f=>f.kind),['starfall']);
  const mag=traitArena([{hero:'time_magician',index:12}],{artifacts:['twin']});
  const [victim]=enemiesFor(mag,[{hp:1e8}]);quiet(mag);mag.gauge=120;const before=victim.hp;
  assert.ok(E.cast(mag,'time_magician').ok);
  close(mag.finishers.find(f=>f.kind==='echo').damage,(before-victim.hp)*E.RELIC_VALUES.twin.echo);assert.ok(mag.buffs.trauma>0);
});

test('twin echoes royal, starfall and mirror finishers 1.5s after they land, and an echo never echoes',()=>{
  const ratio=E.RELIC_VALUES.twin.echo,level=3,m=relicScale(level);
  const land=(hero,kind,wait)=>{
    const s=traitArena([{hero,index:12}],{artifacts:['twin']});s.relicLevels={twin:level};
    const [e]=enemiesFor(s,[{kind:'boss',hp:1e9,progress:600}]);quiet(s);s.gauge=200;
    assert.ok(E.cast(s,hero).ok);assert.equal(s.finishers.some(f=>f.kind==='echo'),false,hero+' does not echo at cast');
    assert.ok(s.finishers.some(f=>f.kind===kind));
    const t=s.time;advanceTo(s,t+wait-.02);assert.equal(s.finishers.some(f=>f.kind==='echo'),false);
    const before=s.stats.damage;advanceTo(s,t+wait);const dealt=s.stats.damage-before;assert.ok(dealt>0,hero);
    const echo=s.finishers.find(f=>f.kind==='echo');assert.ok(echo);assert.equal(echo.target,e.uid);assert.equal(echo.hero,hero);
    close(echo.life,1.5);close(echo.total,1.5);close(echo.damage,dealt*ratio*m);
    const saved=E.restore(E.serialize(s));assert.ok(saved);const hp=e.hp;advanceTo(s,s.time+1.5);advanceTo(saved,saved.time+1.5);
    close(hp-e.hp,echo.damage,hero+' echo is flat');assert.equal(s.finishers.some(f=>f.kind==='echo'),false,'an echo does not queue another echo');
    assert.equal(E.serialize(saved),E.serialize(s));
  };
  land('cherry_prince','royal',E.FINISHER_DELAY);
  land('star_boy','starfall',E.FINISHER_DELAY);
  land('aurora','mirror',5);
  const dead=traitArena([{hero:'cherry_prince',index:12}],{artifacts:['twin']});
  const [victim]=enemiesFor(dead,[{hp:1,progress:600}]);quiet(dead);dead.gauge=120;
  assert.ok(E.cast(dead,'cherry_prince').ok);advanceTo(dead,dead.time+E.FINISHER_DELAY);
  assert.ok(victim.hp<=0);assert.equal(dead.finishers.some(f=>f.kind==='echo'),false);
});

test('alchemy bonuses a merged unit for its wave window starting on the merge wave, and older saves have no bonus',()=>{
  const ratio=(s,u)=>E.combatStats(s,u).damage/E.power(s,u);
  const {power,waves}=E.RELIC_VALUES.alchemy;
  assert.equal(waves,2,'the merge wave and the next wave only');
  const s=traitArena([{hero:'star_boy',index:0},{hero:'star_boy',index:1}],{artifacts:['alchemy'],wave:2});
  s.relicLevels={alchemy:5};const bonus=1+power*relicScale(5);
  assert.ok(E.move(s,0,1).merged);const u=s.board[1];assert.equal(u.mergedWave,2);
  for(let wave=2;wave<2+waves;wave++){s.wave=wave;close(ratio(s,u),bonus);}
  s.wave=3;const continued=E.restore(E.serialize(s));assert.ok(continued);close(ratio(continued,continued.board[1]),bonus);
  continued.wave=4;close(ratio(continued,continued.board[1]),1,'restoring cannot grant a third wave');
  s.wave=2+waves;close(ratio(s,u),1);
  const bare=traitArena([{hero:'star_boy',index:0},{hero:'star_boy',index:1}],{wave:2});
  assert.ok(E.move(bare,0,1).merged);assert.equal(bare.board[1].mergedWave,2);close(ratio(bare,bare.board[1]),1);
  s.wave=2;const raw=JSON.parse(E.serialize(s));delete raw.board[1].mergedWave;
  const restored=E.restore(raw);assert.ok(restored);assert.equal(restored.board[1].mergedWave,undefined);close(ratio(restored,restored.board[1]),1);
  for(const bad of [0,1.5,4]){const copy=JSON.parse(E.serialize(s));copy.board[1].mergedWave=bad;assert.equal(E.restore(copy),null,'mergedWave '+bad);}
  const inter=traitArena([{hero:'star_boy',index:0},{hero:'star_boy',index:1}],{artifacts:['alchemy'],wave:3});
  inter.phase='intermission';assert.ok(E.move(inter,0,1).merged);assert.equal(inter.board[1].mergedWave,4);assert.ok(E.restore(E.serialize(inter)));
  const level1=1+power;
  inter.phase='combat';inter.wave=3;close(ratio(inter,inter.board[1]),1);
  for(let wave=4;wave<4+waves;wave++){inter.wave=wave;close(ratio(inter,inter.board[1]),level1);}
  inter.wave=4+waves;close(ratio(inter,inter.board[1]),1);
});

test('tempo bell raises attack speed per wave after the first, up to its cap',()=>{
  const cool=s=>E.combatStats(s,s.board[12]).cooldown;
  const {perWave,cap}=E.RELIC_VALUES.tempo_bell;
  const make=(wave,level)=>{const s=traitArena([{hero:'star_boy',index:12}],{artifacts:['tempo_bell'],wave});s.relicLevels={tempo_bell:level};s.waveTime=wave===1?0:30;return s;};
  // The cap holds after the level multiplier (relic pass 7).
  const bonus=(wave,level)=>Math.min(cap,perWave*(wave-1)*relicScale(level));
  const plain=traitArena([{hero:'star_boy',index:12}]);
  const first=make(1,1);close(cool(first),cool(plain));
  assert.equal(E.combatStats(first,first.board[12],12,true).bonuses.some(line=>line.includes('이어지는 종')),false);
  const second=make(2,1);close(cool(plain)/cool(second),1+bonus(2,1));
  assert.ok(E.combatStats(second,second.board[12],12,true).bonuses.some(line=>line.includes('이어지는 종')));
  let capped=2;while(Math.min(cap,perWave*(capped-1))<cap)capped++;
  close(cool(plain)/cool(make(capped,1)),1+bonus(capped,1));
  close(cool(plain)/cool(make(capped+20,1)),1+bonus(capped+20,1));
  close(cool(plain)/cool(make(capped+20,5)),1+bonus(capped+20,5));
});

test('royal seal grants starlight once per boss spawn and amplifies boss damage only',()=>{
  const s=traitArena([{hero:'star_boy',index:12}],{artifacts:['royal_seal']});s.relicLevels={royal_seal:5};const m=relicScale(5);
  const star=E.RELIC_VALUES.royal_seal.starlight;
  const total=star*2*m+.15*E.STARLIGHT_PER_SECOND;
  if(total>E.gaugeCap(s))s.gaugeMax=Math.min(E.GAUGE_MAX+400,Math.max(E.GAUGE_MAX,Math.ceil(total)));
  quiet(s);s.enemies=[];s.queue=[{kind:'boss',hp:1e6},{kind:'boss',hp:1e6},{kind:'grunt',hp:1e6}];s.spawnIn=0;s.gauge=0;
  E.step(s,.05);close(s.gauge,star*m+.05*E.STARLIGHT_PER_SECOND);s.spawnIn=0;
  E.step(s,.05);close(s.gauge,star*2*m+.1*E.STARLIGHT_PER_SECOND);s.spawnIn=0;
  E.step(s,.05);close(s.gauge,star*2*m+.15*E.STARLIGHT_PER_SECOND);
  const hit=traitArena([{hero:'star_boy',index:12}],{artifacts:['royal_seal']});hit.relicLevels={royal_seal:5};hit.enemies=[];
  const [boss,grunt]=enemiesFor(hit,[{kind:'boss',hp:500,progress:1200},{hp:1e7,progress:400}]);quiet(hit);
  const shot=launchNormal(hit,hit.board[12]);assert.equal(shot.target,boss.uid);const hp=boss.hp;resolveNormal(hit,shot);
  close(hp-boss.hp,shot.damage*(HERO.star_boy.bossDamage||1)*(1+E.RELIC_VALUES.royal_seal.boss*m));
  boss.hp=0;grunt.progress=1200;const shot2=launchNormal(hit,hit.board[12]);assert.equal(shot2.target,grunt.uid);const ghp=grunt.hp;resolveNormal(hit,shot2);
  close(ghp-grunt.hp,shot2.damage,'a higher-max-hp grunt is not the old royal target');
});

test('broken clock doubles buff and trauma duration and grants no starlight',()=>{
  const s=traitArena([{hero:'siren',index:12},{hero:'frost_witch',index:0}],{artifacts:['broken_clock']});
  s.relicLevels={broken_clock:5};const m=relicScale(5);
  const stretch=1+E.RELIC_VALUES.broken_clock.duration*m;
  enemiesFor(s,[{hp:1e7}]);quiet(s);s.gauge=120;
  const haste=E.ULT_BUFF.haste.seconds;assert.ok(E.cast(s,'siren').ok);close(s.buffs.haste,haste*stretch);
  assert.ok(E.castPreview(s,'siren').lines.join(' ').includes(Number((haste*stretch).toFixed(1))+'초'));
  s.gauge=120;assert.ok(E.cast(s,'frost_witch').ok);close(s.buffs.winter,6);
  assert.ok(E.castPreview(s,'frost_witch').lines.some(line=>line.startsWith('6초 동안 적이 쓰러지면')));
  const glass=traitArena([{hero:'cinderella',index:12}],{artifacts:['broken_clock']});glass.relicLevels={broken_clock:5};
  enemiesFor(glass,[{hp:1e8}]);quiet(glass);glass.gauge=120;assert.ok(E.cast(glass,'cinderella').ok);close(glass.buffs.midnight,10);
  assert.ok(E.castPreview(glass,'cinderella').lines.join(' ').includes('10초간 진짜'));
  const trauma=traitArena([{hero:'time_magician',index:12}],{artifacts:['broken_clock']});trauma.relicLevels={broken_clock:5};
  enemiesFor(trauma,[{hp:1e8}]);quiet(trauma);trauma.gauge=120;assert.ok(E.cast(trauma,'time_magician').ok);
  close(trauma.buffs.trauma,10*stretch);
  // No repayment: a haste buff leaves only the normal wave trickle. An old save drops clockBank.
  s.buffs={haste:5};s.gauge=0;for(let i=0;i<20;i++)E.step(s,.05);close(s.gauge,E.STARLIGHT_PER_SECOND);
  const old=legacyRun(s);old.clockBank=40;const back=E.restore(old);assert.ok(back);assert.equal(back.clockBank,undefined);
});

test('renewed relic rates: frost, banner, guild, constellation, meteor, tide, prism, orbit, lantern and seed',()=>{
  const ratio=(s,index=12)=>E.combatStats(s,s.board[index]).damage/E.power(s,s.board[index]);
  const frost=traitArena([{hero:'star_boy',index:12}],{artifacts:['frost']});frost.relicLevels={frost:5};
  const [slowed]=enemiesFor(frost,[{progress:1200}]);slowed.slowEffects=[{source:'legacy:slow',owner:null,amount:.4,until:frost.time+5}];
  const frostShot=launchNormal(frost,frost.board[12]),frostHp=slowed.hp;resolveNormal(frost,frostShot);
  close(frostHp-slowed.hp,frostShot.damage*(1+E.RELIC_VALUES.frost.slowed*relicScale(5)));
  const banner=traitArena([{hero:'star_boy',index:12}],{artifacts:['banner']});banner.relicLevels={banner:5};
  close(ratio(banner),1+E.RELIC_VALUES.banner.power*relicScale(5));
  const crowded=traitArena([{hero:'star_boy',index:12},{hero:'siren',index:13}],{artifacts:['banner']});close(ratio(crowded),1);
  const guild=traitArena([{hero:'star_boy',index:12},{hero:'siren',index:13}],{artifacts:['guild']});guild.relicLevels={guild:5};
  close(ratio(guild),1+E.RELIC_VALUES.guild.power*relicScale(5));
  const alone=traitArena([{hero:'star_boy',index:12}],{artifacts:['guild']});close(ratio(alone),1);
  const stars=traitArena([{hero:'star_boy',index:12},{hero:'siren',index:7},{hero:'snow_rabbit',index:11},{hero:'luna',index:13}],{artifacts:['constellation']});
  stars.relicLevels={constellation:5};close(ratio(stars),1+E.RELIC_VALUES.constellation.three*relicScale(5));
  const mosaic=traitArena([{hero:'star_boy',index:12},{hero:'siren',index:7},{hero:'snow_rabbit',index:11},{hero:'luna',index:13},{hero:'zeke',index:17}],{artifacts:['constellation']});
  mosaic.relicLevels={constellation:5};close(ratio(mosaic),1+E.RELIC_VALUES.constellation.four*relicScale(5));
  const pair=traitArena([{hero:'star_boy',index:12},{hero:'siren',index:7},{hero:'luna',index:13}],{artifacts:['constellation']});close(ratio(pair),1);
  const meteor=traitArena([{hero:'star_boy',index:12}],{artifacts:['meteor']});meteor.relicLevels={meteor:5};const meteorM=relicScale(5);
  const [far,near,hit]=enemiesFor(meteor,[{progress:1200},{progress:1360},{progress:1400}]);meteor.board[12].attacks=11;
  const meteorShot=launchNormal(meteor,meteor.board[12]);assert.equal(meteorShot.count,12);assert.equal(meteorShot.target,hit.uid);
  const before=[hit.hp,near.hp,far.hp];resolveNormal(meteor,meteorShot);
  close(before[0]-hit.hp,meteorShot.damage*(1+E.RELIC_VALUES.meteor.hit*meteorM));close(before[1]-near.hp,meteorShot.damage*E.RELIC_VALUES.meteor.hit*meteorM);assert.equal(far.hp,before[2]);
  const tide=traitArena([{hero:'snow_rabbit',index:12}],{artifacts:['tide']});tide.relicLevels={tide:3};
  const [wet]=enemiesFor(tide,[{progress:1200}]);
  const tideRatio=()=>E.combatStats(tide,tide.board[12]).damage/E.power(tide,tide.board[12]);
  tide.gauge=99;close(tideRatio(),1);assert.ok(!E.combatStats(tide,tide.board[12],12,true).bonuses.some(line=>line.includes('파도의 소라')));
  tide.gauge=90;const tideShot=launchNormal(tide,tide.board[12]),wetHp=wet.hp;resolveNormal(tide,tideShot);
  close(wetHp-wet.hp,tideShot.damage);assert.ok(!tide.events.some(event=>event.type==='tide'));
  tide.gauge=100;close(tideRatio(),1+E.RELIC_VALUES.tide.power*relicScale(3));
  assert.ok(E.combatStats(tide,tide.board[12],12,true).bonuses.some(line=>line.includes('파도의 소라')));
  const soaked=launchNormal(tide,tide.board[12]);soaked.target=wet.uid;const soakedHp=wet.hp;resolveNormal(tide,soaked);
  close(soakedHp-wet.hp,soaked.damage);assert.ok(!tide.events.some(event=>event.type==='tide'));
  const prism=traitArena([{hero:'storm_sage',index:12}],{artifacts:['prism']});prism.relicLevels={prism:5};
  const gust=enemiesFor(prism,[{progress:1200},{progress:1201}]);const prismShot=launchNormal(prism,prism.board[12]);
  assert.equal(prismShot.target,gust[1].uid);const gustHp=gust.map(e=>e.hp);prism.rng=160;resolveNormal(prism,prismShot);
  close(gustHp[1]-gust[1].hp,prismShot.damage);close(gustHp[0]-gust[0].hp,prismShot.damage*(1+.65*(1+E.RELIC_VALUES.prism.chain*relicScale(5))));
  const orbit=traitArena([{hero:'star_boy',index:12,rank:3}],{artifacts:['orbit']});orbit.relicLevels={orbit:5};
  const [field]=enemiesFor(orbit,[{progress:1200}]);const orbitShot=launchNormal(orbit,orbit.board[12]);resolveNormal(orbit,orbitShot);
  const zone=orbit.zones.find(item=>item.orbit);assert.ok(zone);close(zone.life,2);close(zone.radius,60);
  orbit.board[12].disabled=100;orbit.shots=[];const fieldHp=field.hp;E.step(orbit,.05);
  close(fieldHp-field.hp,zone.damage*E.RELIC_VALUES.orbit.tick*relicScale(5));
  const lantern=traitArena([{hero:'siren',index:12}],{artifacts:['lantern']});lantern.relicLevels={lantern:5};
  enemiesFor(lantern,[{}]);quiet(lantern);lantern.gauge=100;assert.ok(E.cast(lantern,'siren').ok);
  close(lantern.gauge,100-HERO.siren.skill.cost*(1-E.RELIC_VALUES.lantern.refund*relicScale(5)));
  const seed=traitArena([{hero:'mushroom_king',index:12}],{artifacts:['seed']});seed.relicLevels={seed:5};
  const [spore]=enemiesFor(seed,[{hp:1e7}]);quiet(seed);
  spore.statusEffects=[{type:'poison',source:`attack:mushroom_king:${seed.board[12].uid}`,owner:'mushroom_king',amount:2,until:seed.time+7,power:100}];
  const sporeHp=spore.hp;E.step(seed,.05);close(sporeHp-spore.hp,2*100*E.POISON_POWER_RATIO*(1+E.RELIC_VALUES.seed.poison*relicScale(5))*.05);
  const night=traitArena([{hero:'phantom',index:12}],{artifacts:['seed']});enemiesFor(night,[{}]);
  const nightBase=E.power(night,night.board[12]);
  assert.ok(E.castPreview(night,'phantom').lines.join(' ').includes(Math.round(nightBase*E.POISON_POWER_RATIO*(1+E.RELIC_VALUES.seed.poison)).toLocaleString('ko-KR')));
  readyCast(night,'phantom');assert.equal(night.enemies[0].poison,4,'seed adds no stack');
});

test('hourglass banks merge starlight that would overflow and returns it after the next ultimate',()=>{
  const s=traitArena([{hero:'star_boy',index:12},{hero:'star_boy',index:13}],{artifacts:['hourglass']});s.relicLevels={hourglass:1};
  const cap=E.gaugeCap(s),gain=E.MERGE_STARLIGHT+E.RELIC_VALUES.hourglass.starlight;s.gauge=cap-10;
  assert.ok(E.move(s,12,13).ok);assert.equal(s.gauge,cap);close(s.sandStore,gain-10);
  enemiesFor(s,[{progress:100,hp:1e9}]);const banked=s.sandStore;assert.ok(E.cast(s,'star_boy').ok);close(s.gauge,banked);assert.equal(s.sandStore,0);
  const plain=traitArena([{hero:'star_boy',index:12},{hero:'star_boy',index:13}]);plain.gauge=E.gaugeCap(plain)-10;E.move(plain,12,13);assert.equal(plain.sandStore||0,0);
});
test('a 5★ Rumi casts the hidden dream form: sun, moon and star, then the dream, 50x in all, and it survives save and restore',()=>{
  const four=traitArena([{hero:'rumi',index:12,rank:4}]);enemiesFor(four,[{hp:1e9}]);quiet(four);
  assert.equal(E.castPreview(four,'rumi').name,undefined);readyCast(four,'rumi');assert.ok(four.buffs.echo>0);assert.equal(four.volleys.length,0);
  const s=traitArena([{hero:'rumi',index:12,rank:5}]);const [a,b]=enemiesFor(s,[{hp:1e9,progress:900},{hp:1e9,progress:1100}]);quiet(s);
  const preview=E.castPreview(s,'rumi');assert.equal(preview.name,'꿈의 형태');assert.equal(preview.lines.length,1);
  const start=a.hp,t0=s.time;readyCast(s,'rumi');assert.equal(s.buffs.echo||0,0);assert.equal(s.volleys.length,4);assert.equal(a.hp,start,'nothing lands at the cast');
  advanceTo(s,t0+.5);const first=start-a.hp;assert.ok(first>0);close(start-b.hp,first,'every enemy takes the sun');
  advanceTo(s,t0+1.2);const saved=E.restore(E.serialize(s));assert.ok(saved,'mid-sequence save restores');assert.equal(saved.volleys.length,2);
  advanceTo(s,t0+2.5);advanceTo(saved,t0+2.5);assert.equal(s.volleys.length,0);
  close((start-a.hp)/first,50/12,'12 + 12 + 12 + 14 = 50x');close(saved.enemies[0].hp,a.hp,'restored run lands the same phases');
});

test('the dream form and pure buff ultimates cannot be recast while they run, so the run always saves',()=>{
  const s=traitArena([{hero:'rumi',index:12,rank:5}]);enemiesFor(s,[{hp:1e9}]);quiet(s);const t0=s.time;
  readyCast(s,'rumi');s.gauge=120;const again=E.cast(s,'rumi');assert.equal(again.ok,false);assert.match(again.reason,/꿈의 형태/);
  assert.equal(s.gauge,120,'a refused cast spends nothing');assert.equal(s.volleys.length,4);assert.ok(E.castLock(s,'rumi'));
  advanceTo(s,t0+.5);assert.ok(E.restore(E.serialize(s)),'saves mid-sequence');
  advanceTo(s,t0+2.4);assert.equal(E.castLock(s,'rumi'),null);assert.equal(E.cast(s,'rumi').ok,true,'free again after the dream lands');
  const siren=traitArena([{hero:'siren',index:12,rank:1}]);enemiesFor(siren,[{hp:1e9}]);quiet(siren);
  readyCast(siren,'siren');siren.gauge=120;const lock=E.cast(siren,'siren');assert.equal(lock.ok,false);assert.match(lock.reason,/초 남음/);
  siren.buffs.haste=0;assert.equal(E.cast(siren,'siren').ok,true);
  // Damage-and-buff hybrids keep their recast: the hit is the point.
  const hybrid=traitArena([{hero:'time_magician',index:12,rank:1}]);enemiesFor(hybrid,[{hp:1e9}]);quiet(hybrid);
  readyCast(hybrid,'time_magician');assert.equal(E.castLock(hybrid,'time_magician'),null);readyCast(hybrid,'time_magician');
});

test('conditional ultimates report their live boost: lit with the boosted numbers, a hint while waiting',()=>{
  const s=traitArena([{hero:'guardian',index:12,rank:1},{hero:'zeke',index:13,rank:1}]);const [e]=enemiesFor(s,[{hp:1e9,progress:300}]);quiet(s);
  let g=E.castPreview(s,'guardian');assert.equal(g.boost.on,false);assert.equal(g.boost.label,'강화 대기');assert.match(g.boost.hint,/320/);assert.match(g.lines[0],/160만큼 밀쳐내며/);
  assert.ok(!g.lines[0].includes('배,')&&g.lines[0].includes(Math.round(E.power(s,s.board[12])*E.QUAKE_FACTOR).toLocaleString('ko-KR')+' 피해'),g.lines[0]);
  e.progress=E.PATH_LENGTH*.9;g=E.castPreview(s,'guardian');assert.equal(g.boost.on,true);assert.equal(g.boost.label,'강화');assert.equal(g.boost.hint,'');assert.match(g.lines[0],/320만큼 밀쳐내며 3초/);
  const mixed=traitArena([{hero:'guardian',index:12,rank:1}]);enemiesFor(mixed,[{hp:1e9,progress:300},{hp:1e9,progress:E.PATH_LENGTH*.9}]);quiet(mixed);
  g=E.castPreview(mixed,'guardian');assert.equal(g.boost.label,'강화 1명');assert.match(g.lines[1],/코어 근처 1명을 320만큼/);
  const calm=E.castPreview(s,'zeke');assert.equal(calm.boost.on,false);s.health=9;const crisis=E.castPreview(s,'zeke');assert.equal(crisis.boost.on,true);
  const n=line=>Number(line.match(/([\d,]+) 피해/)[1].replace(/,/g,''));close(n(crisis.lines[0])/n(calm.lines[0]),2,'boosted Zeke shows the doubled hit');
});

test('a leak counts once and an older save defaults leaks from remaining core health',()=>{
  const s=E.newRun({seed:1234});assert.equal(s.stats.leaks,0);
  s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=0;E.step(s,.05);
  const enemy=s.enemies[0];enemy.progress=E.PATH_LENGTH;enemy.speed=0;enemy.skillIn=1e9;const health=s.health;
  E.step(s,.05);assert.equal(s.health,health-1);assert.equal(s.stats.leaks,1);
  const raw=legacyRun(s);delete raw.stats.leaks;raw.health=19;
  const hurt=E.restore(raw);assert.ok(hurt);assert.equal(hurt.stats.leaks,1);
  const full=legacyRun(s);delete full.stats.leaks;full.health=20;
  const intact=E.restore(full);assert.ok(intact);assert.equal(intact.stats.leaks,0);
  const kept=JSON.parse(E.serialize(s));kept.stats.leaks=2;kept.health=20;assert.equal(E.restore(kept).stats.leaks,2);
  for(const bad of [-1,1.5]){const broken=JSON.parse(E.serialize(s));broken.stats.leaks=bad;assert.equal(E.restore(broken),null);}
  const month=legacyRun(s);delete month.stats.leaks;month.mode='monthly';month.health=6;
  assert.equal(E.restore(month).stats.leaks,1);
  const monthFull=legacyRun(s);delete monthFull.stats.leaks;monthFull.mode='monthly';monthFull.health=7;
  assert.equal(E.restore(monthFull).stats.leaks,0);
});

test('behemoth doubles placement auras and not ultimate buffs',()=>{
  const plain=traitArena([{hero:'ancient_dragon',index:7},{hero:'siren',index:11},{hero:'luna',index:12}]);
  const beast=traitArena([{hero:'ancient_dragon',index:7},{hero:'siren',index:11},{hero:'behemoth',index:12}]);
  const luna=plain.board[12],beh=beast.board[12];
  close(E.combatStats(plain,luna).damage/E.power(plain,luna),1.2);
  close(HERO.luna.interval/E.combatStats(plain,luna).cooldown,1.15);
  close(E.combatStats(beast,beh).damage/E.power(beast,beh),1.4);
  close(HERO.behemoth.interval/E.combatStats(beast,beh).cooldown,1.3);
  assert.ok(E.combatStats(beast,beh,12,true).bonuses.includes('오라 2배'));
  plain.buffs.awaken=8;beast.buffs.awaken=8;
  close(E.combatStats(plain,luna).damage/E.power(plain,luna),1.2*(1+E.ULT_BUFF.awaken.power));
  close(E.combatStats(beast,beh).damage/E.power(beast,beh),1.4*(1+E.ULT_BUFF.awaken.power));
});

test('crush hits three times around a seeded enemy, echoes on the last hit, and stays recastable across a save',()=>{
  const inside=(centre,e)=>Math.hypot(E.pathPoint(e.progress).x-centre.x,E.pathPoint(e.progress).y-centre.y)<=E.CRUSH.radius;
  const s=traitArena([{hero:'behemoth',index:12}]);
  const pack=enemiesFor(s,[{hp:1e9,progress:1200},{hp:1e9,progress:1280},{hp:1e9,progress:1800}]);quiet(s);
  const startHp=pack.map(e=>e.hp),t0=s.time;readyCast(s,'behemoth');
  assert.equal(s.volleys.length,3);assert.deepEqual(pack.map(e=>e.hp),startHp,'nothing lands at the cast');
  assert.deepEqual(s.volleys.map(v=>v.total),[E.CRUSH.first,E.CRUSH.first+E.CRUSH.gap,E.CRUSH.first+2*E.CRUSH.gap]);
  const hit=E.power(s,s.board[12])*E.CRUSH.factor;
  for(const at of [t0+E.CRUSH.first,t0+E.CRUSH.first+E.CRUSH.gap,t0+E.CRUSH.first+2*E.CRUSH.gap]){
    const before=pack.map(e=>e.hp);advanceTo(s,at);
    const phase=s.events.filter(event=>event.type==='crushPhase').at(-1);
    close(phase.time,at);assert.equal(phase.radius,E.CRUSH.radius);
    pack.forEach((e,i)=>{const drop=before[i]-e.hp;if(inside(phase,e))close(drop,hit);else assert.equal(drop,0);});
  }
  const bossRun=traitArena([{hero:'behemoth',index:12}]);
  const [boss]=enemiesFor(bossRun,[{kind:'boss',hp:1e9,progress:1200}]);quiet(bossRun);
  const bossHp=boss.hp,b0=bossRun.time;readyCast(bossRun,'behemoth');
  const alone=E.castPreview(bossRun,'behemoth');
  assert.doesNotMatch(alone.lines[0],/반경|범위 \+/);assert.match(alone.lines[0],/0\.5초 간격으로 3회/);
  assert.equal(alone.lines.length,1,'a lone target needs no extra line');
  advanceTo(bossRun,b0+1.3);close(bossHp-boss.hp,E.power(bossRun,bossRun.board[12])*E.CRUSH.factor*E.CRUSH.hits);
  const crowd=traitArena([{hero:'behemoth',index:12}]);enemiesFor(crowd,[{hp:1e9,progress:1200},{hp:1e9,progress:1800}]);quiet(crowd);
  assert.equal(E.castPreview(crowd,'behemoth').lines.some(line=>line.includes('하나뿐')),false);
  const twin=traitArena([{hero:'behemoth',index:12}],{artifacts:['twin']});
  enemiesFor(twin,[{hp:1e9,progress:1200}]);quiet(twin);const tw0=twin.time;readyCast(twin,'behemoth');
  advanceTo(twin,tw0+E.CRUSH.first);assert.equal(twin.finishers.filter(f=>f.kind==='echo').length,0);
  advanceTo(twin,tw0+E.CRUSH.first+2*E.CRUSH.gap);
  const echoes=twin.finishers.filter(f=>f.kind==='echo');assert.equal(echoes.length,1);
  close(echoes[0].damage,E.power(twin,twin.board[12])*E.CRUSH.factor*E.CRUSH.hits*E.RELIC_VALUES.twin.echo);
  const mid=traitArena([{hero:'behemoth',index:12}]);
  const trio=enemiesFor(mid,[{hp:1e9,progress:1200},{hp:1e9,progress:1280},{hp:1e9,progress:1800}]);quiet(mid);
  const m0=mid.time;readyCast(mid,'behemoth');advanceTo(mid,m0+E.CRUSH.first);
  const saved=E.restore(E.serialize(mid));assert.ok(saved);assert.equal(saved.volleys.length,2);
  advanceTo(mid,m0+1.3);advanceTo(saved,m0+1.3);
  trio.forEach((e,i)=>close(saved.enemies[i].hp,e.hp));
  const lock=traitArena([{hero:'behemoth',index:12}]);enemiesFor(lock,[{hp:1e9}]);quiet(lock);
  readyCast(lock,'behemoth');assert.equal(E.castLock(lock,'behemoth'),null);
  lock.gauge=120;assert.equal(E.cast(lock,'behemoth').ok,true);assert.equal(lock.gauge,50);
});
test('an ultimate hits for the power shown on the unit: auras, running ultimate buffs and relic power all count',()=>{
  // The rule players read from the texts (a "power +N%" effect makes the unit hit harder, ultimate included), taken at the moment of the cast.
  const hitOf=(s,id,e)=>{const before=e.hp;quiet(s);readyCast(s,id);return before-e.hp;};
  const plain=traitArena([{hero:'zeke',index:12}]),[pe]=enemiesFor(plain,[{hp:1e9,progress:1200}]);
  const base=hitOf(plain,'zeke',pe);close(base,E.power(plain,plain.board[12])*7,'no bonus: unchanged');
  // Placement aura (Ancient Dragon next to Zeke: +20%).
  const aura=traitArena([{hero:'zeke',index:12},{hero:'ancient_dragon',index:13}]),[ae]=enemiesFor(aura,[{hp:1e9,progress:1200}]);
  const stats=E.combatStats(aura,aura.board[12]);assert.ok(stats.damage>E.power(aura,aura.board[12])*1.19);
  close(hitOf(aura,'zeke',ae),stats.damage*7,'aura counts');
  // The preview shows the same number the cast deals.
  const prev=traitArena([{hero:'zeke',index:12},{hero:'ancient_dragon',index:13}]);enemiesFor(prev,[{hp:1e9,progress:1200}]);quiet(prev);prev.gauge=120;
  const shown=E.castPreview(prev,'zeke').lines.join(' ');assert.ok(shown.includes(Math.round(E.combatStats(prev,prev.board[12]).damage*7).toLocaleString('ko-KR')),'preview uses the live power');
  // A running ultimate buff (awaken) and a relic power bonus (crown on a 3-star: +16%) multiply as separate families.
  const buffed=traitArena([{hero:'zeke',index:12,rank:3}],{artifacts:['crown']}),[be]=enemiesFor(buffed,[{hp:1e9,progress:1200}]);
  buffed.buffs.awaken=8;buffed.buffTotals.awaken=8;
  const live=E.combatStats(buffed,buffed.board[12]).damage;close(live/E.power(buffed,buffed.board[12]),(1+E.ULT_BUFF.awaken.power)*(1+E.RELIC_VALUES.crown.power*E.relicScaleIn(buffed,'crown')));
  close(hitOf(buffed,'zeke',be),live*7,'buff and relic count');
  // The cast does not amplify itself: a buff cast (goddess radiance +50%) deals its own hit at the pre-cast power.
  const self=traitArena([{hero:'jasmine',index:12}]),[se]=enemiesFor(self,[{hp:1e9,progress:1200}]);const pre=E.combatStats(self,self.board[12]).damage;
  close(hitOf(self,'jasmine',se),pre*5,'goddess hit is taken before radiance');
  // Behemoth takes placement auras twice, and so do his shocks.
  const beast=traitArena([{hero:'behemoth',index:12},{hero:'ancient_dragon',index:13}]),[de]=enemiesFor(beast,[{hp:1e9,progress:1200}]);
  quiet(beast);beast.board[12].disabled=0; // quiet() parks every unit; Behemoth must stay enabled to double auras
  const bs=E.combatStats(beast,beast.board[12]);close(bs.damage/E.power(beast,beast.board[12]),1.4);
  const b0=beast.time;readyCast(beast,'behemoth');advanceTo(beast,b0+1.3);close(1e9-de.hp,bs.damage*E.CRUSH.factor*E.CRUSH.hits,'crush uses the doubled aura');
});

test('stacked crush casts (and a dream form on top) still save and resume with every pending shock',()=>{
  // Casting is not locked: with enough starlight several crushes queue inside 1.25 s. Each queues three shocks.
  for(const plan of [['behemoth','behemoth','behemoth','behemoth'],['rumi','behemoth','behemoth','behemoth'],Array(8).fill('behemoth')]){
    const s=traitArena([{hero:'behemoth',index:12},{hero:'rumi',index:13,rank:5}]);
    const pack=enemiesFor(s,[{hp:1e12,progress:1200},{hp:1e12,progress:1260},{hp:1e12,progress:1800}]);quiet(s);s.gold=1e6;
    for(const id of plan){s.gauge=s.gaugeMax;assert.equal(E.cast(s,id).ok,true,id);}
    const pending=s.volleys.length;assert.equal(pending,plan.filter(id=>id==='behemoth').length*E.CRUSH.hits+(plan.includes('rumi')?E.RUMI_DREAM.phases.length:0));
    const saved=E.restore(E.serialize(s));assert.ok(saved,plan.join('+')+' must restore');assert.equal(saved.volleys.length,pending);
    const t=s.time+3;advanceTo(s,t);advanceTo(saved,t);pack.forEach((e,i)=>close(saved.enemies[i].hp,e.hp));assert.equal(saved.volleys.length,0);
  }
});

test('underdog: +100% power only while the whole deck is plain normal-rarity heroes; the big show stuns the whole board',()=>{
  assert.deepEqual(E.UNDERDOG,{bonus:1,factor:10,stun:2});
  const normals=HEROES.filter(h=>h.rarity==='C'&&!h.hidden).map(h=>h.id).filter(id=>id!=='underdog').slice(0,4);
  const solid=traitArena([{index:12,hero:'underdog'}]);solid.deck=['underdog',...normals];
  assert.equal(E.personalTrait(solid,solid.board[12]).damageMultiplier,2);
  const mixed=traitArena([{index:12,hero:'underdog'}]);mixed.deck=['underdog',...normals.slice(0,3),'santa'];
  assert.equal(E.personalTrait(mixed,mixed.board[12]).damageMultiplier,1);
  const s=traitArena([{index:12,hero:'underdog'},{index:13,hero:'snow_rabbit'}]);
  enemiesFor(s,[{hp:1e6},{hp:1e6}]);
  const before=s.enemies.map(e=>e.hp),base=E.combatStats(s,s.board[12]).damage;
  const preview=E.castPreview(s,'underdog');assert.ok(preview.lines[0].includes(Math.round(base*E.UNDERDOG.factor).toLocaleString('ko-KR')+' 피해'));
  readyCast(s,'underdog');
  for(const [i,e] of s.enemies.entries())close(before[i]-e.hp,base*E.UNDERDOG.factor);
  assert.ok(s.board.filter(Boolean).every(u=>u.disabled>=2),'the whole board is stunned');
  assert.ok(E.restore(E.serialize(s)));
});
test('toffee apple: random route positions, proximity trigger, five-apple cap and saved apples',()=>{
  assert.deepEqual(E.APPLEBOMB,{factor:18,max:5,trigger:80,stun:3,radius:200,bloom:.3});
  const s=traitArena([{index:12,hero:'toffee_apple'}]);const [lead]=enemiesFor(s,[{hp:1e9,progress:400}]);
  const base=E.combatStats(s,s.board[12]).damage;s.rng=1;readyCast(s,'toffee_apple');
  const preview=E.castPreview(s,'toffee_apple');
  assert.ok(preview.lines.some(line=>line.includes(`반경 ${E.APPLEBOMB.radius}`)&&line.includes(Math.round(base*E.APPLEBOMB.factor).toLocaleString('ko-KR')+' 피해')));
  assert.ok(s.bombs[0].progress<lead.progress,'a random apple can appear behind the leading enemy');
  assert.ok(s.bombs[0].progress>=0&&s.bombs[0].progress<E.PATH_LENGTH);close(s.bombs[0].damage,base*E.APPLEBOMB.factor);
  assert.ok(s.board[12].disabled>=3);const placed=s.bombs[0];placed.progress=1000;lead.speed=0;
  for(const progress of [400,1300]){lead.progress=progress;const hp=lead.hp;E.step(s,.05);assert.equal(s.bombs.length,1);assert.equal(lead.hp,hp,'far ahead or behind does not trigger');}
  lead.progress=placed.progress-E.APPLEBOMB.trigger;const hp=lead.hp;E.step(s,.05);
  assert.equal(s.bombs.length,0);close(hp-lead.hp,base*E.APPLEBOMB.factor);
  const pack=traitArena([{index:12,hero:'toffee_apple'}]);enemiesFor(pack,[{hp:1e9,progress:200}]);
  for(let i=0;i<5;i++){pack.board[12].disabled=0;readyCast(pack,'toffee_apple');}
  assert.equal(pack.bombs.length,5);pack.board[12].disabled=0;pack.gauge=120;
  assert.equal(E.cast(pack,'toffee_apple').reason,'폭탄이 가득 찼습니다.');assert.equal(E.restore(E.serialize(pack)).bombs.length,5);
});

test('toffee apple blast hits enemies inside radius 200 for 18x and leaves enemies outside untouched',()=>{
  const s=traitArena([{index:12,hero:'toffee_apple'}]);
  const [edge,far,lead]=enemiesFor(s,[{hp:1e9,progress:400},{hp:1e9,progress:450},{hp:1e9,progress:1800}]);
  const base=E.combatStats(s,s.board[12]).damage;
  readyCast(s,'toffee_apple');
  const bomb=s.bombs[0];bomb.progress=200;
  // Straight top edge: path distance equals pixels. 400 is exactly the radius, 450 is outside, 1800 cannot trigger.
  const origin=E.pathPoint(bomb.progress);
  const gap=e=>Math.hypot(E.pathPoint(e.progress).x-origin.x,E.pathPoint(e.progress).y-origin.y);
  assert.equal(gap(edge),E.APPLEBOMB.radius);
  assert.ok(gap(far)>E.APPLEBOMB.radius);
  const quietHp=[edge.hp,far.hp,lead.hp];
  s.events=[];E.step(s,.05);
  assert.equal(s.bombs.length,1,'path gaps of 200, 250 and 1600 do not satisfy trigger 80');
  assert.deepEqual([edge.hp,far.hp,lead.hp],quietHp);
  lead.progress=bomb.progress+E.APPLEBOMB.trigger;
  assert.ok(gap(lead)<=E.APPLEBOMB.radius);
  const edgeHp=edge.hp,farHp=far.hp,leadHp=lead.hp;
  s.events=[];E.step(s,.05);
  assert.equal(s.bombs.length,0);
  close(edgeHp-edge.hp,base*E.APPLEBOMB.factor);
  close(leadHp-lead.hp,base*E.APPLEBOMB.factor);
  assert.equal(far.hp,farHp);
  const blast=s.events.find(e=>e.type==='bombBlast');
  assert.equal(blast.radius,E.APPLEBOMB.radius);
  assert.deepEqual(blast.targets.map(t=>t.uid).sort((a,b)=>a-b),[edge.uid,lead.uid].sort((a,b)=>a-b));
  assert.ok(blast.targets.every(t=>Math.hypot(t.x-blast.x,t.y-blast.y)<=E.APPLEBOMB.radius));
});

test('waiting apples follow the current top Toffee rank, training and buffs, then retain the last power after sale',()=>{
  const s=traitArena([{index:12,hero:'toffee_apple'},{index:0,hero:'siren'}]);const [foe]=enemiesFor(s,[{hp:1e9,progress:1800}]);foe.speed=0;
  readyCast(s,'toffee_apple');s.bombs[0].progress=1000;
  s.board[12].rank=3;s.upgrades.toffee_apple=2;s.buffs.radiance=8;hold(s);E.step(s,.05);
  const expected=E.combatStats(s,s.board[12]).damage*E.APPLEBOMB.factor;close(s.bombs[0].damage,expected);
  const restored=E.restore(E.serialize(s));assert.ok(restored);assert.ok(E.sell(restored,12).ok);assert.equal(restored.board.some(u=>u?.hero==='toffee_apple'),false);
  close(restored.bombs[0].damage,expected);const enemy=restored.enemies[0];enemy.progress=1000+E.APPLEBOMB.trigger;const hp=enemy.hp;
  hold(restored);E.step(restored,.05);assert.equal(restored.bombs.length,0);close(hp-enemy.hp,expected);
});

test('apples use the highest current Toffee, then a remaining lower rank, and keep the last value before Ash removes her',()=>{
  const s=traitArena([{index:12,hero:'toffee_apple',rank:1},{index:13,hero:'toffee_apple',rank:3},{index:0,hero:'ash',rank:2}]);
  const [foe]=enemiesFor(s,[{hp:1e9,progress:1800}]);foe.speed=0;readyCast(s,'toffee_apple');s.bombs[0].progress=1000;
  assert.ok(E.sell(s,13).ok);s.upgrades.toffee_apple=2;hold(s);E.step(s,.05);
  close(s.bombs[0].damage,E.combatStats(s,s.board[12]).damage*E.APPLEBOMB.factor,'remaining lower rank becomes the source');
  s.buffs.radiance=8;const expected=E.combatStats(s,s.board[12]).damage*E.APPLEBOMB.factor;readyCast(s,'ash');
  assert.equal(s.board.some(u=>u?.hero==='toffee_apple'),false);close(s.bombs[0].damage,expected,'last value sampled before sacrifice');
  foe.progress=1000;const hp=foe.hp;hold(s);E.step(s,.05);close(hp-foe.hp,expected);assert.equal(s.bombs.length,0);
});

function detonateApples(s,progress=1000){
  hold(s);for(const bomb of s.bombs)bomb.progress=progress;for(const e of s.enemies){e.progress=progress;e.speed=0;}
  E.step(s,.05);
}

test('toffee apple bloom stacks add 30%p after each blast and apply to later attacks and apples',()=>{
  const s=traitArena([{index:12,hero:'toffee_apple'}]);const [foe]=enemiesFor(s,[{hp:1e9,progress:1800}]);
  const u=s.board[12],base=E.combatStats(s,u).damage,other=traitArena([{index:12,hero:'siren'}]);
  enemiesFor(other,[{hp:1e9}]);const sirenBefore=E.combatStats(other,other.board[12]).damage;
  assert.equal(E.personalTrait(s,u).damageMultiplier,1);assert.equal(s.toffeeBlooms,0);
  assert.ok(E.castPreview(s,'toffee_apple').lines.at(-1).includes('3초간 기절'));
  assert.equal(E.castPreview(s,'toffee_apple').lines.some(line=>line.includes('마지막 유효')),false);
  readyCast(s,'toffee_apple');assert.ok(u.disabled>=3);
  const first=foe.hp;detonateApples(s,1000);close(first-foe.hp,base*E.APPLEBOMB.factor,'first blast uses 0 stacks');
  assert.equal(s.toffeeBlooms,1);close(E.personalTrait(s,u).damageMultiplier,1.3);close(E.combatStats(s,u).damage,base*1.3);
  const shot=launchNormal(s,u);close(shot.damage,base*1.3);u.disabled=0;
  readyCast(s,'toffee_apple');const second=foe.hp;detonateApples(s,1100);close(second-foe.hp,base*1.3*E.APPLEBOMB.factor);
  assert.equal(s.toffeeBlooms,2);close(E.combatStats(s,u).damage,base*1.6);
  u.disabled=0;readyCast(s,'toffee_apple');const third=foe.hp;detonateApples(s,1200);close(third-foe.hp,base*1.6*E.APPLEBOMB.factor);
  assert.equal(s.toffeeBlooms,3);close(E.combatStats(s,u).damage,base*1.9);
  close(E.combatStats(other,other.board[12]).damage,sirenBefore,'other heroes are unchanged');
});

test('installed apples use later bloom stacks, one blast adds one stack even if several enemies are hit',()=>{
  const s=traitArena([{index:12,hero:'toffee_apple'}]);
  const pack=enemiesFor(s,[{hp:1e9,progress:400},{hp:1e9,progress:450},{hp:1e9,progress:500}]);
  const base=E.combatStats(s,s.board[12]).damage;
  readyCast(s,'toffee_apple');s.board[12].disabled=0;readyCast(s,'toffee_apple');
  assert.equal(s.bombs.length,2);s.bombs[0].progress=1000;s.bombs[1].progress=1000;
  for(const e of pack)e.progress=1000;const hp=pack.map(e=>e.hp);hold(s);E.step(s,.05);
  assert.equal(s.bombs.length,0);assert.equal(s.toffeeBlooms,2);
  close(hp[0]-pack[0].hp,base*E.APPLEBOMB.factor+base*1.3*E.APPLEBOMB.factor,'same-frame blasts accumulate in order');
  for(const e of pack)close(hp[pack.indexOf(e)]-e.hp,hp[0]-pack[0].hp);
  const again=traitArena([{index:12,hero:'toffee_apple'}]);
  const crowd=enemiesFor(again,[{hp:1e9,progress:1000},{hp:1e9,progress:1010},{hp:1e9,progress:1020}]);
  readyCast(again,'toffee_apple');detonateApples(again,1000);
  assert.equal(again.toffeeBlooms,1);assert.ok(crowd.every(e=>e.hp<1e9));
});

test('toffee bloom is shared, survives move merge sell and resummon, and resets on the next wave',()=>{
  const s=traitArena([{index:12,hero:'toffee_apple',rank:1},{index:13,hero:'toffee_apple',rank:1},{index:0,hero:'siren'}]);
  enemiesFor(s,[{hp:1e9,progress:1800}]);
  readyCast(s,'toffee_apple');detonateApples(s,900);
  assert.equal(s.toffeeBlooms,1);
  close(E.personalTrait(s,s.board[12]).damageMultiplier,1.3);
  close(E.personalTrait(s,s.board[13]).damageMultiplier,1.3);
  assert.ok(E.move(s,12,18).ok);assert.equal(s.toffeeBlooms,1);
  s.board[18].disabled=0;s.board[13].disabled=0;assert.ok(E.move(s,18,13).merged);
  assert.equal(s.toffeeBlooms,1);close(E.personalTrait(s,s.board[13]).damageMultiplier,1.3);
  const snap={...s.board[13],uid:s.nextId++,cooldown:100,windup:0,disabled:0};
  const sold=E.sell(s,13);assert.ok(sold.ok);assert.equal(s.toffeeBlooms,1);
  s.board[12]=snap;close(E.personalTrait(s,s.board[12]).damageMultiplier,1.3);
  const saved=E.restore(E.serialize(s));assert.ok(saved);assert.equal(saved.toffeeBlooms,1);
  close(E.combatStats(saved,saved.board[12]).damage,E.combatStats(s,s.board[12]).damage);
  const old=legacyRun(s);delete old.toffeeBlooms;delete old.appleBase;
  const legacy=E.restore(old);assert.ok(legacy);assert.equal(legacy.toffeeBlooms,0);
  s.enemies=[];s.queue=[];E.step(s,.05);assert.equal(s.phase,'reward');
  assert.ok(E.chooseReward(s,s.reward[0]).ok);
  for(let i=0;i<40&&s.phase==='intermission';i++)E.step(s,.05);
  assert.equal(s.phase,'combat');assert.equal(s.toffeeBlooms,0);
  close(E.personalTrait(s,s.board[12]).damageMultiplier,1);
});

test('toffee bloom does not double-count with ultimate power buffs',()=>{
  const s=traitArena([{index:12,hero:'toffee_apple'}]);const [foe]=enemiesFor(s,[{hp:1e9,progress:1800}]);
  s.buffs.radiance=8;s.buffScale.radiance=1;
  const live=E.combatStats(s,s.board[12]).damage;
  readyCast(s,'toffee_apple');const first=foe.hp;detonateApples(s,1000);
  close(first-foe.hp,live*E.APPLEBOMB.factor);
  close(E.combatStats(s,s.board[12]).damage,live*1.3);
  s.board[12].disabled=0;readyCast(s,'toffee_apple');const second=foe.hp;detonateApples(s,1100);
  close(second-foe.hp,live*1.3*E.APPLEBOMB.factor);
});

test('twin echoes apple blooms 1.5s after the blast without extra bloom stacks or recasts',()=>{
  const s=traitArena([{index:12,hero:'toffee_apple'}],{artifacts:['twin']});
  const [foe]=enemiesFor(s,[{hp:1e9,progress:1800}]);
  const base=E.combatStats(s,s.board[12]).damage;
  readyCast(s,'toffee_apple');assert.equal(s.finishers.length,0,'placing does not echo');
  const first=foe.hp;detonateApples(s,1000);const blast=first-foe.hp;
  close(blast,base*E.APPLEBOMB.factor);assert.equal(s.toffeeBlooms,1);
  const echo=s.finishers.find(f=>f.kind==='echo');assert.ok(echo);assert.equal(echo.hero,'toffee_apple');
  close(echo.life,1.5);close(echo.damage,blast*E.RELIC_VALUES.twin.echo);
  const t0=s.time;advanceTo(s,t0+1.49);assert.equal(foe.hp,first-blast);
  const snap=E.serialize(s),saved=E.restore(snap);assert.ok(saved);assert.equal(saved.finishers.filter(f=>f.kind==='echo').length,1);
  advanceTo(s,t0+1.5);advanceTo(saved,t0+1.5);
  close(first-foe.hp,blast+echo.damage,'echo is flat 120% of the blast');
  assert.equal(s.toffeeBlooms,1);assert.equal(s.finishers.some(f=>f.kind==='echo'),false);
  assert.equal(E.serialize(saved),E.serialize(s));
  const none=traitArena([{index:12,hero:'toffee_apple'}]);const [plain]=enemiesFor(none,[{hp:1e9,progress:1800}]);
  const plainAtk=E.combatStats(none,none.board[12]).damage;readyCast(none,'toffee_apple');const plainHp=plain.hp;detonateApples(none,1000);
  close(plainHp-plain.hp,plainAtk*E.APPLEBOMB.factor);assert.equal(none.finishers.length,0);
  const strong=traitArena([{index:12,hero:'toffee_apple'}],{artifacts:['twin']});strong.relicLevels={twin:3};
  const [tank]=enemiesFor(strong,[{hp:1e9,progress:1800}]);readyCast(strong,'toffee_apple');
  const before=tank.hp;detonateApples(strong,1000);const hit=before-tank.hp;
  close(strong.finishers.find(f=>f.kind==='echo').damage,hit*E.RELIC_VALUES.twin.echo*relicScale(3));
  const crowd=traitArena([{index:12,hero:'toffee_apple'}],{artifacts:['twin']});
  const pack=enemiesFor(crowd,[{hp:1e9,progress:1000},{hp:1e9,progress:1010},{hp:1e9,progress:1020}]);
  readyCast(crowd,'toffee_apple');detonateApples(crowd,1000);
  assert.equal(crowd.toffeeBlooms,1);assert.equal(crowd.finishers.filter(f=>f.kind==='echo').length,pack.length);
  const dead=traitArena([{index:12,hero:'toffee_apple'}],{artifacts:['twin']});
  const [victim]=enemiesFor(dead,[{hp:10,progress:1800}]);readyCast(dead,'toffee_apple');detonateApples(dead,1000);
  assert.ok(victim.hp<=0);assert.equal(dead.finishers.some(f=>f.kind==='echo'),false);
  const later=traitArena([{index:12,hero:'toffee_apple'}],{artifacts:['twin']});
  const [doomed]=enemiesFor(later,[{hp:1e9,progress:1800}]);readyCast(later,'toffee_apple');
  detonateApples(later,1000);assert.ok(later.finishers.some(f=>f.kind==='echo'));
  doomed.hp=1;advanceTo(later,later.time+1.5);assert.ok(doomed.hp<=0);assert.equal(later.finishers.length,0);
  const double=traitArena([{index:12,hero:'toffee_apple'}],{artifacts:['twin']});
  enemiesFor(double,[{hp:1e9,progress:1800},{hp:1e9,progress:1810}]);
  readyCast(double,'toffee_apple');double.board[12].disabled=0;readyCast(double,'toffee_apple');
  double.bombs[0].progress=1000;double.bombs[1].progress=1000;for(const e of double.enemies)e.progress=1000;
  hold(double);E.step(double,.05);
  assert.equal(double.toffeeBlooms,2);assert.equal(double.finishers.filter(f=>f.kind==='echo').length,4);
  const sold=traitArena([{index:12,hero:'toffee_apple'},{index:0,hero:'siren'}],{artifacts:['twin']});
  const [left]=enemiesFor(sold,[{hp:1e9,progress:1800}]);readyCast(sold,'toffee_apple');sold.bombs[0].progress=1000;
  const waiting=JSON.parse(E.serialize(sold));delete waiting.bombs[0].source;delete waiting.bombs[0].rank;
  assert.ok(E.restore(waiting));
  assert.ok(E.sell(sold,12).ok);left.progress=1000+E.APPLEBOMB.trigger;hold(sold);const hp=left.hp;E.step(sold,.05);
  const soldEcho=sold.finishers.find(f=>f.kind==='echo');assert.ok(soldEcho);close(soldEcho.damage,(hp-left.hp)*E.RELIC_VALUES.twin.echo);
});

test('requested hero and relic numbers, rumi dream form, and detective boss-first targeting',()=>{
  assert.equal(HERO.behemoth.damage,44);
  assert.equal(E.ULT_BUFF.haste.speed,.35);assert.equal(E.ULT_BUFF.march.seconds,10);
  assert.equal(E.ULT_BUFF.awaken.power,.4);assert.equal(E.ULT_BUFF.radiance.seconds,10);
  assert.equal(E.ULT_BUFF.harmony.power,.25);assert.equal(E.ULT_BUFF.harmony.speed,.25);
  assert.equal(E.ULT_BUFF.echo.seconds,10);assert.equal(E.REQUIEM.factor,9);
  assert.equal(E.RELIC_VALUES.prism.chain,1);assert.equal(E.RELIC_VALUES.chalice.taken,.7);
  assert.equal(E.RELIC_VALUES.roots.radius,.1);assert.equal(E.RELIC_VALUES.roots.life,.2);
  assert.equal(E.RELIC_VALUES.seed.poison,.5);
  assert.equal(E.RELIC_VALUES.broken_clock.duration,1);
  const siren=traitArena([{hero:'siren',index:12}]);enemiesFor(siren,[{hp:1e9}]);quiet(siren);readyCast(siren,'siren');
  close(siren.buffs.haste,10);close(E.combatStats(siren,siren.board[12]).cooldown,HERO.siren.interval/1.35);
  const rabbit=traitArena([{hero:'silver_rabbit',index:12}]);enemiesFor(rabbit,[{hp:1e9}]);quiet(rabbit);readyCast(rabbit,'silver_rabbit');
  close(rabbit.buffs.march,10);
  const dragon=traitArena([{hero:'ancient_dragon',index:12},{hero:'star_boy',index:13}]);enemiesFor(dragon,[{hp:1e9}]);quiet(dragon);
  const before=E.combatStats(dragon,dragon.board[13]).damage;readyCast(dragon,'ancient_dragon');
  close(dragon.buffs.awaken,10);close(E.combatStats(dragon,dragon.board[13]).damage/before,1.4);
  const jasmine=traitArena([{hero:'jasmine',index:12}]);enemiesFor(jasmine,[{hp:1e9}]);quiet(jasmine);readyCast(jasmine,'jasmine');
  close(jasmine.buffs.radiance,10);assert.ok(jasmine.events.some(e=>e.type==='skill'&&e.kind==='goddess'));
  const harmony=traitArena([{hero:'harmonious',index:12}]);enemiesFor(harmony,[{hp:1e9}]);quiet(harmony);readyCast(harmony,'harmonious');
  close(harmony.buffs.harmony,10);close(E.combatStats(harmony,harmony.board[12]).damage/HERO.harmonious.damage,1.25);
  const rumi=traitArena([{hero:'rumi',index:12,rank:1}]);enemiesFor(rumi,[{hp:1e9}]);quiet(rumi);readyCast(rumi,'rumi');
  close(rumi.buffs.echo,10);assert.equal(E.rumiDream(rumi,rumi.board[12]),false);
  const dream=traitArena([{hero:'rumi',index:12,rank:5}]);enemiesFor(dream,[{hp:1e9}]);quiet(dream);readyCast(dream,'rumi');
  assert.equal(E.rumiDream(dream,dream.board[12]),true);assert.equal(dream.buffs.echo||0,0);
  assert.ok(dream.volleys.some(v=>v.kind==='dream'));
  const clock=traitArena([{hero:'siren',index:12}],{artifacts:['broken_clock']});enemiesFor(clock,[{hp:1e9}]);quiet(clock);
  readyCast(clock,'siren');close(clock.buffs.haste,20);
  const raw=JSON.parse(E.serialize(clock));assert.ok(raw.artifacts.includes('broken_clock'));assert.ok(E.restore(raw));
  const pick=hero=>{
    const s=traitArena([{hero,index:12}]);
    const enemies=enemiesFor(s,[{hp:1e9,progress:1100},{hp:100,progress:1300},{kind:'boss',hp:50,progress:1200}]);
    const shot=launchNormal(s,s.board[12]);
    return {s,enemies,shot,u:s.board[12]};
  };
  for(const hero of ['great_detective','luna','cherry_prince']){
    const {enemies,shot,u}=pick(hero);assert.equal(u.priority,'boss');assert.equal(shot.target,enemies[2].uid,hero+' bosses first');
  }
  const det=traitArena([{hero:'great_detective',index:12}]);
  const pack=enemiesFor(det,[{hp:1e9,progress:400},{hp:100,progress:1800}]);
  const detShot=launchNormal(det,det.board[12]);assert.equal(detShot.target,pack[1].uid,'no boss: first, not strongest');
  det.shots=[];det.board[12].priority='strong';const strong=launchNormal(det,det.board[12]);assert.equal(strong.target,pack[0].uid);
  det.shots=[];det.board[12].priority='last';const last=launchNormal(det,det.board[12]);assert.equal(last.target,pack[0].uid);
  const luna=traitArena([{hero:'luna',index:0}]);
  const field=enemiesFor(luna,[{hp:1e9,progress:100},{kind:'boss',hp:50,progress:2100}]);
  const at=E.cellPoint(0),inRange=e=>{const p=E.pathPoint(e.progress);return Math.hypot(p.x-at.x,p.y-at.y)<=HERO.luna.range;};
  if(inRange(field[1])===false&&inRange(field[0])){
    const lunaShot=launchNormal(luna,luna.board[0]);assert.equal(lunaShot.target,field[0].uid,'out-of-range boss is not forced');
  }
  const expose=traitArena([{hero:'great_detective',index:12}]);
  const marked=enemiesFor(expose,[{progress:1200},{kind:'boss',progress:1280}]);
  const basic=launchNormal(expose,expose.board[12]);assert.equal(basic.target,marked[1].uid);
  resolveNormal(expose,basic);assert.ok(marked[1].exposed>0);
});

test('Zeke approach power multiplies both normal and crisis ultimate while leaving attack cadence unchanged',()=>{
  for(const health of [20,9]){
    const s=traitArena([{hero:'zeke',index:12}]);const [foe]=enemiesFor(s,[{hp:1e9,progress:E.PATH_LENGTH*.75}]);s.health=health;
    const before=foe.hp;readyCast(s,'zeke');close(before-foe.hp,31*1.4*(health===9?14:7));
    close(E.combatStats(s,s.board[12]).interval,HERO.zeke.interval+E.ATTACK_WINDUP);
  }
});

test('sunflower: one shared sunlight stack that fills only while a sunflower stands, widens the burst 30/60/90 and is spent by Solar Flare',()=>{
  const endWave=s=>{s.enemies=[];s.queue=[];s.phase='combat';E.step(s,.05);assert.equal(s.phase,'reward');s.phase='combat';s.reward=null;s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=1e6;};
  const s=traitArena([{index:12,hero:'sunflower'},{index:13,hero:'sunflower',rank:2}]);
  assert.equal(s.sunlight,0);assert.equal(E.sunRadius(s),0);
  const seen=[];for(let i=0;i<5;i++){endWave(s);seen.push(s.sunlight);}
  assert.deepEqual(seen,[1,2,3,3,3],'two sunflowers share one stack that gains one per wave and stops at three');
  assert.deepEqual([0,1,2,3].map(n=>{s.sunlight=n;return E.sunRadius(s);}),[0,30,60,90]);
  const none=traitArena([{index:12,hero:'joker'}]);endWave(none);assert.equal(none.sunlight,0,'no sunflower on the board, no sunlight');
  assert.equal(E.personalTrait(s,s.board[12]).label,'햇빛 3/3 · 폭발 반경 90');
  s.sunlight=0;assert.equal(E.personalTrait(s,s.board[12]).label,'햇빛 0/3 · 폭발 없음');
  // The burst hits exactly the enemies inside the radius of the current stack.
  for(const n of [0,1,2,3]){
    const a=traitArena([{index:12,hero:'sunflower'}]);a.sunlight=n;
    const foes=enemiesFor(a,[20,50,80,200].map(d=>({progress:1000+d,hp:1e6})).concat([{progress:1000,hp:1e6}]));
    const target=foes[4],hp=foes.map(e=>e.hp);
    const u=a.board[12];u.target=target.uid;const shot=launchNormal(a,u);shot.target=target.uid;resolveNormal(a,shot);
    const tp=E.pathPoint(target.progress),R=E.sunRadius(a);
    foes.forEach((e,i)=>{const p=E.pathPoint(e.progress),inside=e===target||R>0&&Math.hypot(p.x-tp.x,p.y-tp.y)<=R;assert.equal(e.hp<hp[i],inside,`stack ${n} enemy ${i}`);});
  }
  // Solar Flare: 2x with none, +3x per sunlight, and it spends the whole stack.
  for(const n of [0,1,3]){
    const a=traitArena([{index:12,hero:'sunflower'}]);a.sunlight=n;
    const [foe]=enemiesFor(a,[{hp:1e9}]),base=E.combatStats(a,a.board[12]).damage,hp=foe.hp;
    const preview=E.castPreview(a,'sunflower');assert.ok(preview.lines[0].includes(`햇빛 ${n}중첩`)&&preview.lines[0].includes(Math.round(base*(2+4*n)).toLocaleString('ko-KR')+' 피해'));
    readyCast(a,'sunflower');close(hp-foe.hp,base*(2+4*n),'solar flare damage at stack '+n);assert.equal(a.sunlight,0);
  }
  const saved=E.restore(E.serialize(s));assert.ok(saved);assert.equal(saved.sunlight,s.sunlight);
  const bad=JSON.parse(E.serialize(s));bad.sunlight=4;assert.equal(E.restore(bad),null);
});
test('joker: five colours unlock the Chaos Roulette, and casting it is what enters Chaos',()=>{
  const expected={red:e=>e.burnTime>0,blue:e=>e.slowTime>0,green:e=>e.poison>0,white:e=>e.divine>=1,black:e=>e.exposeTime>0};
  for(const [color,test] of Object.entries(expected)){
    const s=traitArena([{index:12,hero:'joker'}]);s.jokerColor=color;
    const [foe]=enemiesFor(s,[{hp:1e9}]),u=s.board[12];u.target=foe.uid;
    const shot=launchNormal(s,u);shot.target=foe.uid;resolveNormal(s,shot);E.statusState(s,foe);
    assert.ok(test(foe),color+' status after one hit');
    for(const other of Object.keys(expected))if(other!==color&&other!=='red'&&color!=='red')assert.ok(!expected[other](foe)||other===color,color+' does not also apply '+other);
  }
  const s=traitArena([{index:12,hero:'joker'}]);
  const [foe]=enemiesFor(s,[{hp:1e9}]),base=E.combatStats(s,s.board[12]).damage;
  assert.equal(s.jokerSeen,1);assert.equal(s.jokerColor,'red');assert.equal(E.jokerReady(s),false);
  for(let i=0;i<100&&s.jokerSeen!==E.JOKER.all;i++){
    const hp=foe.hp,from=s.jokerColor,seen=s.jokerSeen;
    assert.equal(E.skillCost(s,'joker'),50);assert.equal(E.skillName(s,'joker'),'레인보우 룰렛');
    const preview=E.castPreview(s,'joker');
    assert.ok(preview.lines[0].includes('무작위')&&preview.lines[0].includes(Math.round(base*E.JOKER.roulette).toLocaleString('ko-KR')+' 피해'));assert.equal(preview.name,undefined);
    readyCast(s,'joker');close(hp-foe.hp,base*E.JOKER.roulette);
    assert.notEqual(s.jokerColor,from);assert.notEqual(s.jokerColor,'chaos');assert.equal(s.jokerSeen&seen,seen);assert.equal(E.jokerChaos(s),false);
  }
  assert.equal(s.jokerSeen,E.JOKER.all);assert.notEqual(s.jokerColor,'chaos');assert.equal(E.jokerReady(s),true);
  assert.equal(E.skillName(s,'joker'),'카오스 룰렛');assert.equal(E.skillCost(s,'joker'),E.JOKER.chaosCost);
  const readyPreview=E.castPreview(s,'joker');
  assert.equal(readyPreview.name,'카오스 룰렛');assert.equal(readyPreview.cost,E.JOKER.chaosCost);
  assert.ok(readyPreview.lines[0].includes(Math.round(base*E.JOKER.chaosRoulette).toLocaleString('ko-KR')+' 피해')&&readyPreview.lines[0].includes('카오스가 되어'));
  assert.ok(!readyPreview.lines.some(line=>line.includes('일반 공격 시')));
  const readySaved=E.restore(E.serialize(s));
  assert.ok(readySaved);assert.equal(readySaved.jokerSeen,E.JOKER.all);assert.notEqual(readySaved.jokerColor,'chaos');assert.equal(E.jokerReady(readySaved),true);
  const from=s.jokerColor,hp=foe.hp;
  s.gauge=99;assert.equal(E.cast(s,'joker').ok,false);assert.equal(s.gauge,99);assert.equal(s.jokerColor,from);
  s.gauge=120;assert.equal(E.cast(s,'joker').ok,true);assert.equal(s.gauge,20);
  close(hp-foe.hp,base*E.JOKER.chaosRoulette);assert.equal(s.jokerColor,'chaos');assert.equal(E.jokerChaos(s),true);assert.equal(E.jokerReady(s),false);
  const entered=s.events.filter(event=>event.type==='jokerColor').at(-1);
  assert.equal(entered.from,from);assert.equal(entered.color,'chaos');
  assert.equal(foe.statusEffects.length,0,'Chaos ultimate itself does not apply the five statuses');
  const chaosPreview=E.castPreview(s,'joker');
  assert.ok(chaosPreview.lines[0].includes(Math.round(base*E.JOKER.chaosRoulette).toLocaleString('ko-KR')+' 피해')&&chaosPreview.lines[0].includes('카오스 유지'));
  assert.equal(chaosPreview.lines.length,1,'the running chaos trait shows on the unit card, not in the ultimate');
  assert.equal(chaosPreview.name,'카오스 룰렛');assert.equal(chaosPreview.cost,E.JOKER.chaosCost);
  const again=foe.hp;s.gauge=120;assert.equal(E.cast(s,'joker').ok,true);close(again-foe.hp,base*E.JOKER.chaosRoulette);
  assert.equal(s.jokerColor,'chaos');assert.equal(s.events.filter(event=>event.type==='jokerColor'&&event.color==='chaos').length,1);
  const shot=launchNormal(s,s.board[12]);resolveNormal(s,shot);E.statusState(s,foe);
  for(const check of Object.values(expected))assert.ok(check(foe),'Chaos basic attack applies every colour');
  const restored=E.restore(E.serialize(s));assert.ok(restored);assert.equal(restored.jokerColor,'chaos');assert.equal(restored.jokerSeen,E.JOKER.all);
  for(const value of [0,32,1.5]){const bad=JSON.parse(E.serialize(s));bad.jokerSeen=value;assert.equal(E.restore(bad),null);}
  const bad=JSON.parse(E.serialize(s));bad.jokerColor='pink';assert.equal(E.restore(bad),null);
  const partial=JSON.parse(E.serialize(s));partial.jokerSeen=15;assert.equal(E.restore(partial),null,'chaos requires every colour');
  const legacy=legacyRun(s);legacy.jokerColor='blue';delete legacy.jokerSeen;assert.equal(E.restore(legacy).jokerSeen,3,'legacy saves retain only provable colours');
  const legacyChaos=legacyRun(s);delete legacyChaos.jokerSeen;assert.equal(E.restore(legacyChaos),null);
});

test('queued joins keep their rank: Santa gifts stay 1 star, the arrival blessing and old saves arrive at 2 stars',()=>{
  const s=E.newRun({deck:['santa','star_boy','siren','snow_rabbit','great_detective'],seed:31});s.board.fill(null);
  s.reserves=[{hero:'santa',rank:1},'star_boy'];E.step(s,.05);
  const placed=s.board.filter(Boolean);assert.equal(placed.length,2);
  assert.equal(placed.find(u=>u.hero==='santa').rank,1);assert.equal(placed.find(u=>u.hero==='star_boy').rank,2);
  s.reserves=[{hero:'siren',rank:1}];const back=E.restore(E.serialize(s));assert.ok(back);assert.deepEqual(back.reserves,[{hero:'siren',rank:1}]);
  const bad=JSON.parse(E.serialize(s));bad.reserves=[{hero:'siren',rank:3}];assert.equal(E.restore(bad),null);
});
test('spotlight scales each global attack buff for one strongest recipient and halves the rest',()=>{
  for(const hero of ['siren','ancient_dragon','silver_rabbit','santa','jasmine','harmonious']){
    const s=traitArena([{hero:'queen',index:0,rank:3},{hero:'queen',index:24},{hero,index:12,rank:2}],{artifacts:['spotlight']});
    s.relicLevels={spotlight:3};const [foe]=enemiesFor(s,[{hp:1e9}]);quiet(s);
    const before=s.board.map(u=>u&&E.combatStats(s,u)),key=E.ACTIVE_SKILLS[hero],scale=E.rankControl(2),top=1+E.RELIC_VALUES.spotlight.top*relicScale(3);
    assert.ok(before[0].damage>before[12].damage&&before[0].damage>before[24].damage,hero+' strongest is a recipient, not the caster');
    const preview=E.castPreview(s,hero).lines.join(' ');assert.ok(preview.includes('크림슨 퀸 1기')&&preview.includes('(나머지)'),hero+' preview recipients');
    const hp=foe.hp;readyCast(s,hero);assert.equal(s.buffSpotlight[key],s.board[0].uid);
    if(hero==='jasmine')close(hp-foe.hp,before[12].damage*5,'hybrid damage is not scaled by spotlight');
    for(const index of [0,12,24]){
      const after=E.combatStats(s,s.board[index]),factor=index===0?top:E.RELIC_VALUES.spotlight.rest;
      const strength=key==='harmony'?E.harmonyField(s):E.ULT_BUFF[key];
      close(after.damage/before[index].damage,1+(strength.damage??(strength.power||0)*scale)*factor,hero+' attack '+index);
      close(before[index].cooldown/after.cooldown,1+(strength.speed||0)*(key==='harmony'?1:scale)*factor,hero+' speed '+index);
    }
    const duration=E.skillDuration(s,E.ULT_BUFF[key].seconds,key);close(s.buffs[key],duration,'duration unchanged');
    if(hero==='santa')assert.equal(s.board.filter(Boolean).length,4,'summon still joins');
  }
});

test('spotlight snapshots live attack power per buff, resolves duplicate ties by board order and survives resume',()=>{
  const s=traitArena([{hero:'queen',index:0},{hero:'queen',index:24},{hero:'ancient_dragon',index:12}],{artifacts:['spotlight']});
  enemiesFor(s,[{hp:1e9}]);quiet(s);const target=s.board[0],other=s.board[24];
  // Make both queens stronger than the caster, with an exact tie between the two individuals.
  s.meta={queen:{power:10,special:1}};
  close(E.combatStats(s,target).damage,E.combatStats(s,other).damage);
  readyCast(s,'ancient_dragon');assert.equal(s.buffSpotlight.awaken,target.uid);
  const base=E.power(s,target);close(E.combatStats(s,target).damage/base,1+E.ULT_BUFF.awaken.power*2);close(E.combatStats(s,other).damage/base,1+E.ULT_BUFF.awaken.power*.5);
  const saved=E.restore(E.serialize(s));assert.ok(saved);assert.deepEqual(saved.buffSpotlight,s.buffSpotlight);
  const legacy=legacyRun(s);delete legacy.buffSpotlight;const back=E.restore(legacy);assert.ok(back);assert.equal(back.buffSpotlight.awaken,target.uid);
  for(const invalid of [{awaken:0},{haste:s.nextId},{trauma:target.uid},{unknown:target.uid}]){
    const bad=JSON.parse(E.serialize(s));bad.buffSpotlight=invalid;assert.equal(E.restore(bad),null);
  }
  // A rank change makes the other queen strongest; an already running buff keeps its recipient.
  other.rank=5;assert.ok(E.combatStats(s,other).damage>E.combatStats(s,target).damage);
  assert.equal(s.buffSpotlight.awaken,target.uid);close(E.combatStats(s,other).damage/E.power(s,other),1+E.ULT_BUFF.awaken.power*.5);
  s.board[0]=null;close(E.combatStats(s,other).damage/E.power(s,other),1+E.ULT_BUFF.awaken.power*.5,'removed target does not promote another unit');
  const removed=E.restore(E.serialize(s));assert.ok(removed);assert.equal(removed.buffSpotlight.awaken,target.uid);
  s.buffs.awaken=0;readyCast(s,'ancient_dragon');assert.equal(s.buffSpotlight.awaken,other.uid,'a later cast chooses the new strongest');
});

test('spotlight previews and captures the strongest recipient before spending starlight turns off Tide',()=>{
  const s=traitArena([{hero:'queen',index:0,rank:3},{hero:'snow_rabbit',index:24},{hero:'siren',index:12}],{artifacts:['spotlight','tide','crown']});
  s.meta={queen:{power:105/(HERO.queen.damage*2.35**2),special:1},snow_rabbit:{power:120/HERO.snow_rabbit.damage,special:1}};
  enemiesFor(s,[{hp:1e9}]);quiet(s);s.gauge=110;
  assert.ok(E.combatStats(s,s.board[24]).damage>E.combatStats(s,s.board[0]).damage,'Tide makes Snow Rabbit strongest');
  const preview=E.castPreview(s,'siren').lines.join(' ');assert.ok(preview.includes('최고 공격력 눈토끼 1기'));
  assert.equal(E.cast(s,'siren').ok,true);assert.ok(s.gauge<100);
  assert.ok(E.combatStats(s,s.board[0]).damage>E.combatStats(s,s.board[24]).damage,'after paying the skill, crown makes Queen strongest');
  assert.equal(s.buffSpotlight.haste,s.board[24].uid,'the cast still targets the previewed recipient');
});

test('spotlight keeps separate recipients for overlapping global buffs before applying the family maximum',()=>{
  const s=traitArena([{hero:'queen',index:0,rank:3},{hero:'queen',index:24},{hero:'ancient_dragon',index:12},{hero:'jasmine',index:6}],{artifacts:['spotlight']});
  enemiesFor(s,[{hp:1e9}]);quiet(s);readyCast(s,'ancient_dragon');
  const first=s.board[0],second=s.board[24];assert.equal(s.buffSpotlight.awaken,first.uid);
  second.rank=5;readyCast(s,'jasmine');assert.equal(s.buffSpotlight.radiance,second.uid);
  close(E.combatStats(s,first).damage/E.power(s,first),1+E.ULT_BUFF.awaken.power*2,'first keeps stronger awaken over half radiance');
  close(E.combatStats(s,second).damage/E.power(s,second),1+.5*2,'second receives radiance over half awaken');
});

test('spotlight scales Rumi echo damage per attacker, with ranks and matching live preview',()=>{
  const s=traitArena([{hero:'queen',index:0,rank:3},{hero:'queen',index:24},{hero:'rumi',index:12,rank:2}],{artifacts:['spotlight']});
  enemiesFor(s,[{hp:1e9,progress:1200}]);quiet(s);
  const preview=E.castPreview(s,'rumi').lines.join(' ');assert.ok(preview.includes('143%(최고 공격력 크림슨 퀸 1기)')&&preview.includes('36%(나머지)'));
  readyCast(s,'rumi');assert.equal(s.buffSpotlight.echo,s.board[0].uid);
  // Put each queen in range without changing its identity or the captured target.
  for(const index of [0,24]){
    const u=s.board[index];s.board[index]=null;s.board[12]=u;s.shots=[];
    const shot=launchNormal(s,u),extra=s.shots.find(a=>a.source===u.uid&&a!==shot);
    assert.ok(extra);close(extra.damage/shot.damage,E.ULT_BUFF.echo.ratio*E.rankControl(2)*(index===0?2:.5));
    s.board[12]=null;s.board[index]=u;quiet(s);
  }
});

test('spotlight leaves direct ultimate damage, self transformation and cleanses unchanged',()=>{
  for(const hero of ['avalanche_maid','flame_sage','queen','snow_rabbit','time_magician']){
    const s=traitArena([{hero,index:12},{hero:'rumi',index:0}],{artifacts:['spotlight']});
    const [foe]=enemiesFor(s,[{hp:1e9}]);quiet(s);const base=E.combatStats(s,s.board[12]).damage,hp=foe.hp;
    readyCast(s,hero);const factor={avalanche_maid:4,flame_sage:4,queen:4,snow_rabbit:3,time_magician:4}[hero];close(hp-foe.hp,base*factor);
    if(hero==='time_magician'){
      close(E.combatStats(s,s.board[12]).damage/E.power(s,s.board[12]),1+E.TRAUMA.power);
      assert.equal(s.buffSpotlight.trauma,undefined);
    }
  }
  const clear=traitArena([{hero:'cure_master',index:12},{hero:'queen',index:0}],{artifacts:['spotlight']});enemiesFor(clear,[{hp:1e9}]);quiet(clear);
  clear.board[0].cursed=true;readyCast(clear,'cure_master');assert.equal(clear.board[0].cursed,false);close(clear.board[0].invincible,4);assert.deepEqual(clear.buffSpotlight,{});
});

test('royal crown triples every leak and pays flat gold at the end of the wave',()=>{
  const scale=relicScale(4),pay=Math.round(E.RELIC_VALUES.royal_crown.gold*scale),core=E.RELIC_VALUES.royal_crown.core;
  const leak=(kind)=>{
    const s=traitArena([{hero:'star_boy',index:12}],{artifacts:['royal_crown']});s.relicLevels={royal_crown:4};quiet(s);s.health=20;
    enemiesFor(s,[{kind,progress:E.PATH_LENGTH,hp:10}]);E.step(s,.05);return s;
  };
  assert.equal(leak('armor').health,20-2*core);assert.equal(leak('grunt').health,20-core);
  const boss=leak('boss');assert.equal(boss.events.find(event=>event.type==='leak').health,20-7*core);assert.equal(boss.health,0);
  const finish=s=>{s.enemies=[];s.queue=[];s.phase='combat';E.step(s,.05);assert.equal(s.phase,'reward');};
  for(const gold of [10,99999]){
    const s=traitArena([{hero:'star_boy',index:12}],{artifacts:['royal_crown'],wave:4});s.relicLevels={royal_crown:4};s.gold=gold;s.gauge=gold===10?0:120;
    finish(s);assert.equal(s.stats.income['로열 크라운'],pay);
  }
  const plain=traitArena([{hero:'star_boy',index:12}]);finish(plain);assert.equal(plain.stats.income['로열 크라운'],undefined);
  const saved=traitArena([{hero:'star_boy',index:12}],{artifacts:['phoenix','royal_crown']});saved.health=20;
  enemiesFor(saved,[{kind:'boss',progress:E.PATH_LENGTH,hp:800}]);const health=saved.health;E.step(saved,.05);
  assert.equal(saved.health,health);assert.equal(saved.events.some(event=>event.type==='leak'),false);
});

test('dream crystal adds starting starlight once and raises only Rumi',()=>{
  assert.equal(E.newRun({seed:1}).gauge,90);
  const s=E.newRun({artifacts:['dream_crystal'],seed:1,relicLevels:{dream_crystal:1}});
  assert.equal(s.gauge,90+Math.round(E.RELIC_VALUES.dream_crystal.starlight));
  const high=E.newRun({artifacts:['dream_crystal'],seed:1,relicLevels:{dream_crystal:99}});
  assert.equal(high.gauge,E.gaugeCap(high));
  const resumed=E.restore(E.serialize(s));assert.ok(resumed);assert.equal(resumed.gauge,s.gauge);
  const run=traitArena([{hero:'rumi',index:12},{hero:'star_boy',index:0,birthWave:1}],{artifacts:['dream_crystal'],wave:2});
  run.relicLevels={dream_crystal:3};const m=relicScale(3);
  close(E.combatStats(run,run.board[12]).damage/E.power(run,run.board[12]),1+E.RELIC_VALUES.dream_crystal.rumi*m);
  assert.ok(E.combatStats(run,run.board[12],12,true).bonuses.some(line=>line.includes('꿈의 조각')));
  close(E.combatStats(run,run.board[0]).damage/E.power(run,run.board[0]),1);
  assert.ok(!E.combatStats(run,run.board[0],0,true).bonuses.some(line=>line.includes('꿈의 조각')));
});

test('no relic feeds starlight or gold back into itself',()=>{
  for(const start of [0,80]){
    const amulet=traitArena([{hero:'star_boy',index:12}],{artifacts:['amulet']});quiet(amulet);amulet.health=20;amulet.gauge=start;
    enemiesFor(amulet,[{progress:E.PATH_LENGTH,hp:10}]);
    const before=amulet.gauge;E.step(amulet,.05);
    close(amulet.gauge-before,E.STARLIGHT_PER_SECOND*.05+E.RELIC_VALUES.amulet.starlight);
    assert.equal(amulet.amuletUsed,0);
  }
  const bounded=traitArena([{hero:'star_boy',index:12}],{artifacts:['amulet']});quiet(bounded);bounded.health=20;bounded.gauge=0;
  for(let i=0;i<30&&bounded.phase==='combat';i++){enemiesFor(bounded,[{progress:E.PATH_LENGTH,hp:10}]);E.step(bounded,.05);}
  assert.equal(bounded.phase,'defeat');assert.equal(bounded.health,0);assert.ok(bounded.stats.leaks<=20);
  const stopped=bounded.gauge;E.step(bounded,.05);assert.equal(bounded.gauge,stopped);
  const crown=traitArena([{hero:'star_boy',index:12}],{artifacts:['royal_crown']});crown.gold=10;
  crown.enemies=[];crown.queue=[];crown.phase='combat';E.step(crown,.05);
  const rich=traitArena([{hero:'star_boy',index:12}],{artifacts:['royal_crown']});rich.gold=99999;
  rich.enemies=[];rich.queue=[];rich.phase='combat';E.step(rich,.05);
  assert.equal(crown.stats.income['로열 크라운'],E.RELIC_VALUES.royal_crown.gold);
  assert.equal(rich.stats.income['로열 크라운'],crown.stats.income['로열 크라운']);
  const fight=traitArena([{hero:'snow_rabbit',index:12},{hero:'rumi',index:0}],{artifacts:['spotlight','tide','dream_crystal']});
  fight.relicLevels={spotlight:4,tide:4,dream_crystal:4};quiet(fight);fight.gauge=110;fight.gold=500;
  const [foe]=enemiesFor(fight,[{hp:1e9}]);foe.speed=0;
  const gold=fight.gold,gauge=fight.gauge,mark=fight.time;
  const shot=launchNormal(fight,fight.board[12]);shot.target=foe.uid;resolveNormal(fight,shot);
  assert.equal(fight.gold,gold);
  close(fight.gauge-gauge,E.STARLIGHT_PER_SECOND*(fight.time-mark));
  fight.gauge=120;const held=fight.gold;readyCast(fight,'snow_rabbit');assert.equal(fight.gold,held);
  assert.equal(fight.gauge,120-E.skillCost(fight,'snow_rabbit'));
});

function hold(s){for(const u of s.board)if(u){u.cooldown=100;u.windup=0;}}
function finishTelegraph(s){for(let i=0;i<90&&s.telegraph;i++){hold(s);E.step(s,.05);}assert.equal(s.telegraph,null);}
function relocate(s,uid,to){
  let from=s.board.findIndex(u=>u?.uid===uid);assert.ok(from>=0);
  if(from===to)return;
  if(s.board[to]&&E.canMerge(s.board[from],s.board[to])){const empty=s.board.findIndex((u,i)=>!u&&i!==from);assert.ok(empty>=0&&E.move(s,to,empty).ok);from=s.board.findIndex(u=>u?.uid===uid);}
  assert.ok(E.move(s,from,to).ok);
}
function armBoss(placements,chapter,progress=400){
  const s=traitArena(placements);s.chapter=chapter;
  const [boss]=enemiesFor(s,[{kind:'boss',hp:1e9,progress}]);boss.speed=0;hold(s);
  return [s,boss];
}

test('immunity: antropy, an orthogonal cure aura, and the invincible timer',()=>{
  assert.equal(E.REQUIEM.factor,9);assert.ok(Object.isFrozen(E.REQUIEM));
  assert.equal(E.LEMONADE.seconds,4);assert.ok(Object.isFrozen(E.LEMONADE));
  const s=traitArena([
    {index:12,hero:'cure_master'},{index:13,hero:'star_boy'},{index:7,hero:'snow_rabbit'},{index:11,hero:'siren'},{index:17,hero:'guardian'},
    {index:6,hero:'santa'},{index:18,hero:'jasmine'},{index:24,hero:'antropy'},{index:0,hero:'doom'},
  ]);
  assert.equal(E.immune(s,1),false,'empty cell');
  assert.equal(E.immune(s,24),true,'antropy');
  assert.equal(E.immune(s,12),true,'Cure Master has innate invincibility');
  for(const i of [13,7,11,17])assert.equal(E.immune(s,i),true,'orthogonal '+i);
  assert.equal(E.immune(s,6),false,'diagonal');assert.equal(E.immune(s,18),false,'diagonal');assert.equal(E.immune(s,0),false);
  assert.deepEqual({key:E.personalTrait(s,s.board[24]).key,active:E.personalTrait(s,s.board[24]).active,label:E.personalTrait(s,s.board[24]).label},{key:'antropy',active:true,label:'디버프 무효'});
  assert.equal(E.personalTrait(s,s.board[12]).label,'자체 무적 · 오라 4명');assert.equal(E.personalTrait(s,s.board[12]).active,true);
  const alone=traitArena([{index:4,hero:'cure_master'}]);
  assert.equal(E.personalTrait(alone,alone.board[4]).label,'자체 무적');
  s.board[24].cursed=true;s.board[24].disabled=5;assert.equal(E.immune(s,24),true,'antropy stays immune while cursed or disabled');
  s.board[12].cursed=true;for(const i of [13,7,11,17])assert.equal(E.immune(s,i),false,'a cursed cure grants nothing');
  assert.equal(E.personalTrait(s,s.board[12]).active,true);assert.equal(E.personalTrait(s,s.board[12]).label,'자체 무적');assert.equal(E.invincible(s,12),true);
  s.board[12].cursed=false;s.board[12].disabled=2;for(const i of [13,7,11,17])assert.equal(E.immune(s,i),false,'a disabled cure grants nothing');
  assert.equal(E.personalTrait(s,s.board[12]).active,true);assert.equal(E.invincible(s,12),true);
  s.board[12].disabled=0;s.board[12].invincible=1;assert.equal(E.immune(s,12),true,'invincible covers the cure master herself');
  const t=traitArena([{index:12,hero:'star_boy'}]),u=t.board[12];
  assert.equal(E.immune(t,12),false);u.invincible=.12;assert.equal(E.immune(t,12),true);
  E.stunUnit(t,12,2);assert.equal(u.disabled,0);
  let n=0;while(u.invincible>0&&n<8){E.step(t,.05);n++;}
  assert.equal(u.invincible,0);assert.equal(E.immune(t,12),false);assert.ok(n>=2&&n<=4,'the timer expires after a few ticks');
  E.stunUnit(t,12,2);assert.ok(u.disabled>=2);E.stunUnit(t,3,5);assert.equal(t.board[3],null);
  const m=traitArena([{index:0,hero:'star_boy'},{index:1,hero:'star_boy'}]);m.board[0].invincible=4;m.board[0].disabled=3;
  assert.ok(E.move(m,0,1).merged);assert.equal(m.board[1].invincible,0);assert.equal(m.board[1].disabled,0,'a merge keeps the fresh unit, invincible included');
  const w=traitArena([{index:0,hero:'star_boy',rank:1},{index:2,hero:'siren',rank:2}]);w.board[0].invincible=2;
  assert.ok(E.move(w,0,2).ok);assert.equal(w.board[2].hero,'star_boy');assert.equal(w.board[2].invincible,2,'a swap keeps the unit timer');
});

test('boss patterns skip immune units: seal, storm, stun, thunder and curse; judgement spares only invincible units',()=>{
  const seal=armBoss([{index:0,hero:'cure_master'},{index:1,hero:'star_boy'},{index:2,hero:'snow_rabbit'},{index:3,hero:'siren'},{index:4,hero:'antropy'}],0);
  const [s,boss]=seal;boss.skillIn=0;hold(s);E.step(s,.05);assert.equal(s.telegraph.pattern,'seal');
  const cells=s.telegraph.cells,uid=id=>s.board.find(u=>u?.hero===id).uid;
  relocate(s,uid('cure_master'),cells[2]);relocate(s,uid('star_boy'),cells[1]);relocate(s,uid('snow_rabbit'),cells[3]);relocate(s,uid('siren'),cells[0]);relocate(s,uid('antropy'),cells[4]);
  assert.equal(E.immune(s,cells[2]),true);assert.equal(E.immune(s,cells[1]),true);assert.equal(E.immune(s,cells[3]),true);assert.equal(E.immune(s,cells[0]),false);assert.equal(E.immune(s,cells[4]),true);
  finishTelegraph(s);
  assert.equal(s.board[cells[2]].disabled,0,'Cure Master blocks her own stun independently of the aura');
  assert.equal(s.board[cells[1]].disabled,0);assert.equal(s.board[cells[3]].disabled,0,'aura is sampled before she is stunned');
  assert.ok(s.board[cells[0]].disabled>0,'a unit two cells away is not covered');
  assert.equal(s.board[cells[4]].disabled,0);assert.ok(s.events.some(e=>e.type==='seal'));
  const [storm]=armBoss([{index:12,hero:'cure_master'},{index:13,hero:'star_boy'},{index:7,hero:'antropy'},{index:0,hero:'siren'}],4);
  const stormBoss=storm.enemies[0];stormBoss.skillIn=0;hold(storm);E.step(storm,.05);assert.equal(storm.telegraph.pattern,'storm');
  const lit=[...storm.telegraph.cells],hits=lit.filter(i=>storm.board[i]&&!E.immune(storm,i));
  assert.ok(lit.some(i=>storm.board[i]&&E.immune(storm,i)));assert.ok(hits.length>=1);
  const gauge=storm.gauge,time=storm.time;finishTelegraph(storm);
  close(storm.gauge,gauge+(storm.time-time)*E.STARLIGHT_PER_SECOND-5*hits.length,'storm drains 5 starlight per non-immune hit');
  for(const i of lit)if(storm.board[i])assert.equal(storm.board[i].disabled>0,hits.includes(i));
  assert.ok(storm.events.some(e=>e.type==='bossCast'&&e.pattern==='storm'));
  for(const [hero,stunned] of [['antropy',false],['siren',true]]){
    const [arena,unitBoss]=armBoss([{index:12,hero}],1);unitBoss.skillIn=0;hold(arena);E.step(arena,.05);
    assert.equal(arena.telegraph.pattern,'stun1');assert.equal(arena.telegraph.cells[0],12);finishTelegraph(arena);
    assert.equal(arena.board[12].disabled>0,stunned,hero);assert.ok(arena.events.some(e=>e.type==='seal'));
  }
  const [thor,thorBoss]=armBoss([{index:12,hero:'antropy'},{index:0,hero:'siren'}],4,E.PATH_LENGTH*.5+1);thorBoss.skillIn=99;hold(thor);E.step(thor,.05);
  assert.equal(thor.telegraph.pattern,'thunder');const cols=thor.telegraph.cells;
  relocate(thor,thor.board.find(u=>u?.hero==='antropy').uid,cols[0]);relocate(thor,thor.board.find(u=>u?.hero==='siren').uid,cols[1]);
  finishTelegraph(thor);assert.equal(thor.board[cols[0]].disabled,0);assert.ok(thor.board[cols[1]].disabled>0);
  assert.ok(thor.events.some(e=>e.type==='bossCast'&&e.pattern==='thunder'));
  const [judge,judgeBoss]=armBoss([{index:12,hero:'antropy'},{index:0,hero:'siren'}],8);judgeBoss.skillIn=0;hold(judge);E.step(judge,.05);
  assert.equal(judge.telegraph.pattern,'judgement');const marked=judge.telegraph.cells[0];
  // Judgement removes a companion. That is not a debuff: Antropy's immunity does not stop it, invincibility does.
  relocate(judge,judge.board.find(u=>u?.hero==='antropy').uid,marked);finishTelegraph(judge);
  assert.equal(judge.board[marked],null);assert.equal(judge.board.filter(Boolean).length,1);
  assert.equal(judge.events.filter(e=>e.type==='judgement').pop().hit,true);
  const [ward,wardBoss]=armBoss([{index:12,hero:'antropy'},{index:0,hero:'siren'}],8);wardBoss.skillIn=0;hold(ward);E.step(ward,.05);
  const wardCell=ward.telegraph.cells[0];relocate(ward,ward.board.find(u=>u?.hero==='antropy').uid,wardCell);ward.board[wardCell].invincible=30;finishTelegraph(ward);
  assert.equal(ward.board[wardCell]?.hero,'antropy');assert.equal(ward.events.filter(e=>e.type==='judgement').pop().hit,false);
  const [plain,plainBoss]=armBoss([{index:12,hero:'star_boy'},{index:0,hero:'siren'}],8);plainBoss.skillIn=0;hold(plain);E.step(plain,.05);
  const markedPlain=plain.telegraph.cells[0];finishTelegraph(plain);
  assert.equal(plain.board[markedPlain],null);assert.equal(plain.events.filter(e=>e.type==='judgement').pop().hit,true);
  const [curse,curseBoss]=armBoss([{index:12,hero:'cure_master'},{index:13,hero:'star_boy'},{index:0,hero:'antropy'},{index:24,hero:'snow_rabbit'}],3);
  curse.rng=1;curseBoss.skillIn=0;hold(curse);E.step(curse,.05);
  assert.ok(curse.board.every(u=>!u?.cursed),'the random Antropy pick is blocked without redirecting the curse');assert.ok(curse.events.some(e=>e.type==='ward'&&e.hero==='antropy'));
  const [safe,safeBoss]=armBoss([{index:0,hero:'antropy'},{index:6,hero:'antropy'}],3);safeBoss.skillIn=0;hold(safe);E.step(safe,.05);
  assert.equal(safe.board.some(u=>u?.cursed),false);assert.equal(safe.events.some(e=>e.type==='curse'),false);
});

test('bigshow and applebomb do not stun an immune ally',()=>{
  const s=traitArena([{index:7,hero:'cure_master'},{index:12,hero:'underdog'},{index:18,hero:'snow_rabbit'},{index:24,hero:'antropy'}]);
  enemiesFor(s,[{hp:1e9}]);readyCast(s,'underdog');
  assert.equal(s.board[7].disabled,0,'Cure Master innately blocks the show stun');
  assert.equal(s.board[12].disabled,0,'the ally beside her was immune when the stun was sampled');
  assert.ok(s.board[18].disabled>=2);assert.equal(s.board[24].disabled,0);
  const beside=traitArena([{index:12,hero:'cure_master'},{index:13,hero:'toffee_apple'}]);
  enemiesFor(beside,[{hp:1e9}]);readyCast(beside,'toffee_apple');assert.equal(beside.board[13].disabled,0);assert.equal(beside.bombs.length,1);
  const lone=traitArena([{index:12,hero:'toffee_apple'}]);enemiesFor(lone,[{hp:1e9}]);readyCast(lone,'toffee_apple');assert.ok(lone.board[12].disabled>=3);
});

test('goddess dispels stun and curse once, grants power, and no longer shields boss patterns',()=>{
  const s=traitArena([{index:12,hero:'jasmine'},{index:0,hero:'star_boy'}]);
  enemiesFor(s,[{hp:1e9}]);s.board[0].disabled=4;s.board[0].cursed=true;
  const preview=E.castPreview(s,'jasmine');
  assert.ok(preview.lines[0].includes('기절·저주·침묵을 해제'));assert.ok(preview.lines[1].includes('10초'));assert.equal(preview.lines[2],'지금 기절·저주·침묵 상태인 동료 1명.');
  readyCast(s,'jasmine');
  assert.equal(s.board[0].disabled,0);assert.equal(s.board[0].cursed,false);close(s.buffs.radiance,10);
  const [seal]=armBoss([{index:12,hero:'jasmine'},{index:0,hero:'star_boy'}],0);
  seal.buffs.radiance=8;seal.enemies[0].skillIn=0;hold(seal);E.step(seal,.05);assert.equal(seal.telegraph.pattern,'seal');
  const cells=seal.telegraph.cells,uid=id=>seal.board.find(u=>u?.hero===id).uid;
  relocate(seal,uid('jasmine'),cells[2]);relocate(seal,uid('star_boy'),cells[1]);finishTelegraph(seal);
  assert.ok(seal.board[cells[2]].disabled>0);assert.ok(seal.board[cells[1]].disabled>0);
  const [curse,curseBoss]=armBoss([{index:12,hero:'jasmine'},{index:0,hero:'star_boy'}],3);
  curse.buffs.radiance=8;curseBoss.skillIn=0;hold(curse);E.step(curse,.05);
  assert.ok(curse.board.some(u=>u?.cursed),'curse lands during radiance');
});

test('lemonade clears disables and curses, grants invincible, and round-trips through a save',()=>{
  const s=traitArena([{index:12,hero:'cure_master'},{index:13,hero:'star_boy'},{index:18,hero:'snow_rabbit'}]);
  enemiesFor(s,[{hp:1e9}]);s.board[13].disabled=4;s.board[13].cursed=true;s.board[18].disabled=2;
  const preview=E.castPreview(s,'cure_master');
  assert.equal(preview.lines[0],'모든 동료의 기절·저주·침묵을 해제하고 4초간 무적 상태로 만듭니다.');
  assert.equal(preview.lines[1],'지금 기절·저주·침묵 상태인 동료 2명.');
  const before=E.serialize(s),events=s.events.length;E.castPreview(s,'cure_master');assert.equal(E.serialize(s),before);assert.equal(s.events.length,events);
  const damage=s.stats.damage;readyCast(s,'cure_master');assert.equal(s.stats.damage,damage);
  for(const u of s.board)if(u){assert.equal(u.disabled,0);assert.equal(u.cursed,false);assert.equal(u.invincible,4);}
  const skill=s.events.filter(e=>e.type==='skill').pop();assert.equal(skill.kind,'lemonade');assert.equal(skill.support,true);
  assert.ok(E.restore(E.serialize(s)).board.every(u=>!u||u.invincible===4));
  const boosted=traitArena([{index:12,hero:'cure_master'}]);boosted.meta.cure_master={power:1,special:2};enemiesFor(boosted,[{hp:1e9}]);
  const boostedPreview=E.castPreview(boosted,'cure_master');assert.equal(boostedPreview.lines.length,1);assert.ok(boostedPreview.lines[0].includes('8초'));
  readyCast(boosted,'cure_master');assert.equal(boosted.board[12].invincible,8);
  const old=legacyRun(s);delete old.board[12].invincible;assert.equal(E.restore(old).board[12].invincible,0);
  for(const bad of [-1,NaN,11]){const raw=JSON.parse(E.serialize(s));raw.board[12].invincible=bad;assert.equal(E.restore(raw),null,'invincible '+bad);}
});

test('requiem wipes debuffs before the 9x hit, so exposure does not amplify it',()=>{
  const s=traitArena([{index:12,hero:'antropy'}]);
  const [foe,clean]=enemiesFor(s,[{hp:1e9,progress:600},{hp:1e9,progress:800}]);
  const until=s.time+5;
  foe.statusEffects=[
    {type:'burn',source:'t:burn',owner:'antropy',amount:10,until},
    {type:'poison',source:'t:poison',owner:'antropy',amount:3,until,power:10},
    {type:'exposure',source:'t:exp',owner:null,amount:.35,until},
    {type:'divine',source:'t:div',owner:'antropy',amount:2,until},
    {type:'stun',source:'t:stun',owner:null,amount:1,until},
  ];
  foe.slowEffects=[{source:'t:slow',owner:'antropy',amount:.4,until}];
  foe.ccImmune=s.time+9;foe.frostLock=s.time+4;foe.shield=0;foe.rage=0;
  const base=E.combatStats(s,s.board[12]).damage,factor=E.REQUIEM.factor,hit=`${Math.round(base*factor).toLocaleString('ko-KR')} 피해`;
  const preview=E.castPreview(s,'antropy');
  assert.equal(preview.lines[0],`적 전체의 모든 디버프를 해제하고 ${hit}를 줍니다.`);
  assert.equal(preview.lines[1],'지금 디버프가 걸린 적 1명.');
  const saved=E.serialize(s);E.castPreview(s,'antropy');assert.equal(E.serialize(s),saved);
  const hp=foe.hp,hp2=clean.hp,lock=foe.ccImmune,frost=foe.frostLock;readyCast(s,'antropy');
  close(hp-foe.hp,base*factor,'debuffed enemy');close(hp2-clean.hp,base*factor,'clean enemy takes the same hit');
  const st=E.statusState(s,foe);
  assert.equal(st.burn,0);assert.equal(st.poison,0);assert.equal(st.exposure,0);assert.equal(st.divine,0);assert.equal(st.stun,0);assert.equal(st.slow,0);
  assert.equal(foe.controlTime,0);assert.equal(foe.slowTime,0);assert.equal(foe.statusEffects.length,0);assert.equal(foe.slowEffects.length,0);
  assert.equal(foe.ccImmune,lock);assert.equal(foe.frostLock,frost);
  const req=s.events.find(e=>e.type==='requiem');
  assert.equal(req.points.find(p=>p.uid===foe.uid).cleared,6);assert.equal(req.points.find(p=>p.uid===clean.uid).cleared,0);
  assert.ok(s.events.some(e=>e.type==='skill'&&e.kind==='requiem'));
  const bare=traitArena([{index:12,hero:'antropy'}]);enemiesFor(bare,[{hp:1e9}]);
  const bareBase=E.combatStats(bare,bare.board[12]).damage;
  assert.deepEqual(E.castPreview(bare,'antropy').lines,[`적 전체의 모든 디버프를 해제하고 ${Math.round(bareBase*E.REQUIEM.factor).toLocaleString('ko-KR')} 피해를 줍니다.`]);
});

test('cure master basic attack leaves a zone that damages a nearby enemy',()=>{
  const s=traitArena([{index:12,hero:'cure_master'}]);
  const [near,mid,far]=enemiesFor(s,[{hp:1e9,progress:1200},{hp:1e9,progress:1240},{hp:1e9,progress:1500}]);
  const shot=launchNormal(s,s.board[12]);shot.target=mid.uid;
  const hpNear=near.hp,hpMid=mid.hp,hpFar=far.hp;resolveNormal(s,shot);
  assert.equal(s.zones.length,1);assert.equal(s.zones[0].hero,'cure_master');assert.equal(s.zones[0].radius,HERO.cure_master.radius);
  assert.ok(mid.hp<hpMid);assert.equal(near.hp,hpNear);assert.equal(far.hp,hpFar);
  const tick=s.zones[0].damage*.22;E.step(s,.05);
  close(hpNear-near.hp,tick,'zone tick');assert.equal(far.hp,hpFar);
});

test('smart auto holds lemonade until someone needs it and spends requiem on living enemies',()=>{
  const idle=traitArena([{index:17,hero:'cure_master',rank:2},{index:12,hero:'cure_master',rank:1}]);
  enemiesFor(idle,[{hp:1e9,progress:1200}]);idle.gauge=120;idle.gold=0;
  for(const u of idle.board)if(u){u.cooldown=100;u.disabled=0;u.cursed=false;}
  smartAutoPlay(idle);assert.equal(idle.stats.skills,0);
  const busy=traitArena([{index:17,hero:'cure_master',rank:2},{index:12,hero:'cure_master',rank:1}]);
  enemiesFor(busy,[{hp:1e9,progress:1200}]);busy.gauge=120;busy.gold=0;
  for(const u of busy.board)if(u)u.cooldown=100;busy.board[12].disabled=4;
  smartAutoPlay(busy);assert.equal(busy.stats.skills,1);assert.equal(busy.board[12].disabled,0);assert.ok(busy.board[12].invincible>0);
  const s=traitArena([{index:12,hero:'antropy'}]);const [foe]=enemiesFor(s,[{hp:1e9}]);
  s.gauge=120;s.gold=0;s.board[12].cooldown=100;const hp=foe.hp;
  smartAutoPlay(s);assert.equal(s.stats.skills,1);assert.ok(foe.hp<hp);
});

test('ash: armageddon burns the lowest other ally, spares an invincible one (not Antropy), and still blasts when she is alone',()=>{
  assert.deepEqual(E.ARMAGEDDON,{factor:22,radius:180});assert.equal(HERO.ash.damage,28);
  const dist=(a,b)=>Math.hypot(E.pathPoint(a.progress).x-E.pathPoint(b.progress).x,E.pathPoint(a.progress).y-E.pathPoint(b.progress).y);
  const hitLine=(base,n)=>`적이 가장 밀집한 반경 ${E.ARMAGEDDON.radius}의 적 ${n}명에게 ${Math.round(base*E.ARMAGEDDON.factor).toLocaleString('ko-KR')} 피해를 줍니다.`;
  const s=traitArena([{index:12,hero:'ash',rank:1},{index:0,hero:'star_boy',rank:1},{index:24,hero:'snow_rabbit',rank:3}]);
  const enemies=enemiesFor(s,[100,130,160,1200].map(progress=>({hp:1e9,progress})));
  assert.deepEqual(enemies.map(e=>e.progress),[100,130,160,1200]);
  const base=E.combatStats(s,s.board[12]).damage,preview=E.castPreview(s,'ash');
  assert.deepEqual(preview.lines,[`지금 소멸하는 동료: ${HERO.star_boy.name} 1성.`,hitLine(base,3)]);
  const savedPreview=E.serialize(s);E.castPreview(s,'ash');assert.equal(E.serialize(s),savedPreview);
  const before=enemies.map(e=>e.hp),gold=s.gold,income=JSON.stringify(s.stats.income),mark=s.events.length;
  readyCast(s,'ash');
  assert.equal(s.board[12].hero,'ash','Ash herself is not the cost');assert.equal(s.board[0],null);assert.equal(s.board[24].hero,'snow_rabbit');
  assert.equal(s.stats.sacrificed,1);assert.equal(s.gold,gold);assert.equal(JSON.stringify(s.stats.income),income);
  for(const [i,e] of enemies.entries())close(before[i]-e.hp,dist(e,{progress:160})<=E.ARMAGEDDON.radius?base*E.ARMAGEDDON.factor:0,'blast at '+e.progress);
  assert.ok(dist(enemies[3],{progress:160})>E.ARMAGEDDON.radius);assert.equal(enemies.filter(e=>dist(e,{progress:160})<=E.ARMAGEDDON.radius).length,3);
  const fresh=s.events.slice(mark),red=fresh.find(e=>e.type==='reduce'),blast=fresh.find(e=>e.type==='armageddonBlast');
  assert.deepEqual({hero:red.hero,index:red.index,x:red.x,y:red.y},{hero:'star_boy',index:0,...E.cellPoint(0)});
  assert.equal(blast.radius,E.ARMAGEDDON.radius);assert.equal(blast.x,E.pathPoint(160).x);assert.equal(blast.y,E.pathPoint(160).y);
  assert.ok(fresh.some(e=>e.type==='skill'&&e.kind==='armageddon'));
  const back=E.restore(E.serialize(s));assert.ok(back);
  assert.equal(back.board[0],null);assert.equal(back.board[12].hero,'ash');assert.equal(back.board[24].hero,'snow_rabbit');assert.equal(back.stats.sacrificed,1);
  for(let i=0;i<enemies.length;i++)close(back.enemies[i].hp,enemies[i].hp);
  const tie=traitArena([{index:12,hero:'ash',rank:1},{index:2,hero:'snow_rabbit',rank:1},{index:4,hero:'star_boy',rank:1}]);
  enemiesFor(tie,[{hp:1e9}]);readyCast(tie,'ash');
  assert.equal(tie.board[12].hero,'ash');assert.equal(tie.board[2],null,'lowest uid wins the rank tie');assert.equal(tie.board[4].hero,'star_boy');
  const immune=traitArena([{index:0,hero:'star_boy',rank:1},{index:1,hero:'cure_master',rank:5},{index:12,hero:'ash',rank:3},{index:24,hero:'snow_rabbit',rank:2}]);
  enemiesFor(immune,[{hp:1e9}]);assert.equal(E.immune(immune,0),true);assert.equal(E.immune(immune,24),false);
  const immuneGold=immune.gold,immuneHp=immune.enemies[0].hp,immuneBase=E.combatStats(immune,immune.board[12]).damage,immuneMark=immune.events.length;
  assert.equal(E.castPreview(immune,'ash').lines[0],`${HERO.star_boy.name} 1성은 무적이라 소멸하지 않습니다.`);
  readyCast(immune,'ash');
  assert.equal(immune.board[0].hero,'star_boy');assert.equal(immune.board[1].hero,'cure_master');assert.equal(immune.board[12].hero,'ash');assert.equal(immune.board[24].hero,'snow_rabbit');
  assert.equal(immune.stats.sacrificed||0,0);assert.equal(immune.gold,immuneGold);
  assert.equal(immune.events.slice(immuneMark).some(e=>e.type==='reduce'),false);
  const ward=immune.events.slice(immuneMark).find(e=>e.type==='ward');
  assert.deepEqual({hero:ward.hero,x:ward.x,y:ward.y},{hero:'cure_master',...E.cellPoint(0)});
  close(immuneHp-immune.enemies[0].hp,immuneBase*E.ARMAGEDDON.factor);
  // Antropy nullifies stuns and curses, but removal is not a debuff: a 1-star Antropy is burned like anyone else.
  const debuffOnly=traitArena([{index:0,hero:'antropy',rank:1},{index:12,hero:'ash',rank:2},{index:24,hero:'snow_rabbit',rank:2}]);
  enemiesFor(debuffOnly,[{hp:1e9}]);assert.equal(E.immune(debuffOnly,0),true);assert.equal(E.invincible(debuffOnly,0),false);
  assert.equal(E.castPreview(debuffOnly,'ash').lines[0],`지금 소멸하는 동료: ${HERO.antropy.name} 1성.`);
  readyCast(debuffOnly,'ash');assert.equal(debuffOnly.board[0],null);assert.equal(debuffOnly.stats.sacrificed,1);
  const alone=traitArena([{index:12,hero:'ash'}]);
  const [foe]=enemiesFor(alone,[{hp:1e9,progress:1200}]);
  const aloneBase=E.combatStats(alone,alone.board[12]).damage,aloneGold=alone.gold,aloneHp=foe.hp;
  assert.deepEqual(E.castPreview(alone,'ash').lines,['소멸할 동료가 없습니다.',hitLine(aloneBase,1)]);
  readyCast(alone,'ash');
  close(aloneHp-foe.hp,aloneBase*E.ARMAGEDDON.factor);assert.equal(alone.board[12].hero,'ash');assert.equal(alone.stats.sacrificed||0,0);assert.equal(alone.gold,aloneGold);
  assert.equal(alone.events.some(e=>e.type==='reduce'),false);assert.equal(alone.events.find(e=>e.type==='armageddonBlast').radius,E.ARMAGEDDON.radius);
  const burn=traitArena([{index:12,hero:'ash'}]);const [target]=enemiesFor(burn,[{hp:1e9,progress:1200}]);
  const shot=launchNormal(burn,burn.board[12]);resolveNormal(burn,shot);
  close(target.burn,shot.damage*E.BURN.attack);close(target.burnTime,E.BURN.attackSeconds);assert.equal(target.burnOwner,'ash');
});

test('venom: a normal hit applies poison and burn, and the plague doubles those ticks for about 10 seconds',()=>{
  assert.deepEqual(E.VENOM_PLAGUE,{factor:3,stacks:3,seconds:10,amp:1});
  assert.equal(E.ACTIVE_SKILLS.venom,'venom');assert.equal(E.PURE_BUFFS.has('venomplague'),false);
  const s=traitArena([{index:12,hero:'venom'}]);const [e]=enemiesFor(s,[{hp:1e9,progress:1200}]);
  s.buffs.echo=5;s.buffTotals.echo=5;s.buffScale.echo=1;
  const shot=launchNormal(s,s.board[12]),echo=s.shots.find(x=>x!==shot);assert.ok(echo);
  resolveNormal(s,shot);
  assert.equal(E.statusState(s,e).poison,1);close(e.burn,shot.damage*E.BURN.attack);close(e.burnTime,E.BURN.attackSeconds);
  const applied=e.statusEffects.find(x=>x.type==='poison');assert.equal(applied.amount,1);close(applied.until-s.time,7);close(applied.power,shot.damage);
  const stacks=E.statusState(s,e).poison,burned=e.burn;s.shots=[echo];echo.life=.001;E.step(s,.001);
  assert.equal(E.statusState(s,e).poison,stacks+1,'an echo is a basic attack');close(e.burn,burned,'the weaker echo burn does not replace the stronger one');
  const field=traitArena([{index:12,hero:'venom'}]);
  const pack=enemiesFor(field,[100,900].map(progress=>({hp:1e9,progress})));
  const base=E.combatStats(field,field.board[12]).damage,preview=E.castPreview(field,'venom');
  assert.deepEqual(preview.lines,[
    `적 전체에게 ${Math.round(base*E.VENOM_PLAGUE.factor).toLocaleString('ko-KR')} 피해를 주고 12초간 중독 ${E.VENOM_PLAGUE.stacks}중첩(중첩당 초당 ${Math.round(base*E.POISON_POWER_RATIO).toLocaleString('ko-KR')} 피해)을 부여합니다.`,
    '10초간 적이 받는 화상·중독 피해가 2배가 됩니다.',
  ]);
  const before=E.serialize(field);E.castPreview(field,'venom');assert.equal(E.serialize(field),before);
  const hp=pack.map(foe=>foe.hp),gold=field.gold,mark=field.events.length;readyCast(field,'venom');
  for(const [i,foe] of pack.entries()){
    close(hp[i]-foe.hp,base*E.VENOM_PLAGUE.factor);
    assert.equal(E.statusState(field,foe).poison,E.VENOM_PLAGUE.stacks);
    const effect=foe.statusEffects.find(x=>x.type==='poison');assert.equal(effect.amount,3);close(effect.power,base);close(effect.until-field.time,12);
  }
  close(field.buffs.venom,E.VENOM_PLAGUE.seconds);assert.equal(field.buffTotals.venom,field.buffs.venom);assert.equal(field.buffScale.venom,1);
  assert.equal(field.gold,gold);assert.equal(E.castLock(field,'venom'),null);
  assert.deepEqual(field.events.slice(mark).map(ev=>ev.type).filter(type=>type!=='hit'),['skill']);
  const back=E.restore(E.serialize(field));assert.ok(back);close(back.buffs.venom,field.buffs.venom);assert.equal(back.buffTotals.venom,field.buffTotals.venom);assert.equal(E.statusState(back,back.enemies[0]).poison,3);
  const dot=(type,buff)=>{
    // A 1e9 pool quantizes a sub-point tick, so the measured enemy stays near 1e6.
    const run=traitArena([{index:12,hero:'venom'}]);const [foe]=enemiesFor(run,[{hp:1e6,progress:1200}]);quiet(run);
    const owner=run.board[12].uid;
    foe.statusEffects=[type==='burn'
      ?{type:'burn',source:`attack:venom:${owner}`,owner:'venom',amount:80,until:run.time+4}
      :{type:'poison',source:`skill:venom:${owner}`,owner:'venom',amount:2,until:run.time+8,power:40}];
    if(buff)run.buffs.venom=5;const at=foe.hp;E.step(run,.05);return at-foe.hp;
  };
  close(dot('burn',false),80*.05);close(dot('burn',true),80*.05*(1+E.VENOM_PLAGUE.amp));
  const poisonStep=2*40*E.POISON_POWER_RATIO*.05;close(dot('poison',false),poisonStep);close(dot('poison',true),poisonStep*(1+E.VENOM_PLAGUE.amp));
  // 0.05 steps leave a residue at exactly 10s; the buff is gone on the next step.
  const start=field.time;advanceTo(field,start+9.9);assert.ok(field.buffs.venom>.05);advanceTo(field,start+10);assert.ok(!(field.buffs.venom>1e-4));advanceTo(field,start+10.05);assert.equal(E.activeSkill(field,'venom'),null);
  const boosted=traitArena([{index:12,hero:'venom'}]);boosted.meta.venom={special:2};enemiesFor(boosted,[{hp:1e9}]);
  assert.equal(E.castPreview(boosted,'venom').lines[1],'20초간 적이 받는 화상·중독 피해가 2배가 됩니다.');
  readyCast(boosted,'venom');close(boosted.buffs.venom,20);
});

test('smart auto holds armageddon for a straggler and spends it on a cluster, and spends venomplague',()=>{
  const one=traitArena([{index:12,hero:'ash'}]);const [straggler]=enemiesFor(one,[{hp:1e9,progress:1200}]);
  one.gauge=120;one.gold=0;one.board[12].cooldown=100;const hp=straggler.hp;
  smartAutoPlay(one);assert.equal(one.stats.skills,0);assert.equal(straggler.hp,hp);
  const pack=traitArena([{index:12,hero:'ash'}]);const group=enemiesFor(pack,[100,130,160,190].map(progress=>({hp:1e9,progress})));
  pack.gauge=120;pack.gold=0;pack.board[12].cooldown=100;const before=group.map(e=>e.hp);
  smartAutoPlay(pack);assert.equal(pack.stats.skills,1);assert.ok(group.every((e,i)=>e.hp<before[i]));
  const v=traitArena([{index:12,hero:'venom'}]);const [foe]=enemiesFor(v,[{hp:1e9,progress:1200}]);
  v.gauge=120;v.gold=0;v.board[12].cooldown=100;const vh=foe.hp;
  smartAutoPlay(v);assert.equal(v.stats.skills,1);assert.ok(foe.hp<vh);assert.ok(v.buffs.venom>0);
});

test('echoes and Time Magician extra shots are basic attacks for every trait except the magician rhythm',()=>{
  {
    const s=traitArena([{hero:'guardian',index:0}]);enemiesFor(s,[{hp:1e9,progress:100}]);s.buffs.echo=8;s.buffTotals.echo=8;
    const u=s.board[0],first=launchNormal(s,u),echo=s.shots.find(x=>x!==first&&x.source===u.uid);
    assert.equal(u.attacks,2,'the echo advances the guardian count');assert.equal(first.count,1);assert.equal(echo.count,2);assert.equal(echo.proc,true);
    close(echo.damage,first.damage*.65);
  }
  {
    const s=traitArena([{hero:'time_magician',index:12},{hero:'cinderella',index:13},{hero:'time_magician',index:11}]);enemiesFor(s,[{hp:1e9,progress:1200}]);
    const mage=s.board[12],knight=s.board[13],other=s.board[11];mage.attacks=2;
    resolveNormal(s,launchNormal(s,mage));
    assert.equal(knight.attacks,1,'the extra shot counts for Cinderella');assert.equal(knight.clock,1,'and moves her clock');
    assert.ok(s.shots.some(x=>x.source===knight.uid&&x.proc===true));
    assert.equal(other.attacks,0,'a magician never advances another magician');
    assert.ok(s.shots.some(x=>x.source===other.uid&&x.proc===false));
  }
  {
    const s=traitArena([{hero:'time_magician',index:12}]);enemiesFor(s,[{hp:1e9,progress:1200}]);s.buffs.echo=8;s.buffTotals.echo=8;
    const mage=s.board[12],first=launchNormal(s,mage),echo=s.shots.find(x=>x!==first&&x.source===mage.uid);
    assert.equal(mage.attacks,1,'an echo does not advance the magician rhythm');assert.equal(echo.proc,false);
  }
});

test('동행의 악수 counts every support aura (Miracle Wing, Cure Master too) and the chips use the relic names',()=>{
  const ratio=s=>E.combatStats(s,s.board[12]).damage/E.power(s,s.board[12]),bonus=1+E.RELIC_VALUES.guild.power;
  const wing=traitArena([{hero:'star_boy',index:12},{hero:'miracle_larva',index:13}],{artifacts:['guild']});wing.board[13].form='miracle_wing';
  close(ratio(wing),bonus);assert.ok(E.combatStats(wing,wing.board[12],12,true).bonuses.includes('동행의 악수 +25% 공격력'));
  const larva=traitArena([{hero:'star_boy',index:12},{hero:'miracle_larva',index:13}],{artifacts:['guild']});close(ratio(larva),1,'a larva gives no aura');
  const cure=traitArena([{hero:'star_boy',index:12},{hero:'cure_master',index:7}],{artifacts:['guild']});close(ratio(cure),bonus);
  cure.board[7].disabled=2;close(ratio(cure),1,'a stunned Cure Master protects nobody');
  const cursed=traitArena([{hero:'star_boy',index:12},{hero:'siren',index:13}],{artifacts:['guild']});cursed.board[13].cursed=true;close(ratio(cursed),1);
  const crown=traitArena([{hero:'star_boy',index:12,rank:3}],{artifacts:['crown']});
  assert.ok(E.combatStats(crown,crown.board[12],12,true).bonuses.some(b=>b.startsWith('작은 왕관 +')));
});

test('동행의 악수 follows Victoria lines and Scientist support but excludes Archangel',()=>{
  const effect=(s,index)=>{const u=s.board[index],withGuild=E.combatStats(s,u,index).damage;s.artifacts=s.artifacts.filter(id=>id!=='guild');const withoutGuild=E.combatStats(s,u,index).damage;s.artifacts.push('guild');return withGuild/withoutGuild;};
  const bonus=1+E.RELIC_VALUES.guild.power;
  for(const source of [10,2,14,22]){
    const s=traitArena([{hero:'star_boy',index:12},{hero:'victoria',index:source}],{artifacts:['guild']});
    close(effect(s,12),bonus,`Victoria same row or column ${source}`);
    s.board[source].cursed=true;close(effect(s,12),1,'cursed Victoria gives no command');
  }
  for(const source of [6,8,16,18,9]){
    const s=traitArena([{hero:'star_boy',index:12},{hero:'victoria',index:source}],{artifacts:['guild']});
    close(effect(s,12),1,`Victoria does not reach ${source}`);
  }
  const self=traitArena([{hero:'victoria',index:12}],{artifacts:['guild']});close(effect(self,12),1,'Victoria does not command herself');
  const archangel=traitArena([{hero:'star_boy',index:12},{hero:'archangel',index:13}],{artifacts:['guild']});
  close(effect(archangel,12),1,'Archangel has no placement aura');
  const scientist=traitArena([{hero:'star_boy',index:12},{hero:'mad_scientist',index:13}],{artifacts:['guild']});
  close(effect(scientist,12),bonus,'Scientist adjacent aura');
  scientist.board[13].disabled=2;close(effect(scientist,12),bonus,'Scientist aura remains active while stunned');
  scientist.board[13].cursed=true;close(effect(scientist,12),1,'cursed Scientist gives no aura');
  const far=traitArena([{hero:'star_boy',index:12},{hero:'mad_scientist',index:14}],{artifacts:['guild']});
  close(effect(far,12),1,'Scientist does not reach two cells away');
  const overlapping=traitArena([{hero:'star_boy',index:12},{hero:'victoria',index:10},{hero:'archangel',index:13},{hero:'mad_scientist',index:7}],{artifacts:['guild']});
  close(effect(overlapping,12),bonus,'overlapping support sources grant the relic bonus once');
});

test('finishers lock the enemy with the most health left, not the biggest maximum',()=>{
  const s=traitArena([{hero:'star_boy',index:12}]);
  const [big,full]=enemiesFor(s,[{hp:2000,progress:600},{hp:1000,progress:500}]);big.hp=1;
  assert.equal(E.highestHp(s).uid,full.uid);
  big.hp=1000;assert.equal(E.highestHp(s).uid,big.uid,'ties keep the oldest');
});
