import {HEROES,HERO,DEFAULT_DECK,battleMeta,Engine as E,EXPECTED_EXPANSION_IDS,SOURCE_REF} from './test-game-adapter.js';
import {compareRow,AXES} from './verdicts.js';
import {uniqueFor,UNMEASURED_SKILL} from './mechanics.js';

export {HEROES,EXPECTED_EXPANSION_IDS,SOURCE_REF};
export const RARITY_BUDGET=Object.freeze({C:1,R:1.1,SR:1.25,UR:1.5});
export const SHAPES=Object.freeze({single:'단일',splash:'범위',pulse:'주변 범위',beam:'관통',cross:'십자 관통',chain:'연쇄',bounce:'도탄',zone:'장판',cleave:'부채꼴'});
export const STATES=Object.freeze(['off','representative','max']);
export const METHOD=Object.freeze({rank:1,targets:5,seconds:20,teamWindow:15,stun:2,mergeSamples:400,critical:false});
const DT=.05,steps=seconds=>Math.round(seconds/DT),EXPANSION=new Set(EXPECTED_EXPANSION_IDS);
const STATUS_NAMES=Object.freeze({burn:'화상',divine:'성광',poison:'중독',slow:'감속',stun:'기절',exposure:'노출',freeze:'빙결'});
const statusOrder=Object.keys(STATUS_NAMES);
const SUPPORT_TYPES=new Set(['echo','haste','awaken','march','harmony','gift','lemonade','miracle_eclose','goddess','miracle_proof','sanctuary']);
const SINGLE_TYPES=new Set(['execute','royal','starfall','mirror']);
const AREA_TYPES=new Set(['dragon','deathhand','armageddon','crush','singularity','applebomb','ultimate_breath','blazing_seal','dark_fantasy','skull_breath','experiment','marshmallow_bomb','treasure_bite']);
const MULTI_TYPES=new Set(['fox_judgment','heartbreaker']);
const HERO_INCOME=Object.freeze({mimic:['미믹 전리품','미믹 보물상자']});

export function skillTags(h){
  const tags=[];
  if(SUPPORT_TYPES.has(h.skill.type)||['vajra_wheel'].includes(h.skill.type))tags.push('보조');
  if(SINGLE_TYPES.has(h.skill.type))tags.push('단일');
  else if(AREA_TYPES.has(h.skill.type))tags.push('범위');
  else if(MULTI_TYPES.has(h.skill.type))tags.push('다중');
  else if(!tags.length||!['miracle_proof','echo','haste','awaken','march','harmony','gift','lemonade','miracle_eclose'].includes(h.skill.type))tags.push('전체');
  const text=h.skill.text;
  if(/기절|빙결|감속|밀/.test(text))tags.push('제어');
  if(/화상|성광|중독|노출/.test(text))tags.push('상태');
  if(/골드|소환|합성/.test(text))tags.push('경제');
  if(/차지|후 .*기절|소멸/.test(text))tags.push('대가');
  return [...new Set(tags)];
}

// Non-status utility read from the text. Statuses come from what the hero actually applied in the runs,
// because the text also names statuses it only reads ("화상·성광…은 유지됩니다", "기절 중인 적에게 12배").
export function utilityTags(h,part='all'){
  const text=part==='trait'?h.trait.text:part==='skill'?h.skill.text:`${h.trait.text} ${h.skill.text}`;
  const tags=[];
  for(const [name,re] of Object.entries({경제:/골드|\d+G/,처형:/체력.*이하|즉사/}))if(re.test(text))tags.push(name);
  return [...new Set(tags)];
}

