// One flight of the public edition. The combat itself is the original engine in base/, untouched:
// this class only adds what happens around it (a gentler curve per dungeon, relics picked up on the
// way, the cheer after a defeat, and picking a flight up again where it fell).
import { Game } from '../base/engine.js';
import { clamp } from '../base/content.js';
import { COLLECTIBLE_ARTIFACTS, loadoutStats } from '../base/meta.js';
import { RELEASE } from './release.js';

const MAX_RELICS = 9;
const NEUTRAL = Object.freeze({});
const relic = id => COLLECTIBLE_ARTIFACTS.find(a => a.id === id);

export const cheerFor = losses => {
  const step = Math.min(RELEASE.cheer.max, Math.max(0, losses));
  return { step, attack: step * RELEASE.cheer.attack, lives: Math.min(RELEASE.cheer.maxLives, Math.floor(step / RELEASE.cheer.lifeEvery)) };
};

export class PublicGame extends Game {
  constructor({ difficulty = 'normal', losses = 0, checkpoint = null, onEvent = () => {}, stage = 0, challenge = false, ...options } = {}) {
    const rule = RELEASE.difficulties[difficulty] ?? RELEASE.difficulties.normal;
    super({ ...options, stage, challenge, mode: rule.base });
    this.difficultyId = difficulty; this.rule = rule; this.ownDifficulty = this.difficulty; this.onEvent = onEvent;
    this.cheer = cheerFor(challenge ? 0 : losses);
    this.loadout.revives += RELEASE.run.freeRevives - 1;
    this.attackBonus += this.cheer.attack;
    if (this.cheer.lives) { this.maxLife += this.cheer.lives; this.player.lives += this.cheer.lives; }
    this.runRelics = []; this.pendingRelics = null;
    if (!checkpoint) this.wear(options.artifacts ?? []);
    if (checkpoint) this.restore(checkpoint);
    else this.startStage(challenge ? 0 : stage);
  }
  // How deep a dungeon counts for the engine. The event dungeon is as deep as this edition says.
  set level(value) { this.depth = value; }
  get level() { const event = this.rule && this.dungeon?.event ? this.rule.event.level : undefined; return event ?? this.depth; }
  get tuning() { return (this.dungeon?.event ? this.rule?.event : this.rule?.dungeons[this.stageIndex]) ?? NEUTRAL; }

  startStage(index, room = 0) {
    if (!this.rule) return super.startStage(index, room); // still inside the engine's own constructor
    super.startStage(index, room);
    const t = this.tuning, own = this.ownDifficulty;
    this.difficulty = { ...own, id: t.density ?? own.id, hp: own.hp * (t.hp ?? 1), speed: own.speed * (t.speed ?? 1), interval: own.interval * (t.interval ?? 1) };
    this.entry = this.snapshot();
  }
  spawnBoss() {
    const usual = this.difficulty, t = this.tuning;
    this.difficulty = { ...usual, hp: this.ownDifficulty.hp * (t.boss ?? t.hp ?? 1) };
    super.spawnBoss();
    this.difficulty = usual;
  }
  // The original brings each formation by the clock, so a strong flight stares at an empty sky for a third of
  // the time. Here the next formation comes as soon as the sky is empty; a slower flight keeps the old pace.
  advancePlan(dt) {
    const wait = RELEASE.run.emptySky;
    if (wait !== null) {
      this.empty = this.enemies.some(e => e.hp > 0) ? 0 : (this.empty || 0) + dt;
      if (this.empty > wait) { const next = Math.min(this.plan[this.planIndex]?.t ?? Infinity, this.stage.duration), skipped = next - this.scriptClock; if (skipped > 0) { this.scriptClock += skipped; this.time += skipped; } this.empty = 0; }
    }
    super.advancePlan(dt);
  }
  update(dt) {
    if (this.phase === 'intro' && this.room > 0 && this.phaseTime === 0) this.phaseTime = RELEASE.run.introSkip;
    super.update(dt);
    // The breath after a cleared stage is shorter here; a cleared dungeon keeps its full ending.
    if (this.phase === 'clear' && this.room < 2 && !this.breathed && this.phaseTime > .9) { this.breathed = true; this.phaseTime += RELEASE.run.clearSkip; }
    if (this.phase !== 'clear') this.breathed = false;
  }

