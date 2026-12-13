import * as source from './data.js';

// This game's copied definitions and art are maintained independently.
// Rarity deliberately carries no stat multiplier; the author will balance it.
export const RARITIES = ['C','R','SR','UR'];
// Display order is independent of content insertion order; keep sampling indices in RARITIES.
const RARITY_ORDER=Object.freeze(Object.fromEntries(RARITIES.map((rarity,i)=>[rarity,i])));
export const compareRarity=(a,b)=>RARITY_ORDER[a.rarity]-RARITY_ORDER[b.rarity];
export const RARITY = {
  C:{name:'커먼',color:'#88aaa3',motif:'잎'},
  R:{name:'레어',color:'#68b8dd',motif:'물결'},
  SR:{name:'슈퍼레어',color:'#bd95ed',motif:'별'},
  UR:{name:'얼티밋레어',color:'#e6be6c',motif:'왕관'},
};
export const ROSTER = {
  C:['star_boy','snow_rabbit','silver_rabbit','night_rabbit','siren','mushroom_king','underdog','joker','sunflower'],
  R:['great_detective','guardian','avalanche_maid','santa','red_dragon','aurora','toffee_apple','antropy','demon_king'],
  SR:['storm_sage','flame_sage','lightning_sage','time_magician','ancient_dragon','phantom','cure_master','ash','miracle_larva'],
  UR:['zeke','luna','jasmine','queen','rumi','cherry_prince','venom','behemoth','gold_dragon'],
};
// Season guardians in rotation order (one per month). Behemoth is a regular late-unlock UR.
export const HIDDEN = ['time_ruler','galaxy_whale','doom','cinderella','harmonious','frost_witch'];
export const DEFAULT_DECK = ['star_boy','snow_rabbit','night_rabbit','siren','great_detective'];
export const HEROES = [...RARITIES.flatMap(rarity=>ROSTER[rarity].map(id=>({
  ...source.HERO[id],rarity,hidden:false,name:id==='avalanche_maid'?'메이드':source.HERO[id].name,
}))),...HIDDEN.map(id=>({...source.HERO[id],rarity:'UR',hidden:true}))];
export const HERO = Object.fromEntries(HEROES.map(h=>[h.id,h]));
// Each relic states its rarity in data.js (12 C, 6 R, 6 SR, 6 UR). The list stays grouped C → R → SR → UR
// for the collection and the draw pools, so a relic added anywhere in the data keeps its own rarity.
export const ARTIFACTS = source.ARTIFACTS.map(a=>{
  if(!RARITIES.includes(a.rarity))throw new Error(`Relic ${a.id} needs a rarity: C, R, SR or UR.`);
  return {...a};
}).sort(compareRarity);
export const ARTIFACT = Object.fromEntries(ARTIFACTS.map(a=>[a.id,a]));
export const validArtifacts = ids=>Array.isArray(ids)&&ids.length<=3&&new Set(ids).size===ids.length&&ids.every(id=>ARTIFACT[id]);
export const BOSS_ORDER = ['artificial_demon','flora','love_iris','curse_iris','thor','poseidon','ares','beelzebub','astea'];
export const BOSSES=source.BOSSES;
const worlds=[0,1,0,3,4,2,5,3,6];
// Main stages. A part is a list of chapters and every chapter is nine stages, one turn of the nine bosses (stage n
// meets BOSS_ORDER[(n-1)%9]). To add stages, append a chapter name to the last part (nine stages) or add a part (its
// worlds turn to dawn and it opens when the part before it is cleared). Every count, tab and unlock that follows a part
// end is derived from this list. See docs/PUBLIC_TEMPO.md.
export const CHAPTER_STAGES=9;
// The public route is two parts of two chapters (36 stages, docs/PUBLIC_TEMPO.md). A web tester sees both parts and the
// dawn garden in a day; the original's longer road lives on as the abyss challenge tier.
export const PARTS=Object.freeze([
  {id:1,name:'달빛의 별길',chapters:['별빛 산책','달빛 정원']},
  {id:2,name:'새벽의 별길',chapters:['새벽 정원','첫 햇살의 언덕']},
].map((part,i,all)=>{
  const start=all.slice(0,i).reduce((n,x)=>n+x.chapters.length*CHAPTER_STAGES,0);
  return Object.freeze({...part,chapters:Object.freeze([...part.chapters]),first:start+1,last:start+part.chapters.length*CHAPTER_STAGES,chapterAt:start/CHAPTER_STAGES});
}));
export const MAIN_STAGES=PARTS.at(-1).last;
// The stage whose first clear opens the second part and the dawn garden.
export const PART_STAGES=PARTS[0].last;
export const partOf=stage=>PARTS.find(x=>stage<=x.last)||PARTS.at(-1);
// Revision 1 has nine intro steps followed by the old level curve (108 steps). Every public stage reads a position on it.
export const INTRO_STAGES=9,PREVIOUS_MAIN_STAGES=108,PREVIOUS_PART_STAGES=54;
const INTRO_HP=Object.freeze([.3,.36,.42,.49,.56,.63,.71,.8,.9]),EASE_JOIN=18,EASE=1.7;
const lineHp=level=>1+2.5*(level-1)/8;
export const levelHp=level=>level>=EASE_JOIN?lineHp(level):1+(lineHp(EASE_JOIN)-1)*Math.pow((level-1)/(EASE_JOIN-1),EASE);
export const previousStageHp=stage=>stage<=INTRO_STAGES?INTRO_HP[stage-1]:levelHp(stage-INTRO_STAGES);
// Health at any position of the old curve (fractions interpolate between its two steps).
export function routeHp(position){
  const at=Math.min(PREVIOUS_MAIN_STAGES,Math.max(1,position)),lower=Math.floor(at),hp=previousStageHp(lower);
  return hp+(previousStageHp(Math.ceil(at))-hp)*(at-lower);
}
// The 36-stage route (2026-12-09). [stage, old-curve position] anchors, linear between them. Three paces, one per phase
// of the web test: stages 1–8 never stop a new player (the in-game auto clears them on the first try while the tutorial
// opens one system at a time); chapter two climbs to the auto wall, where enhancing, relics, the garden and a new
// formation are what move the player on; the second part climbs slowly to the old position 62 and asks for hand play
// (placement, ultimate timing, the team that answers each boss). The rest of the old curve is the abyss tier.
export const ROUTE=Object.freeze([[0,0],[1,1],[3,6],[5,12],[6,16.5],[9,21.5],[10,27],[12,31.5],[16,40],[18,43],[19,47],[24,55],[27,58.5],[30,63],[36,70]].map(Object.freeze));
const interpolate=(table,x,from,to)=>{
  if(x<=table[0][from])return table[0][to];
  for(let i=1;i<table.length;i++){const a=table[i-1],b=table[i];if(x<=b[from])return a[to]+(b[to]-a[to])*(x-a[from])/(b[from]-a[from]);}
  const a=table.at(-2),b=table.at(-1);return b[to]+(b[to]-a[to])*(x-b[from])/(b[from]-a[from]);
};
// Old-curve position of a public stage, and the (fractional) public stage at an old-curve position.
export const routeAt=stage=>interpolate(ROUTE,stage,0,1);
export const compressedStageAt=previousStage=>previousStage<=0?0:Math.min(MAIN_STAGES,interpolate(ROUTE,previousStage,1,0));
export const ROUTE_END=routeAt(MAIN_STAGES);
export const stageMilestone=previousStage=>Math.round(compressedStageAt(previousStage));
// A migrated account keeps difficulty gates it already reached while its clear count rounds down.
export const stageForUnlocks=p=>Math.max(p.cleared,stageMilestone(p.stageLegacyCleared??0));
export const levelOf=stage=>Math.max(0,Math.floor(routeAt(stage)+1e-9)-INTRO_STAGES);
// How many old steps one first clear stands for. First-clear rewards pay for every step it skips, so a tester holds
// about the same resources at the same difficulty as on the long route (within 1%: skipped steps pay at the level reached),
// with fewer battles in between.
export const stageSpan=stage=>stage<1?0:routeAt(stage)-routeAt(stage-1);
export const stageHp=stage=>routeHp(routeAt(stage));
const DAWN_NAMES=['새벽 정원','깨어난 숲의 노래','맑은 심연','여명의 왕좌','벼락 새벽의 첨탑','잿불의 성채','재창세의 성원'];
export const CHAPTERS=Array.from({length:MAIN_STAGES},(_,id)=>{
  const stage=id+1,cycle=Math.floor(id/CHAPTER_STAGES)+1,part=partOf(stage).id,boss=BOSS_ORDER[id%9],themeAt=worlds[id%9],base=source.STAGE_THEMES[themeAt],level=levelOf(stage);
  return {...base,id,name:part===1?`${base.name}`:DAWN_NAMES[themeAt],caption:`${cycle}번째 별길 · ${BOSSES[boss].name}`,bosses:[boss,boss,boss],
    hp:stageHp(stage),level,cycle,stage,part};
});
// A sortie started before compression keeps the old boss and scenery while using its new stage number for settlement.
export function battleChapter(run){
  const stage=run.legacyMainStage;
  if(stage===undefined)return CHAPTERS[run.chapter]??CHAPTERS[PART_STAGES+run.chapter%CHAPTER_STAGES];
  return CHAPTERS[(stage-1)%CHAPTER_STAGES+(stage>PREVIOUS_PART_STAGES?PART_STAGES:0)];
}
// The former temporary Behemoth clear grant is retired. Already owned companions stay owned.
export const CLEAR_UNLOCKS=Object.freeze({});
// Companions added after the first part open to the normal summon and the collection only once its last stage
// has been cleared (before that the summon pool and the collection are exactly what they were). Every new
// companion goes on this list.
// The public build lets them join at the auto wall of the first part, so the wall arrives with new answers to it.
export const LATE_UNLOCK_STAGE=9;
export const LATE_COMPANIONS=Object.freeze(['behemoth','underdog','toffee_apple','joker','sunflower','antropy','cure_master','ash','venom','demon_king','miracle_larva','gold_dragon']);
// All challenge modes sample these bands of the old curve (`from`/`to` are old-curve positions, see routeHp) from their
// first wave to their last. One tier per phase: easy is the first part, hard opens with the second part and ends at the
// last stage's difficulty, and abyss opens when the last stage is cleared and carries the rest of the old curve.
export const CHALLENGE_WAVES=18;
export const TIERS=Object.freeze({
  // lateAt parks the late add-on on the last waves. weeklyLate (see wavePlan) raises every
  // weekly enemy the same way, so a full clear stays a stretch after the board has snowballed.
  // It is small enough that hard stays above easy without a weeklyLate of its own.
  easy:{name:'쉬움',unlock:3,from:1,to:30,late:1,lateAt:6,boss:1.05,weeklyLate:.4,monthly:.363,reward:1.3},
  hard:{name:'어려움',unlock:PART_STAGES,from:30,to:ROUTE_END,late:.9,boss:1.15,monthly:.363,reward:2.3},
  abyss:{name:'심연',unlock:MAIN_STAGES,from:ROUTE_END,to:PREVIOUS_MAIN_STAGES,late:1,boss:1.25,monthly:.4235,reward:3.4},
});
export const TIER_IDS=Object.keys(TIERS);
export const VERSION=source.VERSION,GRID=source.GRID,MAX_RANK=source.MAX_RANK;
export const BLESSINGS=source.BLESSINGS,BLESSING=source.BLESSING,TRANSFORM_ART=source.TRANSFORM_ART;
export const ASSET_PATHS=source.ASSET_PATHS;
export const TUNING=Object.freeze({
  heroDrawCost:100,relicDrawCost:80,heroRates:[.698,.25,.048,.004],pity:{normal:200,season:200},
  // Gift basket: one gift every 15 minutes (candy → letter → bouquet), up to eight waiting.
  basketHours:.25,basketMax:8,dailyBonus:30,
  // Stat renewal v1: duplicates +5% each with a support milestone every 5.
  // levelCost* only converts old garden-level saves into greenhouse beds.
  duplicateGrowth:1.58,enhanceStep:.05,levelStep:.04,levelCostBase:90,levelCostGrowth:1.12,
  specialStep:.10,specialEvery:5,dispatchHours:1,dispatchStageStep:.05,
  // Dispatch pays mostly dust; a small crystal share keeps it worth sending once dust is spare.
  dispatchDust:3,dispatchDreams:.6,
  idleHours:4,idleDustPerHour:168,idleDustStep:24,firstClearBase:160,firstClearStep:10,challengeRewardScale:3,
  // Dream greenhouse beds (docs/GARDEN_BALANCE.md): a steady slope to the knee, a firmer one to knee2, then a soft cap.
  // Each bed's knee meets the next bed's opening (rose 25 ≈ level 15, spring 18 ≈ level 30). Later beds start at the
  // price of that stage's income and meet the earlier beds' prices in the soft cap. knee is the bloom (만개) stage.
  // Spring opens on the climb to the auto wall (more ultimates are the first answer to it) and seed in the second part.
  // The dawn crit beds open with part two and the stardust bed halfway through it.
  beds:{rose:{unlock:0,base:120,growth:1.05,knee:25,steep:1.09,knee2:42,steep2:1.2},spring:{unlock:7,base:300,growth:1.06,knee:18,steep:1.09,knee2:28,steep2:1.2},seed:{unlock:13,base:700,growth:1.06,knee:12,steep:1.09,knee2:20,steep2:1.2},
    // Second garden (opens with part two): price grows by `growth` to `rise` (70% of the soft-cap level), by `steep`
    // from there to `knee2` (the soft-cap level), by `steep2` after; effects are linear and unbounded, so the soft cap
    // comes from price. See docs/archive/DAWN_GARDEN.md for the pacing model.
    crit:{unlock:PART_STAGES,base:400,growth:1.09,rise:21,knee:21,steep:1.15,knee2:30,steep2:1.2,resampleFrom:38,afterSoftCapPrice:.5,priceTransition:12},
    critDamage:{unlock:PART_STAGES,base:500,growth:1.13,rise:18,knee:18,steep:1.19,knee2:25,steep2:1.2},
    stardust:{unlock:24,base:1200,growth:1.05,rise:34,knee:34,steep:1.11,knee2:49,steep2:1.2}},
  // Relic tiers (pass 17): steps at 10, 25, 48, 82, 132, 208, 322, 493 ... draws. The first step is one 10-pull, and the
  // early tiers raise the odds faster than before; from about 500 draws the UR rate stays within 0.1%p of the old curve.
  relicThresholdBase:10,relicThresholdGrowth:1.5,relicProbabilityHalf:5,
});
