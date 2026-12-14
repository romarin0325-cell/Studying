import test from 'node:test';
import assert from 'node:assert/strict';

const {createProfile,command,validateProfile,parseProfile,ProfileStore,SAVE_KEY}=await import('../src/profile.js');
const E=await import('../src/combat/engine.js');
const {createBattle,resumeBattle}=await import('../src/battle.js');
const {HERO,HEROES,CHAPTERS,TIERS,TIER_IDS,BOSS_ORDER,CHALLENGE_WAVES,ARTIFACTS,DEFAULT_DECK,MAIN_STAGES,PART_STAGES,ROUTE_END,routeHp}=await import('../src/content.js');
const {HOUR,stageDust}=await import('../src/economy.js');
const {weeklyReward,monthlyReward}=await import('../src/monthly.js');
const {season,eventWindow}=await import('../src/preview/season.js');
const {oathScore,oathBosses,oathMods,OATH_BANDS,OATH_RULES,OATH_WAVES,oathState}=await import('../src/preview/oath.js');
const {twinBosses,twinBandReward,twinState,twinLocks,TWIN_WAVES,TWIN_SIDE}=await import('../src/preview/twin.js');
const {requestTracker,requestGoal,REQUEST,REQUEST_GAP_MIN,REQUEST_GAP_SPAN,REQUEST_MAX}=await import('../src/preview/requests.js');
const {FAVORITE}=await import('../src/bond.js');
const {REQUEST_REWARD:REQUEST_PAY,REQUEST_HEROES,REQUESTS,AFTERWORDS}=await import('../src/preview/requests-data.js');
const {unlockProfile,testGrant,TEST_TOOLS}=await import('../src/test-unlock.js');

const NOW=Date.parse('2026-10-03T15:00:00Z'),TWIN_NOW=NOW+4*HOUR;
const close=(a,b,m)=>{assert.ok(Math.abs(a-b)<1e-8,m||`${a} !~ ${b}`);};
const profile=()=>unlockProfile(createProfile(NOW));
const ok=(p,action,args={},now=p.active?.mode==='twin'||action==='begin'&&args.mode==='twin'?TWIN_NOW:NOW)=>{const r=command(p,action,args,now);assert.equal(r.ok,true,r.message);return r;};
const enemyWeight={grunt:1,armor:3.5,runner:.65,wisp:.9,boss:32};
const enemyKind=(i,wave)=>i%7===6&&wave>=3?'armor':i%5===4&&wave>=2?'runner':i%9===8&&wave>=5?'wisp':'grunt';
function legacyWave(wave,chapter=0,mode='main',tier='easy',hp=CHAPTERS[chapter].hp){
  if(mode==='weekly'){
    const {base,oldWave}=E.challengeBase(wave,tier),oldCount=12+Math.round(oldWave)*2,count=Math.round(oldCount*Math.min(.9,.64+(oldWave/2-1)*.025));
    const sequence=Array.from({length:count},(_,i)=>{const kind=enemyKind(i,Math.ceil(oldWave/2));return {kind,hp:Math.round(base*enemyWeight[kind])};});
    const t=TIERS[tier]||TIERS.easy;
    if(wave%3===0)sequence.splice(Math.min(6,count),0,{kind:'boss',hp:Math.round(base*32*E.BOSS_HEALTH_SCALE*t.boss)});
    const k=(Math.min(wave,CHALLENGE_WAVES)-1)/(CHALLENGE_WAVES-1),grow=1+(t.weeklyLate||0)*Math.pow(k,6);
    if(grow!==1)for(const e of sequence)e.hp=Math.round(e.hp*grow);
    return {sequence,interval:Math.max(.46,1.05-(oldWave-1)*.06),healthBudget:sequence.reduce((n,e)=>n+e.hp,0)};
  }
  const oldWave=wave*2,base=E.WAVE_BASE_HEALTH*Math.pow(1.34,oldWave-1)*hp,oldCount=12+oldWave*2;
  const budget=Array.from({length:oldCount},(_,i)=>Math.round(base*enemyWeight[enemyKind(i,wave)])).reduce((a,b)=>a+b,0);
  const count=Math.round(oldCount*Math.min(.9,.64+(wave-1)*.025));
  const kinds=Array.from({length:count},(_,i)=>enemyKind(i,wave)),weight=kinds.reduce((sum,k)=>sum+enemyWeight[k],0);let assigned=0;
  const sequence=kinds.map((kind,i)=>{const hp=i===count-1?budget-assigned:Math.round(budget*enemyWeight[kind]/weight);assigned+=hp;return {kind,hp};});
  const bossHp=Math.round(Math.round(base*32)*E.BOSS_HEALTH_SCALE);
  if(wave===3||wave===6)sequence.splice(Math.min(6,count),0,{kind:'boss',hp:bossHp});
  return {sequence,interval:Math.max(.46,1.05-(oldWave-1)*.06),healthBudget:budget+(wave===3||wave===6?bossHp:0)};
}
const LEFT=['star_boy','snow_rabbit','night_rabbit','siren','great_detective'];
const RIGHT=['silver_rabbit','mushroom_king','underdog','joker','sunflower'];
const RELIC=ARTIFACTS.map(a=>a.id);
const partyOf=(left=LEFT,right=RIGHT,relicsL=RELIC.slice(0,2),relicsR=RELIC.slice(2,4))=>({left:{deck:left,relics:relicsL},right:{deck:right,relics:relicsR}});
function unit(proto,hero,uid){return {...proto,hero,uid,rank:1,cursed:false,disabled:0,invincible:0};}
function spawn(s,kind,hp,wave=s.wave){
  s.wave=wave;s.queue=[{kind,hp}];s.spawnIn=0;s.enemies=[];E.step(s,.05);return s.enemies[0];
}

test('a season covers two consecutive event windows, including before the KST epoch',()=>{
  for(const start of [-17*HOUR,NOW]){
    const span=8*HOUR,index=(start+9*HOUR)/span,end=start+span,id=`S${index}`;
    assert.deepEqual(season(start),{index,id,start,end,msLeft:span});
    assert.deepEqual(season(start+4*HOUR),{index,id,start,end,msLeft:4*HOUR});
    assert.deepEqual(season(end-1),{index,id,start,end,msLeft:1});
    assert.equal(season(end).index,index+1);assert.equal(eventWindow(end-1).index,index*2+1);
  }
});

