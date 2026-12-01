// The sole boundary to the full-roster test game. Nothing in this package writes
// back to defense/, and the build refuses the 42-character release roster.
import {HEROES,HERO,DEFAULT_DECK} from '../../defense/src/content.js';
import {EXPANSION_IDS} from '../../defense/src/expansion-companions.js';
import {battleMeta} from '../../defense/src/battle.js';
import * as Engine from '../../defense/src/combat/engine.js';

export const SOURCE_REF='codex/defense-full-roster@125f36d';
export const EXPECTED_EXPANSION_IDS=Object.freeze([
  'ancient_soul','victoria','deep_lord','sakura','dainichi_nyorai','gumiho','archangel','sylphid',
  'succubus','skull_dragon','mad_scientist','crystal_dancer','blessing_tail','marshmallow','mimic','silent_librarian',
]);

const actual=[...EXPANSION_IDS].sort(),expected=[...EXPECTED_EXPANSION_IDS].sort();
if(HEROES.length!==58||actual.join()!==expected.join()){
  throw new Error(`Full-roster test contract failed: expected 58 heroes / 16 expansion ids, got ${HEROES.length} / ${actual.length}. Build this lab from codex/defense-full-roster.`);
}

export {HEROES,HERO,DEFAULT_DECK,battleMeta,Engine};
