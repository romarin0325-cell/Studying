import test from 'node:test';
import {buildCompanionGuide} from '../scripts/build-companion-guide.mjs';

test('committed companion guide matches a fresh build',async()=>{
  await buildCompanionGuide(undefined,{check:true});
});
