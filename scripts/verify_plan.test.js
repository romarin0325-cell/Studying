'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const test = require('node:test');
const { createPlan } = require('./verify_plan.js');
const { parseNameStatusZ, resolveChanges } = require('./verify.js');

function changes(...files) {
  return files.map(file => ({ status: 'M', paths: [file] }));
}

function ids(plan) {
  return plan.steps.map(step => step.id);
}

// Steps of the changed game itself, without the cross-edition Star Garden check.
function ownSteps(plan) {
  return plan.steps.filter(step => !step.id.startsWith('defense:editions'));
}

function games(plan) {
  return new Set(plan.steps.map(step => step.game));
}

test('save migrator inputs rebuild once before the browser contract test across editions', () => {
  for (const file of ['scripts/build-defense-migrator.mjs', 'scripts/test-defense-migrator.mjs', 'defense/tools/save-migrator.js', 'defense/src/save/legacy.js', 'defense_public/src/profile.js', 'defense_expansion/src/combat/ultimate-effects.js']) {
    const plan=createPlan(changes(file));
    const build=plan.steps.findIndex(s=>s.id==='defense:migrator:1-build'),browser=plan.steps.findIndex(s=>s.id==='defense:migrator:2-browser');
    assert.ok(build>=0&&browser>build,file);
    assert.equal(plan.steps.filter(s=>s.id==='defense:migrator:1-build').length,1,file);
    assert.equal(plan.warnings.some(w=>w.includes('No automated test mapped')),false,file);
  }
});

test('a change to shared Star Garden code checks that the three editions still match', () => {
  for (const file of ['scripts/defense-editions.mjs', 'scripts/defense-editions.json', 'scripts/defense-editions.test.mjs', 'defense/src/combat/audio.js', 'defense_public/tests/combat.test.mjs', 'defense_expansion/scripts/simulate.mjs']) {
    const plan=createPlan(changes(file));
    assert.equal(plan.steps.filter(s=>s.id==='defense:editions').length,1,file);
    assert.equal(plan.warnings.some(w=>w.includes('No automated test mapped')),false,file);
  }
  assert.equal(createPlan(changes('defense/docs/STAGES.md')).steps.some(s=>s.id==='defense:editions'),false);
  assert.equal(createPlan(changes('scripts/defense-editions.mjs')).steps.some(s=>s.id==='defense:editions-tool'),true);
  assert.equal(createPlan(changes('defense/src/combat/audio.js')).steps.some(s=>s.id==='defense:editions-tool'),false);
});

test('retired Card folders select no checks and raise no unmapped-file warning when deleted', () => {
  for (const folder of ['card_deepseek', 'card_astra', 'card_lumen', 'card_claude', 'card_meridian']) {
    const removed = createPlan([
      { status: 'D', paths: [folder + '/build.mjs'] },
      { status: 'D', paths: [folder + '/src/main.js'] },
      { status: 'D', paths: [folder + '/dist/index.html'] }
    ]);
    assert.deepEqual(removed.steps, [], folder);
    assert.deepEqual(removed.warnings, [], folder);
    assert.deepEqual(removed.blocked, [], folder);
  }
});

test('Legacy inputs and its browser scenario build the Legacy output before one browser check', () => {
  for (const file of ['card_legacy/src/legacy.css', 'card_legacy/build.mjs', 'scripts/verify_card_uis.mjs']) {
    const plan = createPlan(changes(file));
    assert.deepEqual([...games(plan)], ['card'], file);
    const smoke = ids(plan).indexOf('card:uis:smoke');
    const build = ids(plan).indexOf('card:legacy:build');
    assert.ok(build >= 0 && build < smoke, file);
    assert.equal(ids(plan).some(id => /^card:(?:astra|lumen):/.test(id)), false, file);
    assert.equal(plan.steps.filter(step => step.args.includes('scripts/verify_card_uis.mjs')).length, 1, file);
    assert.deepEqual(plan.browsers, ['chromium'], file);
    assert.deepEqual(plan.warnings, [], file);
  }
  const legacy = createPlan(changes('card_legacy/src/legacy.js'));
  assert.deepEqual(legacy.detectedGames, ['card']);
  assert.ok(ids(legacy).includes('card:syntax:card_legacy/src/legacy.js'));
  assert.deepEqual(createPlan(changes('card_legacy/README.md', 'card_legacy/dist/DREAMWEAVER-Legacy.html')).steps, []);
});

