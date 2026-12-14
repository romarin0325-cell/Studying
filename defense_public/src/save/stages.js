import {PREVIOUS_MAIN_STAGES,compressedStageAt} from '../content.js';
// Revision 1 is the 108-step curve. Keep past routes independent of the live anchors.
export const STAGE_REV=4;
export const REVISION2_STAGES=90;
const REVISION3_ROUTE=Object.freeze([[0,0],[1,1],[4,6],[7,11],[8,14],[9,20],[12,22],[15,24.5],[18,28],[24,38],[30,49],[36,62]].map(Object.freeze));
export const REVISION3_STAGES=REVISION3_ROUTE.at(-1)[0];
const lastStageAt=position=>Math.floor(compressedStageAt(position)+1e-9);
// A revision 1 clear count (old steps) on the current route. Clears round down so no difficulty is skipped.
export const migratedStage=stage=>Number.isSafeInteger(stage)&&stage>=0&&stage<=PREVIOUS_MAIN_STAGES?lastStageAt(stage):stage;
// The old-curve position a revision 2 stage stood for, and that stage on the current route.
export const revision2Position=stage=>stage<=0?0:1+(stage-1)*(PREVIOUS_MAIN_STAGES-1)/(REVISION2_STAGES-1);
export const migratedRevision2Stage=stage=>Number.isSafeInteger(stage)&&stage>=0&&stage<=REVISION2_STAGES?lastStageAt(revision2Position(stage)):stage;
export function revision3Position(stage){
  if(stage<=0)return 0;
  for(let i=1;i<REVISION3_ROUTE.length;i++){
    const [end,to]=REVISION3_ROUTE[i];if(stage>end)continue;
    const [start,from]=REVISION3_ROUTE[i-1];
    return from+(to-from)*(stage-start)/(end-start);
  }
  return REVISION3_ROUTE.at(-1)[1];
}
// The unlock stage a revision 3 account had: its clears, or the rounded stage of older steps it carried.
export function revision3Gate(cleared,legacy=0){
  let stage=0;
  if(legacy>0)for(let i=1;i<REVISION3_ROUTE.length;i++){
    const [end,to]=REVISION3_ROUTE[i],[start,from]=REVISION3_ROUTE[i-1];stage=end;
    if(legacy<=to){stage=start+(end-start)*(legacy-from)/(to-from);break;}
  }
  return Math.max(cleared,Math.round(stage));
}
export const migratedRevision3Stage=stage=>Number.isSafeInteger(stage)&&stage>=0&&stage<=REVISION3_STAGES?lastStageAt(revision3Position(stage)):stage;