// Every label below is executed by the fixture of the same state. `same` marks a state with no extra
// condition beyond another one, so the UI says so instead of implying a separate measurement.
export const CONDITIONS=Object.freeze({
  ancient_soul:{kind:'상태 조합',off:'표적 디버프 없음',representative:'화상+성광 2종',max:'7종 디버프',note:'평타는 스스로 두 상태를 묻힌 뒤 강화, 필살기는 종류당 +1.5배'},
  victoria:{kind:'배치·지연',off:'대열 수혜 0명(대각선 배치)',representative:'행·열 수혜 3명',max:'행·열 수혜 4명',note:'필살기는 5초 차지 뒤 8초 지속. 팀 효과는 15초 창 평균'},
  deep_lord:{kind:'상태 개수',off:'디버프 0종',representative:'디버프 3종',max:'7종 디버프',note:'3종부터 평타 +75%, 필살기 3→9배·밀치기·기절'},
  sakura:{kind:'상태 조합',off:'초기 상태 없음',representative:'화상+성광 표적',max:'화상+성광 표적',same:{max:'representative'},note:'4번째 평타의 반경 90 부적, 두 상태가 모두 있으면 필살기 기절'},
  dainichi_nyorai:{kind:'강화 개수',off:'아군 강화 0종',representative:'강화 3종+성광',max:'강화 5종+성광',note:'개인 수치는 외부 강화 자체의 효과를 빼고 특성 상승만 측정. 필살기는 강화를 소비해 대지의 축복으로 압축(팀 창은 실제 강화 10초로 측정)'},
  gumiho:{kind:'편성·상태 조합',off:'혼합 등급·상태 없음',representative:'동일 등급+화상',max:'동일 등급+화상+성광',note:'동일 등급 편성은 공격력 +100%, 필살기 6/9/12배'},
  archangel:{kind:'배치',off:'인접 동료 0명',representative:'인접 3명',max:'인접 4명',note:'인접 동료 기절 회복 +50%. 필살기 성역(공격력 +20%, 기절 1회 무시)은 배치와 무관'},
  sylphid:{kind:'시간 창',off:'개전 10초 이후',representative:'개전 10초',max:'개전 연장 4초+질풍(설정값)',note:'최대 조건의 연장 4초는 처치로 쌓지 않고 상한값을 설정'},
  succubus:{kind:'주기·선행 제어',off:'감속 없음',representative:'감속 표적',max:'감속 표적',same:{max:'representative'},note:'4번째 평타 밀치기·감속, 감속 중 필살기 기절'},
  skull_dragon:{kind:'배치·자기 대가',off:'인접 동료 있음',representative:'고립',max:'고립',same:{max:'representative'},note:'고립 +80%·범위 +25%, 필살기 뒤 3초 자기 기절'},
  mad_scientist:{kind:'배치·선행 제어',off:'인접 0명·제어 없음',representative:'인접 3명·감속 표적',max:'인접 4명·기절 표적',note:'본인 화력과 인접 오라를 분리'},
  crystal_dancer:{kind:'반응·선행 제어',off:'기절 없음',representative:'기절 표적',max:'기절 표적+보스 기절 반격',note:'최대 조건은 실제 보스(플로라)의 기절 패턴으로 반격을 실행. 반격은 10초마다 1회'},
  blessing_tail:{kind:'상태·합성 사건',off:'성광 없음',representative:'성광 표적(아군 부여)',max:'합성으로 성광 부여',note:'최대 조건은 실제 합성을 실행해 생긴 성광만 사용'},
  marshmallow:{kind:'합성 확률',off:'합성 없음',representative:'합성 1회(기대값)',max:'합성 1회·태양의 축복 발동',note:'합성을 반복 실행해 발동률을 재고, 팀 공속 +20% 8초의 피해를 4인 표본으로 측정'},
  mimic:{kind:'처치 경제',off:'처치 없음',representative:'평타 처치',max:'필살기 처치',note:'2웨이브 일반 적 체력으로 실제 처치. 평타 웨이브 10G 상한, 필살기 적당 2G'},
  silent_librarian:{kind:'주기·합성 사건',off:'노출 없음',representative:'노출 표적',max:'노출 표적+합성 파동',note:'5번째 평타 노출, 합성 시 반경 180 공격력 3배'},
});
const SUPPORT_FORMATION=new Set(['victoria','mad_scientist','archangel']);
const FORMATION={off:[6,8,16,18],representative:[7,11,13,18],max:[7,11,13,17]};
const CENTER=12,HELPER_POOL=['zeke','snow_rabbit','luna','red_dragon','ash','santa'];
const helpersFor=id=>HELPER_POOL.filter(x=>x!==id).slice(0,4);

