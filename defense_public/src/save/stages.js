import {PREVIOUS_MAIN_STAGES,compressedStageAt} from '../content.js';
export const STAGE_REV=2;
export const migratedStage=stage=>Number.isSafeInteger(stage)&&stage>=0&&stage<=PREVIOUS_MAIN_STAGES?Math.floor(compressedStageAt(stage)):stage;
