import {expansionUltimateEffects,expansionFactorFor} from './expansion-ultimate-effects.js';
import {ULT_BUFF,CINDERELLA,DEATHHAND,FINISHER_DELAY,STARFALL_FACTOR,THUNDER_FACTOR,QUAKE_FACTOR,WINTER_EXPOSURE,BURN,SNOW_RABBIT,WINTER_COURT,CRUSH,GOLD_DRAGON,WHALE,QUEEN_TAX,fortuneFactor,executeThresholdFor,UNDERDOG,APPLEBOMB,SUNFLOWER,JOKER,REQUIEM,LEMONADE,ARMAGEDDON,VENOM_PLAGUE} from './ultimate-rules.js';

// Read the same unexpired statuses for prediction and resolution, without touching the enemy.
export function ultimateStatus(enemy,time){
  if(!Array.isArray(enemy.statusEffects))return {burnTime:enemy.burnTime||0,controlTime:Math.max(enemy.controlTime||0,enemy.stun||0,enemy.freeze||0),divine:enemy.divine||0,divineTime:enemy.divineTime||0};
  let burnTime=0,burn=0,stun=0,freeze=0,divine=0,divineTime=0;
  for(const effect of enemy.statusEffects){
    const remaining=effect.until-time;if(remaining<=1e-9)continue;
    if(effect.type==='burn'){if(effect.amount>burn||effect.amount===burn&&remaining>burnTime){burn=effect.amount;burnTime=remaining;}}
    else if(effect.type==='stun')stun=Math.max(stun,remaining);
    else if(effect.type==='freeze')freeze=Math.max(freeze,remaining);
    else if(effect.type==='divine'){divine+=effect.amount;divineTime=Math.max(divineTime,remaining);}
  }
  return {burnTime,controlTime:Math.max(stun,freeze),divine,divineTime};
}
export const royalEmpowered=view=>!!view&&(view.burnTime>0||view.divine>=3&&view.divineTime>0);