function deckFor(h,key){
  if(h.id==='gumiho'&&key!=='off')return [h.id,...HEROES.filter(x=>x.rarity===h.rarity&&!x.hidden&&x.id!==h.id).slice(0,4).map(x=>x.id)];
  return [h.id,...DEFAULT_DECK.filter(id=>id!==h.id)].slice(0,5);
}
function addHelper(a,hero,cell){
  if(a.s.board[cell])return null;
  const ally={...a.u,hero,uid:a.s.nextId++,cooldown:1e8,windup:0,target:null,attacks:0,born:-10,birthWave:1,disabled:0,cursed:false,stunWard:0,stunWardSource:null};
  a.s.board[cell]=ally;a.s.meta[hero]??={power:1,special:1};a.s.upgrades[hero]??=0;return ally;
}
function addLabStatus(a,type){
  for(const e of a.s.enemies){
    if(e.boss)continue;
    if(type==='slow')e.slowEffects.push({source:'lab:slow',owner:null,amount:.35,until:1e6});
    else e.statusEffects.push({type,amount:type==='poison'?20:type==='exposure'?.15:1,until:1e6,source:'lab:'+type,owner:null,...(type==='poison'?{power:E.power(a.s,a.u)}:{})});
    E.statusState(a.s,e);
  }
}
export function statusesFor(id,key){
  if(key==='off')return [];
  if(key==='max'&&['ancient_soul','deep_lord'].includes(id))return ['burn','divine','poison','slow','stun','exposure','freeze'];
  if(id==='gumiho')return key==='max'?['burn','divine']:['burn'];
  if(['ancient_soul','sakura'].includes(id))return ['burn','divine'];
  if(id==='deep_lord')return ['burn','divine','slow'];
  if(id==='dainichi_nyorai')return ['divine'];
  if(id==='blessing_tail')return key==='representative'?['divine']:[];
  if(id==='succubus')return ['slow'];
  if(id==='mad_scientist')return [key==='max'?'stun':'slow'];
  if(id==='crystal_dancer')return ['stun'];
  if(id==='silent_librarian')return ['exposure'];
  return [];
}
export const FULL_ENVIRONMENT=Object.freeze(['burn','divine','poison','slow','stun','exposure','freeze']);
const gruntHp=chapter=>E.wavePlan(2,chapter).sequence.find(x=>x.kind==='grunt').hp;

