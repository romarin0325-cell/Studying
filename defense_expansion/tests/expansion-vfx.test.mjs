import test from 'node:test';
import assert from 'node:assert/strict';
import * as E from '../src/combat/engine.js';
import {DEFAULT_DECK,HERO} from '../src/content.js';
import {EXPANSION_IDS,EXPANSION_RARITIES,EXPANSION_VFX_ASSET_PATHS} from '../src/expansion-companions.js';
import {EXPANSION_VFX,EXPANSION_FX_PROFILES,EXPANSION_RASTER_VFX,drawExpansionEmblem,drawExpansionShot,drawExpansionSkill,expansionAllyPoints,syncExpansionVfx} from '../src/combat/expansion-vfx.js';
import {CombatFX,FX_PROFILES} from '../src/combat/effects.js';

const noop=()=>{},gradient={addColorStop:noop};
function canvas(){
  const cv={width:720,height:780,dataset:{}},state={globalAlpha:1,globalCompositeOperation:'source-over',depth:0,ops:0};
  const ctx=new Proxy(state,{
    get(o,k){
      if(k in o)return o[k];if(k==='canvas')return cv;
      if(k==='save')return ()=>{o.depth++;o.ops++;};
      if(k==='restore')return ()=>{assert.ok(o.depth>0,'unmatched restore');o.depth--;o.ops++;};
      if(String(k).startsWith('create')&&String(k).endsWith('Gradient'))return ()=>gradient;
      if(k==='createPattern')return ()=>({});
      return (...args)=>{o.ops++;return args[0];};
    },
    set(o,k,v){o[k]=v;return true;},
  });
  cv.getContext=()=>ctx;return cv;
}
globalThis.window={devicePixelRatio:1};
globalThis.document={createElement:tag=>{assert.equal(tag,'canvas');return canvas();}};

function arena(id){
  const deck=[id,...DEFAULT_DECK.filter(hero=>hero!==id)].slice(0,5),s=E.newRun({deck,seed:7319,crit:null}),template=s.board.find(Boolean);
  s.board.fill(null);s.events=[];s.shots=[];s.queue=[];s.spawnIn=1e6;s.gold=1000;s.gauge=120;
  s.board[12]={...template,uid:s.nextId++,hero:id,rank:3,birthWave:s.wave,born:0,cooldown:100,windup:0,target:null,attacks:0,harvest:12,disabled:0,stunWard:0,riposteAt:0,priority:E.targetingLocked(id)?'random':HERO[id].bossDamage||HERO[id].bossPriority?'boss':'first'};
  s.queue=Array.from({length:6},()=>({kind:'grunt',hp:1e9}));
  for(let i=0;i<6;i++){s.spawnIn=0;E.step(s,.001);}
  for(const [i,e] of s.enemies.entries())Object.assign(e,{progress:1360+i*12,speed:0,skillIn:1e6,shield:0});
  s.queue=[];s.spawnIn=1e6;s.events=[];return s;
}
function launch(s){
  const u=s.board[12];u.cooldown=0;u.windup=0;u.target=null;
  for(let i=0;i<10;i++){E.step(s,.05);const shot=s.shots.find(q=>q.source===u.uid&&q.proc!==false);if(shot)return shot;}
  assert.fail('no basic attack from '+u.hero);
}
function effect(s){
  const cv=canvas(),fx=new CombatFX(cv.getContext('2d'),{images:{}});fx.s=s;
  for(const e of s.enemies)fx.enemies.set(e.uid,{enemy:{...e},point:E.pathPoint(e.progress),hp:e.hp});
  return {fx,ctx:cv.getContext('2d')};
}

test('the sixteen expansion companions own distinct attack and ultimate silhouettes',()=>{
  assert.deepEqual(Object.keys(EXPANSION_VFX),EXPANSION_IDS);
  assert.equal(new Set(Object.values(EXPANSION_VFX).map(v=>v.motif)).size,EXPANSION_IDS.length);
  assert.equal(new Set(Object.values(EXPANSION_VFX).map(v=>v.skill)).size,EXPANSION_IDS.length);
  for(const id of EXPANSION_IDS){
    assert.equal(FX_PROFILES[id],EXPANSION_FX_PROFILES[id],id+' profile');
    const {fx,ctx}=effect(arena(id)),before=ctx.ops;
    assert.equal(drawExpansionEmblem(fx,id,360,405,220,0,.9),true,id+' emblem');
    assert.ok(ctx.ops>before,id+' emblem did not draw');assert.equal(ctx.depth,0,id+' emblem context');
  }
});