  // ---------- relics picked up during a flight ----------
  relicChoices(count = RELEASE.run.choices) {
    if (this.phase !== 'quiz' || this.artifacts.size >= MAX_RELICS) return [];
    if (!this.pendingRelics) {
      const pool = COLLECTIBLE_ARTIFACTS.filter(a => !this.artifacts.has(a.id) && (this.challenge || RELEASE.run.offered.includes(a.id)));
      const picks = [];
      while (pool.length && picks.length < count) {
        const special = this.random() < RELEASE.run.rareChoice, fitting = pool.filter(a => (a.rarity !== 'normal') === special), from = fitting.length ? fitting : pool;
        const next = from[Math.floor(this.random() * from.length)];
        picks.push(next.id); pool.splice(pool.indexOf(next), 1);
      }
      this.pendingRelics = picks;
    }
    return [...this.pendingRelics];
  }
  // The same arithmetic as the original's challenge reward (tests/game.test.mjs compares the two).
  gainRelic(id) {
    if (!relic(id) || this.artifacts.has(id) || this.artifacts.size >= MAX_RELICS) return false;
    const old = this.loadout, oldMax = this.maxLife;
    this.artifacts.add(id); this.recount();
    this.player.lives = clamp(this.player.lives + this.maxLife - oldMax, 1, this.maxLife);
    this.bombs = clamp(this.bombs + this.loadout.bombs - old.bombs, 0, this.maxBombs);
    if (id === 'origin') this.power = Math.min(5, this.power + 1);
    while (this.powerPoints >= this.powerRequirement && this.power < 5) { this.powerPoints -= this.powerRequirement; this.power++; }
    if (id === 'resurgence') { this.player.lives = this.maxLife; this.setMaxPower(); }
    if (id === 'miracle') { this.bombs = Math.min(this.maxBombs, this.bombs + 5); this.setMaxPower(); }
    if (id === 'clover') this.player.barrier = true;
    this.runRelics.push(id); this.pendingRelics = null;
    return true;
  }
  // The original dresses a hero with three relics. Here there can be more slots, counted the same way.
  wear(ids) {
    const worn = [...new Set(ids)].filter(relic).slice(0, MAX_RELICS); if (worn.length <= this.artifacts.size) return;
    this.artifacts = new Set(worn); this.recount();
    this.player.lives = Math.min(this.maxLife, this.loadout.lives + (this.hero.lifeBonus || 0) + this.cheer.lives); this.bombs = Math.min(this.maxBombs, this.loadout.bombs + (this.hero.bombBonus || 0));
    this.player.barrier = this.artifacts.has('clover'); this.power = this.artifacts.has('origin') ? 2 : 1;
  }
  recount() {
    this.loadout = loadoutStats([...this.artifacts], this.mode, MAX_RELICS);
    this.loadout.revives += RELEASE.run.freeRevives - 1;
    this.maxLife = this.loadout.maxLife + (this.hero.lifeBonus || 0) + this.cheer.lives;
    this.maxBombs = this.loadout.maxBombs + (this.hero.bombBonus || 0);
    this.player.radius = Math.max(1, (this.hero.radius || 5) + this.loadout.radius);
    this.attackBonus = this.loadout.attack + this.cheer.attack;
    this.refreshRequirements();
  }
  recover() {
    this.player.lives = Math.min(this.maxLife, this.player.lives + 1);
    this.bombs = Math.min(this.maxBombs, this.bombs + 1);
  }
  // On to the next stage, the next sky of the challenge, or the end.
  proceed() { this.pendingRelics = null; return this.completeQuiz(null); }

  // ---------- picking a flight up again ----------
  // What the hero carried through the door of this stage. Plain data, so it can be saved.
  snapshot() {
    return { stage: this.stageIndex, room: this.room, lives: this.player.lives, bombs: this.bombs, power: this.power, points: this.powerPoints,
      score: Math.round(this.score), artifacts: [...this.artifacts], runRelics: [...(this.runRelics ?? [])], masks: this.maskUses, revives: this.reviveAttempts,
      barrier: !!this.player.barrier, graze: this.graze, kills: this.kills, combo: this.bestCombo, deaths: this.stats.deaths, perfect: this.stats.spellsCaptured, timeBonus: this.timeBonus, seconds: Math.round(this.realTime) };
  }
  restore(from) {
    this.artifacts = new Set(from.artifacts.filter(relic).slice(0, MAX_RELICS)); this.runRelics = [...from.runRelics];
    this.recount();
    this.player.lives = clamp(from.lives, 1, this.maxLife); this.bombs = clamp(from.bombs, 0, this.maxBombs);
    this.power = clamp(from.power, 1, 5); this.powerPoints = from.points; this.player.barrier = from.barrier;
    this.score = from.score; this.graze = from.graze; this.kills = from.kills; this.bestCombo = from.combo;
    this.maskUses = from.masks; this.reviveAttempts = from.revives; this.reviveUsed = from.revives > 0;
    this.stats.deaths = from.deaths; this.stats.spellsCaptured = from.perfect; this.timeBonus = from.timeBonus; this.realTime = from.seconds;
    this.startStage(from.stage, from.room);
  }
}

// After a defeat the hero stands up at the door of the stage where they fell, rested: at least a fresh
// flight's lives and bombs, and the free revival back.
export function rested(entry, setup) {
  const fresh = new PublicGame({ ...setup, checkpoint: null, onEvent: () => {} });
  return { ...entry, lives: Math.max(entry.lives, fresh.player.lives), bombs: Math.max(entry.bombs, fresh.bombs), power: Math.max(entry.power, 2), revives: 0, masks: 0 };
}
export const validCheckpoint = c => !!c && Number.isInteger(c.stage) && c.stage >= 0 && c.stage < 12 && [0, 1, 2].includes(c.room)
  && ['lives', 'bombs', 'power', 'points', 'score', 'masks', 'revives', 'graze', 'kills', 'combo', 'deaths', 'perfect', 'timeBonus', 'seconds'].every(k => Number.isFinite(c[k]) && c[k] >= 0)
  && Array.isArray(c.artifacts) && Array.isArray(c.runRelics);