export function arena(h,key='off',opt={}){
  const {targets=METHOD.targets,statuses=statusesFor(h.id,key),hp=1e12,chapter=2,boss=false,events=true,isolateBuffs=true,buffSeconds=99}=opt;
  const deck=deckFor(h,key);
  const profile={beds:{rose:0,crit:0,critDamage:0},heroes:Object.fromEntries(deck.map(id=>[id,{owned:true,enhance:0}]))};
  const meta=battleMeta(profile,deck),s=E.newRun({deck,chapter,seed:20261130,crit:null,meta});
  const u={...s.board.find(Boolean),uid:1000,hero:h.id,rank:1,form:undefined,cooldown:0,windup:0,target:null,attacks:0,born:-10,birthWave:1,disabled:0,invincible:0,stunWard:0,stunWardSource:null,riposteAt:0};
  s.board.fill(null);s.board[2]=u;s.wave=2;s.waveTime=11;s.gold=200;s.gauge=120;s.upgrades[h.id]=0;s.meta[h.id]??={power:1,special:1};
  if(h.id==='sylphid'&&key!=='off'){s.waveTime=0;s.sylphidExtension=key==='max'?4:0;if(key==='max')s.buffs.gale=99;}
  if(h.id==='skull_dragon'&&key==='off')addHelper({s,u},'snow_rabbit',1);
  if(h.id==='dainichi_nyorai'&&key!=='off')for(const buff of E.TEAM_STAT_BUFFS.slice(0,key==='max'?5:3)){
    // isolateBuffs keeps the buffs countable for the trait while removing their own stat effect,
    // so Dainichi's personal number is comparable with peers measured without those buffs.
    s.buffs[buff]=buffSeconds;s.buffTotals[buff]=buffSeconds;if(isolateBuffs)s.buffScale[buff]=1e-9;
  }
  const spawns=[...Array.from({length:targets},()=>({kind:'grunt',hp})),...(boss?[{kind:'boss',hp:1e12}]:[])];
  s.queue=[...spawns];for(let i=0;i<spawns.length;i++){s.spawnIn=0;E.step(s,.001);}
  s.queue=[];s.spawnIn=1e8;s.events=[];s.shots=[];s.stats.damage=0;s.stats.byHero={};
  const grunts=s.enemies.filter(e=>!e.boss);
  grunts.forEach((e,i)=>Object.assign(e,{progress:284+(i-(grunts.length-1)/2)*24,speed:0,skillIn:1e8,hp,maxHp:hp}));
  for(const e of s.enemies.filter(e=>e.boss))Object.assign(e,{progress:300,speed:0,hp:1e12,maxHp:1e12});
  const a={s,u,h,key,seconds:METHOD.seconds,event:null};for(const type of statuses)addLabStatus(a,type);
  if(events)a.event=prepareEvent(a);
  u.cooldown=0;u.windup=0;u.target=null;u.attacks=0;return a;
}
function damageBy(s,id){return s.stats.byHero?.[id]||0;}
function heroIncome(s,id){return (HERO_INCOME[id]||[]).reduce((n,source)=>n+(s.stats.income?.[source]||0),0);}

// Merge a rank-1 twin into the measuring unit through the real move() path, then put the rank-1
// measuring unit back so the damage runs stay at the same rank as every other row.
function mergeTwin(a){
  const {s,u}=a,cell=s.board.indexOf(u),twin=1,before=damageBy(s,u.hero),sun=s.buffs.sunBless||0;
  s.board[twin]={...u,uid:s.nextId++};
  const result=E.move(s,twin,cell);s.board[cell]=u;s.board[twin]=null;
  const marked=s.enemies.filter(e=>e.hp>0&&e.statusEffects.some(x=>x.source?.startsWith(`merge:${u.hero}:`))).length;
  return {merged:!!result.merged,damage:damageBy(s,u.hero)-before,sunBless:(s.buffs.sunBless||0)>sun,marked};
}
let sunSeed=null;
function sunBlessSeed(){
  if(sunSeed!==null)return sunSeed;
  for(let seed=1;seed<500;seed++){const a=arena(HERO.marshmallow,'off',{targets:1,events:false});a.s.rng=seed;if(mergeTwin(a).sunBless)return sunSeed=seed;}
  throw new Error('Marshmallow merge never produced sunBless');
}
function prepareEvent(a){
  const {h,key}=a;
  if(key!=='max')return null;
  if(h.id==='blessing_tail'||h.id==='silent_librarian')return {kind:'merge',...mergeTwin(a)};
  if(h.id==='marshmallow'){a.s.rng=sunBlessSeed();return {kind:'merge',...mergeTwin(a)};}
  return null;
}