test('all challenge modes use the full tier band and keep their original wave composition and bonuses',()=>{
  assert.deepEqual(TIER_IDS.map(id=>[TIERS[id].name,TIERS[id].unlock,TIERS[id].from,TIERS[id].to]),[
    ['쉬움',3,1,30],['어려움',PART_STAGES,30,ROUTE_END],['심연',MAIN_STAGES,ROUTE_END,108],
  ]);
  for(const chapter of [0,8,17,MAIN_STAGES-1])for(let wave=1;wave<=6;wave++)assert.deepEqual(E.wavePlan(wave,chapter),legacyWave(wave,chapter));
  for(const tier of TIER_IDS)for(let wave=1;wave<=18;wave++)assert.deepEqual(E.wavePlan(wave,0,'weekly',tier),legacyWave(wave,0,'weekly',tier));
  for(const tier of TIER_IDS){
    const t=TIERS[tier],hpAt=progress=>routeHp(t.from+(t.to-t.from)*progress**.33);
    for(let wave=1;wave<=CHALLENGE_WAVES;wave++){
      const k=(wave-1)/(CHALLENGE_WAVES-1),oldWave=2+10*k**.33;
      close(E.challengeBase(wave,tier).base,E.WAVE_BASE_HEALTH*1.34**(oldWave-1)*hpAt(k)*(1+t.late*k**(t.lateAt??.33)));
    }
    for(let wave=1;wave<=OATH_WAVES;wave++){
      const progress=(wave-1)/(OATH_WAVES-1),k=progress*11/17,oldWave=2+10*k**.33;
      const base=E.WAVE_BASE_HEALTH*1.34**(oldWave-1)*hpAt(progress)*(1+t.late*k**(t.lateAt??.33));
      const plan=E.wavePlan(wave,0,'oath',tier);
      assert.equal(plan.sequence.filter(e=>e.kind==='boss').length,wave%3===0?1:0);
      assert.equal(plan.sequence.find(e=>e.kind==='grunt').hp,Math.round(base));
      close(plan.interval,Math.max(.46,1.05-(oldWave-1)*.06));
      if(wave%3===0)assert.equal(plan.sequence.find(e=>e.kind==='boss').hp,Math.round(base*32*E.BOSS_HEALTH_SCALE*t.boss));
    }
    for(let wave=1;wave<=TWIN_WAVES;wave++){
      const plan=E.wavePlan(wave,0,'twin',tier);
      assert.deepEqual(plan,legacyWave(wave,0,'main',tier,hpAt((wave-1)/(TWIN_WAVES-1))));
    }
  }
  assert.equal(E.lastWave({mode:'oath'}),9);
  assert.equal(E.lastWave({mode:'twin'}),6);
  assert.equal(E.lastWave({mode:'main'}),6);
  assert.equal(E.lastWave({mode:'weekly'}),18);
  const oath=E.newRun({mode:'oath',seed:1});oath.wave=9;oath.queue=[];oath.enemies=[];oath.spawnIn=1e9;E.step(oath,.05);assert.equal(oath.phase,'victory');
  const twin=E.newRun({mode:'twin',seed:1});twin.wave=5;twin.queue=[];twin.enemies=[];twin.spawnIn=1e9;E.step(twin,.05);assert.equal(twin.phase,'reward');
  twin.phase='combat';twin.wave=6;twin.queue=[];twin.enemies=[];E.step(twin,.05);assert.equal(twin.phase,'victory');
});

test('hard and abyss entries use the same clear boundaries in all four modes',()=>{
  for(const mode of ['weekly','monthly','oath','twin'])for(const [tier,stage] of [['hard',PART_STAGES],['abyss',MAIN_STAGES]]){
    const now=mode==='twin'?TWIN_NOW:NOW,p=profile();
    if(mode==='twin')ok(p,'twinParty',partyOf(),now);
    const args={mode,tier,oaths:[],side:'left'};
    p.cleared=stage-1;
    assert.match(command(p,'begin',args,now).message,new RegExp(`스테이지 ${stage}`));
    p.cleared=stage;
    ok(p,'begin',args,now);
    assert.equal(p.active.tier,tier);
    const migrated=parseProfile({...p,active:null,stageRev:3});
    assert.ok(migrated.cleared<stage);assert.equal(migrated.stageGate,stage);
    ok(migrated,'begin',args,now);assert.equal(migrated.active.tier,tier);assert.ok(validateProfile(migrated));
  }
});

test('a mode uses one measured HP multiplier at spawn for its whole tier range',()=>{
  for(const [mode,scale] of Object.entries({weekly:.44,monthly:1,oath:.31,twin:.30}))for(const tier of TIER_IDS){
    const s=E.newRun({mode,tier,seed:1,oaths:mode==='oath'?['tough1']:[]});
    const [first]=s.queue;
    s.spawnIn=0;E.step(s,.05);
    assert.equal(s.enemies[0].maxHp,Math.round(first.hp*scale*(mode==='oath'?1.25:1)),`${mode} ${tier}`);
  }
});

test('each starlight oath changes only its own combat rule',()=>{
  const tough=E.newRun({oaths:['tough1','haste'],seed:1});
  const grunt=spawn(tough,'grunt',1000);
  assert.equal(grunt.hp,Math.round(1000*1.25));
  let speed=49;speed*=1.1;speed*=1.15;assert.equal(grunt.speed,speed);
  const heavier=E.newRun({oaths:['tough2','tyrant'],mode:'oath',lineup:['flora','thor','ares'],seed:2});
  const boss=spawn(heavier,'boss',1000,3);
  assert.equal(boss.boss,'flora');
  assert.equal(boss.maxHp,Math.round(1000*(1.5*.31)*1.5));
  assert.equal(spawn(heavier,'boss',1000,6).boss,'thor');
  assert.equal(spawn(heavier,'boss',1000,9).boss,'ares');
  const fallback=E.newRun({mode:'oath',seed:3});
  assert.equal(spawn(fallback,'boss',100,3).boss,CHAPTERS[0].bosses[0]);
  const haste=E.newRun({oaths:['tyrant'],mode:'oath',lineup:['flora'],seed:4});
  const patterned=spawn(haste,'boss',1e12,3);patterned.speed=0;patterned.progress=0;patterned.skillIn=10;
  let expected=10;for(let i=0;i<20;i++)expected-=.05*(1/.7);
  for(let i=0;i<20;i++)E.step(haste,.05);
  close(patterned.skillIn,expected);
  assert.equal(oathMods(['tyrant']).bossHaste,1/.7);
  const calm=E.newRun({seed:4});const plain=spawn(calm,'boss',1e12,3);plain.speed=0;plain.skillIn=10;
  for(let i=0;i<20;i++)E.step(calm,.05);close(plain.skillIn,9);
  const heavy=E.newRun({oaths:['heavy'],deck:['joker',...DEFAULT_DECK.filter(id=>id!=='joker')].slice(0,5),seed:5});
  assert.equal(E.skillCost(heavy,'star_boy'),HERO.star_boy.skill.cost+20);
  heavy.jokerColor='chaos';heavy.jokerSeen=E.JOKER.all;assert.equal(E.skillCost(heavy,'joker'),E.JOKER.chaosCost+20);
  const caster=heavy.board.find(Boolean);heavy.queue=[{kind:'grunt',hp:1e9}];heavy.spawnIn=0;heavy.enemies=[];E.step(heavy,.05);
  heavy.gold=99999;heavy.gauge=HERO[caster.hero].skill.cost+19;assert.equal(E.cast(heavy,caster.hero).ok,false);
  heavy.gauge=HERO[caster.hero].skill.cost+20;assert.equal(E.cast(heavy,caster.hero).ok,true);
  const dry=E.newRun({oaths:['drought'],artifacts:['hourglass'],seed:6});
  const proto=dry.board.find(Boolean);dry.board.fill(null);
  dry.board[0]=unit(proto,'star_boy',dry.nextId++);dry.board[1]=unit(proto,'star_boy',dry.nextId++);
  dry.gauge=dry.gaugeMax;const sand=dry.sandStore,gauge=dry.gauge;
  assert.equal(E.move(dry,0,1).merged,true);
  assert.equal(dry.stats.merges,1);assert.equal(dry.gauge,gauge);assert.equal(dry.sandStore,sand);
  const wet=E.newRun({artifacts:['hourglass'],seed:6});
  const base=wet.board.find(Boolean);wet.board.fill(null);
  wet.board[0]=unit(base,'star_boy',wet.nextId++);wet.board[1]=unit(base,'star_boy',wet.nextId++);
  wet.gauge=wet.gaugeMax;assert.equal(E.move(wet,0,1).merged,true);assert.ok(wet.sandStore>sand);
  const capped=E.newRun({oaths:['untrained'],seed:7});capped.gold=99999;assert.equal(E.trainCap(capped),0);assert.equal(E.trainCap(E.newRun({seed:7})),5);
  assert.deepEqual(E.upgrade(capped,capped.deck[0]),{ok:false,reason:'별빛 서약: 이번 원정에서는 훈련할 수 없습니다.'});
  assert.equal(capped.upgrades[capped.deck[0]],0);
  const sun=E.newRun({seed:11}),dusk=E.newRun({oaths:['drought'],seed:11});sun.gauge=dusk.gauge=0;E.step(sun,.05);E.step(dusk,.05);
  assert.ok(sun.gauge>0);assert.ok(Math.abs(dusk.gauge-sun.gauge/2)<1e-9);
  const glow=E.newRun({oaths:['afterglow'],seed:12});glow.queue=[];glow.enemies=[];glow.spawnIn=1e9;glow.gauge=glow.gaugeMax;E.step(glow,.05);assert.equal(glow.phase,'reward');assert.equal(glow.gauge,30);
  const kept=E.newRun({seed:12});kept.queue=[];kept.enemies=[];kept.spawnIn=1e9;kept.gauge=kept.gaugeMax;E.step(kept,.05);assert.ok(kept.gauge>30);
  assert.equal(E.newRun({seed:8}).gold,70);
  assert.equal(E.newRun({oaths:['purse'],seed:8}).gold,35);
  assert.equal(E.newRun({oaths:['purse'],startGold:1,seed:8}).gold,Math.round(71*.5));
  const glass=E.newRun({oaths:['glass'],seed:9});assert.equal(glass.health,10);assert.equal(E.coreHealthMax(glass),10);
  const leaked=spawn(glass,'grunt',1e9);leaked.progress=E.PATH_LENGTH;leaked.speed=0;E.step(glass,.05);assert.ok(glass.health<10);assert.notEqual(glass.phase,'defeat');
  const aura=E.newRun({oaths:['scatter'],deck:['ancient_dragon','siren','behemoth','star_boy','luna'],seed:10});
  const plainAura=E.newRun({deck:aura.deck,seed:10});
  const sample=aura.board.find(Boolean);
  for(const s of [aura,plainAura]){s.board.fill(null);s.board[11]=unit(sample,'ancient_dragon',1);s.board[7]=unit(sample,'siren',2);s.board[12]=unit(sample,'star_boy',3);}
  close(E.combatStats(plainAura,plainAura.board[12]).damage/E.power(plainAura,plainAura.board[12]),1.2);
  close(E.combatStats(aura,aura.board[12]).damage/E.power(aura,aura.board[12]),1.1);
  close(HERO.star_boy.interval/E.combatStats(plainAura,plainAura.board[12]).cooldown,1.15);
  close(HERO.star_boy.interval/E.combatStats(aura,aura.board[12]).cooldown,1.075);
  for(const s of [aura,plainAura])s.board[12]=unit(sample,'behemoth',4);
  close(E.combatStats(plainAura,plainAura.board[12]).damage/E.power(plainAura,plainAura.board[12]),1.4);
  close(E.combatStats(aura,aura.board[12]).damage/E.power(aura,aura.board[12]),1.2);
  close(HERO.behemoth.interval/E.combatStats(plainAura,plainAura.board[12]).cooldown,1.3);
  close(HERO.behemoth.interval/E.combatStats(aura,aura.board[12]).cooldown,1.15);
});