test('shared Card data rebuilds both UIs and the save converter', () => {
  const plan = createPlan(changes('card/game/data.js'));
  for (const id of ['card:build', 'card:legacy:build']) {
    assert.equal(ids(plan).filter(candidate => candidate === id).length, 1, id);
  }
  assert.deepEqual([...games(plan)], ['card']);
  assert.deepEqual(plan.browsers, ['chromium']);
  assert.equal(plan.steps.filter(step => step.browsers.length).length, 1);
  assert.ok(ids(plan).indexOf('card:migrator:1-build') < ids(plan).indexOf('card:migrator:2-browser'));
  assert.deepEqual(plan.warnings, []);
});

test('shared chain and transfer behavior select the cross-UI check after fresh builds', () => {
  const plan = createPlan(changes('card/game/progress_transfer.js', 'card/game/chain_challenge.js', 'card/game/chain_challenge.css', 'scripts/verify_card_uis.mjs'));
  for (const id of ['card:build', 'card:legacy:build']) {
    assert.ok(ids(plan).indexOf(id) < ids(plan).indexOf('card:uis:smoke'), id);
    assert.equal(ids(plan).filter(candidate => candidate === id).length, 1, id);
  }
  assert.equal(plan.steps.filter(step => step.args.includes('scripts/verify_card_uis.mjs')).length, 1);
  assert.equal(ids(plan).some(id => id.endsWith(':smoke') && id !== 'card:uis:smoke'), false);
  assert.deepEqual([...games(plan)], ['card']);
});

test('Card base controller and styles rebuild only Card, not Legacy', () => {
  for (const file of ['card/src/astra.js', 'card/src/mobile.css']) {
    const plan = createPlan(changes(file));
    assert.ok(ids(plan).includes('card:build'), file);
    assert.equal(ids(plan).includes('card:legacy:build'), false, file);
    assert.equal(ids(plan).some(id => /^card:(?:astra|lumen):/.test(id)), false, file);
    assert.deepEqual(plan.browsers, [], file);
  }
});