function run(a,{cast=false}={}){
  const {s,u,h}=a,before=damageBy(s,h.id),income=heroIncome(s,h.id),kills=s.stats.kills;
  let castResult={ok:true},spent=0;if(cast){s.gauge=E.GAUGE_MAX;castResult=E.cast(s,h.id);spent=E.GAUGE_MAX-s.gauge;}
  const control={stun:0,slow:0,push:0,exposure:0,selfDisabled:0},trace=[],seen=new Map(s.enemies.map(e=>[e.uid,e.progress])),applied={trait:new Set(),skill:new Set()};
  const note=(source,type)=>applied[String(source).startsWith('skill:')?'skill':'trait'].add(type);
  for(let i=0;i<steps(a.seconds);i++){
    E.step(s,DT);
    for(const e of s.enemies){
      if(e.hp<=0)continue;
      if(e.statusEffects.some(x=>(x.type==='stun'||x.type==='freeze')&&x.owner===h.id&&x.until>s.time+1e-9))control.stun+=DT;
      if(e.slowEffects.some(x=>x.owner===h.id&&x.until>s.time+1e-9))control.slow+=DT;
      for(const x of e.statusEffects)if(x.owner===h.id){note(x.source,x.type);if(x.type==='exposure'&&x.until>s.time+1e-9)control.exposure+=x.amount*DT;}for(const x of e.slowEffects)if(x.owner===h.id)note(x.source,'slow');
      const prev=seen.get(e.uid);if(prev!==undefined&&e.progress<prev-1e-6)control.push+=prev-e.progress;seen.set(e.uid,e.progress);
    }
    if(u.disabled>0)control.selfDisabled+=DT;
    trace.push(damageBy(s,h.id)-before);
  }
  return {damage:damageBy(s,h.id)-before,castResult,spent,control,applied,trace,gold:heroIncome(s,h.id)-income,kills:s.stats.kills-kills};
}

// Personal measurements. `statuses` lets a peer be measured in the subject's enemy-status environment.
export function measurePersonal(h,key='representative',opt={}){
  const S=METHOD.seconds;
  const direct=arena(h,key,opt),stats=E.combatStats(direct.s,direct.u,2,true);
  const single=run(arena(h,key,{...opt,targets:1})),singleCast=run(arena(h,key,{...opt,targets:1}),{cast:true}),normal=run(arena(h,key,opt)),skilled=run(arena(h,key,opt),{cast:true});
  // Value per 100 starlight uses what the cast actually spent (Star Boy spends the whole gauge).
  const ok=!!skilled.castResult.ok,gain=skilled.damage-normal.damage,spent=skilled.spent||h.skill.cost||1,per100=x=>x/spent*100;
  // Seconds until half of the skill's extra damage has landed (Gold Dragon charges 5 s, Behemoth hits over 1 s).
  const half=ok&&gain>0?skilled.trace.findIndex((x,i)=>x-normal.trace[i]>=gain/2):-1,delay=half<0?0:(half+1)*DT;
  const skillControl=Object.fromEntries(['stun','slow','push','exposure'].map(k=>[k,ok?per100(Math.max(0,skilled.control[k]-normal.control[k])):0]));
  return {
    directDps:stats.damage/stats.interval,singleDps:single.damage/S,normalDps:normal.damage/S,range:stats.range,radius:stats.radius,
    basicControl:{stun:normal.control.stun,slow:normal.control.slow,push:normal.control.push,exposure:normal.control.exposure},
    skill:{ok,reason:ok?null:skilled.castResult.reason||'발동 실패',spent:ok?spent:0,gain:ok?gain:0,value:ok?per100(gain):0,single:ok&&singleCast.castResult.ok?per100(singleCast.damage-single.damage):0,delay,control:skillControl,selfDisabled:ok?Math.max(0,skilled.control.selfDisabled-normal.control.selfDisabled):0},
    applied:{trait:statusOrder.filter(t=>normal.applied.trait.has(t)||single.applied.trait.has(t)),skill:ok?statusOrder.filter(t=>skilled.applied.skill.has(t)):[]},
    bonuses:stats.bonuses,prepared:direct.event,
  };
}

