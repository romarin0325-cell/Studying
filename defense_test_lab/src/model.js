import {HEROES,HERO,DEFAULT_DECK,battleMeta,Engine as E,EXPECTED_EXPANSION_IDS,SOURCE_REF} from './test-game-adapter.js';

export {HEROES,EXPECTED_EXPANSION_IDS,SOURCE_REF};
export const RARITY_BUDGET=Object.freeze({C:1,R:1.1,SR:1.25,UR:1.5});
export const SHAPES=Object.freeze({single:'단일',splash:'범위',pulse:'주변 범위',beam:'관통',cross:'십자 관통',chain:'연쇄',bounce:'도탄',zone:'장판',cleave:'부채꼴'});
const STATUS_NAMES=['화상','성광','중독','감속','기절','노출','빙결'];
const SUPPORT_TYPES=new Set(['echo','haste','awaken','march','harmony','gift','lemonade','miracle_eclose','goddess','miracle_proof','sanctuary']);
const SINGLE_TYPES=new Set(['execute','royal','starfall','mirror']);
const AREA_TYPES=new Set(['dragon','deathhand','armageddon','crush','singularity','applebomb','ultimate_breath','blazing_seal','dark_fantasy','skull_breath','experiment','marshmallow_bomb','treasure_bite']);
const MULTI_TYPES=new Set(['fox_judgment','heartbreaker']);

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

export function utilityTags(h,part='all'){
  const text=part==='trait'?h.trait.text:part==='skill'?h.skill.text:`${h.trait.text} ${h.skill.text}`;
  const tags=STATUS_NAMES.filter(x=>text.includes(x));
  for(const [name,re] of Object.entries({지원:/(?:다른|모든|인접한?|같은 행과 열의 다른) 동료.*(?:공격력|공격 속도|공격속도)|아군.*강화/,경제:/골드|유료 소환|무료 소환|적당 \d+G/,합성:/합성/,보호:/무적|회복|기절.*무시/,밀치기:/밀쳐|경로 뒤/,반격:/반격|되돌려/,처형:/체력.*이하|즉사/,관통:/관통/}))if(re.test(text))tags.push(name);
  return [...new Set(tags)];
}

export const CONDITIONS=Object.freeze({
  ancient_soul:{kind:'상태 조합',off:'표적 디버프 없음',representative:'화상+성광 2종',max:'7종 디버프',note:'평타는 스스로 두 상태를 묻힌 뒤 강화, 필살기는 종류당 +1.5배'},
  victoria:{kind:'배치·지연',off:'대열 수혜 0명',representative:'행·열 수혜 3명, 5초 차지',max:'행·열 수혜 4명, 5초 차지',note:'본인 DPS와 팀 기여를 분리'},
  deep_lord:{kind:'상태 개수',off:'디버프 0종',representative:'디버프 3종',max:'7종 디버프',note:'3종부터 평타 +75%, 필살기 3→9배·밀치기·기절'},
  sakura:{kind:'주기·상태 조합',off:'초기 상태 없음',representative:'화상+성광 표적',max:'화상+성광·밀집 5기',note:'4번째 평타의 반경 90 부적과 필살기 기절'},
  dainichi_nyorai:{kind:'강화 개수',off:'아군 강화 0종',representative:'강화 3종+성광',max:'강화 5종+성광',note:'평타 최대 +40%, 필살기는 강화 소비 후 대지의 축복'},
  gumiho:{kind:'편성·상태 조합',off:'혼합 등급·상태 없음',representative:'동일 등급+화상',max:'동일 등급+화상+성광',note:'동일 등급 편성은 공격력 +100%'},
  archangel:{kind:'상태·지원',off:'성광 없음',representative:'인접 3명·성역',max:'인접 4명·성역',note:'기절 회복과 1회 방호는 피해와 별도'},
  sylphid:{kind:'시간 창',off:'개전 10초 이후',representative:'개전 10초',max:'개전 연장 4초+질풍',note:'짧은 웨이브 평균과 지속전 평균을 구분'},
  succubus:{kind:'주기·선행 제어',off:'감속 없음',representative:'감속 표적',max:'감속·밀집 5기',note:'4번째 평타 밀치기, 감속 중 필살기 기절'},
  skull_dragon:{kind:'배치·자기 대가',off:'인접 동료 있음',representative:'고립',max:'고립·밀집 5기',note:'고립 +80%와 필살기 뒤 3초 자기 기절'},
  mad_scientist:{kind:'배치·선행 제어',off:'인접·제어 없음',representative:'인접 3명·감속 표적',max:'인접 4명·기절 표적',note:'본인 화력과 인접 오라를 분리'},
  crystal_dancer:{kind:'반응·선행 제어',off:'기절 없음',representative:'기절 표적',max:'보스 기절 반격+기절 표적',note:'보스 반격은 10초마다 1회'},
  blessing_tail:{kind:'상태·합성 사건',off:'성광 없음',representative:'성광 표적',max:'성광+합성 발동',note:'합성 성광은 피해와 별도'},
  marshmallow:{kind:'합성 확률',off:'합성 없음',representative:'합성 기대값 50%',max:'태양의 축복 발동',note:'8초 팀 공속 +20%의 확률 기대값'},
  mimic:{kind:'처치 경제',off:'처치 불가',representative:'평타 처치 5기',max:'필살기 처치 5기',note:'평타 웨이브 10G 상한, 필살기 적당 2G'},
  silent_librarian:{kind:'주기·합성 사건',off:'노출 없음',representative:'노출 표적',max:'노출+합성 파동',note:'5번째 평타 노출, 합성 반경 피해'},
});

