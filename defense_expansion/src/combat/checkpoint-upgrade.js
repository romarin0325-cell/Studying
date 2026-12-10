// Battle checkpoints written before checkpointRevision existed. restore() hands such a checkpoint here once;
// it is converted in place to the current format (CHECKPOINT_REVISION) and then validated like any other.
// Current combat code never reads the old fields: keep every old-format rule in this file.
import {GAUGE_MAX,BOSS_HEALTH_SCALE,CHECKPOINT_REVISION,POISON_CAP,DIVINE_CAP,DAMAGE_TAKEN_CAP,critSeed,jokerChaos,jokerBit,targetingLocked,syncStatuses,statusTypes,appleSource,combatStats,toffeeBloomMult,coreHealthMax,has,spotlightTarget} from './engine.js';
import {BOSS_ORDER,HERO} from '../content.js';
import {APPLEBOMB,ULT_BUFF} from './ultimate-rules.js';
import {oathMods} from '../preview/oath.js';

function legacyStatuses(s,e){
  const effects=[];
  const legacy=(type,amount,duration,owner=null,power)=>{
    if(amount>0&&duration>0)effects.push({type,source:`legacy:${type}`,owner,amount,until:s.time+duration,...(power===undefined?{}:{power})});
  };
  legacy('exposure',Math.min(DAMAGE_TAKEN_CAP,e.exposed||0),e.exposeTime);
  legacy('burn',e.burn,e.burnTime,e.burnOwner||'flame_sage');
  // Old poison was a Mushroom-only effect. Preserve that remaining DPS once;
  // future applications use the actual caster's complete attack snapshot.
  legacy('poison',Math.min(POISON_CAP,e.poison||0),e.poisonTime,'mushroom_king',HERO.mushroom_king.damage*(s.meta?.mushroom_king?.power||1)*(1+(s.relicAttack||0)));
  legacy('stun',1,e.stun);legacy('freeze',1,e.freeze||0);
  legacy('divine',Math.min(DIVINE_CAP,e.divine||0),e.divineTime);
  return effects;
}