// One numeric definition feeds both cast() and castPreview(). The engine owns target selection,
// damage application, RNG and presentation; this module never changes a run or consumes randomness.
export function ultimateEffect(type,{control=1,scale=1,training=0,gold=0,gauge=0,sunlight=0,crisis=false,chaos=false,duration=(n)=>n,buffCount=0,gale=false,mimicTreasure=0}={}){
  const cc=n=>n*control*scale;
  const effect={type,burn:BURN.skill,burnSeconds:BURN.skillSeconds};
  const defs={
    miracle_eclose:{},deathhand:{factor:DEATHHAND.base,perDebuff:DEATHHAND.perDebuff,radius:DEATHHAND.radius},
    glassfall:{factor:CINDERELLA.ult,seconds:duration(10)},
    goddess:{factor:5,buff:'radiance'},trauma:{factor:4,buff:'trauma',seconds:duration(10,'trauma')},
    ice_court:{factor:9,seconds:duration(WINTER_COURT.seconds*scale),slow:WINTER_COURT.slow*scale,exposure:WINTER_EXPOSURE},
    royal:{factor:24,boostFactor:48,delay:FINISHER_DELAY},starfall:{factor:STARFALL_FACTOR*gauge,delay:FINISHER_DELAY},mirror:{factor:12,delay:5},
    freeze:{factor:3,stun:cc(SNOW_RABBIT.freeze),slow:SNOW_RABBIT.skillSlow*scale,slowSeconds:SNOW_RABBIT.seconds},
    avalanche:{factor:4,boostFactor:12,slow:.5,slowSeconds:4},dragon:{factor:14,radius:180},
    inferno:{factor:7*(crisis?2:1),boostFactor:14},combust:{factor:4,boostFactor:10},
    plague:{factor:3,poison:8,poisonSeconds:12,threshold:20,burst:.3},
    expose:{factor:3,exposure:Math.min(.8,(.35+training*.02)*control*scale),seconds:10},
    quake:{factor:QUAKE_FACTOR,push:160*control,boostPush:320*control,stun:cc(1.5),boostStun:cc(3),near:2/3},
    nightmare:{factor:4,push:220*control,exposure:Math.min(.8,.25*control*scale),seconds:6,poison:4,poisonSeconds:12},
    rewind:{factor:3,back:6*control,stun:cc(2)},
    vortex:{factor:5,pull:Math.min(.9,.65*control),stun:cc(1.5),slow:.6,slowSeconds:4},
    singularity:{factor:WHALE.factor,perMark:WHALE.perMark,pull:Math.min(.9,.65*control),slow:.6,slowSeconds:4},
    execute:{factor:16,boostFactor:30,threshold:executeThresholdFor(control),targets:5,extra:5},
    flurry:{factor:9},thunder:{factor:THUNDER_FACTOR,stun:cc(1.2)},fortune:{factor:fortuneFactor(gold,training)},
    dividend:{factor:4,gold:QUEEN_TAX},bigshow:{factor:UNDERDOG.factor,allyStun:UNDERDOG.stun},
    solarflare:{factor:SUNFLOWER.base+SUNFLOWER.per*Math.min(SUNFLOWER.max,sunlight),sunlight:Math.min(SUNFLOWER.max,sunlight)},
    roulette:{factor:chaos?JOKER.chaosRoulette:JOKER.roulette},
    applebomb:{factor:APPLEBOMB.factor,radius:APPLEBOMB.radius,allyStun:APPLEBOMB.stun},
    crush:{factor:CRUSH.factor,hits:CRUSH.hits,gap:CRUSH.gap,first:CRUSH.first},requiem:{factor:REQUIEM.factor},
    lemonade:{seconds:duration(LEMONADE.seconds)},armageddon:{factor:ARMAGEDDON.factor,radius:ARMAGEDDON.radius},
    ultimate_breath:{factor:GOLD_DRAGON.factor,radius:GOLD_DRAGON.radius,charge:GOLD_DRAGON.charge},
    venomplague:{factor:VENOM_PLAGUE.factor,poison:VENOM_PLAGUE.stacks,poisonSeconds:12,seconds:duration(VENOM_PLAGUE.seconds)},
  };
  for(const [skill,key] of Object.entries({echo:'echo',haste:'haste',awaken:'awaken',march:'march',gift:'festive',goddess:'radiance',harmony:'harmony'})){
    const buff=ULT_BUFF[key];defs[skill]={...defs[skill],buff:key,seconds:duration(buff.seconds,key)};
  }
  Object.assign(defs,expansionUltimateEffects({control,scale,training,duration,buffCount,gale,mimicTreasure}));
  Object.assign(effect,defs[type]);
  effect.factorFor=(view={})=>{
    if(type==='royal')return royalEmpowered(view)?effect.boostFactor:effect.factor;
    if(type==='deathhand')return effect.factor+effect.perDebuff*(view.debuffs||0);
    if(type==='avalanche')return view.controlTime>0?effect.boostFactor:effect.factor;
    if(type==='combust')return view.burnTime>0?effect.boostFactor:effect.factor;
    if(type==='singularity')return effect.factor*(1+effect.perMark*(view.divine||0));
    if(type==='execute')return view.hp/view.maxHp<=effect.threshold?effect.boostFactor:effect.factor;
    return expansionFactorFor(type,effect,view);
  };
  return effect;
}

// Preserve the actual payment order: cost, lantern refund, then saved sand (each addition caps).
export function ultimatePayment(s,{spent,goldCost,refund=0,gaugeMax}){
  let gauge=s.gauge-spent;
  const add=value=>{gauge=Math.max(0,Math.min(gaugeMax,gauge+value));};
  if(refund)add(spent*refund);
  if(s.sandStore>0)add(s.sandStore);
  return {spent,gold:s.gold-goldCost,gauge,sandStore:s.sandStore>0?0:s.sandStore};
}