test('the four authored raster atlases map one attack and ultimate frame to every expansion hero',()=>{
  assert.deepEqual(Object.keys(EXPANSION_RASTER_VFX),EXPANSION_IDS);
  assert.equal(Object.keys(EXPANSION_VFX_ASSET_PATHS).length,4);
  for(const [rarity,ids] of Object.entries(EXPANSION_RARITIES))for(const [frame,id] of ids.entries()){
    assert.deepEqual(EXPANSION_RASTER_VFX[id],{
      atlas:'effects-card-expansion-'+rarity.toLowerCase(),attackFrame:frame,ultimateFrame:frame+4,
    },id);
  }
  const {fx}=effect(arena('ancient_soul')),calls=[];
  fx.art.images=Object.fromEntries(Object.values(EXPANSION_RASTER_VFX).map(v=>[v.atlas,{}]));
  fx.atlasStamp=(...args)=>calls.push(args);
  for(const id of EXPANSION_IDS)assert.equal(drawExpansionEmblem(fx,id,360,405,220,0,.9),true,id);
  assert.equal(calls.length,16);
  for(const [i,id] of EXPANSION_IDS.entries()){
    const spec=EXPANSION_RASTER_VFX[id],call=calls[i];
    assert.deepEqual(call.slice(0,4),[spec.atlas,spec.ultimateFrame,4,2],id);
    assert.equal(call.at(-1),'source-over',id+' blend');
  }
});

test('only piercing attacks draw the full raster and non-piercing attacks crop the comet head',()=>{
  for(const id of EXPANSION_IDS){
    const {fx,ctx}=effect(arena(id)),draws=[],lines=[],spec=EXPANSION_RASTER_VFX[id];
    fx.art.images[spec.atlas]={naturalWidth:1024,naturalHeight:512};
    ctx.drawImage=(...args)=>draws.push(args);
    ctx.moveTo=(...args)=>lines.push(args);
    assert.equal(drawExpansionShot(fx,{hero:id,rank:3},null,{x:230,y:330,angle:0,t:.5}),true,id);
    assert.equal(draws.length,1,id);
    const [,sx,sy,sw,sh,,,w,h]=draws[0];
    if(HERO[id].shape==='beam'){
      assert.deepEqual([sx,sy,sw,sh,w,h],[spec.attackFrame*256,0,256,256,116,48],id);
      assert.deepEqual(lines,[],id+' beam has an extra line');
    }else{
      assert.deepEqual([sx,sy,sw,sh,w,h],[(spec.attackFrame+.55)*256,.28*256,.45*256,.44*256,50,34],id);
      assert.equal(lines.length,1,id);
      assert.ok(230-lines[0][0]<21,id+' trail footprint');
    }
    draws.length=0;lines.length=0;
    fx.event({type:'impact',hero:id,x:290,y:320,rank:3});
    assert.ok(fx.impacts.find(e=>e.type==='impact').total<.3,id+' quiet contact lifetime');
  }
});

test('field marks are board-centred and the area edge follows the engine blast, with no generic cast',()=>{
  for(const id of EXPANSION_IDS){
    const {fx,ctx}=effect(arena(id)),stamps=[],edges=[],spec=EXPANSION_RASTER_VFX[id];
    fx.art.images[spec.atlas]={};fx.atlasStamp=(...args)=>stamps.push(args);
    ctx.ellipse=(...args)=>edges.push(args);
    fx.drawCast=()=>assert.fail(id+' played the generic cast');
    const field=['ancient_soul','deep_lord','dainichi_nyorai','archangel','sylphid','blessing_tail','mimic','silent_librarian'].includes(id);
    const blast={x:644,y:560},radius=137;
    assert.equal(drawExpansionSkill(fx,{hero:id,total:1.6,life:1.07,origin:{x:180,y:390},blast,radius,targets:[{x:644,y:571}]}),true,id);
    assert.equal(stamps.some(call=>call[4]===360&&call[5]===405),field,id+' board emblem');
    if(['succubus','skull_dragon','mad_scientist','marshmallow'].includes(id)){
      assert.ok(edges.some(([x,y,r,h])=>x===blast.x&&y===blast.y&&r===radius&&h===radius),id+' real edge');
    }
  }
});

