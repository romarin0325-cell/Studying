import {HEROES,HERO,DEFAULT_DECK} from '../content.js';
import {MIRACLE_FORMS} from '../new-companions.js';
import * as E from '../combat/engine.js';
import {battleMeta} from '../battle.js';
import {critStats,combatPower} from '../economy.js';
import {EXPANSION_IDS} from '../expansion-companions.js';
// Expansion lab (defense_expansion/): the original lab's screen and measurement, plus the conditions the sixteen
// card companions need. Every condition below runs the real engine rule it measures (merge, aura, stored treasure, boss stun).
export const expansionIds=new Set(EXPANSION_IDS);
export const shapes={single:'단일',splash:'범위',pulse:'주변 범위',beam:'관통',cross:'십자 관통',chain:'연쇄',bounce:'도탄',zone:'장판'};
export const roster=[...HEROES,...Object.entries(MIRACLE_FORMS).filter(([id])=>id!=='miracle_larva').map(([id,f])=>({...HERO.miracle_larva,...f,id,owner:'miracle_larva'}))];
export const effects=['감속','노출','기절','빙결','성광','중독','화상','침묵'];
export function tags(h){const text=h.trait.text+' '+h.skill.text;return effects.filter(t=>text.includes(t)||t==='중독'&&/독 \d|독이|독 피해/.test(text)||t==='화상'&&/불태|불타|불타는/.test(text)||t==='빙결'&&/얼리|얼어|얼립/.test(text)||t==='성광'&&h.trait.type==='battery');}
export function skillType(h){const t=h.skill.type;if(['echo','haste','awaken','march','harmony','gift','lemonade','miracle_eclose','miracle_proof'].includes(t))return '보조';if(['fox_judgment','heartbreaker'].includes(t))return '다중';if(['execute','royal','starfall','mirror'].includes(t))return '단일';if(['dragon','deathhand','armageddon','crush','singularity','applebomb','ultimate_breath','blazing_seal','dark_fantasy','skull_breath','experiment','marshmallow_bomb'].includes(t))return '범위';return '전체';}
export const conditionDefaults={coreNear:false,coreCrisis:false,auroraEven:false,normalDeck:false,lightningTeam:false,rabbitTeam:false,powerAura:false,speedAura:false,harmonyTeam:false,falseCinderella:false,supportTeam:false,goldOpening:false,appleApproach:false,prism:false,heroMax:false,victoriaCommand:false,madAura:false,adjacentAlly:false,sameRarity:false,teamBuffs:false,mergeEvent:false,sunBless:false,gale:false,mimicTreasure:false,mimicLate:false,bossStun:false,age:1,joker:0,gold:200,gauge:120};
const nativeConditions={
 gold_dragon:{goldOpening:true},zeke:{coreNear:true,coreCrisis:true},aurora:{auroraEven:true},underdog:{normalDeck:true},lightning_sage:{lightningTeam:true},night_rabbit:{rabbitTeam:true},sunflower:{sun:3},star_boy:{age:0},time_ruler:{age:2},behemoth:{powerAura:true,speedAura:true},harmonious:{harmonyTeam:true},time_magician:{supportTeam:true},doom:{gold:240},cinderella:{falseCinderella:false},joker:{joker:5},toffee_apple:{appleApproach:true},
 sylphid:{gale:true},gumiho:{sameRarity:true},dainichi_nyorai:{teamBuffs:true},blessing_tail:{mergeEvent:true},silent_librarian:{mergeEvent:true},marshmallow:{mergeEvent:true},mimic:{mimicLate:true},crystal_dancer:{boss:true,bossStun:true},
};
// What a fixed-target damage run cannot value. Shown in each row's details, never added to DPS.
export const unmeasured={
 mimic:'웨이브 클리어로 얻은 보물 1스택, 또는 장기전 후반의 12스택에서 공격력과 필살기 골드를 봅니다. 골드는 따로 표시합니다. 대표 조건은 12스택입니다.',
 mad_scientist:'"매드사이언티스트 인접" 조건은 받는 동료의 공격력과 공격 속도를 높이고 그 유닛을 침묵시킵니다.',
 victoria:'대열 지휘 오라는 받는 동료 쪽에서 "빅토리아 행·열 지휘" 조건으로 봅니다.',
 skull_dragon:'측정 칸에 혼자 있으면 고립 강화가 켜집니다. "인접 동료 1명"으로 해제 상태를 봅니다. 필살기 뒤에는 시전자와 모든 동료가 10초간 침묵합니다.',
 crystal_dancer:'보스 기절 반격은 "보스 기절 공격" 조건(보스 표적)에서 실제 기절 판정으로 실행합니다.',
 archangel:'성광이 있는 적에게만 1.5배이므로 "성광" 적 상태로 봅니다. 성역의 기절·저주·침묵 해제는 별도 효과입니다.',
 sakura:'폭염부의 기절은 피해에 넣지 않습니다.',
 succubus:'4번째 공격의 기절·감속은 피해에 넣지 않습니다.',
 silent_librarian:'노출로 늘어나는 다른 동료의 피해는 넣지 않습니다. 합성 노출은 "합성 1회" 조건으로 봅니다.',
 blessing_tail:'합성 성광은 "합성 1회" 조건으로 봅니다.',
 marshmallow:'"합성 1회"로 달콤한 햇살을 발동합니다. 치명타 피해 증가는 "치명타"를 켜면 측정됩니다.',
 sylphid:'"질풍" 조건에서 템페스트크로의 배율이 두 배가 됩니다. 팀 치명타 확률 증가는 "치명타"를 켜면 측정됩니다.',
 gumiho:'여우불 9발은 시드에 따라 표적이 달라지며 한 발마다 반경 30의 적 모두에게 적중합니다. 동일 등급 편성은 "동일 등급 편성" 조건입니다.',
};
export function baselineOptions(o){return {...o,...conditionDefaults,low:false,slow:false,burn:false,divine:false,poison:false,exposure:false,stun:false,freeze:false,sun:0};}
export function sortRows(rows,key){return [...rows].sort((a,b)=>key==='name'?a.h.name.localeCompare(b.h.name,'ko'):key==='normal'?b.normal.dps-a.normal.dps:key==='normalSkill'?b.normal.skillDamage-a.normal.skillDamage:(b.r[key]??0)-(a.r[key]??0));}
export const defaults={...conditionDefaults,rank:1,training:0,enhance:0,rose:0,critBed:0,critDamageBed:0,critical:false,targets:5,seconds:20,boss:false,low:false,slow:false,burn:false,divine:false,poison:false,exposure:false,stun:false,freeze:false,sun:0};
export function arena(h,opt={},draft={}){
 const o={...defaults,...opt,...(opt.heroMax?nativeConditions[h.id]||{}:{})},id=h.owner||h.id;
 const normalPool=HEROES.filter(x=>x.rarity==='C'&&!x.hidden).map(x=>x.id);
 const samePool=HEROES.filter(x=>x.rarity===HERO[id].rarity&&!x.hidden&&x.id!==id).map(x=>x.id);
 const deck=[id,...(o.normalDeck?normalPool:o.sameRarity?samePool:[...new Set(['great_detective',...DEFAULT_DECK])]).filter(x=>x!==id)].slice(0,5);
 const beds={rose:o.rose,crit:o.critBed,critDamage:o.critDamageBed},entry={owned:true,enhance:o.enhance};
 const profile={beds,heroes:Object.fromEntries(deck.map(hero=>[hero,hero===id?entry:{owned:true,enhance:0}]))};
 const meta=battleMeta(profile,deck);meta[id].power*=draft.power||1;
 const s=E.newRun({deck,chapter:2,seed:20261026,crit:o.critical?critStats(beds,Infinity):null,artifacts:o.prism?['prism']:[],meta});
 const index=o.coreNear?10:o.harmonyTeam||o.supportTeam?7:2;
 const u={...s.board.find(Boolean),uid:1000,hero:id,rank:o.rank,form:h.owner?h.id:undefined,cooldown:0,windup:0,target:null,attacks:0,born:-10,birthWave:2-o.age,disabled:0,invincible:0};
 s.board.fill(null);s.board[index]=u;s.wave=2;if(id==='gold_dragon')s.waveTime=o.goldOpening?0:11;s.health=o.coreCrisis?9:20;s.gold=o.gold;s.jokerColor=o.joker===5?'chaos':E.JOKER.colors[o.joker]||'red';s.jokerSeen=o.joker===5?E.JOKER.all:1|(1<<Math.max(0,E.JOKER.colors.indexOf(s.jokerColor)));s.upgrades[id]=o.training;s.sunlight=o.sun;
 const helpers=[];
 const addHelper=(hero,cell,extra={})=>{if(cell===undefined||s.board[cell])return;const ally={...u,hero,form:undefined,uid:(s.nextId++)+2000,cooldown:1e8,windup:0,target:null,attacks:0,...extra};s.board[cell]=ally;helpers.push(ally);s.upgrades[hero]??=0;s.meta[hero]??={power:1,special:1};};
 if(o.auroraEven&&id==='aurora')addHelper(id,24);
 if(o.lightningTeam&&id==='lightning_sage'){for(const cell of [1,6,11])addHelper(id,cell);}
 if(o.rabbitTeam&&id==='night_rabbit'){addHelper('snow_rabbit',24);addHelper('silver_rabbit',23);}
 if(o.falseCinderella&&id==='cinderella')addHelper(id,24,{uid:u.uid-1});
 if(o.harmonyTeam&&id==='harmonious')E.neighbors(index).forEach((cell,i)=>addHelper(['star_boy','queen','snow_rabbit','silver_rabbit'][i],cell));
 if(o.supportTeam&&id==='time_magician')E.neighbors(index).forEach((cell,i)=>addHelper(['star_boy','queen','snow_rabbit','silver_rabbit'][i],cell));
 const adjacent=E.neighbors(index);
 if(o.powerAura)addHelper('ancient_dragon',adjacent.find(cell=>!s.board[cell]));
 if(o.speedAura)addHelper('siren',adjacent.find(cell=>!s.board[cell]));
 // Expansion placement: Victoria on the same row or column (never adjacent), a scientist or a plain ally on a free side.
 // Victoria and the scientist join the deck as in a real run.
 const deckHelper=hero=>{if(!s.deck.includes(hero))s.deck=[...s.deck,hero];};
 if(o.victoriaCommand&&id!=='victoria')deckHelper('victoria');
 if(o.madAura&&id!=='mad_scientist')deckHelper('mad_scientist');
 if(o.victoriaCommand&&id!=='victoria')addHelper('victoria',Array.from({length:25},(_,cell)=>cell).find(cell=>cell!==index&&!s.board[cell]&&!adjacent.includes(cell)&&(Math.floor(cell/5)===Math.floor(index/5)||cell%5===index%5)));
 if(o.madAura&&id!=='mad_scientist')addHelper('mad_scientist',adjacent.find(cell=>!s.board[cell]));
 if(o.adjacentAlly)addHelper('snow_rabbit',adjacent.find(cell=>!s.board[cell]));
 // Dainichi counts buff kinds; the buffs are kept with a vanishing effect so only the count changes the result.
 if(o.teamBuffs)for(const buff of E.TEAM_STAT_BUFFS.slice(0,3)){s.buffs[buff]=99;s.buffTotals[buff]=99;s.buffScale[buff]=1e-9;}
 if(o.sunBless)s.buffs.sunBless=E.EXPANSION_RULES.marshmallow.mergeSeconds;
 delete s.buffs.gale;delete s.buffTotals.gale;
 if(o.gale)s.buffs.gale=E.skillDuration(s,E.EXPANSION_RULES.sylphid.galeSeconds*E.special(s,'sylphid'),'gale');
 if(id==='mimic')s.mimicTreasure=o.mimicLate?12:o.mimicTreasure?1:0;
 s.queue=Array.from({length:o.targets},()=>({kind:(o.boss||h.id==='storm_sage')?'boss':'grunt',hp:1e12}));
 for(let i=0,n=s.queue.length;i<n;i++){s.spawnIn=0;E.step(s,.001);}
 s.queue=[{kind:'grunt',hp:1e12}];s.spawnIn=1e8;s.events=[];s.shots=[];s.stats.damage=0;s.stats.byHero={};
 s.enemies.forEach((e,i)=>{Object.assign(e,{progress:(o.coreNear?1925:284)+(i-(o.targets-1)/2)*24,speed:0,skillIn:1e8,hp:1e12,maxHp:o.low?4e12:1e12});
 const add=(type,amount,power=0)=>e.statusEffects.push({type,amount,power,until:1e6,source:'lab:'+type,owner:'lab'});
 if(o.burn)add('burn',.001);if(o.divine)add('divine',3);if(o.poison){add('poison',20,E.power(s,u));e.statusEffects.at(-1).until=s.time+12;}if(o.exposure)add('exposure',.35);if(o.stun)add('stun',1);if(o.freeze)add('freeze',1);if(o.slow)e.slowEffects.push({source:'lab',owner:'lab',amount:.35,until:1e6});
 E.statusState(s,e);});
 // A real merge into the measured cell (merge effects such as divine, exposure, poison or sun blessing),
 // then the measured unit goes back so every row stays at the selected rank.
 let merge=null;
 if(o.mergeEvent){const twin=[3,1,8,6,0,4].find(cell=>cell!==index&&!s.board[cell]);if(twin!==undefined){s.board[twin]={...u,uid:s.nextId++};const merged=E.move(s,twin,index);merge={merged:s.board[index]?.rank===u.rank+1,result:merged};s.board[index]=u;s.board[twin]=null;}}
 s.events=[];s.shots=[];s.stats.damage=0;s.stats.byHero={};
 u.cooldown=0;u.windup=0;u.target=null;u.attacks=0;
 return {s,u,o,h,draft,index,helpers,merge,incomeStart:{...s.stats.income},stunAt:0};
}
export function advance(a,dt){
 const count=a.u.attacks;
 // Explicit contact fixture: one target approaches the first random apple.
 if(a.o.appleApproach&&a.s.bombs.length){const bomb=a.s.bombs[0],contact=Math.max(0,bomb.progress-E.APPLEBOMB.trigger/2),first=a.s.enemies.find(e=>e.hp>0);if(first){const shift=contact-first.progress;for(const e of a.s.enemies)if(e.hp>0)e.progress=Math.max(0,Math.min(E.PATH_LENGTH,e.progress+shift));}}
 // Boss stun fixture: every 10 seconds the first living boss stuns the measured unit for 2 seconds through the
 // engine's own stunUnit (wards, immunities and Crystal Dancer's riposte apply).
 if(a.o.bossStun&&a.s.time+1e-9>=a.stunAt){const boss=a.s.enemies.find(e=>e.boss&&e.hp>0);a.stunAt+=10;if(boss)E.stunUnit(a.s,a.index,2,{boss});}
 E.step(a.s,dt);if(a.draft.interval&&a.u.attacks!==count)a.u.cooldown=Math.max(.02,a.draft.interval-.13);
}
export function castArena(a){const {s,h}=a;s.gauge=h.skill.type==='starfall'?a.o.gauge:E.skillCost(s,h.owner||h.id);return E.cast(s,h.owner||h.id);}
// Gold a hero's own effect produced during the run: every income source except ordinary kill bounty and wave pay.
const heroGold=a=>Object.entries(a.s.stats.income).filter(([source])=>source!=='격파'&&source!=='웨이브').reduce((n,[source,v])=>n+v-(a.incomeStart[source]||0),0);
export function measure(h,opt={},draft={}){
 const a=arena(h,opt,draft),stats=E.combatStats(a.s,a.u,a.index,true),preview=E.castPreview(a.s,h.owner||h.id);
 const run=(cast,isolated=false)=>{const b=arena(h,opt,draft);let immediate=0,ok={ok:true};if(cast){const before=b.s.stats.damage;ok=castArena(b);immediate=b.s.stats.damage-before;}for(let t=0;t<b.o.seconds;t+=.05){if(isolated)for(const unit of b.s.board)if(unit){unit.cooldown=1e8;unit.windup=0;}advance(b,.05);}const damage=Object.entries(b.s.stats.byHero).filter(([id])=>id!=='lab').reduce((n,[,d])=>n+d,0);return {damage,immediate,ok,gold:heroGold(b)};};
 const normal=run(false),skill=run(true),isolated=run(true,true),merge=a.merge,cost=draft.cost||E.skillCost(a.s,h.owner||h.id),gain=skill.damage-normal.damage;
 return {base:h.damage,combatPower:combatPower(h.owner||h.id,{owned:true,enhance:a.o.enhance},{rose:a.o.rose}),power:stats.damage,interval:draft.interval||stats.interval,dps:normal.damage/a.o.seconds,direct:stats.damage/stats.interval,skill:skill.immediate,skillDamage:isolated.damage,gain,conditions:a.o,conditionNote:'개인 적중·주기·형태 효과는 실제 엔진에 포함',value:gain/(h.skill.type==='starfall'?a.o.gauge:cost)*100,cost,preview,bonuses:stats.bonuses,ok:skill.ok.ok,reason:skill.ok.ok?'':skill.ok.reason||'',gold:normal.gold,skillGold:skill.ok.ok?skill.gold-normal.gold:0,merge,expansion:expansionIds.has(h.owner||h.id),unmeasured:unmeasured[h.owner||h.id]||''};
}
