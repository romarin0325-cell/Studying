// The optional local solo and unlocked artifacts are compiled separately.
// Their save formats never depend on a query string or a mutable browser flag.
export const SOLO=typeof __GARDEN_SOLO__!=='undefined'&&__GARDEN_SOLO__===true;
export const UNLOCKED=typeof __GARDEN_UNLOCKED__!=='undefined'&&__GARDEN_UNLOCKED__===true;
// Content preview (starlight oath, twin-star expedition, companion requests): a bright unlocked test build only.
export const PREVIEW=typeof __GARDEN_PREVIEW__!=='undefined'&&__GARDEN_PREVIEW__===true;
export const TEAM_SIZE=SOLO?1:5;
export const SAVE_KEY=SOLO?'astra.star-garden.expansion-solo.v1':PREVIEW?'astra.star-garden.expansion-preview.v1':UNLOCKED?'astra.star-garden.expansion-unlocked.v1':'astra.star-garden.expansion.v1';
// The expansion keeps its own slot. When that slot is empty the first load reads the original game's
// matching slot as a starting point (read only), so earlier expansion test progress kept under the shared key carries over.
export const ORIGINAL_SAVE_KEY=SOLO?'astra.star-garden.solo.v1':PREVIEW?'astra.star-garden.preview.v1':UNLOCKED?'astra.star-garden.unlocked.v1':'astra.star-garden.test.v1';
