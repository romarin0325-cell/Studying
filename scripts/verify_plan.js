'use strict';

const path = require('path');

const ACTIVE_ROOT_GAMES = Object.freeze(['card', 'shooter', 'shooter_public', 'survivor', 'defense', 'defense_public', 'defense_expansion']);
const ALL_GAMES = Object.freeze(['card', 'shooter', 'shooter_public', 'defense', 'survivor', 'defense_public', 'defense_expansion']);

function normalizePath(file) {
  return String(file || '').replace(/\\/g, '/').replace(/^\.\//, '');
}

function changePaths(changes) {
  const files = new Set();
  for (const change of changes || []) {
    for (const file of change.paths || []) {
      const normalized = normalizePath(file);
      if (normalized) files.add(normalized);
    }
  }
  return [...files].sort();
}

function currentChangePaths(changes) {
  const files = new Set();
  for (const change of changes || []) {
    const status = String(change.status || '').charAt(0);
    if (status === 'D') continue;
    const paths = change.paths || [];
    const currentPaths = status === 'R' || status === 'C'
      ? paths.slice(-1)
      : paths;
    for (const file of currentPaths) {
      const normalized = normalizePath(file);
      if (normalized) files.add(normalized);
    }
  }
  return [...files].sort();
}

function isDocumentation(file) {
  if (/^defense(?:_public)?\/docs\/ASSET_OPTIMIZATION\.json$/.test(file)) return false;
  if (/^(?:survivor|defense|defense_public|defense_expansion)\/assets\/Jua-OFL\.txt$/.test(file)) return false;
  const lower = file.toLowerCase();
  return (
    lower.endsWith('.md')
    || lower.endsWith('.txt')
    || lower.endsWith('.adoc')
    || lower.startsWith('docs/')
    || /\/docs\//.test(lower)
  );
}

function isVerificationPath(file) {
  return (
    file === 'package.json'
    || file === 'package-lock.json'
    || file === 'scripts/verify.js'
    || file === 'scripts/verify_plan.js'
    || file === 'scripts/verify_plan.test.js'
    || /^\.github\/workflows\/(?:verify|defense)\.yml$/.test(file)
  );
}

function makeStep(id, game, description, command, args, options = {}) {
  return {
    id,
    game,
    description,
    command,
    args,
    needsInstall: Boolean(options.needsInstall),
    browsers: [...new Set(options.browsers || [])]
  };
}

function addStep(plan, step) {
  const signature = candidate => (
    candidate.command + '\0' + candidate.args.join('\0')
  );
  if (!plan.steps.some(existing => (
    existing.id === step.id || signature(existing) === signature(step)
  ))) {
    plan.steps.push(step);
  }
}

function addNodeCheck(plan, game, file) {
  addStep(
    plan,
    makeStep(
      game + ':syntax:' + file,
      game,
      'Parse changed JavaScript: ' + file,
      'node',
      ['--check', file]
    )
  );
}

function addNodeTest(plan, game, id, description, files) {
  const unique = [...new Set(files)].sort();
  if (unique.length === 0) return;
  addStep(plan, makeStep(id, game, description, 'node', ['--test', ...unique]));
}

function addBrowserScript(plan, game, id, description, file, browsers = ['chromium']) {
  addStep(
    plan,
    makeStep(id, game, description, 'node', [file], {
      needsInstall: true,
      browsers
    })
  );
}

function planCard(plan, files) {
  const cardFiles = files.filter(file => file.startsWith('card/'));
  const productFiles = cardFiles.filter(file => !isDocumentation(file));
  const directScripts = files.filter(file => (
    (file.startsWith('scripts/verify_card_') && file !== 'scripts/verify_card_uis.mjs')
    || file === 'scripts/verify_gemini_api_models.js'
  ));

  for (const script of directScripts) {
    addStep(
      plan,
      makeStep(
        'card:direct:' + script,
        'card',
        'Run the changed Card contract check: ' + script,
        'node',
        [script]
      )
    );
  }

  const directTests = productFiles.filter(file => /^card\/tests\/.+\.mjs$/.test(file));
  for (const testFile of directTests) {
    addBrowserScript(
      plan,
      'card',
      'card:test:' + testFile,
      'Run the changed Card browser scenario: ' + testFile,
      testFile
    );
  }

  const sourceFiles = productFiles.filter(file => (
    !file.startsWith('card/tests/')
    && !file.startsWith('card/dist/')
    && !file.startsWith('card/tools/')
    && file !== 'card/AGENTS.override.md'
  ));
  for (const file of sourceFiles.filter(file => /\.(?:js|mjs|cjs)$/.test(file))) {
    addNodeCheck(plan, 'card', file);
  }

  if (sourceFiles.some(file => (
    /^card\/game\/(?:vocab_data|collocation_data|toeic|toeic_explanations|data)\.js$/.test(file)
  ))) {
    addStep(
      plan,
      makeStep(
        'card:learning-contract',
        'card',
        'Check the changed Card learning data contract',
        'node',
        ['scripts/verify_card_learning_data.js']
      )
    );
  }
  if (sourceFiles.some(file => /(?:music_data|music_player)\.js$/.test(file))) {
    addStep(
      plan,
      makeStep(
        'card:music-contract',
        'card',
        'Check the changed Card music behavior',
        'node',
        ['scripts/verify_card_music_player.js']
      )
    );
  }
  if (sourceFiles.some(file => /(?:battle_runtime|rpg_features|logic)\.js$/.test(file))) {
    addStep(
      plan,
      makeStep(
        'card:combat-regression',
        'card',
        'Check the closest Card combat regressions',
        'node',
        ['scripts/verify_card_combat_regressions.js']
      )
    );
  }
  if (sourceFiles.some(file => /(?:data|card_pool_rules|card_pool_view)\.js$/.test(file))) {
    addStep(
      plan,
      makeStep(
        'card:basic-sets',
        'card',
        'Check Card data and basic-set boundaries',
        'node',
        ['scripts/verify_card_basic_sets.js']
      )
    );
  }

  if (sourceFiles.length > 0) {
    addStep(
      plan,
      makeStep(
        'card:build',
        'card',
        'Build the changed DREAMWEAVER deployment input once',
        'npm',
        ['run', 'build:card'],
        { needsInstall: true }
      )
    );
  }
}

// The standalone Legacy presentation reads current card/game inputs. Its browser scenario
// (progress transfer, chain challenge, mobile surfaces) runs only for Legacy or shared-behavior changes.
function planCardLegacy(plan, files, currentFiles) {
  const legacy = currentFiles.filter(file => /^card_legacy\/(?:(?:src|assets)\/|(?:build\.mjs|package\.json)$)/.test(file) && !isDocumentation(file));
  const legacyBrowser = legacy.length > 0 || files.some(file => (
    file === 'scripts/verify_card_uis.mjs'
    || /^card\/game\/(?:progress_transfer\.js|chain_challenge\.(?:js|css))$/.test(file)
  ));
  const sharedGame = files.some(file => file === 'card/build-shared.mjs' || (file.startsWith('card/game/') && !isDocumentation(file)));

  for (const file of legacy.filter(file => /\.(?:js|mjs)$/.test(file))) addNodeCheck(plan, 'card', file);
  if (sharedGame || legacyBrowser) {
    addStep(plan, makeStep('card:legacy:build', 'card', 'Build the standalone Legacy presentation', 'node', ['card_legacy/build.mjs']));
  }
  if (legacyBrowser) {
    addBrowserScript(plan, 'card', 'card:uis:smoke', 'Check Legacy progress transfer, chain challenge and mobile UI', 'scripts/verify_card_uis.mjs');
  }
}

// Astra 6.3 is a standalone presentation over current card/game. Its build and
// five browser scenarios run when the presentation itself changes.
function planCardAstra63(plan, files, currentFiles) {
  const isAstraSource = file => /^card-astra6\.3\/(?:(?:src|assets|tests)\/|(?:build\.mjs|package\.json)$)/.test(file) && !isDocumentation(file);
  for (const file of currentFiles.filter(file => isAstraSource(file) && /\.(?:js|mjs)$/.test(file))) addNodeCheck(plan, 'card', file);
  const touched = files.some(file => isAstraSource(file) || file.startsWith('card-astra6.3/dist/'));
  if (!touched) return;
  addStep(plan, makeStep('card:astra63:1-build', 'card', 'Build the Astra 6.3 presentation', 'node', ['card-astra6.3/build.mjs']));
  for (const name of ['catalog', 'play', 'transfer', 'shared', 'screens']) {
    addBrowserScript(plan, 'card', 'card:astra63:2-' + name, 'Run the Astra 6.3 browser scenario: ' + name, 'card-astra6.3/tests/' + name + '.mjs');
  }
}

function planCardPixel(plan, files, currentFiles) {
  const isPixelGameSource = file => file.startsWith('card_pixel/game/') && !isDocumentation(file);
  for (const file of currentFiles.filter(file => isPixelGameSource(file) && /\.(?:js|mjs|cjs)$/.test(file))) {
    addNodeCheck(plan, 'card', file);
  }
  if (files.some(file => isPixelGameSource(file) || /^card\/game\/[^/]+\.js$/.test(file))) {
    addNodeTest(plan, 'card', 'card:pixel:rules', 'Check the Pixel Relay bridge and run rules', [
      'card_pixel/game/tests/bridge.test.mjs',
      'card_pixel/game/tests/rules.test.mjs',
      'card_pixel/game/tests/run.test.mjs',
      'card_pixel/game/tests/music.test.mjs',
      'card_pixel/game/tests/daily.test.mjs'
    ]);
  }
}

function planShooter(plan, files, currentFiles) {
  const current = new Set(currentFiles);
  const shooterFiles = files.filter(file => file.startsWith('shooter/'));
  const productFiles = shooterFiles.filter(file => !isDocumentation(file));
  const directUnitTests = productFiles.filter(file => current.has(file) && /^shooter\/tests\/.+\.test\.mjs$/.test(file));
  const selectedUnitTests = new Set(directUnitTests);
  const directFlowTests = productFiles.filter(file => (
    current.has(file) && /^shooter\/tests\/.+\.mjs$/.test(file) && !file.endsWith('.test.mjs')
  ));

  for (const testFile of directFlowTests) {
    addBrowserScript(
      plan,
      'shooter',
      'shooter:test:' + testFile,
      'Run the changed Shooter browser scenario: ' + testFile,
      testFile
    );
  }

  const sourceFiles = productFiles.filter(file => (
    !file.startsWith('shooter/tests/')
    && !file.startsWith('shooter/dist/')
    && !file.startsWith('shooter/artifacts/')
  ));
  for (const file of sourceFiles.filter(file => current.has(file) && /\.(?:js|mjs|cjs)$/.test(file))) {
    addNodeCheck(plan, 'shooter', file);
  }

  if (sourceFiles.includes('shooter/meta.js')) {
    selectedUnitTests.add('shooter/tests/patch-economy.test.mjs');
  }
  if (sourceFiles.some(file => file === 'shooter/engine.js' || file === 'shooter/content.js')) {
    selectedUnitTests.add('shooter/tests/patch-combat.test.mjs');
  }
  if (sourceFiles.some(file => (
    file === 'shooter/sync-learning.mjs'
    || file.startsWith('shooter/learning/')
  ))) {
    addStep(
      plan,
      makeStep(
        'shooter:learning-contract',
        'shooter',
        'Check the Card-to-Shooter learning snapshot contract',
        'node',
        ['shooter/sync-learning.mjs', '--check']
      )
    );
  }
  addNodeTest(
    plan,
    'shooter',
    'shooter:selected-unit-tests',
    'Run changed and closest Shooter unit regressions once',
    [...selectedUnitTests]
  );

  if (sourceFiles.length > 0) {
    addStep(
      plan,
      makeStep(
        'shooter:build',
        'shooter',
        'Build the changed AstralBloom deployment input once',
        'npm',
        ['run', 'build', '--prefix', 'shooter'],
        { needsInstall: true }
      )
    );
  }
}

// The public shooter (shooter_public/) keeps its own copy of the original's combat and art in base/.
// Its unit tests take seconds, so they always run together; the browser flow runs when the page can change.
function planShooterPublic(plan, files, currentFiles) {
  const game = 'shooter_public';
  const product = files.filter(file => file.startsWith(game + '/') && !isDocumentation(file));
  if (!product.length) return;
  const page = product.some(file => /^shooter_public\/(?:base\/|src\/|dist\/|deploy\/cloudflare\/|build\.mjs$|tools\/(?:bundle|serve|local-d1)\.mjs$|tests\/flow\.mjs$)/.test(file));
  addStep(plan, makeStep(game + ':contracts-and-regressions', game, 'Run the public shooter tests once', 'node', ['--test', game + '/tests/*.test.mjs']));
  if (!page) return;
  addStep(plan, makeStep(game + ':build', game, 'Build the public shooter once', 'node', [game + '/build.mjs'], { needsInstall: true }));
  addBrowserScript(plan, game, game + ':flow', 'Play the public shooter from the first tap to the ending at phone sizes', game + '/tests/flow.mjs', ['chromium', 'webkit']);
  plan.steps.find(step => step.id === game + ':flow').args.push('chromium', 'webkit');
}

function planSurvivor(plan, files, currentFiles) {
  const product = files.filter(file => file.startsWith('survivor/') && !isDocumentation(file));
  if (!product.length) return;
  const inputs = product.filter(file => /^survivor\/(?:src\/|assets\/|scripts\/(?:(?:build|prepare-assets|pack-jasmine|art-normalization)\.mjs|prepare-font\.py)$|index\.html$|package\.json$)/.test(file));
  const current = new Set(currentFiles);
  const direct = product.filter(file => current.has(file) && /^survivor\/tests\/.*\.test\.mjs$/.test(file));
  const checks = new Set(direct);

  if (inputs.some(file => /survivor\/src\/(?:engine|combat|weapons)\.js/.test(file))) checks.add('survivor/tests/engine.test.mjs');
  if (inputs.some(file => /survivor\/src\/(?:profile|save|storage)\.js/.test(file))) checks.add('survivor/tests/profile.test.mjs');

  addNodeTest(plan, 'survivor', 'survivor:contracts-and-regressions', 'Check Nocturne combat and persistence contracts', [...checks]);
  if (checks.has('survivor/tests/assets.test.mjs')) {
    const step = plan.steps.find(s => s.id === 'survivor:contracts-and-regressions');
    if (step) step.needsInstall = true;
  }

  // Standalone scripts outside build
  const standaloneScripts = product.filter(file => current.has(file) && file.startsWith('survivor/scripts/') && !inputs.includes(file) && /\.(?:js|mjs|cjs)$/.test(file));
  for (const file of standaloneScripts) addNodeCheck(plan, 'survivor', file);

  if (inputs.length) {
    addStep(plan, makeStep('survivor:build', 'survivor', 'Build the changed offline Nocturne inputs once', 'node', ['survivor/scripts/build.mjs'], { needsInstall: true }));
  }
  if (product.some(file => file === 'survivor/tests/browser.mjs')) {
    addBrowserScript(plan, 'survivor', 'survivor:offline-browser', 'Play the committed standalone HTML offline at mobile and desktop sizes', 'survivor/tests/browser.mjs');
  }
  if (product.some(file => file === 'survivor/tests/browser-webkit.mjs')) {
    addBrowserScript(plan, 'survivor', 'survivor:offline-webkit', 'Check Nocturne file playback, resume and backup import in WebKit', 'survivor/tests/browser-webkit.mjs', ['webkit']);
  }
}

function planDefense(plan, files, currentFiles) {
  const product = files.filter(file => file.startsWith('defense/') && !isDocumentation(file));
  if (!product.length) return;
  // lab.html and build-lab.mjs are inputs of the committed balance lab, which build.mjs writes and checks with the release.
  const inputs = product.filter(file => /^defense\/(?:src\/|assets\/|index\.html$|lab\.html$|package\.json$|docs\/ASSET_OPTIMIZATION\.json$|scripts\/(?:build|build-lab|local-inputs|image-pack|image-policy|theme-bright)\.mjs$)/.test(file));
  const current = new Set(currentFiles);
  const direct = product.filter(file => current.has(file) && /^defense\/tests\/.*\.test\.mjs$/.test(file));

  // Standalone scripts outside build
  const standaloneScripts = product.filter(file => current.has(file) && file.startsWith('defense/scripts/') && !inputs.includes(file) && /\.(?:js|mjs|cjs)$/.test(file));
  for (const file of standaloneScripts) addNodeCheck(plan, 'defense', file);

  const checks = new Set(direct);
  const add = name => checks.add('defense/tests/' + name + '.test.mjs');

  if (product.some(file => /^defense\/scripts\/art\/sd-pipeline\//.test(file))) add('sd-pipeline');

  if (inputs.some(file => /^defense\/(?:docs\/ASSET_OPTIMIZATION\.json$|scripts\/(?:build|image-pack|image-policy|local-inputs)\.mjs$|assets\/optimized\/ui\/)/.test(file))) add('build');
  // Each source selects the existing tests that pin its contract. data.js and content.js hold every number,
  // text, roster entry and relic, so they select the text/number, economy, combat, roster and report checks.
  // Sources read by the generated reports select generated-reports, which compares the committed
  // CURRENT_VALUES.md and JSON reports with them.
  for (const [pattern, names] of [
    [/^defense\/src\/(?:data|content)\.js$/, ['text', 'economy', 'combat', 'assets', 'independence', 'lines', 'bond', 'generated-reports']],
    [/^defense\/src\/economy\.js$/, ['economy', 'generated-reports']],
    [/^defense\/src\/combat\/engine\.js$/, ['combat', 'text', 'generated-reports']],
    [/^defense\/src\/combat\/ultimate-(?:rules|effects)\.js$/, ['combat', 'ultimate-effects', 'text', 'generated-reports']],
    [/^defense\/src\/(?:battle|smart-auto)\.js$/, ['combat']],
    [/^defense\/src\/profile\.js$/, ['profile', 'generated-reports']],
    [/^defense\/src\/save\//, ['profile', 'save-migration', 'preview', 'study', 'bond', 'monthly']],
    [/^defense\/src\/monthly\.js$/, ['monthly']],
    [/^defense\/src\/runtime\.js$/, ['runtime']],
    [/^defense\/src\/bond\.js$/, ['bond']],
    [/^defense\/src\/lines\.js$/, ['lines']],
    [/^defense\/src\/test-unlock\.js$/, ['dawn']],
    [/^defense\/src\/memorial\.js$/, ['memorial']],
    [/^defense\/src\/(?:new-)?memorial-media\.js$/, ['replace-memorials', 'generated-reports']],
    [/^defense\/src\/library\.js$/, ['study', 'generated-reports']],
    [/^defense\/src\/(?:course|quiz|tutor)\.js$/, ['study']],
    [/^defense\/src\/(?:asset-policy|portrait-layout|combat\/render)\.js$/, ['assets']],
    [/^defense\/src\/combat\/effects\.js$/, ['companion-vfx', 'lightning-vfx']],
    [/^defense\/src\/(?:app|combat\/(?:ur-vfx|ur-warm|render|effects))\.js$/, ['ur-vfx']],
    [/^defense\/src\/combat\/(?:new-)?companion-vfx\.js$/, ['companion-vfx']],
    [/^defense\/src\/combat\/lightning-vfx\.js$/, ['lightning-vfx']],
    [/^defense\/(?:src\/lab\/|lab\.html$|scripts\/build-lab\.mjs$)/, ['lab']],
    [/^defense\/scripts\/requested-stage-sim\.mjs$/, ['requested-stage-sim']],
    [/^defense\/scripts\/(?:analyze|report-data|current-values|generated-reports)\.mjs$/, ['generated-reports']]
  ]) {
    if (product.some(file => pattern.test(file))) names.forEach(add);
  }
  // The packer guard test imports only output-guard.mjs (no sharp), so it needs no install.
  if (product.some(file => /^defense\/scripts\/art\/(?:output-guard|pack_defense_directions|pack-sd)\.mjs$/.test(file))) add('packer-guard');

  addNodeTest(plan, 'defense', 'defense:contracts-and-regressions', 'Check Star Garden collection, growth, tickets and actual combat regressions', [...checks]);
  // These tests load sharp or esbuild.
  if (['assets', 'build', 'companion-vfx', 'generated-reports', 'memorial', 'replace-memorials', 'solo', 'study'].some(name => checks.has('defense/tests/' + name + '.test.mjs'))) {
    const step = plan.steps.find(s => s.id === 'defense:contracts-and-regressions');
    if (step) step.needsInstall = true;
  }

  if (inputs.length) {
    addStep(plan, makeStep('defense:build', 'defense', 'Build Star Garden from its deployment inputs once', 'node', ['defense/scripts/build.mjs'], { needsInstall: true }));
  }
  if (product.includes('defense/tests/browser.mjs')) {
    addBrowserScript(plan, 'defense', 'defense:offline-browser', 'Exercise the standalone portrait UI, draft and resume offline', 'defense/tests/browser.mjs');
  }
}

function planDefensePublic(plan, files, currentFiles) {
  const game = 'defense_public';
  const product = files.filter(file => file.startsWith(game + '/') && !isDocumentation(file));
  if (!product.length) return;
  const inputs = /^defense_public\/(?:src\/|assets\/|index\.html$|package\.json$|docs\/ASSET_OPTIMIZATION\.json$|scripts\/(?:build|local-inputs|image-pack|image-policy|theme-bright)\.mjs$)/;
  addStep(plan, makeStep(game + ':contracts-and-regressions', game, 'Run the public Star Garden tests once', 'node', ['--test', game + '/tests/*.test.mjs'], { needsInstall: true }));
  if (product.some(file => inputs.test(file))) {
    addStep(plan, makeStep(game + ':build', game, 'Build public Star Garden from its deployment inputs once', 'node', [game + '/scripts/build.mjs'], { needsInstall: true }));
  }
  const web = product.some(file => inputs.test(file) || /^defense_public\/(?:release\.example\.json$|deploy\/cloudflare\/|scripts\/(?:public-web|check-public|serve-public)\.mjs$|tests\/(?:public-browser|public-web\.test|analytics\.test|collector(?:-smoke|\.test))\.mjs$)/.test(file));
  if (web) {
    addStep(plan, makeStep(game + ':build-web', game, 'Build only the allowlisted public web artifact', 'node', [game + '/scripts/build.mjs', '--public-web'], { needsInstall: true }));
    addStep(plan, makeStep(game + ':check-web', game, 'Check hashes, source exposure and security headers', 'node', [game + '/scripts/check-public.mjs']));
    addStep(plan, makeStep(game + ':collector:install', game, 'Install the isolated locked Cloudflare test tools', 'npm', ['ci', '--prefix', game + '/deploy/cloudflare', '--no-audit', '--no-fund'], { needsInstall: true }));
    addStep(plan, makeStep(game + ':collector:runtime', game, 'Exercise the collector on local workerd and D1 without deploying', 'node', [game + '/tests/collector-smoke.mjs'], { needsInstall: true }));
    addBrowserScript(plan, game, game + ':web-browser', 'Check the actual HTTP release on mobile Chromium and WebKit', game + '/tests/public-browser.mjs', ['chromium', 'webkit']);
  }
  const browser = game + '/tests/browser.mjs';
  if (currentFiles.includes(browser)) addBrowserScript(plan, game, game + ':offline-browser', 'Run the public Star Garden browser scenario', browser);
}

// The expansion (defense_expansion/) is the original game plus the sixteen card companions, kept as a separate
// version until the owner decides whether they join the original. It runs its whole suite whenever it changes.
function planDefenseExpansion(plan, files, currentFiles) {
  const game = 'defense_expansion';
  const product = files.filter(file => file.startsWith(game + '/') && !isDocumentation(file));
  if (!product.length) return;
  const inputs = /^defense_expansion\/(?:src\/|assets\/|index\.html$|lab\.html$|companion-guide\.html$|package\.json$|docs\/ASSET_OPTIMIZATION\.json$|scripts\/(?:build|build-lab|build-companion-guide|local-inputs|image-pack|image-policy|theme-bright)\.mjs$)/;
  addStep(plan, makeStep(game + ':contracts-and-regressions', game, 'Run the expansion Star Garden tests once', 'node', ['--test', game + '/tests/*.test.mjs'], { needsInstall: true }));
  if (product.some(file => inputs.test(file))) {
    addStep(plan, makeStep(game + ':build', game, 'Build expansion Star Garden and its balance lab from their inputs once', 'node', [game + '/scripts/build.mjs'], { needsInstall: true }));
  }
  const browser = game + '/tests/browser.mjs';
  if (currentFiles.includes(browser)) addBrowserScript(plan, game, game + ':offline-browser', 'Run the expansion Star Garden browser scenario', browser);
}

function createPlan(changes, options = {}) {
  const files = changePaths(changes);
  const currentFiles = currentChangePaths(changes);
  const onlyGame = options.onlyGame || null;
  if (onlyGame && !ALL_GAMES.includes(onlyGame)) {
    throw new Error('Unknown game: ' + onlyGame);
  }

  const plan = {
    files,
    detectedGames: ALL_GAMES.filter(game => files.some(file => file.startsWith(game + '/') || (
      game === 'card' && /^(?:card_legacy\/|card_pixel\/game\/)/.test(file)
    ))),
    steps: [],
    skipped: [],
    warnings: [],
    blocked: []
  };

  const verificationFiles = files.filter(isVerificationPath);
  if (!onlyGame && verificationFiles.length > 0) {
    addStep(
      plan,
      makeStep(
        'verification:selector-fixtures',
        'verification',
        'Run range-selection and command-isolation fixtures',
        'node',
        ['--test', 'scripts/verify_plan.test.js']
      )
    );
  }

  if (files.includes('package-lock.json')) {
    plan.warnings.push(
      'Shared dependency compatibility is not automatically claimed for games without changed product files.'
    );
  }

  const shouldPlan = game => !onlyGame ? ACTIVE_ROOT_GAMES.includes(game) : onlyGame === game;
  if (shouldPlan('card')) {
    planCard(plan, files);
    planCardLegacy(plan, files, currentFiles);
    planCardPixel(plan, files, currentFiles);
    planCardAstra63(plan, files, currentFiles);
    if (files.some(file => /^(?:card\/(?:game\/(?:data|logic|save|card_pool_rules|progress_transfer)\.js$|tools\/|dist\/CardSaveMigrator\.html$)|card_pixel\/game\/(?:core\/|src\/(?:engine|content)\/|src\/ui\/storage\.js$|tools\/core-bundle\.mjs$|assets\/sprites\.json$)|scripts\/(?:build|test)-card-migrator\.mjs$)/.test(file))) {
      addStep(plan, makeStep('card:migrator:1-build', 'card', 'Build the offline Card save converter', 'node', ['scripts/build-card-migrator.mjs'], { needsInstall: true }));
      addBrowserScript(plan, 'card', 'card:migrator:2-browser', 'Restore converted files in the shipped games', 'scripts/test-card-migrator.mjs');
    }
  }
  if (shouldPlan('shooter')) planShooter(plan, files, currentFiles);
  if (shouldPlan('shooter_public')) planShooterPublic(plan, files, currentFiles);
  if (shouldPlan('defense')) planDefense(plan, files, currentFiles);
  if (shouldPlan('defense_public')) planDefensePublic(plan, files, currentFiles);
  if (shouldPlan('defense_expansion')) planDefenseExpansion(plan, files, currentFiles);
  if (shouldPlan('survivor')) planSurvivor(plan, files, currentFiles);

  // The offline migrator bundles all three editions. It lives outside any one game's
  // independent runtime tree, but must be rebuilt and tested when its inputs change.
  const migratorInput = file => /^(?:defense(?:_public|_expansion)?\/src\/|defense\/tools\/|defense\/dist\/StarGardenSaveMigrator\.html$|scripts\/(?:build|test)-defense-migrator\.mjs$)/.test(file);
  if ((!onlyGame || /^defense(?:_public|_expansion)?$/.test(onlyGame)) && files.some(migratorInput)) {
    addStep(plan, makeStep('defense:migrator:1-build', 'defense', 'Build the offline save migrator for every save variant', 'node', ['scripts/build-defense-migrator.mjs'], { needsInstall: true }));
    addBrowserScript(plan, 'defense', 'defense:migrator:2-browser', 'Check migration and downloaded game backups offline', 'scripts/test-defense-migrator.mjs');
  }

  // The editions copy shared code instead of importing it; scripts/defense-editions.json lists what must stay equal.
  const editionInput = file => /^(?:defense(?:_public|_expansion)?\/(?:src|tests|scripts|tools)\/|scripts\/defense-editions\.(?:mjs|json|test\.mjs)$)/.test(file);
  if ((!onlyGame || /^defense(?:_public|_expansion)?$/.test(onlyGame)) && files.some(editionInput)) {
    addStep(plan, makeStep('defense:editions', 'defense', 'Check the files the three Star Garden editions share are still the same', 'node', ['scripts/defense-editions.mjs', '--check']));
  }
  if (files.some(file => /^scripts\/defense-editions\.(?:mjs|test\.mjs)$/.test(file))) {
    addStep(plan, makeStep('defense:editions-tool', 'defense', 'Run the edition checker\'s own tests', 'node', ['--test', 'scripts/defense-editions.test.mjs']));
  }

  for (const game of plan.detectedGames) {
    if (onlyGame && game !== onlyGame) {
      plan.skipped.push(game + ' is outside the requested dedicated game scope.');
    }
  }

  const ordinaryDocs = files.filter(file => isDocumentation(file) && !isVerificationPath(file));
  if (ordinaryDocs.length > 0) {
    plan.skipped.push('Runtime checks are not selected for non-deployment documentation.');
  }

  const mapped = new Set([
    ...files.filter(isVerificationPath),
    ...files.filter(file => ALL_GAMES.some(game => file.startsWith(game + '/'))),
    ...files.filter(file => file.startsWith('card_legacy/')),
    ...files.filter(file => file.startsWith('card-astra6.3/')),
    ...files.filter(file => file.startsWith('card_pixel/game/')),
    ...files.filter(file => /^card_(?:deepseek|astra|lumen|claude|meridian)\//.test(file) && !currentFiles.includes(file)),
    ...files.filter(file => file.startsWith('scripts/verify_card_')),
    ...files.filter(file => file === 'scripts/verify_gemini_api_models.js'),
    ...files.filter(file => /^scripts\/(?:build|test)-(?:card|defense)-migrator\.mjs$/.test(file)),
    ...files.filter(file => /^scripts\/defense-editions\.(?:mjs|json|test\.mjs)$/.test(file)),
    ...ordinaryDocs,
    ...files.filter(file => file.startsWith('rpg/')),
    '.gitignore',
    '.gitattributes'
  ]);
  const unselectedExecutable = files.filter(file => (
    !mapped.has(file)
    && /\.(?:js|mjs|cjs|json|ya?ml|html|css)$/.test(file)
  ));
  if (unselectedExecutable.length > 0) {
    plan.warnings.push(
      'No automated test mapped for: ' + unselectedExecutable.join(', ')
    );
    for (const file of unselectedExecutable.filter(f => currentFiles.includes(f) && /\.(?:js|mjs|cjs)$/.test(f))) {
      addNodeCheck(plan, 'standalone', file);
    }
  }

  plan.steps.sort((a, b) => a.id.localeCompare(b.id));
  plan.needsInstall = plan.steps.some(step => step.needsInstall);
  plan.browsers = [...new Set(plan.steps.flatMap(step => step.browsers))].sort();
  return plan;
}

function fullPlan(game) {
  if (!ALL_GAMES.includes(game)) throw new Error('Unknown game: ' + game);
  const plan = {
    files: [],
    detectedGames: [game],
    steps: [],
    skipped: [],
    warnings: ['Full verification was explicitly requested for ' + game + '.'],
    blocked: []
  };
  if (game === 'card') {
    for (const script of ['lint:card', 'test:card:smoke', 'test:card:browser', 'verify:card']) {
      addStep(
        plan,
        makeStep('full:card:' + script, 'card', 'Run full Card check: ' + script, 'npm', ['run', script], {
          needsInstall: true,
          browsers: script.includes('browser') || script === 'verify:card' ? ['chromium'] : []
        })
      );
    }
  } else if (game === 'shooter') {
    addStep(
      plan,
      makeStep(
        'full:shooter',
        'shooter',
        'Run the explicit full Shooter suite',
        'npm',
        ['run', 'verify:shooter'],
        { needsInstall: true, browsers: ['chromium'] }
      )
    );
  } else if (game === 'survivor' || game === 'shooter_public' || game === 'defense' || game === 'defense_public' || game === 'defense_expansion') {
    throw new Error('Use the mapped standalone-game checks; a full-suite alias is not defined.');
  }
  plan.needsInstall = true;
  plan.browsers = [...new Set(plan.steps.flatMap(step => step.browsers))].sort();
  return plan;
}

module.exports = {
  ACTIVE_ROOT_GAMES,
  ALL_GAMES,
  changePaths,
  currentChangePaths,
  createPlan,
  fullPlan,
  isDocumentation,
  isVerificationPath,
  normalizePath
};
