import {PREVIOUS_MAIN_STAGES,MAIN_STAGES} from '../content.js';
import {STAGE_REV,REVISION2_STAGES,REVISION3_STAGES,migratedStage,migratedRevision2Stage,revision2Position,migratedRevision3Stage,revision3Position,revision3Gate} from './stages.js';
import {HEROES,ARTIFACTS,TUNING,TIERS,CHALLENGE_WAVES,INTRO_STAGES} from '../content.js';
import {calendar,relicLevel,collectionBonus,levelCost,HOUR} from '../economy.js';
import {battleMeta,captureBattle} from '../battle.js';
import {betterRecord,WEEKLY_ENTRIES} from '../monthly.js';
import {MEMORIAL_STORIES} from '../memorial.js';
import {BOND_MAX} from '../bond.js';
import {entry,freshFtue,freshBeginner,freshStudy,PROFILE_REVISION} from './defaults.js';

// Historical formats are handled only at the save boundary. Never call these from gameplay.
const integer=(n,max=Number.MAX_SAFE_INTEGER)=>Number.isSafeInteger(n)&&n>=0&&n<=max;
const legacyLevelCost=level=>Math.ceil(18*1.14**(level-1));
const MEMORIAL_LAYOUT_BEFORE_PASS18=Object.freeze({miracle_larva:6,silver_rabbit:1,night_rabbit:9,guardian:13,santa:9,aurora:1,galaxy_whale:1,cinderella:7,frost_witch:1,behemoth:13,toffee_apple:11,underdog:12,joker:13,sunflower:12,antropy:12,cure_master:12,ash:12,venom:12});

function migrateStudy(p){
  if(p.study===undefined)p.study=freshStudy();
  if(p.study&&typeof p.study==='object'&&p.study.solved===undefined)p.study.solved=[];
}

// Unknown historical payments close the period, preventing a second full reward.
function migrateWeekly(p){
  if(p.weeklyRuns!==undefined)return;p.weeklyRuns=typeof p.weekly==='string'?1:0;p.weeklyBest=null;if(!p.weeklyRuns||p.active?.mode==='weekly')return;
  const r=Array.isArray(p.results)?p.results.find(r=>r?.mode==='weekly'&&integer(r.at)&&calendar(r.at).week===p.weekly):null;
  if(r&&integer(r.round)&&integer(r.reward)&&r.reward>0)p.weeklyBest={round:Math.min(CHALLENGE_WAVES,r.round),won:!!r.won,tier:TIERS[r.tier]?r.tier:'easy',reward:r.reward};
  else p.weeklyRuns=WEEKLY_ENTRIES;
}

function migrateNotices(p){if(!Array.isArray(p.noticeLate))p.noticeLate=[];}

function migrateBasket(p){if(p.basket===undefined)p.basket={at:integer(p.clockAt)?p.clockAt:0,next:0};}

// Old companion training costs become garden investment; refund only the remainder.
function migrateGarden(p){
  if(p.garden!==undefined||p.beds!==undefined||!p.heroes||typeof p.heroes!=='object')return;
  let spent=0;
  for(const e of Object.values(p.heroes))if(e&&Number.isSafeInteger(e.level))for(let l=1;l<e.level;l++){spent+=legacyLevelCost(l);if(!Number.isSafeInteger(spent))throw new Error('Invalid legacy training budget');}
  p.garden=1;while(spent>=levelCost(p.garden)){spent-=levelCost(p.garden);p.garden++;}
  if(Number.isSafeInteger(p.dust))p.dust+=spent;
  for(const e of Object.values(p.heroes))if(e&&Number.isSafeInteger(e.level))e.level=1;
  migrateBeds(p);const a=p.active;
  if(a?.run&&typeof a.run==='string'&&Array.isArray(a.deck)&&a.deck.every(id=>p.heroes[id])){try{const run=JSON.parse(a.run);run.meta=battleMeta(p,a.deck);a.run=JSON.stringify(run);}catch{}}
}

function migrateRelics(p){
  if(p.relicRev!==undefined)return;
  p.relicRev=2;const a=p.active;
  if(a?.run&&typeof a.run==='string'){try{const run=JSON.parse(a.run);run.relicAttack=collectionBonus(p.relics);run.relicLevels=Object.fromEntries((Array.isArray(p.equipped)?p.equipped:[]).map(id=>[id,relicLevel(p.relics?.[id])]));a.run=JSON.stringify(run);}catch{}}
}

