import {PREVIOUS_MAIN_STAGES,compressedStageAt} from '../content.js';
// Revision 1: the 108-step route. Revision 2 (2026-11-24): 90 stages reading it linearly. Revision 3 (2026-12-09): the
// 36-stage route of content.js ROUTE.
export const STAGE_REV=3;
export const REVISION2_STAGES=90;
const lastStageAt=position=>Math.floor(compressedStageAt(position)+1e-9);
// A revision 1 clear count (old steps) on the current route. Clears round down so no difficulty is skipped.
export const migratedStage=stage=>Number.isSafeInteger(stage)&&stage>=0&&stage<=PREVIOUS_MAIN_STAGES?lastStageAt(stage):stage;
// The old-curve position a revision 2 stage stood for, and that stage on the current route.
export const revision2Position=stage=>stage<=0?0:1+(stage-1)*(PREVIOUS_MAIN_STAGES-1)/(REVISION2_STAGES-1);
export const migratedRevision2Stage=stage=>Number.isSafeInteger(stage)&&stage>=0&&stage<=REVISION2_STAGES?lastStageAt(revision2Position(stage)):stage;