const fiveSameRarity=h=>HEROES.filter(x=>x.rarity===h.rarity&&!x.hidden).slice(0,5).map(x=>x.id);
const helperIds=['zeke','snow_rabbit','luna','red_dragon'];
function addHelper(a,hero,cell){
  if(a.s.board[cell])return;
  const ally={...a.u,hero,uid:a.s.nextId++,cooldown:1e8,windup:0,target:null,attacks:0,born:-10,birthWave:1,disabled:0};
  a.s.board[cell]=ally;a.s.meta[hero]??={power:1,special:1};a.s.upgrades[hero]??=0;
}
function addStatus(a,type){
  for(const e of a.s.enemies){
    if(type==='slow')e.slowEffects.push({source:'lab:slow',owner:null,amount:.35,until:1e6});
    else e.statusEffects.push({type,amount:type==='poison'?20:type==='exposure'?.15:1,until:1e6,source:'lab:'+type,owner:null,...(type==='poison'?{power:E.power(a.s,a.u)}:{})});
    E.statusState(a.s,e);
  }
}
function statusesFor(id,key){
  if(key==='off')return [];
  if(key==='max'&&['ancient_soul','deep_lord'].includes(id))return ['burn','divine','poison','slow','stun','exposure','freeze'];
  if(['ancient_soul','sakura','gumiho'].includes(id))return key==='max'?['burn','divine']:id==='gumiho'?['burn']:['burn','divine'];
  if(id==='deep_lord')return ['burn','divine','slow'];
  if(id==='dainichi_nyorai'||id==='blessing_tail')return ['divine'];
  if(id==='succubus'||id==='mad_scientist')return [key==='max'?'stun':'slow'];
  if(id==='crystal_dancer')return ['stun'];
  if(id==='silent_librarian')return ['exposure'];
  return [];
}

export function arena(h,key='off',{targets=5,seconds=20}={}){
  let deck=[h.id,...DEFAULT_DECK.filter(id=>id!==h.id)].slice(0,5);
  if(h.id==='gumiho'&&key!=='off')deck=fiveSameRarity(h);
  const profile={beds:{rose:0,crit:0,critDamage:0},heroes:Object.fromEntries(deck.map(id=>[id,{owned:true,enhance:0}]))};
  const meta=battleMeta(profile,deck),s=E.newRun({deck,chapter:2,seed:20261130,crit:null,meta});
  const u={...s.board.find(Boolean),uid:1000,hero:h.id,rank:1,form:undefined,cooldown:0,windup:0,target:null,attacks:0,born:-10,birthWave:1,disabled:0,invincible:0};
  s.board.fill(null);s.board[2]=u;s.wave=2;s.waveTime=11;s.gold=200;s.gauge=120;s.upgrades[h.id]=0;s.meta[h.id]??={power:1,special:1};
  if(h.id==='sylphid'&&key!=='off'){s.waveTime=0;s.sylphidExtension=key==='max'?4:0;if(key==='max')s.buffs.gale=99;}
  if(h.id==='skull_dragon'&&key==='off')addHelper({s,u},'snow_rabbit',1);
  if(h.id==='dainichi_nyorai'&&key!=='off')for(const buff of E.TEAM_STAT_BUFFS.slice(0,key==='max'?5:3))s.buffs[buff]=99;
  s.queue=Array.from({length:targets},()=>({kind:'grunt',hp:1e12}));
  for(let i=0;i<targets;i++){s.spawnIn=0;E.step(s,.001);}
  s.queue=[];s.spawnIn=1e8;s.events=[];s.shots=[];s.stats.damage=0;s.stats.byHero={};
  s.enemies.forEach((e,i)=>Object.assign(e,{progress:284+(i-(targets-1)/2)*24,speed:0,skillIn:1e8,hp:1e12,maxHp:1e12}));
  const a={s,u,h,key,seconds};for(const type of statusesFor(h.id,key))addStatus(a,type);
  u.cooldown=0;u.windup=0;u.target=null;u.attacks=0;return a;
}
function damageBy(s,id){return s.stats.byHero?.[id]||0;}
function run(a,cast=false){
  const before=damageBy(a.s,a.h.id);let castResult={ok:true};
  if(cast){a.s.gauge=120;castResult=E.cast(a.s,a.h.id);}
  for(let t=0;t<a.seconds;t+=.05)E.step(a.s,.05);
  return {damage:damageBy(a.s,a.h.id)-before,castResult};
}
function teamFixture(id,key){
  const h=HERO[id],a=arena(h,key,{targets:5,seconds:20}),cells=[2,7,11,13];
  a.s.board[2]=null;a.s.board[12]=a.u;
  helperIds.forEach((hero,i)=>addHelper(a,hero,cells[i]));a.s.deck=[id,...helperIds];
  const sum=()=>cells.reduce((n,cell)=>{const u=a.s.board[cell],st=E.combatStats(a.s,u,cell);return n+st.damage/st.interval;},0);
  const active=sum();a.u.cursed=true;const without=sum();a.u.cursed=false;
  let skill=0,delay=0;
  if(['victoria','archangel','dainichi_nyorai'].includes(id)){
    const before=sum();a.s.gauge=120;E.cast(a.s,id);delay=id==='victoria'?5.05:.05;for(let t=0;t<delay;t+=.05)E.step(a.s,.05);skill=before?sum()/before-1:0;
  }
  return {placement:without?active/without-1:0,skill,delay};
}