function migrateDispatch(p){
  if(!Array.isArray(p.dispatches))return;
  for(const d of p.dispatches)if(d&&integer(d.start)&&integer(d.end)&&d.end-d.start===20*HOUR)d.start=d.end-TUNING.dispatchHours*HOUR;
}

function migratePity(p){
  if(p.pity===undefined)p.pity={normal:0,season:0};
  else if(p.pity&&typeof p.pity==='object'&&!Array.isArray(p.pity)){if(p.pity.normal===undefined)p.pity.normal=0;if(p.pity.season===undefined)p.pity.season=0;}
}

function migrateRelicSnapshot(p){
  const a=p.active;if(!a||typeof a!=='object'||a.relicAttack!==undefined&&a.relicLevels!==undefined)return;
  let run=null;if(typeof a.run==='string'){try{run=JSON.parse(a.run);}catch{}}
  const equipped=a.mode==='twin'?(Array.isArray(a.relics)?a.relics:[]):(Array.isArray(p.equipped)?p.equipped:[]);
  if(a.relicAttack===undefined)a.relicAttack=Number.isFinite(run?.relicAttack)?run.relicAttack:collectionBonus(p.relics);
  if(a.relicLevels===undefined){const from=run?.relicLevels&&typeof run.relicLevels==='object'&&!Array.isArray(run.relicLevels)?run.relicLevels:null;a.relicLevels=Object.fromEntries(equipped.map(id=>[id,from&&Number.isInteger(from[id])?from[id]:relicLevel(p.relics?.[id])]));}
}

// Map the scroll fraction using the old paragraph count, then record the current count.
function migrateMemories(p){
  if(!p.memories||typeof p.memories!=='object'||Array.isArray(p.memories))return;
  for(const [id,m] of Object.entries(p.memories)){
    const story=MEMORIAL_STORIES[id];if(!story||!m||typeof m!=='object'||!Number.isSafeInteger(m.page))continue;
    const now=story.paragraphs.length,was=Number.isSafeInteger(m.of)&&m.of>0?m.of:MEMORIAL_LAYOUT_BEFORE_PASS18[id]??now;
    if(was!==now)m.page=was>1?Math.min(now-1,Math.max(0,Math.round(m.page/(was-1)*(now-1)))):0;
    m.of=now;
  }
}

// Every unlock the account had on the revision 3 route stays open, whichever revision it comes from.
function keepGate(p,stage){if(stage>0)p.stageGate=stage;}
// Before revision 4 a boss rush kept its next boss at five times its health and scaled it down on arrival.
function settleRush(p){
  if(p.active?.mode!=='monthly'||typeof p.active.run!=='string')return;
  try{
    const run=JSON.parse(p.active.run);if(!Array.isArray(run?.queue))return;
    for(const e of run.queue)if(Number.isFinite(e?.hp))e.hp=Math.max(1,Math.round(e.hp*.2));
    p.active.run=JSON.stringify(run);
  }catch{}
}
// Preserve stage difficulty and clear receipts across the authored route revision.
function migrateStages(p){
  if(p.stageRev===undefined){insertIntroStages(p);p.stageRev=1;}
  if(p.stageRev===2)return migrateRoute(p,REVISION2_STAGES,revision2Position,migratedRevision2Stage);
  if(p.stageRev===3)return migrateRoute(p,REVISION3_STAGES,revision3Position,migratedRevision3Stage);
  if(p.stageRev!==1||!integer(p.cleared,PREVIOUS_MAIN_STAGES))return;
  const oldCleared=p.cleared;
  keepGate(p,revision3Gate(0,oldCleared));settleRush(p);
  p.stageRev=STAGE_REV;p.stageLegacyCleared=oldCleared;p.cleared=migratedStage(oldCleared);
  if(Array.isArray(p.perfect))p.perfect=[...new Set(p.perfect.map(migratedStage))];
  if(Array.isArray(p.results))for(const r of p.results)if(r?.mode==='main')r.stage=migratedStage(r.stage);
  const a=p.active;
  if(a?.mode!=='main'||!integer(a.stage,PREVIOUS_MAIN_STAGES)||a.stage<1)return;
  a.legacyMainStage=a.stage;
  // A first-clear attempt stays on the next uncleared stage even when two old stages map to the same stage.
  a.stage=Math.min(MAIN_STAGES,a.stage===oldCleared+1?p.cleared+1:migratedStage(a.stage));
  if(typeof a.run==='string'){
    try{
      const run=JSON.parse(a.run);
      if(run?.chapter===a.legacyMainStage-1){run.chapter=a.stage-1;run.legacyMainStage=a.legacyMainStage;a.run=JSON.stringify(run);}
    }catch{}
  }
}

