import {EXPANSION_RULES as R} from '../expansion-companions.js';
import {ULT_BUFF} from './ultimate-rules.js';

export function expansionUltimateEffects({control,scale,duration,buffCount=0}){
  const cc=n=>n*control*scale,exposure=n=>Math.min(.8,cc(n));
  return {
    soul_harvest:{factor:R.ancientSoul.base,perDebuff:R.ancientSoul.perDebuff},
    miracle_proof:{seconds:duration(ULT_BUFF.victoriaMiracle.seconds,'victoriaMiracle')},
    abyss_embrace:{factor:R.deepLord.base,boostFactor:R.deepLord.empowered,threshold:R.deepLord.threshold,push:R.deepLord.push*control,stun:cc(R.deepLord.stun)},
    blazing_seal:{factor:R.sakura.factor,radius:R.sakura.skillRadius,stun:cc(R.sakura.stun)},
    vajra_wheel:{factor:R.dainichi.base+R.dainichi.perBuffSkill*buffCount,seconds:duration(ULT_BUFF.earthBlessing.seconds,'earthBlessing')},
    fox_judgment:{factor:R.gumiho.factor,shots:R.gumiho.shots},
    sanctuary:{factor:R.archangel.factor,statusSeconds:R.archangel.statusSeconds,seconds:duration(ULT_BUFF.sanctuary.seconds,'sanctuary')},
    tempest_claw:{factor:R.sylphid.factor,slow:R.sylphid.slow*scale,slowSeconds:R.sylphid.slowSeconds,seconds:duration(R.sylphid.galeSeconds,'gale')},
    dark_fantasy:{factor:R.succubus.factor,radius:R.succubus.radius,slow:R.succubus.skillSlow*scale,seconds:R.succubus.seconds,exposure:exposure(R.succubus.exposure),stun:cc(R.succubus.stun)},
    skull_breath:{factor:R.skullDragon.factor,radius:R.skullDragon.radius},
    experiment:{factor:R.madScientist.base,boostFactor:R.madScientist.controlled,radius:R.madScientist.radius,poison:R.madScientist.poison,poisonSeconds:R.madScientist.poisonSeconds,exposure:exposure(R.madScientist.exposure),seconds:R.madScientist.exposureSeconds},
    heartbreaker:{factor:R.crystalDancer.base,boostFactor:R.crystalDancer.controlled,targets:R.crystalDancer.targets,extendStun:cc(R.crystalDancer.extendStun)},
    blessing_beam:{factor:R.blessingTail.factor,boostFactor:R.blessingTail.marked},
    marshmallow_bomb:{factor:R.marshmallow.factor,radius:R.marshmallow.radius,burnSeconds:R.marshmallow.burnSeconds,slow:R.marshmallow.slow*scale,slowSeconds:R.marshmallow.slowSeconds},
    treasure_bite:{minGold:R.mimic.minGold,maxGold:R.mimic.maxGold},
    silent_archive:{factor:R.silentLibrarian.factor,stun:cc(R.silentLibrarian.stun),seconds:R.silentLibrarian.skillSeconds,exposure:exposure(R.silentLibrarian.exposure)},
  };
}
export function expansionFactorFor(type,effect,view){
  if(type==='soul_harvest')return effect.factor+effect.perDebuff*(view.debuffs||0);
  if(type==='abyss_embrace')return view.debuffs>=effect.threshold?effect.boostFactor:effect.factor;
  if(type==='experiment')return view.stun>0||view.slowTime>0?effect.boostFactor:effect.factor;
  if(type==='heartbreaker')return view.stun>0?effect.boostFactor:effect.factor;
  if(type==='blessing_beam')return view.divineTime>0?effect.boostFactor:effect.factor;
  return effect.factor;
}