export function measureHero(h,key='representative'){
  const directArena=arena(h,key),stats=E.combatStats(directArena.s,directArena.u,2,true),normal=run(arena(h,key),false),skilled=run(arena(h,key),true);
  const team=['victoria','mad_scientist','archangel','dainichi_nyorai'].includes(h.id)?teamFixture(h.id,key):{placement:0,skill:0,delay:0};
  const condition=CONDITIONS[h.id];
  return {id:h.id,key,directDps:stats.damage/stats.interval,normalDps:normal.damage/20,skillGain:skilled.castResult.ok?Math.max(0,skilled.damage-normal.damage):0,skillValue:skilled.castResult.ok?Math.max(0,skilled.damage-normal.damage)/(h.skill.cost||1)*100:0,range:h.range,radius:h.radius,team,bonuses:stats.bonuses,condition:condition?.[key]||'기본 전투 조건'};
}

export function buildEvidence(){
  const expansion=new Set(EXPECTED_EXPANSION_IDS),rows=HEROES.map(h=>({hero:{id:h.id,name:h.name,rarity:h.rarity,shape:h.shape,damage:h.damage,interval:h.interval,range:h.range,radius:h.radius,trait:h.trait,skill:h.skill,skillTags:skillTags(h),traitUtility:utilityTags(h,'trait'),skillUtility:utilityTags(h,'skill'),new:expansion.has(h.id)},measurements:Object.fromEntries(['off','representative','max'].map(key=>[key,measureHero(h,key)]))}));
  const comparisons=[];
  for(const row of rows.filter(r=>r.hero.new)){
    const rep=row.measurements.representative,budget=RARITY_BUDGET[row.hero.rarity];
    const attackPeers=rows.filter(p=>p.hero.id!==row.hero.id&&p.hero.shape===row.hero.shape).map(p=>({id:p.hero.id,name:p.hero.name,rarity:p.hero.rarity,value:p.measurements.representative.normalDps/RARITY_BUDGET[p.hero.rarity],raw:p.measurements.representative.normalDps,utility:p.hero.traitUtility})).sort((a,b)=>b.value-a.value);
    const primary=row.hero.skillTags.find(t=>['단일','범위','다중','전체','보조'].includes(t));
    const skillPeers=rows.filter(p=>p.hero.id!==row.hero.id&&p.hero.skillTags.includes(primary)).map(p=>({id:p.hero.id,name:p.hero.name,rarity:p.hero.rarity,value:p.measurements.representative.skillValue/RARITY_BUDGET[p.hero.rarity],raw:p.measurements.representative.skillValue,utility:p.hero.skillUtility})).sort((a,b)=>b.value-a.value);
    const attackDominates=attackPeers.filter(p=>rep.normalDps/budget>p.value*1.05&&p.utility.every(t=>row.hero.traitUtility.includes(t)));
    const skillDominates=skillPeers.filter(p=>rep.skillValue/budget>p.value*1.05&&p.utility.every(t=>row.hero.skillUtility.includes(t)));
    comparisons.push({id:row.hero.id,attackPeers,skillPeers,attackDominates,skillDominates,primarySkill:primary});
  }
  return {version:1,source:SOURCE_REF,generatedAt:'2026-11-30',method:{rank:1,targets:5,seconds:20,critical:false,budgets:RARITY_BUDGET,states:['off','representative','max'],dominance:'등급 예산 정규화 후 5% 이상 우위이며 비교 대상의 해당 파트 효용 태그를 모두 포함할 때 상위호환 위험'},roster:{total:HEROES.length,expansion:EXPECTED_EXPANSION_IDS.length},conditions:CONDITIONS,rows,comparisons};
}