export function upgradeCheckpoint(s){
  // Older engines wrote statusRevision 1 and balanceRevision 2 or 3; anything else is not a Star Garden checkpoint.
  if(s.statusRevision!==undefined&&s.statusRevision!==1||s.balanceRevision!==undefined&&s.balanceRevision!==2&&s.balanceRevision!==3)return false;
  const legacyStatus=s.statusRevision===undefined,unscaledBosses=s.balanceRevision===undefined;
  delete s.statusRevision;delete s.balanceRevision;
  // Retired: the summon bag (summons sample the deck), the clock relic's bank and the Queen's tax buff.
  if(s.bag!==undefined){if(!Array.isArray(s.bag)||s.bag.length>6||new Set(s.bag).size!==s.bag.length||s.bag.some(h=>!s.deck.includes(h)))return false;delete s.bag;}
  delete s.clockBank;
  // Expansion: Mimic's gold counter and Sylphid's extension became mimicTreasure and the current Sylphid rule.
  delete s.mimicGold;delete s.sylphidExtension;
  if(s.finishers===undefined)s.finishers=[];
  if(s.volleys===undefined)s.volleys=[];
  if(s.goldCharge===undefined)s.goldCharge=null;if(s.victoriaCharge===undefined)s.victoriaCharge=null;
  if(s.buffTotals===undefined)s.buffTotals={...s.buffs};
  if(s.buffScale===undefined)s.buffScale={};
  if(s.buffSpotlight===undefined)s.buffSpotlight={};
  for(const o of [s.buffs,s.buffTotals,s.buffScale])if(o&&o.tax!==undefined)delete o.tax;
  if(s.edictWave===undefined)s.edictWave=0;
  if(s.sunlight===undefined)s.sunlight=0;if(s.jokerColor===undefined)s.jokerColor='red';
  // Older saves can prove only the initial red and the currently displayed colour.
  if(s.jokerSeen===undefined){if(jokerChaos(s))return false;s.jokerSeen=1|jokerBit(s.jokerColor);}
  if(s.bombs===undefined)s.bombs=[];if(s.sandStore===undefined)s.sandStore=0;if(s.amuletUsed===undefined)s.amuletUsed=0;
  if(s.mimicTreasure===undefined)s.mimicTreasure=0;
  if(s.gaugeMax===undefined)s.gaugeMax=GAUGE_MAX;
  for(const e of s.enemies)if(e){
    for(const key of ['divine','divineTime','rage','shield','ccImmune','frostLock','dawn','ultControl'])if(e[key]===undefined)e[key]=0;
    // Frost stacks were retired by the stat renewal; an in-progress run drops them.
    if(Array.isArray(e.statusEffects))e.statusEffects=e.statusEffects.filter(effect=>effect?.type!=='frost');
    delete e.frostStacks;delete e.frostTime;
  }
  if(typeof s.phoenixUsed!=='boolean')return false;
  if(s.phoenixUses===undefined)s.phoenixUses=s.phoenixUsed?1:0;
  delete s.phoenixUsed;
  if(!Number.isInteger(s.critRng)||s.critRng<=0)s.critRng=critSeed(s.seed);
  for(const u of s.board)if(u){
    if(u.hero==='miracle_larva'&&u.form===undefined)u.form='miracle_larva';
    // An old checkpoint cannot reveal its birth wave. Start its new age
    // effect here once, rather than inventing past waves or changing rank.
    if(u.birthWave===undefined)u.birthWave=s.wave;
    if(u.invincible===undefined)u.invincible=0;
    if(u.stunWard===undefined)u.stunWard=0;
    if(u.stunWardSource===undefined)u.stunWardSource=u.stunWard?'archangel':null;
    if(u.riposteAt===undefined)u.riposteAt=0;
    if(targetingLocked(u.hero)){
      if(!['first','boss','strong','last','random'].includes(u.priority))return false;
      u.priority='random';
    }
  }
  if(s.tier===undefined)s.tier='easy';
  if(s.met===undefined)s.met=BOSS_ORDER.length;
  if(s.timeRulerUid===undefined)s.timeRulerUid=null;
  for(const e of s.enemies)if(e&&legacyStatus){
    // Before the status renewal an enemy kept one value per status; each becomes one effect with its remaining time.
    if(['slow','slowTime','stun','burn','burnTime','poison','poisonTime','exposed','exposeTime','divine','divineTime'].some(key=>!Number.isFinite(e[key])))return false;
    if(e.statusEffects===undefined)e.statusEffects=legacyStatuses(s,e);
    if(e.slowEffects===undefined)e.slowEffects=e.slowTime>0&&e.slow>0?[{source:'legacy',amount:e.slow,until:s.time+e.slowTime}]:[];
    if(!Array.isArray(e.slowEffects))return false;
    for(const effect of e.slowEffects){
      if(effect?.source==='legacy'){effect.source='legacy:slow';effect.owner=null;}
      else if(/^(attack|skill):[a-z_]+$/.test(effect?.source)){effect.owner=effect.source.split(':')[1];effect.source=`legacy:slow:${effect.source}`;}
    }
    // The per-status fields are rebuilt from the effects, as for every checkpoint after validation.
    if(!Array.isArray(e.statusEffects)||e.statusEffects.some(effect=>!statusTypes.includes(effect?.type)||!Number.isFinite(effect.until)||!Number.isFinite(effect.amount)))return false;
    syncStatuses(s,e);
  }
  for(const shot of s.shots)if(shot?.hero==='flame_sage'&&shot.ground===undefined){shot.ground=true;shot.target=null;}
  // Pending shots from older saves carry the old splash radius. Use the beam width on impact.
  for(const shot of s.shots)if(shot?.radius===62&&['ancient_soul','marshmallow'].includes(shot.hero))shot.radius=HERO[shot.hero].radius;
  // Aurora's mirror once echoed 45% of what it caught up to a cap; it now echoes its own ratio and stores without a cap.
  for(const f of s.finishers)if(f?.kind==='mirror'){if(f.ratio===undefined)f.ratio=.45;delete f.cap;}
  // Pending pre-patch shocks already committed to their old radius; do not shrink them on resume.
  for(const v of s.volleys)if(v?.kind==='crush'&&v.radius===undefined)v.radius=150;
  if(s.toffeeBlooms===undefined)s.toffeeBlooms=0;
  if(s.appleBase===undefined){
    const u=appleSource(s);
    if(u)s.appleBase=combatStats(s,u).damage/toffeeBloomMult(s);
    else if(s.bombs[0]?.damage>0)s.appleBase=s.bombs[0].damage/APPLEBOMB.factor/toffeeBloomMult(s);
    else s.appleBase=0;
  }
  if(s.relicLevels===undefined)s.relicLevels={};
  if(s.oaths===undefined)s.oaths=[];
  if(s.moveCooldown===undefined)s.moveCooldown=0;
  if(s.castWave===undefined)s.castWave=[];
  if(s.side===undefined)s.side=null;
  if(s.lineup===undefined)s.lineup=null;
  if(s.stats&&s.stats.leaks===undefined)s.stats.leaks=s.health<coreHealthMax({...s,oathMods:oathMods(s.oaths)})?1:0;
  if(s.settlement&&s.settlement.edict===undefined)s.settlement.edict=0;
  if(unscaledBosses){
    // Keep an in-progress v2 expedition and its boss HP ratio; the revision mark stops a second reduction.
    for(const e of s.enemies)if(e?.kind==='boss'){
      const maxHp=Math.max(1,Math.round(e.maxHp*BOSS_HEALTH_SCALE)),ratio=maxHp/e.maxHp;
      e.maxHp=maxHp;e.hp*=ratio;e.channelHp*=ratio;
    }
    for(const e of s.queue)if(e?.kind==='boss')e.hp=Math.max(1,Math.round(e.hp*BOSS_HEALTH_SCALE));
  }
  // Old runs had no recipient snapshots. Choose once when resuming, then preserve each buff's target.
  if(has(s,'spotlight')){
    const target=spotlightTarget(s);
    if(target)for(const key of Object.keys(ULT_BUFF))if(s.buffs[key]>0&&s.buffSpotlight[key]===undefined)s.buffSpotlight[key]=target.uid;
  }
  s.checkpointRevision=CHECKPOINT_REVISION;
  return true;
}