function teamFixture(h,key,{realBuffs=false,cells=SUPPORT_FORMATION.has(h.id)?FORMATION[key]:FORMATION.max}={}){
  const a=arena(h,key,{events:false,isolateBuffs:!realBuffs,buffSeconds:realBuffs?10:99}),helpers=helpersFor(h.id);
  a.s.board[2]=null;a.s.board[CENTER]=a.u;
  const units=helpers.map((id,i)=>addHelper(a,id,cells[i])).filter(Boolean);a.s.deck=[h.id,...helpers];
  const dps=()=>units.map(unit=>{const i=a.s.board.indexOf(unit);if(i<0)return 0;const st=E.combatStats(a.s,unit,i);return st.damage/st.interval;});
  return {...a,units,dps,sum:()=>dps().reduce((n,x)=>n+x,0)};
}
// Stunned seconds per helper hero; a helper removed from the board (Ash's sacrifice) is absent from the map.
function stunSeconds(f){
  for(const unit of f.units){const i=f.s.board.indexOf(unit);if(i>=0)E.stunUnit(f.s,i,METHOD.stun);}
  const out=Object.fromEntries(f.units.filter(unit=>f.s.board.includes(unit)).map(unit=>[unit.hero,0]));
  for(let i=0;i<steps(METHOD.stun+1);i++){E.step(f.s,DT);for(const unit of f.units)if(unit.hero in out&&f.s.board.includes(unit)&&unit.disabled>0)out[unit.hero]+=DT;}
  return out;
}
const savedStun=(open,guarded)=>Object.keys(guarded).reduce((n,hero)=>n+Math.max(0,(open[hero]??0)-guarded[hero]),0);
export function measureTeam(h,key='representative'){
  const base=teamFixture(h,key),active=base.dps();base.u.cursed=true;const without=base.dps();base.u.cursed=false;
  const activeSum=active.reduce((n,x)=>n+x,0),withoutSum=without.reduce((n,x)=>n+x,0);
  const beneficiaries=active.filter((x,i)=>x>without[i]*1.001).length;
  const shielded=teamFixture(h,key),open=teamFixture(h,key);open.u.cursed=true;
  const protection=savedStun(stunSeconds(open),stunSeconds(shielded));
  // Skill: the same fixture with and without the cast, stepped together over one fixed window.
  const realBuffs=h.id==='dainichi_nyorai',quiet=teamFixture(h,key,{realBuffs}),cast=teamFixture(h,key,{realBuffs});
  cast.s.gauge=E.GAUGE_MAX;const castResult=E.cast(cast.s,h.id),spent=castResult.ok?E.GAUGE_MAX-cast.s.gauge:0;
  let quietSum=0,castSum=0,peak=0,delay=null;
  for(let i=0;i<steps(METHOD.teamWindow);i++){
    const q=quiet.sum(),c=cast.sum();quietSum+=q*DT;castSum+=c*DT;
    const ratio=q?c/q-1:0;if(Math.abs(ratio)>Math.abs(peak)+1e-12)peak=ratio;if(delay===null&&ratio>.001)delay=i*DT;
    E.step(quiet.s,DT);E.step(cast.s,DT);
  }
  const cost=spent||h.skill.cost||1,extra=castResult.ok?castSum-quietSum:0;
  let skillProtection=0;
  // Helpers sit off the hero's neighbours here, so a placement aura (Cure Master) does not hide the skill's own ward.
  if(castResult.ok){const plain=teamFixture(h,key,{cells:FORMATION.off}),warded=teamFixture(h,key,{cells:FORMATION.off});warded.s.gauge=E.GAUGE_MAX;E.cast(warded.s,h.id);skillProtection=savedStun(stunSeconds(plain),stunSeconds(warded));}
  return {
    placement:withoutSum?activeSum/withoutSum-1:0,beneficiaries,protection,
    skillOk:!!castResult.ok,skillPeak:castResult.ok?peak:0,skillWindow:castResult.ok&&quietSum?extra/quietSum:0,skillExtra:extra,skillTeamValue:extra/cost*100,skillProtection,delay:castResult.ok?delay:null,
  };
}