test('an oath run and a twin run restore with recomputed mods and reject a bad save',()=>{
  const oath=E.newRun({mode:'oath',oaths:['lowstar','nobeam'],lineup:['flora','thor','ares'],seed:11});
  const twin=E.newRun({mode:'twin',side:'right',lineup:['love_iris','curse_iris'],seed:12});
  for(const s of [oath,twin]){
    const restored=E.restore(E.serialize(s));
    assert.ok(restored);
    assert.equal(E.serialize(restored),E.serialize(s));
    assert.deepEqual(restored.oathMods,oathMods(s.oaths));
  }
  const raw=JSON.parse(E.serialize(oath));
  raw.oathMods={core:20,hp:9};const fixed=E.restore(raw);assert.deepEqual(fixed.oathMods,oathMods(['lowstar','nobeam']));
  for(const oaths of [['tough1','tough2'],['nope'],'lowstar']){const bad=JSON.parse(E.serialize(oath));bad.oaths=oaths;assert.equal(E.restore(bad),null);}
  const side=JSON.parse(E.serialize(twin));side.side='up';assert.equal(E.restore(side),null);
  const lineup=JSON.parse(E.serialize(twin));lineup.lineup=['not-a-boss'];assert.equal(E.restore(lineup),null);
  const legacy=JSON.parse(E.serialize(E.newRun({seed:13})));delete legacy.checkpointRevision;legacy.phoenixUsed=legacy.phoenixUses>0;delete legacy.oaths;delete legacy.oathMods;delete legacy.side;delete legacy.lineup;
  const old=E.restore(legacy);assert.ok(old);assert.deepEqual(old.oaths,[]);assert.equal(old.side,null);assert.equal(old.lineup,null);assert.deepEqual(old.oathMods,{});
  const hurt=JSON.parse(E.serialize(oath));hurt.health=21;assert.equal(E.restore(hurt),null);
});

test('starlight oath pays each band once, ignores a failed run and keeps an older lifetime',()=>{
  const p=profile();assert.equal(p.oath,undefined);
  const rng=p.rng;assert.equal(command(p,'begin',{mode:'oath',tier:'hard'},NOW).ok,false);assert.equal(p.rng,rng);
  p.cleared=2;assert.match(command(p,'begin',{mode:'oath',oaths:[]},NOW).message,/스테이지 3/);p.cleared=10;
  assert.match(command(p,'begin',{mode:'oath',tier:'hard',oaths:[]},NOW).message,/어려움/);p.cleared=MAIN_STAGES;
  assert.match(command(p,'begin',{mode:'oath',oaths:['tough1','tough2']},NOW).message,/함께 걸 수 없습니다/);
  assert.match(command(p,'begin',{mode:'oath',oaths:['nobeam','rabbits']},NOW).message,/함께 걸 수 없습니다/);
  assert.match(command(p,'begin',{mode:'oath',oaths:['lowstar'],deck:['zeke',...LEFT.slice(0,4)]},NOW).message,/C·R/);
  assert.match(command(p,'begin',{mode:'oath',oaths:['nobeam'],deck:['silver_rabbit',...LEFT.slice(0,4)]},NOW).message,/관통/);
  assert.match(command(p,'begin',{mode:'oath',oaths:['rabbits']},NOW).message,/은토끼·눈토끼·밤토끼/);
  const first=['lowstar','nobeam','drought'];
  ok(p,'begin',{mode:'oath',tier:'easy',oaths:first});
  assert.equal(p.active.stage,season(NOW).index%Math.min(p.cleared,MAIN_STAGES)+1);
  assert.deepEqual(p.active.oaths,first);
  const run=createBattle(p);assert.deepEqual(run.oaths,first);assert.deepEqual(run.lineup,oathBosses(season(p.active.started).index,9));
  p.active.run=E.serialize(run);assert.equal(validateProfile(p),true);assert.ok(resumeBattle(p));
  const dreams=p.dreams,fail=ok(p,'settle',{token:p.active.token,round:3,won:false});
  assert.equal(fail.score,0);assert.equal(fail.record,null);assert.equal(fail.newBest,false);assert.deepEqual(fail.bands,[]);assert.equal(fail.reward,0);assert.equal(p.dreams,dreams);
  ok(p,'begin',{mode:'oath',tier:'easy',oaths:first});
  const win=ok(p,'settle',{token:p.active.token,round:9,won:true,deck:['zeke']});
  assert.equal(win.score,oathScore('easy',first));assert.equal(win.score,10);assert.equal(win.newBest,true);
  assert.deepEqual(win.bands,[{score:5,reward:390},{score:10,reward:450}]);assert.equal(win.reward,840);
  assert.equal(p.dreams,dreams+840);assert.deepEqual(win.record.deck,LEFT);assert.equal(p.oath.paid,2);assert.equal(validateProfile(p),true);
  ok(p,'begin',{mode:'oath',tier:'easy',oaths:first});
  const again=ok(p,'settle',{token:p.active.token,round:9,won:true});
  assert.equal(again.newBest,false);assert.deepEqual(again.bands,[]);assert.equal(p.dreams,dreams+840);
  const more=['lowstar','nobeam','drought','heavy','untrained','purse'];
  ok(p,'begin',{mode:'oath',tier:'easy',oaths:more});
  const better=ok(p,'settle',{token:p.active.token,round:9,won:true});
  assert.equal(better.score,18);assert.deepEqual(better.bands,[{score:15,reward:540}]);assert.equal(p.dreams,dreams+1380);assert.equal(p.oath.lifetime.score,18);
  ok(p,'begin',{mode:'oath',tier:'easy',oaths:first});
  const lost=ok(p,'settle',{token:p.active.token,round:1,won:false});
  assert.equal(lost.score,0);assert.equal(p.oath.best.score,18);assert.equal(p.dreams,dreams+1380);
  const frozen=JSON.stringify(p);oathState(p,NOW);assert.equal(JSON.stringify(p),frozen);
});