// Revisions 2 and 3 may already carry a farther revision 1 receipt and a live legacy fight.
function migrateRoute(p,limit,position,mapStage){
  if(!integer(p.cleared,limit))return;
  const oldCleared=p.cleared,reached=Math.floor(position(oldCleared)+1e-9);
  keepGate(p,p.stageRev===3?revision3Gate(oldCleared,p.stageLegacyCleared):revision3Gate(0,Math.max(reached,p.stageLegacyCleared??0)));settleRush(p);
  const steps=integer(p.stageLegacyCleared,PREVIOUS_MAIN_STAGES)?p.stageLegacyCleared:0;
  p.stageRev=STAGE_REV;p.cleared=Math.max(mapStage(oldCleared),migratedStage(steps));
  if(oldCleared>0||steps>0)p.stageLegacyCleared=Math.max(steps,reached);
  if(Array.isArray(p.perfect))p.perfect=[...new Set(p.perfect.map(mapStage))];
  if(Array.isArray(p.results))for(const r of p.results)if(r?.mode==='main')r.stage=mapStage(r.stage);
  const a=p.active;
  if(a?.mode!=='main'||!integer(a.stage,limit)||a.stage<1)return;
  const before=a.stage;
  a.stage=Math.min(MAIN_STAGES,before===oldCleared+1?p.cleared+1:mapStage(before));
  if(typeof a.run==='string'){
    try{
      const run=JSON.parse(a.run);
      if(run?.chapter===before-1){run.chapter=a.stage-1;a.run=JSON.stringify(run);}
    }catch{}
  }
}

function migrateTwin(p){
  if(p?.twin&&typeof p.twin==='object'&&!Array.isArray(p.twin)&&Object.hasOwn(p.twin,'set'))delete p.twin.set;
}

function migrateBattleSnapshot(p){
  const a=p.active;if(!a||typeof a!=='object')return;
  if(a.mode==='oath'&&a.oathRules===undefined)a.oathRules=3;
  if(a.snapshot===undefined)captureBattle(p);
}

function migrateBeginner(p,now){const legacy=!(p.cleared<=2&&p.draws===0);if(p.ftue===undefined)p.ftue=freshFtue(legacy);if(p.ftue&&typeof p.ftue==='object'&&p.ftue.tours===undefined)p.ftue.tours=[];migrateChallengeFtue(p.ftue);if(p.beginner===undefined)p.beginner=legacy?null:freshBeginner(now);if(p.firstTen===undefined)p.firstTen=legacy;if(p.eventSeen===undefined)p.eventSeen='';if(p.eventFlip===undefined)p.eventFlip=false;if(p.trial===undefined)p.trial=false;}

function migrateBeds(p){
  if(p.beds===undefined&&integer(p.garden)&&p.garden>=1){p.beds={rose:4*(p.garden-1),spring:0,seed:0};delete p.garden;p.bedRev=2;}
  if(p.beds&&typeof p.beds==='object'&&p.bedRev===undefined&&integer(p.beds.rose)){p.beds.rose*=2;p.bedRev=2;}
  if(p.beds&&typeof p.beds==='object'&&p.bedRev===2&&integer(p.beds.spring)&&integer(p.beds.seed)){p.beds.spring=3*Math.min(p.beds.spring,10)+Math.max(0,p.beds.spring-10);p.beds.seed=2*Math.min(p.beds.seed,10)+Math.max(0,p.beds.seed-10);p.bedRev=3;}
  // Revision 4: the dawn garden's three beds (crit chance, crit damage, stardust) start empty.
  if(p.beds&&typeof p.beds==='object'&&p.bedRev===3){for(const id of ['crit','critDamage','stardust'])if(p.beds[id]===undefined)p.beds[id]=0;p.bedRev=4;}
}

function migrateDaily(p){
  const d=p.daily;if(!d||typeof d!=='object')return;
  if(d.merges===undefined){p.daily={day:typeof d.day==='string'?d.day:'',combat:d.combat===true,merges:0,idle:false,free:false,relicFree:false,bouquet:false,accel:false,claimed:Array.isArray(d.claimed)?d.claimed.filter(id=>id==='combat'):[]};return;}
  if(d.accel===undefined)d.accel=false;
  if(d.relicFree===undefined)d.relicFree=false;
}