function measureMimicEconomy(h,key){
  if(key==='off')return {kind:'kill',gold:0,kills:0,hp:null};
  const hp=gruntHp(2),result=run(arena(h,key,{hp}),{cast:key==='max'});
  return {kind:'kill',gold:result.gold,kills:result.kills,hp};
}
function measureMarshmallowMerge(key,prepared){
  if(key==='off')return null;
  let fired=0;
  for(let i=0;i<METHOD.mergeSamples;i++){const a=arena(HERO.marshmallow,'off',{targets:1,events:false});a.s.rng=(Math.imul(i+1,2654435761)>>>0)||1;if(mergeTwin(a).sunBless)fired++;}
  const quiet=teamFixture(HERO.marshmallow,'off'),blessed=teamFixture(HERO.marshmallow,'off');
  blessed.s.buffs.sunBless=8;let quietSum=0,blessSum=0;
  for(let i=0;i<steps(METHOD.teamWindow);i++){quietSum+=quiet.sum()*DT;blessSum+=blessed.sum()*DT;E.step(quiet.s,DT);E.step(blessed.s,DT);}
  const rate=fired/METHOD.mergeSamples,extra=blessSum-quietSum;
  return {kind:'sunBless',rate,samples:METHOD.mergeSamples,fired:key==='max'?!!prepared?.sunBless:null,triggeredExtra:extra,triggeredWindow:quietSum?extra/quietSum:0,teamExtra:key==='max'?extra:rate*extra};
}
function measureRiposte(h){
  const a=arena(h,'max',{chapter:1,boss:true,events:false}),{s,u}=a,boss=s.enemies.find(e=>e.boss);
  let ripostes=0,bossStun=0,selfDisabled=0;
  for(let i=0;i<steps(METHOD.seconds);i++){
    s.events=[];E.step(s,DT);ripostes+=s.events.filter(e=>e.type==='crystalRiposte').length;
    if(boss.statusEffects.some(x=>x.type==='stun'&&x.owner==='crystal_dancer'&&x.until>s.time+1e-9))bossStun+=DT;
    if(u.disabled>0)selfDisabled+=DT;
  }
  // Damage of one riposte through the same stunUnit() path the boss pattern calls.
  const probe=arena(h,'max',{chapter:1,boss:true,events:false}),target=probe.s.enemies.find(e=>e.boss),before=damageBy(probe.s,h.id);
  E.stunUnit(probe.s,probe.s.board.indexOf(probe.u),2,{boss:target});
  return {kind:'riposte',boss:boss.boss,ripostes,bossStun,selfDisabled,damagePerRiposte:damageBy(probe.s,h.id)-before};
}
function measureEvent(h,key,prepared){
  if(h.id==='mimic')return measureMimicEconomy(h,key);
  if(h.id==='marshmallow')return measureMarshmallowMerge(key,prepared);
  if(h.id==='crystal_dancer'&&key==='max')return measureRiposte(h);
  if((h.id==='silent_librarian'||h.id==='blessing_tail')&&key==='max')return prepared;
  return null;
}

export function measureHero(h,key='representative'){
  const {prepared,...personal}=measurePersonal(h,key),team=measureTeam(h,key),condition=CONDITIONS[h.id],event=measureEvent(h,key,prepared);
  return {id:h.id,key,condition:condition?.[key]||'기본 전투 조건',...personal,team,event,economy:{gold:event?.kind==='kill'?event.gold:0}};
}

const round=value=>typeof value==='number'?Number(value.toFixed(3)):Array.isArray(value)?value.map(round):value&&typeof value==='object'?Object.fromEntries(Object.entries(value).map(([k,v])=>[k,round(v)])):value;