test('real engine attacks and casts route every expansion hero through dedicated production CombatFX',()=>{
  for(const id of EXPANSION_IDS){
    const s=arena(id),shot=launch(s),attack=s.events.find(e=>e.type==='attack'&&e.hero===id);
    assert.ok(attack,id+' missing real attack event');assert.equal(shot.hero,id);
    const view=effect(s),mid={...shot,life:shot.total*.5},beforeShot=view.ctx.ops;
    view.fx.drawShot(mid,s);assert.ok(view.ctx.ops>beforeShot,id+' dedicated shot did not draw');assert.equal(view.ctx.depth,0,id+' shot context');

    s.events=[];shot.life=.001;E.step(s,.001);const impact=s.events.find(e=>e.type==='impact'&&e.hero===id);assert.ok(impact,id+' missing real impact event');
    const hitView=effect(s),beforeHit=hitView.ctx.ops;hitView.fx.event(impact);hitView.fx.draw(.05);
    assert.ok(hitView.ctx.ops>beforeHit,id+' dedicated impact did not draw');assert.equal(hitView.ctx.depth,0,id+' impact context');

    s.events=[];s.gauge=120;s.gold=1000;s.board[12].disabled=0;
    const cast=E.cast(s,id);assert.equal(cast.ok,true,id+' cast');if(id==='victoria')for(let i=0;i<100;i++)E.step(s,.05);const skillEvent=s.events.find(e=>e.type==='skill'&&e.hero===id);assert.ok(skillEvent,id+' missing real skill event');
    if(id==='victoria'){assert.equal(skillEvent.support,true);assert.deepEqual(expansionAllyPoints(skillEvent),skillEvent.allies);assert.deepEqual(skillEvent.targets,skillEvent.allies);}
    if(id==='archangel'){assert.equal(skillEvent.support,false);assert.deepEqual(expansionAllyPoints(skillEvent),skillEvent.allies);assert.ok(skillEvent.targets.every(p=>s.enemies.some(e=>e.uid===p.uid)),'sanctuary damage receipts stay on enemies');}
    const skillView=effect(s);skillView.fx.event(skillEvent);
    assert.ok(skillView.fx.impacts.every(e=>!['ultimate','support'].includes(e.type)),id+' borrowed a generic target emblem');
    assert.ok(skillView.fx.impacts.every(e=>['expansionSupport','foxShot','archivePages'].includes(e.type)),id+' non-dedicated skill receipt');
    if(id==='gumiho'){
      const shots=skillView.fx.impacts;
      assert.deepEqual(shots.map(p=>p.uid),skillEvent.foxShots.map(p=>p.uid));
      assert.equal(shots.length,9);
      for(const [i,p] of shots.entries())assert.ok(Math.abs(p.delay-(.15+i*.1))<1e-9);
    }
    const skill={...skillEvent,uid:99,life:1.36,total:1.6},beforeSkill=skillView.ctx.ops;
    skillView.fx.drawSkillField(skill);skillView.fx.drawSkillOver([skill],s);skillView.fx.draw(.19);
    assert.ok(skillView.ctx.ops>beforeSkill,id+' dedicated ultimate did not draw');assert.equal(skillView.ctx.depth,0,id+' skill context');
  }
});

test('reduced motion still draws a receipt on every target of a field skill',()=>{
  const {fx}=effect(arena('silent_librarian')),targets=Array.from({length:26},(_,i)=>({uid:90+i,x:76+i*17,y:276}));
  const receipts=[];fx.glow=(kind,color,x)=>receipts.push(x);fx.reduced=true;
  fx.drawSkillOver([{hero:'silent_librarian',targets,total:1.6,life:1.35}],fx.s);
  assert.deepEqual(receipts,targets.map(p=>p.x));
});