test('event rewards and settlement follow the starting season',()=>{
  assert.equal(OATH_BANDS.reduce((n,b)=>n+b.reward,0),7080);
  assert.deepEqual(TIER_IDS.map(t=>[0,1,2].map(i=>twinBandReward(t,i))),[[294,372,567],[519,654,1002],[765,969,1479]]);
  const boundary=season(NOW).end,after=boundary+60000;
  for(const mode of ['oath','twin']){
    const before=boundary-(mode==='oath'?4*HOUR:0)-60000;
    const p=profile();if(mode==='twin')ok(p,'twinParty',partyOf(),before);
    const initial=mode==='oath'?{mode,tier:'hard',oaths:[]}:{mode,tier:'easy',side:'left'};
    const begin=mode==='oath'?{mode,tier:'hard',oaths:['drought']}:{mode,tier:'easy',side:'right'};
    ok(p,'begin',initial,before-60000);const first=ok(p,'settle',{token:p.active.token,round:mode==='oath'?9:4,won:true},before-30000);assert.ok(first.reward>0);
    ok(p,'begin',begin,before);const out=ok(p,'settle',{token:p.active.token,round:mode==='oath'?9:6,won:true},after);
    const state=p[mode];assert.equal(state.period,season(before).id);assert.deepEqual(out.bands.map(b=>b.reward),[mode==='oath'?540:372]);assert.ok(parseProfile(structuredClone(p)));
    if(mode==='oath'){assert.equal(state.best.at,boundary-1);assert.equal(state.lifetime.at,boundary-1);assert.equal(oathState(p,after).best,null);}
    else{assert.equal(state.records.easy.right.at,boundary-1);assert.equal(state.best.easy.at,boundary-1);assert.equal(state.lifetime.at,boundary-1);assert.equal(twinState(p,after).best.easy,null);}
    const q=profile();if(mode==='twin')ok(q,'twinParty',partyOf(),before);ok(q,'begin',begin,before);q[mode]=structuredClone(state);q[mode].period=season(after).id;
    if(mode==='oath'){q.oath.best=null;q.oath.paid=0;}const saved=structuredClone(q[mode]);const guarded=ok(q,'settle',{token:q.active.token,round:6,won:true},after);assert.deepEqual(q[mode],saved);assert.equal(guarded.reward,0);
    const lost=profile();if(mode==='twin')ok(lost,'twinParty',partyOf(),before);ok(lost,'begin',initial,before);const failure=ok(lost,'settle',{token:lost.active.token,round:0,won:false},after);assert.equal(lost[mode].period,season(before).id);assert.equal(failure.reward,0);assert.ok(parseProfile(structuredClone(lost)));
  }
  const p=profile();ok(p,'begin',{mode:'oath',tier:'hard',oaths:[]},TWIN_NOW-60000);ok(p,'settle',{token:p.active.token,round:9,won:true},TWIN_NOW+60000);assert.equal(oathState(p,TWIN_NOW).best.score,12);assert.equal(oathState(p,boundary).best,null);
});

