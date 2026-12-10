// Enemy health that depends on the edition's stage list. The battle engine (combat/engine.js) is the same file in the
// original and the public edition; only this file differs (the expansion keeps the original's copy).
// The original: 108 main stages, each with its own `hp`; challenge tiers sample the stage line 1+2.5·(stage−1)/8.
import {CHAPTERS,CHALLENGE_WAVES} from '../content.js';
import {TWIN_STAGE} from '../preview/twin.js';

// Every mode starts on one of the main stages.
export const chapterLimit=()=>CHAPTERS.length;
// Restore check for the stage fields of a checkpoint.
export const validStage=s=>!!CHAPTERS[s.chapter];
// The stage whose scenery and main-mode bosses the battle uses.
export const battleChapter=s=>CHAPTERS[s.chapter];
// Where challenge wave `wave` sits: k (0..1) on the 18-wave curve, progress (0..1) through the tier band, and the
// waves past the end. The oath's nine waves are stretched over the first twelve waves of the curve.
export function challengePace(wave,mode){
  if(mode==='oath')wave=1+(wave-1)*11/8;
  const k=(Math.min(wave,CHALLENGE_WAVES)-1)/(CHALLENGE_WAVES-1);
  return {k,progress:k,over:Math.max(0,wave-CHALLENGE_WAVES)};
}
// Health multiplier at `position` (0..1, already bent) through a tier band.
export const bandHp=(tier,position)=>1+2.5*(tier.from+(tier.to-tier.from)*position-1)/8;
// Health multiplier of a six-wave (main or twin) battle. The twin plays its tier's main stage.
export const stageHp=({chapter,mode,tier})=>CHAPTERS[mode==='twin'?(TWIN_STAGE[tier]||TWIN_STAGE.easy)-1:chapter].hp;
// Extra multiplier on every enemy's health, per mode.
export const modeHp=()=>1;