test('Star Garden is an isolated target with one build and no commands for other games', () => {
  const plan = createPlan(changes('defense/src/content.js', 'defense/src/app.js', 'defense/src/combat/engine.js', 'defense/dist/StarGardenDefense.html', 'scripts/verify_plan.js'));
  assert.deepEqual(plan.blocked, []);
  assert.deepEqual([...games(plan)], ['defense', 'verification']);
  assert.equal(plan.steps.filter(s => s.id === 'defense:build').length, 1);
  assert.doesNotMatch(plan.steps.map(s => s.args.join(' ')).join('\n'), /lint:defense|test:defense|shooter\/|card\/tests|survivor\//);
  const dedicated = createPlan(changes('defense/src/app.js', 'scripts/verify_plan.js'), { onlyGame: 'shooter' });
  assert.deepEqual(dedicated.steps, []);
  assert.deepEqual(dedicated.blocked, []);
});

test('Star Garden compression inventory and imported build helpers are deployment inputs', () => {
  for (const file of ['defense/docs/ASSET_OPTIMIZATION.json','defense/scripts/image-policy.mjs','defense/scripts/image-pack.mjs','defense/scripts/theme-bright.mjs','defense/assets/optimized/merge/units/luna.webp']) {
    const plan = createPlan(changes(file));
    assert.deepEqual([...games(plan)], ['defense'], file);
    assert.equal(plan.steps.filter(s => s.id === 'defense:build').length, 1, file);
    assert.ok(!plan.browsers.length, file);
  }
});

test('Star Garden build contracts run for preparation inputs and install dependencies even when test-only', () => {
  for (const file of ['defense/scripts/build.mjs', 'defense/scripts/image-policy.mjs', 'defense/scripts/image-pack.mjs', 'defense/docs/ASSET_OPTIMIZATION.json', 'defense/assets/optimized/ui/portraits/zeke.webp']) {
    const plan = createPlan(changes(file));
    const step = plan.steps.find(s => s.id === 'defense:contracts-and-regressions');
    assert.ok(step.args.includes('defense/tests/build.test.mjs'), file);
    assert.equal(step.needsInstall, true, file);
    assert.equal(plan.steps.filter(s => s.id === 'defense:build').length, 1, file);
    assert.deepEqual(plan.browsers, [], file);
    assert.deepEqual([...games(plan)], ['defense'], file);
  }
  const direct = createPlan(changes('defense/tests/build.test.mjs'));
  assert.equal(direct.steps.find(s => s.args.includes('defense/tests/build.test.mjs')).needsInstall, true);
  assert.ok(!direct.steps.some(s => s.id === 'defense:build'));
});

test('Star Garden docs, test-only and unknown paths keep the smallest safe boundary', () => {
  const docs = createPlan(changes('defense/README.md', 'defense/docs/archive/UI_ASSET_RESEARCH.md'));
  assert.deepEqual(docs.steps, []);
  assert.equal(docs.needsInstall, false);
  const tests = createPlan(changes('defense/tests/profile.test.mjs'));
  assert.ok(tests.steps.some(s => s.args.includes('--test')));
  assert.ok(!ids(tests).some(id => id.includes(':build')));
  assert.deepEqual(tests.browsers, []);
  const browser = createPlan(changes('defense/tests/browser.mjs'));
  assert.ok(ids(browser).includes('defense:offline-browser'));
  assert.ok(!ids(browser).includes('defense:build'));
  assert.deepEqual(createPlan(changes('defense/dist/StarGardenDefense.html')).blocked, []);
  assert.deepEqual(createPlan(changes('defense/scripts/unknown.mjs')).blocked, []);
  assert.deepEqual(createPlan(changes('defense/tests/unmapped-helper.mjs')).blocked, []);
});

test('Star Garden presentation-only changes select build without economy or combat tests', () => {
  const plan = createPlan(changes('defense/src/style.css'));
  assert.deepEqual(plan.blocked, []);
  assert.ok(ids(plan).includes('defense:build'));
  assert.ok(!plan.steps.some(s => s.args.includes('--test')));
});

test('Star Garden monthly and render/save helpers select their own contracts without unrelated game commands', () => {
  for (const [file, required] of [['monthly', ['monthly']], ['runtime', ['runtime']]]) {
    const plan = createPlan(changes('defense/src/' + file + '.js'));
    assert.deepEqual(plan.blocked, []);
    assert.deepEqual([...games(plan)], ['defense']);
    const units = plan.steps.find(s => s.id === 'defense:contracts-and-regressions');
    for (const name of required) assert.ok(units.args.includes('defense/tests/' + name + '.test.mjs'));
    assert.doesNotMatch(plan.steps.map(s => s.args.join(' ')).join('\n'), /lint:defense|test:defense|shooter\/|card\/tests|survivor\//);
  }
});

test('Star Garden sources select the existing tests that pin their contracts', () => {
  const contracts = file => createPlan(changes(file)).steps.find(s => s.id === 'defense:contracts-and-regressions');
  const selected = file => (contracts(file)?.args || []).filter(a => a.endsWith('.test.mjs')).map(a => a.slice('defense/tests/'.length, -'.test.mjs'.length));
  const content = ['assets', 'bond', 'combat', 'economy', 'generated-reports', 'independence', 'lines', 'text'];
  for (const [file, expected] of [
    ['defense/src/data.js', content],
    ['defense/src/content.js', content],
    ['defense/src/combat/engine.js', ['combat', 'generated-reports', 'text']],
    ['defense/src/bond.js', ['bond']],
    ['defense/src/smart-auto.js', ['combat']],
    ['defense/src/combat/effects.js', ['companion-vfx', 'lightning-vfx', 'ur-vfx']],
    ['defense/src/combat/render.js', ['assets', 'ur-vfx']],
    ['defense/src/combat/ur-vfx.js', ['ur-vfx']],
    ['defense/src/combat/ur-warm.js', ['ur-vfx']],
    ['defense/src/lab/model.js', ['lab']],
    ['defense/lab.html', ['lab']],
    ['defense/scripts/build-lab.mjs', ['lab']],
    ['defense/src/memorial.js', ['memorial']],
    ['defense/src/course.js', ['study']],
    ['defense/scripts/current-values.mjs', ['generated-reports']],
    ['defense/src/app.js', ['ur-vfx']]
  ]) assert.deepEqual(selected(file), expected, file);
  // The lab inputs rebuild the committed lab (CI compares it); tests that load sharp install dependencies.
  for (const file of ['defense/lab.html', 'defense/scripts/build-lab.mjs']) {
    assert.equal(createPlan(changes(file)).steps.filter(s => s.id === 'defense:build').length, 1, file);
  }
  for (const file of ['defense/src/memorial.js', 'defense/src/course.js', 'defense/src/data.js']) assert.equal(contracts(file).needsInstall, true, file);
  assert.equal(contracts('defense/src/bond.js').needsInstall, false);
});

test('Star Garden local data, copied images, font and font license each validate their own consumer', () => {
  for (const file of ['defense/src/data.js', 'defense/assets/merge/units/luna.webp', 'defense/assets/moonlit/realm-bosses.webp', 'defense/assets/Jua-Regular.ttf', 'defense/assets/Jua-OFL.txt', 'defense/scripts/local-inputs.mjs']) {
    const plan = createPlan(changes(file));
    assert.deepEqual(plan.blocked, [], file);
    assert.deepEqual([...games(plan)], ['defense'], file);
    assert.ok(ids(plan).includes('defense:build'), file + ' build');
    assert.equal(plan.steps.filter(s => s.id === 'defense:build').length, 1);
    assert.doesNotMatch(plan.steps.map(s => s.id).join(' '), /generated-reports|offline-webkit/);
  }
});

test('Star Garden generated JSON alone selects 0 checks without a build or browser', () => {
  for (const file of ['defense/docs/BALANCE_SNAPSHOT.json', 'defense/docs/ASSET_PROVENANCE.json']) {
    const plan = createPlan(changes(file));
    assert.deepEqual(plan.blocked, []);
    assert.deepEqual(plan.steps, []);
    const deleted = createPlan([{ status: 'D', paths: [file] }]);
    assert.deepEqual(deleted.steps, []);
    const renamed = createPlan([{ status: 'R100', paths: [file, 'defense/docs/moved.json'] }]);
    assert.deepEqual(renamed.steps, []);
  }
});

test('Star Garden report generator changes run unit test only', () => {
  for (const file of ['defense/scripts/generated-reports.mjs', 'defense/scripts/report-data.mjs']) {
    const plan = createPlan(changes(file));
    assert.deepEqual(plan.blocked, []);
    assert.deepEqual(plan.browsers, []);
    assert.ok(plan.steps.some(s => s.args.includes('defense/tests/generated-reports.test.mjs')));
    assert.equal(ids(plan).includes('defense:build'), false);
    assert.equal(ids(plan).includes('defense:generated-reports'), false);
  }
});

test('Star Garden packer changes run the dependency-free guard test without a build or install', () => {
  for (const file of ['defense/scripts/art/output-guard.mjs', 'defense/scripts/art/pack_defense_directions.mjs', 'defense/scripts/art/pack-sd.mjs']) {
    const plan = createPlan(changes(file));
    const units = plan.steps.find(s => s.id === 'defense:contracts-and-regressions');
    assert.ok(units && units.args.includes('defense/tests/packer-guard.test.mjs'), file);
    assert.equal(units.needsInstall, false, file);
    assert.equal(ids(plan).includes('defense:build'), false, file);
  }
});

test('public Star Garden product changes select its unit suite once without mapping other games', () => {
  const plan = createPlan(changes('defense_public/tests/profile.test.mjs', 'defense_public/scripts/progression-sim.mjs'));
  assert.deepEqual(plan.detectedGames, ['defense_public']);
  assert.deepEqual(plan.warnings, []);
  // Shared-code changes also run the cross-edition check (its own step); the edition's own steps are unchanged.
  assert.deepEqual(ownSteps(plan).map(step => [step.command, ...step.args]), [['node', '--test', 'defense_public/tests/*.test.mjs']]);
  assert.ok(plan.steps.some(step => step.id === 'defense:editions'));
  assert.deepEqual(plan.browsers, []);
  assert.deepEqual(createPlan(changes('defense_public/README.md', 'defense_public/docs/notes.json')).steps, []);
});

test('public Star Garden deployment inputs select one build with dependencies and the unit suite', () => {
  const inputs = ['src/tempo.js', 'assets/example.webp', 'assets/Jua-OFL.txt', 'index.html', 'package.json', 'docs/ASSET_OPTIMIZATION.json',
    ...['build', 'local-inputs', 'image-pack', 'image-policy', 'theme-bright'].map(name => 'scripts/' + name + '.mjs')];
  for (const files of [...inputs.map(input => [input]), inputs]) {
    const plan = createPlan(changes(...files.map(file => 'defense_public/' + file)));
    assert.deepEqual(ownSteps(plan).map(step=>step.id).filter(id=>!id.startsWith('defense:migrator:')), ['defense_public:build', 'defense_public:build-web', 'defense_public:check-web', 'defense_public:collector:install', 'defense_public:collector:runtime', 'defense_public:contracts-and-regressions', 'defense_public:web-browser']);
    assert.deepEqual(ownSteps(plan)[0].args, ['defense_public/scripts/build.mjs']);
    assert.equal(ownSteps(plan)[0].needsInstall, true);
  }
});

test('public Star Garden browser changes select Chromium and its unit suite', () => {
  const file = 'defense_public/tests/browser.mjs';
  const plan = createPlan(changes(file));
  assert.deepEqual(ownSteps(plan).map(step=>step.id), ['defense_public:contracts-and-regressions', 'defense_public:offline-browser']);
  assert.deepEqual(plan.browsers, ['chromium']);
  assert.deepEqual(ownSteps(plan)[1].args, [file]);
  assert.deepEqual(ownSteps(plan)[1].browsers, ['chromium']);
});

test('public web scripts and collector changes select the HTTP release gate without other games', () => {
  for(const file of ['release.example.json','scripts/public-web.mjs','scripts/check-public.mjs','scripts/serve-public.mjs','tests/public-browser.mjs','tests/analytics.test.mjs','tests/collector.test.mjs','tests/collector-smoke.mjs','deploy/cloudflare/worker.mjs','deploy/cloudflare/wrangler.jsonc','deploy/cloudflare/package-lock.json']){
    const plan=createPlan(changes('defense_public/'+file));
    assert.ok(ids(plan).includes('defense_public:build-web'),file);
    assert.ok(ids(plan).includes('defense_public:collector:runtime'),file);
    assert.deepEqual(plan.browsers,['chromium','webkit'],file);
    assert.ok(ownSteps(plan).every(step=>step.game==='defense_public'),file);
  }
});

test('the public shooter runs its unit tests always and its browser flow only when the page can change', () => {
  const steps = (...files) => createPlan(changes(...files.map(file => 'shooter_public/' + file)));
  for (const file of ['src/app.js', 'src/release.js', 'base/engine.js', 'build.mjs', 'deploy/cloudflare/worker.mjs', 'tests/flow.mjs']) {
    const plan = steps(file);
    assert.deepEqual(plan.detectedGames, ['shooter_public'], file);
    assert.deepEqual(plan.steps.map(step => step.id), ['shooter_public:build', 'shooter_public:contracts-and-regressions', 'shooter_public:flow'], file);
    assert.deepEqual(plan.browsers, ['chromium', 'webkit'], file);
  }
  assert.deepEqual(steps('tools/tempo.mjs', 'tests/game.test.mjs').steps.map(step => step.id), ['shooter_public:contracts-and-regressions']);
  assert.deepEqual(steps('docs/TEMPO.md', 'README.md').steps, []);
  assert.deepEqual(createPlan(changes('shooter/engine.js')).detectedGames, ['shooter']);
});

test('Nocturne runtime builds once and never selects existing game suites', () => {
  const plan = createPlan(changes('survivor/src/engine.js', 'survivor/assets/jasmine.webp', 'scripts/verify_plan.js'));
  assert.deepEqual(plan.blocked, []);
  assert.deepEqual([...games(plan)], ['survivor', 'verification']);
  assert.equal(plan.steps.filter(s => s.id === 'survivor:build').length, 1);
  assert.ok(ids(plan).includes('survivor:contracts-and-regressions'));
  assert.doesNotMatch(plan.steps.map(s => s.args.join(' ')).join('\n'), /lint:defense|test:defense|shooter\/|card\//);
});

test('Nocturne documentation and selector-only edits never run a game; dist-only and unknown paths do not block', () => {
  assert.equal(createPlan(changes('survivor/README.md')).steps.length, 0);
  assert.deepEqual([...games(createPlan(changes('scripts/verify_plan.js')))], ['verification']);
  assert.deepEqual(createPlan(changes('survivor/dist/AstraNocturne.html')).blocked, []);
  assert.deepEqual(createPlan(changes('survivor/mystery.js')).blocked, []);
  const testOnly = createPlan(changes('survivor/tests/profile.test.mjs'));
  assert.equal(ids(testOnly).includes('survivor:build'), false);
  assert.equal(testOnly.needsInstall, false);
  assert.ok(ids(createPlan(changes('survivor/assets/Jua-OFL.txt'))).includes('survivor:build'));
  assert.ok(ids(createPlan(changes('survivor/scripts/prepare-font.py'))).includes('survivor:build'));
});

test('Nocturne does not trigger on external game art changes', () => {
  const plan = createPlan(changes('defense/assets/merge/units/rumi.webp'));
  assert.equal(games(plan).has('survivor'), false);
});

test('Nocturne anatomical processor is a build input; review viewer checks syntax', () => {
  const processor = createPlan(changes('survivor/scripts/art-normalization.mjs'));
  assert.deepEqual(processor.blocked, []);
  assert.deepEqual([...games(processor)], ['survivor']);
  assert.equal(processor.steps.filter(s => s.id === 'survivor:build').length, 1);
  const viewer = createPlan(changes('survivor/scripts/review-art.mjs'));
  assert.deepEqual(viewer.blocked, []);
  assert.deepEqual([...games(viewer)], ['survivor']);
  assert.ok(ids(viewer).includes('survivor:syntax:survivor/scripts/review-art.mjs'));
  assert.equal(ids(viewer).includes('survivor:build'), false);
  assert.equal(ids(viewer).includes('survivor:offline-browser'), false);
});

test('Card-only changes never select Shooter or Defense commands', () => {
  const plan = createPlan(changes('card/game/logic.js'));
  assert.ok(games(plan).has('card'));
  assert.equal(games(plan).has('shooter'), false);
  assert.equal(games(plan).has('defense'), false);
  assert.ok(ids(plan).includes('card:build'));
  assert.ok(ids(plan).includes('card:combat-regression'));
  assert.equal(ids(plan).includes('card:bundle-smoke'), false);
});

test('RELAYMARE or shared Card rules select the headless suite once', () => {
  const files = ['card_pixel/game/src/engine/bridge.js', 'card/game/logic.js'];
  for (const scope of [[files[0]], [files[1]], files]) {
    const plan = createPlan(changes(...scope));
    const steps = plan.steps.filter(s => s.id === 'card:pixel:rules');
    assert.equal(steps.length, 1);
    assert.equal(steps[0].command, 'node');
    assert.deepEqual(steps[0].args, [
      '--test', 'card_pixel/game/tests/bridge.test.mjs', 'card_pixel/game/tests/daily.test.mjs',
      'card_pixel/game/tests/music.test.mjs', 'card_pixel/game/tests/rules.test.mjs', 'card_pixel/game/tests/run.test.mjs'
    ]);
    assert.equal(steps[0].needsInstall, false);
    assert.deepEqual(plan.browsers, ['chromium']);
    assert.equal(ids(plan).filter(id => id === 'card:migrator:2-browser').length, 1);
    assert.deepEqual(plan.warnings, []);
    assert.deepEqual(plan.detectedGames, ['card']);
  }
  const play = createPlan(changes('card_pixel/game/tests/play.mjs'));
  assert.ok(play.steps.every(s => s.args[0] === '--test' || s.args[0] === '--check'));
  assert.deepEqual(play.browsers, []);
  const docs = createPlan(changes('card_pixel/plan/README.md', 'card_pixel/game/README.md'));
  assert.deepEqual(docs.steps, []);
});

test('Shooter-only changes select direct build and combat checks without bundle smoke', () => {
  const plan = createPlan(changes('shooter/engine.js'));
  assert.deepEqual([...games(plan)], ['shooter']);
  assert.ok(ids(plan).includes('shooter:build'));
  assert.ok(ids(plan).includes('shooter:selected-unit-tests'));
  assert.equal(ids(plan).includes('shooter:bundle-smoke'), false);
});

test('non-deployment documentation and AGENTS instructions install and run no game tooling or tests', () => {
  const plan = createPlan(changes('shooter/README.md', 'docs/notes.md', 'AGENTS.md', 'card/AGENTS.override.md', 'docs/verification-policy.md'));
  assert.equal(plan.steps.length, 0);
  assert.equal(plan.needsInstall, false);
  assert.deepEqual(plan.browsers, []);
  assert.match(plan.skipped.join('\n'), /documentation/);
});

test('root package script changes do not select every game', () => {
  const plan = createPlan(changes('package.json'));
  assert.deepEqual(ids(plan), ['verification:selector-fixtures']);
  assert.deepEqual([...games(plan)], ['verification']);
  assert.equal(plan.needsInstall, false);
});

test('Gemini verifier changes select the verifier without a duplicated CI regex', () => {
  const plan = createPlan(changes('scripts/verify_gemini_api_models.js'));
  assert.deepEqual(ids(plan), ['card:direct:scripts/verify_gemini_api_models.js']);
  assert.deepEqual([...games(plan)], ['card']);
});

test('Card learning changes add the data contract without selecting Shooter', () => {
  const plan = createPlan(changes('card/game/vocab_data.js'));
  assert.ok(ids(plan).includes('card:learning-contract'));
  assert.ok(ids(plan).includes('card:build'));
  assert.equal(games(plan).has('shooter'), false);
});

test('renames and deletes preserve every path needed for scope selection', () => {
  const parsed = parseNameStatusZ(
    'R100\0shooter/engine.js\0card/game/logic.js\0D\0shooter/meta.js\0'
  );
  assert.deepEqual(parsed, [
    { status: 'R100', paths: ['shooter/engine.js', 'card/game/logic.js'] },
    { status: 'D', paths: ['shooter/meta.js'] }
  ]);
  const plan = createPlan(parsed);
  assert.equal(games(plan).has('card'), true);
  assert.equal(games(plan).has('shooter'), true);
});

test('moving Shooter manual sources into docs preserves deployment scope without invoking removed source paths', () => {
  const plan = createPlan([
    { status: 'R100', paths: ['shooter/manual.js', 'shooter/docs/manual-content.js'] },
    { status: 'R100', paths: ['shooter/manual-data.js', 'shooter/docs/manual-data.js'] },
    { status: 'D', paths: ['shooter/generate-manual.mjs'] },
    { status: 'D', paths: ['shooter/tests/old-flow.mjs'] },
    { status: 'D', paths: ['shooter/tests/old.test.mjs'] },
    { status: 'M', paths: ['shooter/build.mjs'] }
  ]);
  assert.ok(ids(plan).includes('shooter:build'));
  assert.deepEqual(plan.blocked, []);
  const commands = plan.steps.map(step => step.args.join(' ')).join('\n');
  assert.doesNotMatch(commands, /shooter\/(?:manual\.js|manual-data\.js|generate-manual\.mjs|tests\/old)/);
  assert.equal(games(plan).has('defense'), false);
});

test('distribution-only edits do not block', () => {
  const plan = createPlan(changes('shooter/dist/AstralBloom.html'));
  assert.equal(plan.steps.length, 0);
  assert.deepEqual(plan.blocked, []);
});

test('minimal plans never contain full, balance-matrix, or unrelated game commands', () => {
  const plan = createPlan(changes(
    'scripts/verify.js',
    'shooter/meta.js',
    'shooter/tests/patch-economy.test.mjs'
  ));
  const commands = plan.steps.map(step => [step.command, ...step.args].join(' ')).join('\n');
  assert.doesNotMatch(commands, /verify:full|simulation-balance|test:defense/);
});

test('repository SD workflow selects its own controls without building the game', () => {
  const plan=createPlan(changes('defense/scripts/art/sd-pipeline/artifacts.mjs'));
  const unit=plan.steps.find(s=>s.args[0]==='--test');
  assert.ok(unit.args.includes('defense/tests/sd-pipeline.test.mjs'));
  assert.equal(plan.steps.some(s=>s.id==='defense:build'),false);
  assert.ok(plan.steps.every(s=>s.game==='defense'));
  assert.equal(plan.browsers.includes('chromium'),false);
});

test('changed Shooter tests and their source mappings execute each command once', () => {
  const plan = createPlan(changes(
    'shooter/app.js',
    'shooter/engine.js',
    'shooter/tests/patch-input-flow.mjs',
    'shooter/tests/patch-combat.test.mjs'
  ));
  const inputRuns = plan.steps.filter(step => (
    step.command === 'node'
    && step.args.join(' ') === 'shooter/tests/patch-input-flow.mjs'
  ));
  assert.equal(inputRuns.length, 1);
  const unitSteps = plan.steps.filter(step => step.args[0] === '--test');
  assert.equal(unitSteps.length, 1);
  assert.equal(
    unitSteps[0].args.filter(arg => arg === 'shooter/tests/patch-combat.test.mjs').length,
    1
  );
});

function runGit(cwd, args) {
  const result = spawnSync('git', args, { cwd, encoding: 'utf8' });
  assert.equal(result.status, 0, String(result.stderr || result.stdout));
  return result.stdout.trim();
}

test('merge-base scope excludes changes added only to main after the feature fork', t => {
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'verify-plan-'));
  t.after(() => fs.rmSync(cwd, { recursive: true, force: true }));
  runGit(cwd, ['init', '-b', 'main']);
  runGit(cwd, ['config', 'user.email', 'verify@example.invalid']);
  runGit(cwd, ['config', 'user.name', 'Verify Fixture']);
  fs.writeFileSync(path.join(cwd, 'README.md'), 'base\n');
  runGit(cwd, ['add', 'README.md']);
  runGit(cwd, ['commit', '-m', 'base']);

  runGit(cwd, ['switch', '-c', 'feature']);
  fs.mkdirSync(path.join(cwd, 'shooter'), { recursive: true });
  fs.writeFileSync(path.join(cwd, 'shooter', 'app.js'), 'export const feature = true;\n');
  runGit(cwd, ['add', 'shooter/app.js']);
  runGit(cwd, ['commit', '-m', 'feature']);
  const featureHead = runGit(cwd, ['rev-parse', 'HEAD']);

  runGit(cwd, ['switch', 'main']);
  fs.mkdirSync(path.join(cwd, 'card', 'game'), { recursive: true });
  fs.writeFileSync(path.join(cwd, 'card', 'game', 'logic.js'), 'export const mainOnly = true;\n');
  runGit(cwd, ['add', 'card/game/logic.js']);
  runGit(cwd, ['commit', '-m', 'main only']);
  const currentMain = runGit(cwd, ['rev-parse', 'HEAD']);

  const scope = resolveChanges({
    cwd,
    baseRef: currentMain,
    headRef: featureHead,
    includeWorktree: false
  });
  const files = scope.changes.flatMap(change => change.paths);
  assert.deepEqual(files, ['shooter/app.js']);
});

test('the PR workflow installs only the browsers the selector requests', () => {
  const workflow = fs.readFileSync(path.join(__dirname, '../.github/workflows/verify.yml'), 'utf8');
  assert.match(workflow, /needs_chromium == 'true'[\s\S]*npx playwright install --with-deps chromium/);
  assert.match(workflow, /needs_webkit == 'true'[\s\S]*npx playwright install --with-deps webkit/);
  assert.equal(createPlan(changes('defense/tests/browser.mjs')).browsers.includes('chromium'), true);
  assert.equal(createPlan(changes('defense/docs/archive/MEMORIAL_MEDIA.md')).browsers.includes('chromium'), false);
});

test('missing refs fail as BLOCKED_SCOPE rather than selecting zero tests', () => {
  assert.throws(
    () => resolveChanges({
      baseRef: 'refs/heads/definitely-missing',
      headRef: 'HEAD',
      includeWorktree: false
    }),
    error => error && error.code === 'BLOCKED_SCOPE'
  );
});

test('an Astra 6.3 presentation change builds it once before its browser scenarios', () => {
  for (const file of ['card-astra6.3/src/battle.css', 'card-astra6.3/src/stage.js', 'card-astra6.3/build.mjs', 'card-astra6.3/tests/play.mjs', 'card-astra6.3/dist/DREAMWEAVER.html']) {
    const plan = createPlan(changes(file));
    const build = plan.steps.findIndex(s => s.id === 'card:astra63:1-build');
    assert.ok(build >= 0, file);
    for (const name of ['catalog', 'play', 'transfer', 'shared', 'screens']) {
      assert.ok(plan.steps.findIndex(s => s.id === 'card:astra63:2-' + name) > build, file + ' ' + name);
    }
    assert.equal(plan.warnings.some(w => w.includes('No automated test mapped')), false, file);
  }
  assert.equal(ids(createPlan(changes('card-astra6.3/README.md'))).some(id => id.startsWith('card:astra63')), false);
});
