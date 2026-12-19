// Shared test helpers for the 2026-12-11 combat overhaul.
// Bosses now fight with three spell cards; each card has its own health bar,
// so one huge hit breaks only the current card. These helpers defeat or step
// a boss the way a player would, card by card.

// Breaks every remaining card until the boss falls. Returns the number of frames used.
export function defeatBoss(g, { maxFrames = 2400 } = {}) {
  let frames = 0;
  while (g.boss && !g.bossDefeated && frames++ < maxFrames) {
    const b = g.boss;
    if (g.phase === 'boss' && b.card >= 0 && b.hp > 0) { b.invuln = 0; g.damage(b, b.hp + 1e6, b.x, b.y); }
    if (!g.bossDefeated) g.update(1 / 60);
  }
  return frames;
}

// Breaks the current card only, then waits for the next declaration.
export function breakCurrentCard(g) {
  const b = g.boss; if (!b || b.card < 0) return false;
  const next = b.card + 1; b.invuln = 0; g.damage(b, b.hp + 1e6, b.x, b.y);
  for (let i = 0; i < 240 && !g.bossDefeated && g.boss.card !== next; i++) g.update(1 / 60);
  return true;
}

// Steps until the boss has declared and started a card.
export function waitForCard(g, maxSeconds = 8) {
  for (let i = 0; i < maxSeconds * 60; i++) { if (g.boss?.card >= 0 && g.boss.started) return true; g.update(1 / 60); }
  return false;
}

// Rooms now end on the wave script clock (it pauses while a sentinel lives),
// after every scripted formation has entered.
export function endWave(g) { g.time = g.stage.duration + .1; g.scriptClock = g.stage.duration + .1; g.planIndex = g.plan.length; }

// Kills and card breaks now add hit-stop and slow motion, so room transitions
// take a little longer in game time. Steps until the phase is reached.
export function untilPhase(g, phase, maxSeconds = 8) {
  for (let i = 0; i < maxSeconds * 60 && g.phase !== phase; i++) g.update(1 / 60);
  return g.phase === phase;
}

// Puts the boss on its last card and finishes it with one hit, without letting
// the clock run: for tests about what a victory pays.
export function finishBoss(g) {
  g.phase = 'boss'; g.declareCard(g.stageSpells.length - 1);
  const b = g.boss; b.invuln = 0; b.started = true; g.damage(b, b.hp + 1e6, b.x, b.y);
}

// A game whose boss has just started the given card, with nobody shooting.
export function startCard(Game, options, index) {
  const g = new Game({ height: 900, seed: 41, ...options, challenge: options.stage === 6 });
  g.startStage(options.stage, 2); g.spawnBoss(); g.phase = 'boss'; g.boss.y = 150;
  g.player.fire = 1e9; g.player.invincible = 1e9; g.declareCard(index);
  for (let i = 0; i < 300 && !g.boss.started; i++) g.update(1 / 60);
  return g;
}

export const liveBullets = g => g.bullets.filter(b => !b.dead);

// Install accessors only in a test copy of the offline build.
export function instrument(html, code) {
  const marker = 'Object.defineProperty(globalThis, "astralDiagnostics"';
  if (!html.includes(marker)) throw new Error('Missing diagnostics in the release bundle');
  return html.replace(marker, () => code + '\n' + marker);
}

// Menus slide in for a moment. Positions are measured once every finite animation has ended.
export const settled = page => page.evaluate(() => Promise.all(document.getAnimations()
  .filter(a => a.effect?.getComputedTiming().iterations !== Infinity).map(a => a.finished.catch(() => {}))).then(() => {}));