test('twin parties stay disjoint, the latest run replaces that side, and each tier pays its own bands',()=>{
  const fresh=profile();const deck=[...fresh.deck],equipped=[...fresh.equipped];
  assert.match(command(fresh,'twinParty',partyOf(LEFT,[...LEFT]),NOW).message,/같은 동료/);
  assert.match(command(fresh,'twinParty',partyOf(LEFT,RIGHT,['hourglass'],['hourglass']),NOW).message,/같은 유물/);
  assert.match(command(fresh,'twinParty',partyOf(LEFT.slice(0,4),RIGHT),NOW).message,/5명/);
  assert.match(command(fresh,'begin',{mode:'twin',side:'left'},TWIN_NOW).message,/5명/);
  ok(fresh,'twinParty',partyOf());assert.deepEqual(fresh.deck,deck);assert.deepEqual(fresh.equipped,equipped);
  ok(fresh,'dispatch',{slot:0,id:'star_boy'});
  ok(fresh,'twinParty',partyOf());
  ok(fresh,'begin',{mode:'twin',tier:'easy',side:'left'});
  assert.ok(fresh.dispatches.some(d=>fresh.active.deck.includes(d.hero)));
  ok(fresh,'claimDispatch',{slot:0},NOW+HOUR);
  assert.equal(command(fresh,'twinParty',partyOf(),NOW).message,'진행 중인 쌍성 원정을 먼저 마치세요.');
  assert.deepEqual(fresh.active.deck,LEFT);assert.deepEqual(fresh.active.relics,RELIC.slice(0,2));
  assert.deepEqual(Object.keys(fresh.active.relicLevels),RELIC.slice(0,2));
  const battle=createBattle(fresh);assert.deepEqual(battle.artifacts,RELIC.slice(0,2));assert.equal(battle.side,'left');
  assert.deepEqual(battle.lineup,twinBosses(season(fresh.active.started).index,'left',9));
  fresh.active.run=E.serialize(battle);assert.equal(validateProfile(fresh),true);assert.ok(resumeBattle(fresh));
  fresh.active.run=null;
  const zero=ok(fresh,'settle',{token:fresh.active.token,round:0,damage:0,won:false});
  assert.equal(zero.newBest,true);assert.equal(zero.total,0);assert.deepEqual(zero.bands,[]);assert.equal(fresh.twin.best.easy.total,0);
  ok(fresh,'begin',{mode:'twin',tier:'easy',side:'left'});
  const left=ok(fresh,'settle',{token:fresh.active.token,round:9,damage:-5,won:true});
  assert.equal(left.round,TWIN_WAVES);assert.equal(left.side,'left');assert.equal(left.total,TWIN_WAVES);
  assert.equal(fresh.twin.records.easy.left.damage,0);assert.deepEqual(fresh.twin.records.easy.left.deck,LEFT);assert.equal(fresh.results[0].round,9);
  assert.deepEqual(left.bands,[{tier:'easy',total:4,reward:twinBandReward('easy',0)}]);
  const beforePay=fresh.dreams;
  ok(fresh,'begin',{mode:'twin',tier:'easy',side:'right'});
  const right=ok(fresh,'settle',{token:fresh.active.token,round:2,damage:4});
  assert.equal(fresh.twin.records.easy.left.round,6);assert.equal(fresh.twin.records.easy.right.round,2);assert.equal(right.total,8);
  assert.equal(fresh.twin.best.easy.total,8);
  assert.deepEqual(right.bands,[{tier:'easy',total:8,reward:twinBandReward('easy',1)}]);
  assert.equal(fresh.dreams,beforePay+twinBandReward('easy',1));
  const dreams=fresh.dreams,lifetimeTotal=fresh.twin.lifetime.total;
  ok(fresh,'begin',{mode:'twin',tier:'easy',side:'left'});
  const replay=ok(fresh,'settle',{token:fresh.active.token,round:1,damage:100});
  assert.equal(fresh.twin.records.easy.left.round,1);assert.equal(fresh.twin.records.easy.left.damage,100);assert.equal(replay.total,3);
  assert.equal(replay.newBest,false);assert.deepEqual(replay.bands,[]);
  assert.equal(fresh.twin.best.easy.total,8);assert.equal(fresh.twin.paid.easy,2);assert.equal(fresh.twin.lifetime.total,lifetimeTotal);
  assert.equal(fresh.dreams,dreams);
  assert.equal(twinBandReward('easy',0),3*Math.round(75*1.3));
  ok(fresh,'twinParty',partyOf());assert.equal(fresh.twin.records.easy.left.round,1);assert.equal(fresh.twin.best.easy.total,8);
  const shifted={left:{deck:['guardian',...LEFT.slice(1)],relics:RELIC.slice(0,2)},right:{deck:RIGHT,relics:RELIC.slice(2,4)}};
  ok(fresh,'twinParty',shifted);assert.equal(fresh.twin.records.easy.left.round,1);assert.equal(fresh.twin.best.easy.total,8);assert.equal(fresh.twin.paid.easy,2);
  ok(fresh,'twinParty',partyOf());
  ok(fresh,'begin',{mode:'twin',tier:'hard',side:'left'});
  const hard=ok(fresh,'settle',{token:fresh.active.token,round:4,damage:1});
  assert.equal(hard.total,4);assert.deepEqual(hard.bands,[{tier:'hard',total:4,reward:twinBandReward('hard',0)}]);
  assert.equal(twinBandReward('hard',0),3*Math.round(75*2.3));assert.equal(fresh.twin.paid.easy,2);assert.equal(fresh.twin.paid.hard,1);
  assert.equal(fresh.twin.lifetime.tier,'hard');assert.equal(fresh.twin.lifetime.total,4);
  const overlap={left:{deck:['guardian',...LEFT.slice(1)],relics:RELIC.slice(4,6)},right:{deck:['star_boy',...RIGHT.slice(1)],relics:RELIC.slice(6,8)}};
  ok(fresh,'twinParty',overlap);
  assert.deepEqual(twinLocks(fresh,NOW,'easy','right').heroes,fresh.twin.records.easy.left.deck);
  assert.deepEqual(twinLocks(fresh,NOW,'easy','left').heroes,fresh.twin.records.easy.right.deck);
  // The new right party shares a companion with the left record: entering is allowed, its result stays and the left record is cleared.
  ok(fresh,'begin',{mode:'twin',tier:'easy',side:'right'});
  const swap=ok(fresh,'settle',{token:fresh.active.token,round:3,damage:1});
  assert.equal(fresh.twin.records.easy.left,null);assert.equal(fresh.twin.records.easy.right.round,3);assert.equal(swap.total,3);
  assert.equal(fresh.twin.best.easy.total,8);assert.equal(fresh.twin.paid.easy,2);assert.deepEqual(swap.bands,[]);assert.equal(validateProfile(fresh),true);
  ok(fresh,'begin',{mode:'twin',tier:'easy',side:'left'});
  ok(fresh,'settle',{token:fresh.active.token,round:1,damage:1});
  assert.deepEqual(fresh.twin.records.easy.left.deck,overlap.left.deck);
  ok(fresh,'begin',{mode:'twin',tier:'easy',side:'right'});
  const later=season(NOW).end,before=JSON.stringify(fresh),view=twinState(fresh,later);
  assert.equal(view.records.easy.left,null);assert.equal(view.best.hard,null);assert.equal(view.paid.hard,0);
  assert.equal(view.lifetime.tier,'hard');assert.deepEqual(view.party.left.deck,overlap.left.deck);
  assert.equal(JSON.stringify(fresh),before);assert.equal(validateProfile(fresh),true);
});

test('a twin total at a higher tier also pays the lower tiers once, and the old pay still counts',()=>{
  const fresh=profile();ok(fresh,'twinParty',partyOf());
  ok(fresh,'begin',{mode:'twin',tier:'abyss',side:'left'});
  const left=ok(fresh,'settle',{token:fresh.active.token,round:6,damage:1,won:true});
  assert.deepEqual(left.bands.map(b=>b.tier),['easy','hard','abyss']);
  assert.equal(left.bands.reduce((n,b)=>n+b.reward,0),twinBandReward('easy',0)+twinBandReward('hard',0)+twinBandReward('abyss',0));
  assert.deepEqual(fresh.twin.paid,{easy:1,hard:1,abyss:1});assert.equal(fresh.twin.best.easy,null);assert.equal(validateProfile(fresh),true);
  // Easy itself: a lower result pays nothing new, a higher one pays only the bands above the credit.
  ok(fresh,'begin',{mode:'twin',tier:'easy',side:'left'});
  assert.deepEqual(ok(fresh,'settle',{token:fresh.active.token,round:5,damage:1}).bands,[]);
  ok(fresh,'begin',{mode:'twin',tier:'easy',side:'right'});
  assert.deepEqual(ok(fresh,'settle',{token:fresh.active.token,round:6,damage:1,won:true}).bands,[{tier:'easy',total:8,reward:twinBandReward('easy',1)}]);
  assert.deepEqual(fresh.twin.paid,{easy:2,hard:1,abyss:1});assert.equal(validateProfile(fresh),true);
});