export function buildEvidence(){
  const rows=HEROES.map(h=>{
    const isNew=EXPANSION.has(h.id),measured=isNew?STATES:['representative'];
    const measurements=Object.fromEntries(measured.map(key=>[key,measureHero(h,key)]));
    const states=STATES.filter(key=>measurements[key]),any=test=>states.some(key=>test(measurements[key]));
    const applied=part=>[...new Set(states.flatMap(key=>measurements[key].applied[part]))].sort((a,b)=>statusOrder.indexOf(a)-statusOrder.indexOf(b)).map(t=>STATUS_NAMES[t]);
    // Support, protection and push are read from the measurements, not the text.
    const measuredTags=part=>part==='trait'?[any(m=>m.team.placement>.001)&&'지원',any(m=>m.team.protection>.001)&&'보호',any(m=>m.basicControl.push>0)&&'밀치기'].filter(Boolean):[any(m=>m.team.skillWindow>.001)&&'지원',any(m=>m.team.skillProtection>.001)&&'보호',any(m=>m.skill.control.push>0)&&'밀치기'].filter(Boolean);
    return {hero:{id:h.id,name:h.name,rarity:h.rarity,shape:h.shape,color:h.color,damage:h.damage,interval:h.interval,range:h.range,radius:h.radius,trait:h.trait,skill:h.skill,skillTags:skillTags(h),traitUtility:[...applied('trait'),...measuredTags('trait'),...utilityTags(h,'trait')],skillUtility:[...applied('skill'),...measuredTags('skill'),...utilityTags(h,'skill')],traitUnique:uniqueFor(h.id,'trait'),skillUnique:uniqueFor(h.id,'skill'),skillUnmeasured:UNMEASURED_SKILL[h.id]||null,new:isNew,hidden:!!h.hidden},measurements};
  });
  // Peers are re-measured in the subject's representative enemy-status environment so a status-dependent
  // peer (e.g. Red Dragon on burning targets) is not compared against a buffed subject in a bare arena.
  const cache=new Map();
  const peerAt=(id,statuses)=>{const key=`${id}|${[...statuses].sort().join('+')}`;if(!cache.has(key)){const {prepared,...m}=measurePersonal(HERO[id],'representative',{statuses,events:false});cache.set(key,m);}return cache.get(key);};
  const comparisons=rows.map(row=>compareRow(row,rows,{budgets:RARITY_BUDGET,environment:statusesFor(row.hero.id,'representative'),fullEnvironment:FULL_ENVIRONMENT,peerAt}));
  return round({version:2,source:SOURCE_REF,generatedAt:'2026-12-01',method:{...METHOD,budgets:RARITY_BUDGET,states:STATES,axes:AXES,
    dominance:'완전 상위호환: 같은 평타 형태 또는 같은 필살기 계열에서 등급 예산으로 나눈 주 축이 5% 이상 높고, 사거리·반경과 제어·지원·보호·경제·대가 축이 모두 같거나 나으며, 비교 대상의 효용·고유 효과를 모두 가질 때. 이 조건이 대상의 대표 적 상태, 조건 꺼짐, 디버프 7종 세 환경 모두에서 성립해야 한다. 열세 축은 등급 보정 없는 실제 수치로 본다. 주 축만 높으면 예산 우위로, 낮은 등급이 같은 역할(효용·고유 효과 포함)에서 실제 주 축 수치로 앞서면 등급 역전으로 따로 분류한다.',
    limits:['기존 42명은 조건 모델 없이 대표 상태 하나만 측정한다. 비교할 때는 대상의 적 상태 환경을 맞춰 다시 잰다.','팀 지원은 4인 표본의 공격력·공속 효과와 기절 보호만 잰다. 반향·즉발 피해 같은 다른 팀 효과는 효용 태그로만 비교한다.','경제는 미믹의 처치 골드만 측정한다. 다른 동료의 골드·소환·연계처럼 측정 축 밖의 효과는 고유 효과 표(src/mechanics.js)로 비교한다.','토피애플·미라클라바·루미 필살기는 멈춘 표적 측정으로 가치를 낼 수 없어 필살기 판정에서 뺀다.','실피드 최대 조건의 4초 연장은 처치로 쌓지 않고 상한값을 설정한다.','치명타·유물·훈련·성급은 제외한 1성 기준이다.']},
    roster:{total:HEROES.length,expansion:EXPECTED_EXPANSION_IDS.length},conditions:CONDITIONS,rows,comparisons});
}