test('a fox shot above the cut-in holds all nine ground flames without changing their order',()=>{
  const {fx,ctx}=effect(arena('gumiho')),rings=[];
  ctx.ellipse=(...args)=>rings.push(args);
  const foxShots=Array.from({length:9},(_,i)=>({uid:i,x:160+40*i,y:i?685:143,radius:30}));
  fx.event({type:'skill',hero:'gumiho',foxShots});
  assert.deepEqual(fx.impacts.map(p=>p.uid),foxShots.map(p=>p.uid));
  assert.deepEqual(fx.impacts.map(p=>p.delay),foxShots.map((_,i)=>1+i*.1));
  fx.draw(.97);fx.drawAttackShapes();assert.equal(rings.length,0);
  fx.draw(.06);fx.drawAttackShapes();assert.deepEqual(rings.map(p=>p.slice(0,4)),[[160,143,30,30]]);
});

test('Gale refresh preserves whether the cast was boosted and battle events carry their own visuals',()=>{
  const s=arena('sylphid'),{fx}=effect(s);
  for(const boosted of [false,true]){
    s.buffs.gale=boosted?3:0;s.events=[];s.gauge=120;
    syncExpansionVfx(fx,s);
    assert.ok(E.cast(s,'sylphid').ok);
    const event=s.events.find(e=>e.type==='skill');
    for(const e of s.events)fx.event(e);
    assert.equal(!!fx.expansionBoostedGale?.has(event.targets),boosted);
    assert.equal(fx.impacts.at(-1).type,'expansionGale');
  }
  const p=E.cellPoint(12);
  fx.event({type:'sunBless',...p,seconds:8});
  assert.deepEqual([fx.impacts.at(-1).type,fx.impacts.at(-1).x,fx.impacts.at(-1).y],['expansionSunBless',p.x,p.y]);
  s.events=[];assert.equal(E.silenceUnit(s,12,2),true);
  fx.event(s.events.find(e=>e.type==='silence'));
  assert.equal(fx.impacts.at(-1).type,'expansionSilence');
});

test('Victoria charge immunity and Archangel ward receipts keep their actual provider and dedicated art',()=>{
  for(const id of ['victoria','archangel']){
    const s=arena(id);s.gauge=120;assert.ok(E.cast(s,id).ok);s.events=[];
    assert.equal(E.stunUnit(s,12,2),false,id+' ward');const ward=s.events.find(e=>e.type==='ward');assert.equal(ward.hero,id);
    const view=effect(s),before=view.ctx.ops;view.fx.event(ward);assert.equal(view.fx.impacts.at(-1).hero,id);view.fx.draw(.05);
    assert.ok(view.ctx.ops>before,id+' ward art did not draw');assert.equal(view.ctx.depth,0,id+' ward context');
  }
});

test('simultaneous Victoria and Gold charge visuals render independently from saved timers',()=>{
  const s=arena('victoria');s.deck[1]='gold_dragon';s.upgrades.gold_dragon=0;s.board[3]={...s.board[12],uid:s.nextId++,hero:'gold_dragon',priority:'first'};
  assert.ok(E.cast(s,'victoria').ok);s.gauge=120;assert.ok(E.cast(s,'gold_dragon').ok);
  const restored=E.restore(E.serialize(s));assert.ok(restored);
  const view=effect(restored);let before=view.ctx.ops;view.fx.drawPersonalTraits(restored,false);view.fx.drawPersonalTraits(restored,true);
  assert.ok(view.ctx.ops>before,'both charge effects draw');assert.equal(view.ctx.depth,0);
  before=view.ctx.ops;view.fx.drawPersonalTraits(restored,true,restored.goldCharge.source);assert.ok(view.ctx.ops>before,'Victoria remains visible when Gold hidden');
  before=view.ctx.ops;view.fx.drawPersonalTraits(restored,true,restored.victoriaCharge.source);assert.ok(view.ctx.ops>before,'Gold remains visible when Victoria hidden');assert.equal(view.ctx.depth,0);
});
