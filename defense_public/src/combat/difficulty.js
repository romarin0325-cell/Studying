// Enemy health that depends on the edition's stage list. The battle engine (combat/engine.js) is the same file in the
// original and the public edition; only this file differs (the expansion keeps the original's copy).
// The public edition: 36 main stages read positions on the former 108-stage curve (content.js routeHp), a sortie
// started before that compression keeps its old stage (`legacyMainStage`), and every challenge mode has one health
// multiplier.
import {CHAPTERS,TIERS,CHALLENGE_WAVES,PREVIOUS_MAIN_STAGES,previousStageHp,routeHp,battleChapter} from '../content.js';
import {OATH_WAVES} from '../preview/oath.js';

// Main sorties use the 36 public stages; challenges still start on one of the former main stages.
export const chapterLimit=mode=>mode==='main'?CHAPTERS.length:PREVIOUS_MAIN_STAGES;
// Restore check for the stage fields of a checkpoint.
export function validStage(s){
  if(!Number.isInteger(s.chapter)||s.chapter<0||s.chapter>=chapterLimit(s.mode))return false;
  return s.legacyMainStage===undefined||s.mode==='main'&&Number.isInteger(s.legacyMainStage)&&s.legacyMainStage>=1&&s.legacyMainStage<=PREVIOUS_MAIN_STAGES;
}
// The stage whose scenery and main-mode bosses the battle uses.
export {battleChapter};
// Where challenge wave `wave` sits: k (0..1) on the 18-wave curve, progress (0..1) through the tier band over the
// mode's own waves, and the waves past the end. The oath still uses the former 1–12 wave pacing and late multiplier
// over its nine waves.
export function challengePace(wave,mode){
  const waves=mode==='oath'?OATH_WAVES:CHALLENGE_WAVES,progress=(Math.min(wave,waves)-1)/(waves-1);
  return {k:mode==='oath'?progress*11/(CHALLENGE_WAVES-1):progress,progress,over:Math.max(0,wave-waves)};
}
// Health multiplier at `position` (0..1, already bent) through a tier band. Tier bands are old-curve positions
// (content.js TIERS), so abyss can run past the last public stage.
export const bandHp=(tier,position)=>routeHp(tier.from+(tier.to-tier.from)*position);
// Health multiplier of a six-wave (main or twin) battle. Twin changes the stage difficulty on each wave (`band`).
export const stageHp=({chapter,mode,tier,legacyMainStage,band})=>mode==='twin'?bandHp(TIERS[tier]||TIERS.easy,band):legacyMainStage===undefined?CHAPTERS[chapter].hp:previousStageHp(legacyMainStage);
// One enemy-health multiplier per mode (the boss rush has its own curve in engine.js), measured at the public easy and hard unlock gates.
const MODE_HP=Object.freeze({weekly:.44,oath:.31,twin:.30});
export const modeHp=mode=>MODE_HP[mode]??1;