test('every companion has three requests in order, real goal heroes, three lines each way and an afterword',()=>{
  assert.deepEqual([...REQUEST_HEROES].sort(),Object.keys(HERO).sort());
  for(const id of REQUEST_HEROES){
    const list=REQUESTS.filter(r=>r.hero===id);assert.deepEqual(list.map(r=>r.order),[1,2,3],id);
    for(const r of list){
      assert.equal(r.id,id+'-'+r.order);assert.equal(r.arrive.length,3,r.id);assert.equal(r.thanks.length,3,r.id);assert.ok(r.title&&r.hint,r.id);
      for(const h of [].concat(r.goal.with||[],r.goal.hero||[]))assert.ok(HERO[h],r.id+' '+h);
      assert.ok(['clear','casts','bosses','rank','flag'].includes(r.goal.type),r.id);assert.ok(requestGoal(r.id)>=1,r.id);
    }
    assert.ok(AFTERWORDS[id]?.title&&AFTERWORDS[id].paragraphs.length>=4,id);
  }
  assert.equal(new Set(REQUESTS.map(r=>r.title)).size,REQUESTS.length,'titles are unique');
});
test('companion requests arrive on a cadence, progress from the active deck, and pay a thank-you once',()=>{
  const tracker=requestTracker();
  tracker.observe({board:[{hero:'silver_rabbit'},{hero:'snow_rabbit'}]},[{type:'skill',hero:'night_rabbit'},{type:'kill',boss:'flora'},{type:'kill',boss:null}]);
  tracker.observe({board:[]},[{type:'reduce',by:'ash'},{type:'skill',hero:'ash'}]);
  const feats=tracker.feats(true);assert.equal(feats.casts.night_rabbit,1);assert.equal(feats.bosses,1);assert.deepEqual(feats.flags,['moonlit']);
  const spared=requestTracker();spared.observe({board:[]},[{type:'skill',hero:'ash'}]);assert.deepEqual(spared.feats(false).flags,['spared']);
  // Every companion has requests now; only Night Rabbit may visit first, Underdog and Ash join for the next two.
  const p=profile(),owned=Object.fromEntries(Object.entries(p.heroes).map(([id,h])=>[id,h.owned]));
  for(const id of Object.keys(p.heroes))if(id!=='night_rabbit')p.heroes[id].owned=false;
  const first=ok(p,'requestArrive');assert.deepEqual(first.arrived,['night_rabbit-1']);
  assert.equal(REQUEST_GAP_MIN,30*60000);assert.equal(REQUEST_GAP_SPAN,30*60000);assert.equal(REQUEST_MAX,3);
  assert.ok(p.requests.next>=NOW+REQUEST_GAP_MIN&&p.requests.next<NOW+REQUEST_GAP_MIN+REQUEST_GAP_SPAN);
  const rng=p.rng,next=p.requests.next;assert.deepEqual(command(p,'requestArrive',{},next-1).arrived,[]);assert.equal(p.rng,rng);assert.equal(p.requests.next,next);
  ok(p,'requestDecline',{id:'night_rabbit-1'});assert.deepEqual(p.requests.active,[]);
  assert.deepEqual(ok(p,'requestArrive',{},next).arrived,['night_rabbit-1']);
  p.heroes.underdog.owned=true;p.heroes.ash.owned=true;
  const secondAt=p.requests.next;const second=ok(p,'requestArrive',{},secondAt).arrived[0];
  const thirdAt=p.requests.next;const third=ok(p,'requestArrive',{},thirdAt).arrived[0];
  assert.equal(new Set(['night_rabbit-1',second,third]).size,3);assert.equal(p.requests.active.length,REQUEST_MAX);
  const capped=p.rng,full=p.requests.next;assert.deepEqual(ok(p,'requestArrive',{},full).arrived,[]);assert.equal(p.rng,capped);assert.equal(p.requests.next,full);
  ok(p,'requestSeen',{id:'night_rabbit-1'});assert.equal(p.requests.active.find(e=>e.id==='night_rabbit-1').seen,true);
  assert.equal(command(p,'requestSeen',{id:'missing'},NOW).message,'부탁을 찾을 수 없습니다.');
  for(const [id,o] of Object.entries(owned))p.heroes[id].owned=o;
  const deck=['star_boy','snow_rabbit','night_rabbit','siren','mushroom_king'];
  p.requests={next:NOW+REQUEST_GAP_MIN,active:[
    {id:'night_rabbit-1',at:NOW,seen:true,count:0,done:false},
    {id:'underdog-2',at:NOW,seen:false,count:0,done:false},
    {id:'ash-2',at:NOW,seen:false,count:0,done:false},
  ],claimed:['underdog-1','ash-1'],after:[],read:[]};
  ok(p,'begin',{mode:'main',deck});
  const progressed=ok(p,'settle',{token:p.active.token,round:1,won:false,deck:['ash'],feats:{won:true,casts:{ash:10},bosses:4,flags:[]}});
  assert.deepEqual(progressed.requestsDone,['night_rabbit-1','underdog-2','ash-2']);
  const ash=p.requests.active.find(e=>e.id==='ash-2');assert.equal(ash.count,2);assert.equal(ash.done,true);
  assert.equal(validateProfile(p),true);
  p.requests={next:NOW+REQUEST_GAP_MIN,active:[{id:'underdog-1',at:NOW,seen:false,count:0,done:false}],claimed:[],after:[],read:[]};
  ok(p,'begin',{mode:'main',deck:LEFT});
  ok(p,'settle',{token:p.active.token,round:1,won:true,deck:['underdog'],feats:{won:false,casts:{},bosses:3,flags:['spared']}});
  assert.equal(p.requests.active[0].count,0);
  p.requests={next:NOW+REQUEST_GAP_MIN,active:[{id:'underdog-1',at:NOW,seen:false,count:0,done:false},{id:'ash-3',at:NOW,seen:false,count:0,done:false}],claimed:['ash-1','ash-2'],after:[],read:[]};
  ok(p,'begin',{mode:'main',deck:['underdog',...LEFT.slice(1)]});
  const flagged=ok(p,'settle',{token:p.active.token,round:1,won:true,feats:{won:false,casts:{},bosses:2,flags:['spared']}});
  assert.deepEqual(flagged.requestsDone,['underdog-1','ash-3']);
  const dust=p.dust;ok(p,'begin',{mode:'main'});const quiet=ok(p,'settle',{token:p.active.token,round:1,won:true});
  assert.equal(quiet.requestsDone,undefined);assert.equal(p.dust,dust+stageDust(p.results[0].stage,true,false));assert.equal(quiet.reward,0);
  ok(p,'begin',{mode:'weekly',tier:'easy'});
  while(p.active.draft.length<5)ok(p,'draft',{index:0});
  const weekly=ok(p,'settle',{token:p.active.token,round:4,won:false});
  assert.equal(weekly.reward,weeklyReward('easy',4,false));assert.equal(weekly.requestsDone,undefined);
  p.heroes.night_rabbit.bond=0;p.heroes.night_rabbit.bondXp=0;p.gifts.letter=998;
  p.requests={next:NOW,active:[{id:'night_rabbit-1',at:NOW,seen:true,count:1,done:true}],claimed:[],after:[],read:[]};
  assert.equal(command(p,'requestDecline',{id:'night_rabbit-1'},NOW).message,'이미 끝낸 부탁은 거절할 수 없습니다.');
  const thanked=ok(p,'requestThank',{id:'night_rabbit-1'});
  assert.equal(thanked.hero,'night_rabbit');assert.equal(thanked.gift,FAVORITE.night_rabbit);assert.equal(thanked.points,200);assert.equal(REQUEST_PAY.bond,200);assert.equal(thanked.afterword,false);
  assert.equal(p.gifts.letter,999);assert.equal(p.heroes.night_rabbit.bond,3);assert.equal(p.heroes.night_rabbit.bondXp,50);
  p.requests.active.push({id:'night_rabbit-2',at:NOW,seen:false,count:3,done:true});
  assert.equal(ok(p,'requestThank',{id:'night_rabbit-2'}).afterword,false);
  p.requests.active.push({id:'night_rabbit-3',at:NOW,seen:false,count:1,done:true});
  assert.equal(ok(p,'requestThank',{id:'night_rabbit-3'}).afterword,true);
  assert.deepEqual(p.requests.after,['night_rabbit']);
  ok(p,'requestAfterRead',{hero:'night_rabbit'});ok(p,'requestAfterRead',{hero:'night_rabbit'});assert.deepEqual(p.requests.read,['night_rabbit']);
  assert.equal(command(p,'requestAfterRead',{hero:'ash'},NOW).message,'아직 후기를 볼 수 없습니다.');
  assert.equal(command(p,'requestThank',{id:'night_rabbit-1'},NOW).message,'부탁을 찾을 수 없습니다.');
  assert.equal(validateProfile(p),true);
  assert.equal(testGrant(p,'request-now'),'동료의 부탁이 바로 도착할 수 있게 했어요');assert.equal(p.requests.next,0);
  ok(p,'begin',{mode:'oath',oaths:['glass'],tier:'abyss'});
  assert.equal(testGrant(p,'season-reset'),'서약·쌍성 시즌 기록을 초기화했어요');
  assert.equal(p.active,null);assert.equal(p.oath,undefined);
  ok(p,'twinParty',partyOf());ok(p,'begin',{mode:'main'});
  testGrant(p,'season-reset');assert.equal(p.active.mode,'main');assert.deepEqual(p.twin.party.left.deck,LEFT);assert.equal(p.twin.best,undefined);
  assert.ok(TEST_TOOLS.some(t=>t.kind==='request-now'&&t.label==='부탁 바로 도착'));
  assert.ok(TEST_TOOLS.some(t=>t.kind==='season-reset'&&t.label==='서약·쌍성 시즌 초기화'));
});