// Old hearts are preserved up to the current cap; no new bond points are invented.
function migrateBond(p){
  if(p.heroes&&typeof p.heroes==='object')for(const e of Object.values(p.heroes))if(e&&typeof e==='object'){if(e.bondXp===undefined)e.bondXp=0;if(Number.isSafeInteger(e.bond)&&e.bond>BOND_MAX)e.bond=BOND_MAX;if(e.bond===BOND_MAX)e.bondXp=0;}
  if(p.gifts===undefined)p.gifts={candy:0,letter:0,bouquet:0};if(p.lobby===undefined)p.lobby=null;
  if(p.lobby!==null&&p.lobby!==p.partner)p.lobby=null;
  if(p.daily&&typeof p.daily==='object'&&p.daily.bouquet===undefined)p.daily.bouquet=false;
}

function insertIntroStages(p){
  if(!(Number.isSafeInteger(p.cleared)&&p.cleared>0))return;
  const shift=n=>Number.isSafeInteger(n)&&n>=1?n+INTRO_STAGES:n;
  p.cleared+=INTRO_STAGES;
  if(Array.isArray(p.perfect))p.perfect=p.perfect.map(shift);
  if(Array.isArray(p.results))for(const r of p.results)if(r?.mode==='main')r.stage=shift(r.stage);
  const a=p.active;if(!a||typeof a!=='object'||a.mode!=='main')return;
  a.stage=shift(a.stage);
  if(typeof a.run==='string'){try{const run=JSON.parse(a.run);if(Number.isSafeInteger(run?.chapter))run.chapter+=INTRO_STAGES;a.run=JSON.stringify(run);}catch{}}
}

function migrateMonthly(p){
  if(Object.hasOwn(p,'monthlyBest'))return;
  // The oldest marker meant entry consumed, and finished attempts paid instantly.
  // Preserve a paid period's receipt. A still-active old attempt has not paid yet.
  const records=(p.results||[]).filter(r=>r.mode==='monthly').map(r=>({period:calendar(r.at).month,token:`legacy-${r.at}`,round:r.round,damage:0,seconds:0,at:r.at,deck:[...p.deck]}));
  p.monthlyBest=records.find(r=>r.period===p.monthly)||null;
  p.monthlyLifetime=records.reduce((best,r)=>betterRecord(r,best)?r:best,null);
  p.monthlyClaim=p.monthlyBest;
  if(p.active?.mode==='monthly'&&!p.monthlyBest)p.monthly=null;
}

function migrateChallengeFtue(ftue){
  for(const key of ['seen','tours']){
    const ids=ftue?.[key];
    if(Array.isArray(ids)&&ids.includes('challenge'))ftue[key]=[...new Set([...ids.filter(id=>id!=='challenge'),'draft','monthly','event'])];
  }
}

export function migrateLegacyProfile(p,{grantClearUnlocks,now=Date.now()}){
  if(p?.version!==1)return;
  migrateBeginner(p,now);
  migrateNotices(p);
  migrateMonthly(p);
  migrateGarden(p);
  migrateBeds(p);
  migrateDaily(p);
  migrateBond(p);
  migrateRelics(p);
  migrateStudy(p);
  migrateBasket(p);
  migrateDispatch(p);
  migratePity(p);
  migrateRelicSnapshot(p);
  migrateMemories(p);
  migrateTwin(p);
  migrateWeekly(p);
  migrateStages(p);
  if(p.relics&&typeof p.relics==='object')for(const a of ARTIFACTS)if(!p.relics[a.id])p.relics[a.id]={owned:false,enhance:0,copies:0};
  if(p.heroes&&typeof p.heroes==='object'&&!Array.isArray(p.heroes))for(const h of HEROES)if(!p.heroes[h.id])p.heroes[h.id]=entry(false);
  if(Number.isSafeInteger(p.cleared)&&p.heroes&&typeof p.heroes==='object'&&!Array.isArray(p.heroes))grantClearUnlocks(p);
  if(p.perfect===undefined)p.perfect=[];
  if(p.memories===undefined)p.memories={};
  if(p.settings&&p.settings.quality===undefined)p.settings.quality='standard';
  if(p.settings&&p.settings.cutin===undefined)p.settings.cutin=true;
  migrateBattleSnapshot(p);
  p.schemaRevision=PROFILE_REVISION;
}