test('unowned companions never arrive with or progress requests, even through weekly draft',()=>{
  const p=profile();
  for(const e of Object.values(p.heroes))e.owned=false;
  const ownedIds=['star_boy','snow_rabbit','night_rabbit','siren','underdog'];
  for(const id of ownedIds)p.heroes[id].owned=true;
  p.deck=[...ownedIds];
  p.cleared=MAIN_STAGES;

  // Unowned companions never arrive via requestArrive when owned heroes have exhausted their requests.
  p.requests={next:0,active:[],claimed:ownedIds.flatMap(id=>[1,2,3].map(n=>`${id}-${n}`)),after:[...ownedIds],read:[]};
  assert.deepEqual(ok(p,'requestArrive').arrived,[]);

  // An unowned hero's own request never arrives and never progresses even if present in state.
  p.requests={next:NOW+REQUEST_GAP_MIN,active:[
    {id:'ash-1',at:NOW,seen:false,count:0,done:false},
    {id:'siren-3',at:NOW,seen:false,count:0,done:false},
    {id:'night_rabbit-3',at:NOW,seen:false,count:0,done:false},
  ],claimed:['siren-1','siren-2','night_rabbit-1','night_rabbit-2'],after:[],read:[]};
  ok(p,'begin',{mode:'weekly',tier:'easy'});
  const unownedDeck=['ash','siren','harmonious','night_rabbit','silver_rabbit'];
  p.active.draft=[];p.active.boon=0;
  for(const id of unownedDeck){
    p.active.offers=[{id,boon:'focus'},{id:id==='star_boy'?'snow_rabbit':'star_boy',boon:'spark'}];
    ok(p,'draft',{index:0});
  }
  const blocked=ok(p,'settle',{token:p.active.token,round:18,won:true,feats:{won:true,casts:{ash:3,siren:2},bosses:3,flags:['moonlit','spared'],ranks:{ash:3}}});
  assert.deepEqual(blocked.requestsDone,[]);
  assert.ok(p.requests.active.every(e=>e.count===0&&!e.done));

  // Rarity-constrained clear request (underdog-2: C only) also ignores wins that rely on unowned C draft picks.
  p.requests={next:NOW+REQUEST_GAP_MIN,active:[
    {id:'underdog-2',at:NOW,seen:false,count:0,done:false},
    {id:'star_boy-1',at:NOW,seen:false,count:0,done:false},
  ],claimed:['underdog-1'],after:[],read:[]};
  ok(p,'begin',{mode:'weekly',tier:'easy'});
  const mixedC=['underdog','star_boy','snow_rabbit','night_rabbit','sunflower'];
  p.active.draft=[];p.active.boon=0;
  for(const id of mixedC){
    p.active.offers=[{id,boon:'focus'},{id:id==='siren'?'aurora':'siren',boon:'spark'}];
    ok(p,'draft',{index:0});
  }
  const partial=ok(p,'settle',{token:p.active.token,round:18,won:true,feats:{won:true,casts:{},bosses:2,flags:[]}});
  assert.deepEqual(partial.requestsDone,['star_boy-1'],'owned hero request still completes while unowned C teammate blocks underdog-2');
  assert.equal(p.requests.active.find(e=>e.id==='underdog-2').done,false);
});

test('a stored oath and twin expedition still validates inside the profile store',async()=>{
  let raw=JSON.stringify(profile());const storage={getItem:()=>raw,setItem:(k,v)=>{assert.equal(k,SAVE_KEY);raw=v;}};
  const store=new ProfileStore(storage,NOW);
  const call=(action,args,now=NOW)=>{const r=store.transact(action,args,now);assert.equal(r.ok,true,r.message);return r;};
  call('twinParty',partyOf());
  call('begin',{mode:'oath',tier:'abyss',oaths:['glass','purse']});
  const battle=createBattle(store.value);assert.equal(battle.health,10);const {seedGold}=await import('../src/economy.js');assert.equal(battle.gold,Math.round((70+seedGold(store.value.beds.seed))*.5));
  store.saveRun(E.serialize(battle));assert.equal(validateProfile(store.value),true);
  call('settle',{token:store.value.active.token,round:9,won:true});
  assert.equal(store.value.oath.best.score,27);assert.equal(store.value.oath.paid,5);
  call('begin',{mode:'twin',tier:'easy',side:'right'},TWIN_NOW);
  call('settle',{token:store.value.active.token,round:4,damage:Number.POSITIVE_INFINITY},TWIN_NOW);
  assert.equal(store.value.twin.records.easy.right.damage,0);assert.equal(store.value.twin.best.easy.total,4);
  assert.equal(monthlyReward({round:1,tier:'easy'})>0,true);
  assert.equal(HEROES.length,42);
});

test('an old twin set is dropped on load and overlapping side records are rejected',()=>{
  const p=profile();
  ok(p,'twinParty',partyOf());
  p.twin.period=season(NOW).id;
  p.twin.set={key:'old',tier:'easy',left:{round:2,damage:1},right:null};
  p.twin.best={easy:{total:2,left:{round:2,damage:1},right:{round:0,damage:0},key:'legacy',at:NOW},hard:null,abyss:null};
  p.twin.paid={easy:0,hard:0,abyss:0};
  p.twin.lifetime={tier:'easy',total:2,at:NOW};
  const loaded=parseProfile(JSON.stringify(p));
  assert.ok(loaded);
  assert.equal(loaded.twin.set,undefined);
  assert.equal(loaded.twin.best.easy.total,2);
  assert.equal(loaded.twin.best.easy.key,'legacy');
  assert.equal(loaded.twin.paid.easy,0);
  assert.deepEqual(loaded.twin.party.left.deck,LEFT);
  assert.equal(validateProfile(loaded),true);
  loaded.twin.records={
    easy:{left:{round:1,damage:0,deck:[...LEFT],relics:[],at:NOW},right:{round:1,damage:0,deck:[...LEFT],relics:[],at:NOW}},
    hard:{left:null,right:null},abyss:{left:null,right:null},
  };
  assert.equal(validateProfile(loaded),false);
});

test('a rank goal counts once, a clear goal can require every listed hero, and arrivals span the request heroes',()=>{
  REQUEST['star_boy-rank']={id:'star_boy-rank',hero:'star_boy',order:1,goal:{type:'rank',hero:'star_boy',n:4}};
  REQUEST['siren-clear']={id:'siren-clear',hero:'siren',order:1,goal:{type:'clear',with:['siren','star_boy'],n:1}};
  try{
    assert.equal(requestGoal('star_boy-rank'),1);
    assert.equal(requestGoal('siren-clear'),1);
    const tracker=requestTracker();
    tracker.observe({board:[{hero:'star_boy',rank:3},{hero:'siren',rank:1},null,{rank:6}]},[]);
    tracker.observe({board:[{hero:'star_boy',rank:2},{hero:'star_boy',rank:4}]},[]);
    const feats=tracker.feats(true);
    assert.equal(feats.ranks.star_boy,4);assert.equal(feats.ranks.siren,1);assert.equal(feats.ranks.undefined,undefined);
    const p=profile();
    p.requests={next:NOW+REQUEST_GAP_MIN,active:[
      {id:'star_boy-rank',at:NOW,seen:false,count:0,done:false},
      {id:'siren-clear',at:NOW,seen:false,count:0,done:false},
    ],claimed:[],after:[],read:[]};
    ok(p,'begin',{mode:'main',deck:LEFT});
    const low=ok(p,'settle',{token:p.active.token,round:1,won:true,feats:{won:true,casts:{},bosses:0,flags:[],ranks:{star_boy:3,siren:1}}});
    assert.deepEqual(low.requestsDone,['siren-clear']);
    assert.equal(p.requests.active.find(e=>e.id==='star_boy-rank').done,false);
    p.requests={next:NOW+REQUEST_GAP_MIN,active:[{id:'star_boy-rank',at:NOW,seen:false,count:0,done:false}],claimed:[],after:[],read:[]};
    ok(p,'begin',{mode:'main',deck:LEFT});
    const ranked=ok(p,'settle',{token:p.active.token,round:1,won:false,feats});
    assert.deepEqual(ranked.requestsDone,['star_boy-rank']);
    assert.equal(p.requests.active[0].count,1);assert.equal(p.requests.active[0].done,true);assert.equal(validateProfile(p),true);
    p.requests={next:NOW+REQUEST_GAP_MIN,active:[{id:'siren-clear',at:NOW,seen:false,count:0,done:false}],claimed:[],after:[],read:[]};
    ok(p,'begin',{mode:'main',deck:['star_boy','snow_rabbit','night_rabbit','guardian','great_detective']});
    const missed=ok(p,'settle',{token:p.active.token,round:1,won:true,feats:{won:true,casts:{},bosses:0,flags:[]}});
    assert.deepEqual(missed.requestsDone,[]);assert.equal(p.requests.active[0].count,0);
    p.requests={next:NOW+REQUEST_GAP_MIN,active:[{id:'star_boy-rank',at:NOW,seen:false,count:0,done:false}],claimed:[],after:[],read:[]};
    ok(p,'begin',{mode:'main',deck:LEFT});
    const bad=ok(p,'settle',{token:p.active.token,round:1,won:true,feats:{won:true,casts:{},bosses:0,flags:[],ranks:{star_boy:9}}});
    assert.deepEqual(bad.requestsDone,[]);assert.equal(p.requests.active[0].count,0);assert.equal(validateProfile(p),true);
    const q=profile();
    for(const id of REQUEST_HEROES)q.heroes[id].owned=true;
    const seen=[];let t=NOW;
    for(let i=0;i<REQUEST_HEROES.length+1;i++){
      const r=ok(q,'requestArrive',{},t);
      if(!r.arrived.length)break;
      seen.push(r.arrived[0]);t=q.requests.next;
    }
    assert.equal(seen.length,Math.min(REQUEST_MAX,REQUEST_HEROES.length));
    const heroes=seen.map(id=>REQUEST[id].hero);
    assert.equal(new Set(heroes).size,heroes.length);
    assert.ok(heroes.every(id=>REQUEST_HEROES.includes(id)));
    assert.equal(validateProfile(q),true);
  }finally{
    delete REQUEST['star_boy-rank'];delete REQUEST['siren-clear'];
  }
});

test('oath scores carry their rules version: an old hard record keeps 10 points, a new one scores 12',()=>{
  const p=profile(),period=season(NOW).id,deck=[...p.deck];
  const old={period,token:'old',score:10+2,tier:'hard',oaths:['haste'],deck,at:NOW};
  p.oath={period,best:old,paid:2,lifetime:old};assert.equal(validateProfile(p),true,'a v1 record (no rules) validates with the 10-point base');
  p.oath={period,best:{...old,score:14},paid:2,lifetime:{...old,score:14}};assert.equal(validateProfile(p),false,'a v1 record cannot claim the v2 base');
  p.oath={period,best:{...old,score:14,rules:2},paid:2,lifetime:{...old,score:14,rules:2}};assert.equal(validateProfile(p),true);
  assert.equal(oathScore('hard',['haste']),14);assert.equal(oathScore('hard',['haste'],1),12);
  assert.deepEqual(OATH_BANDS.map(b=>b.score),[5,10,15,20,25,30,35,40,45,50]);
});

test('a v1 record keeps the 3 points 깨어난 군주 had; v2 scores it 2',()=>{
  const p=profile(),period=season(NOW).id,deck=[...p.deck];
  const old={period,token:'old',score:3,tier:'easy',oaths:['tyrant'],deck,at:NOW};
  p.oath={period,best:old,paid:0,lifetime:old};assert.equal(validateProfile(p),true);
  assert.equal(oathScore('easy',['tyrant']),2);assert.equal(oathScore('easy',['tyrant'],1),3);
});

test('v3 retunes deck oath points while v1 and v2 saved scores and paid bands survive',()=>{
  for(const [id,deck] of [['nobeam',LEFT],['rabbits',['silver_rabbit','snow_rabbit','night_rabbit','siren','santa']]]){
    for(const rules of [1,2,3]){
      const p=profile(),period=season(NOW).id;
      const score=oathScore('hard',[id],rules),old={period,token:`old-${rules}`,score,tier:'hard',oaths:[id],deck:[...deck],at:NOW,...(rules===1?{}:{rules})};
      assert.equal(score,(rules===1?10:12)+(rules<3?(id==='nobeam'?3:2):(id==='nobeam'?2:4)));
      p.oath={period,best:old,paid:2,lifetime:old};
      const saved=parseProfile(JSON.stringify(p));assert.ok(saved,`${id} v${rules}`);assert.equal(saved.oath.best.score,score);assert.equal(saved.oath.paid,2);
      ok(saved,'begin',{mode:'oath',tier:'hard',oaths:[id],deck});
      const wallet=saved.dreams,result=ok(saved,'settle',{token:saved.active.token,round:9,won:true});
      assert.equal(result.record.rules,OATH_RULES);assert.equal(result.score,oathScore('hard',[id]));
      assert.ok(result.bands.every(b=>b.score>10),'already paid bands are never paid again');
      assert.equal(saved.dreams,wallet+result.reward);assert.ok(validateProfile(saved));
    }
  }
});
