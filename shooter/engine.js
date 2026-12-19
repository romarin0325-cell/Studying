import { HEROES, DUNGEONS, LIMITS, clamp } from './content.js';
import { COLLECTIBLE_ARTIFACTS, DIFFICULTIES, loadoutStats } from './meta.js';
import { TAU, fan, stepBullet, stepLaser, laserSegment, laserHitWidth, pointSegmentDistance } from './danmaku.js';
import { fireWeapon, startHeroBomb, updateHeroBomb, BOMB_SPECS, weaponDamageBase, cutBullets } from './arsenal.js';
import { newTrait, traitRoom, traitKill, traitStrike, traitGraze, traitPickup, traitHurt, traitTick, traitRewind } from './traits.js';
import { roomPlan, spawnFormation, stepEnemy, enemyDeath, ENEMY_SCORE } from './waves.js';
import { SPELLS, SENTINEL_SPELLS, bossCardHp, SPELL_TIME } from './spells.js';

// Stable compaction keeps hit order, draw order and random draws unchanged.
// Recycle only plain records that have no owners outside their active list.
function retain(list, keep, pool) {
  let write = 0;
  for (let i = 0; i < list.length; i++) {
    const item = list[i];
    if (keep(item)) {
      if (write !== i) list[write] = item;
      write++;
    } else if (pool) pool.push(item);
  }
  if (write !== list.length) list.length = write;
}
const alive = item => item.life > 0;
const unexpired = item => item.age < item.life;
const SUPPORT = [['leaf', 'fairyFire', 1], ['mirror', 'darkFairyFire', -1]];
const distance = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
const DUNGEON_ENEMY_SCALE = [1.12,1.16,1.20,1.25,1.30,1.35,1.55];
const ABYSS_ENEMY_HP_SCALE = [1.30,1.26,1.22,1.18,1.14,1.10];
const ABYSS_SENTINEL_HP_SCALE = [1.40,1.36,1.32,1.28,1.24,1.20];
const ABYSS_BOSS_HP_SCALE = [1.60,1.54,1.48,1.42,1.36,1.30];
const MIRACLE_BOMBS = 5;
const RECOVERY_DROP_RATE = .70;
const EVENT_TELEPORT_HP_MULTIPLIER = 1.25;
// Ordinary kills are worth "drop value": a small fighter 1, gunners 2, turrets 4.
// A power item is released each time this much value has been destroyed.
const POWER_DROP_VALUE = 7;
export const CORONA_DAMAGE = 7000;
export const HOLYFLAME_DAMAGE = 20000;

export const powerNeeded = (hero, dew) => (hero === 0 || hero === 7 ? 4 : 3) - Number(dew);
export const spellBonus = (stage, remaining) => Math.round((4000 + stage * 700 + remaining * 160) / 10) * 10;

export class Game {
  constructor({ hero = 0, weapon = 0, stage = 0, height = 900, seed = 41, mode = 'normal', artifacts = [], challenge = false, onEvent = () => {} } = {}) {
    this.challenge = challenge; this.pendingArtifacts = null; this.celestialWave = 0;
    this.hero = HEROES[hero]; this.heroIndex = hero; this.weaponIndex = weapon; this.weapon = this.hero.weapons[weapon].id;
    this.width = 450; this.height = height; this.seed = seed; this.fxSeed = (seed * 7919 + 17) >>> 0; this.mode = mode; this.onEvent = onEvent;
    this.difficulty = DIFFICULTIES.find(d => d.id === mode) || DIFFICULTIES[1];
    this.free = { sparks: [], particles: [], debris: [], stars: [] };
    this.loadout = loadoutStats(artifacts, this.difficulty.id); this.artifacts = new Set(this.loadout.ids);
    this.maxLife = this.loadout.maxLife + (this.hero.lifeBonus || 0); this.maxBombs = this.loadout.maxBombs + (this.hero.bombBonus || 0); this.room = 0; this.reviveUsed = false; this.reviveAttempts = 0; this.fairyFire = 0; this.darkFairyFire = 0; this.maskUses = 0;
    this.player = { x: 225, y: height * .78, targetX: 225, targetY: height * .78, radius: Math.max(1,(this.hero.radius || 5)+this.loadout.radius), lives: this.loadout.lives + (this.hero.lifeBonus || 0), barrier: this.artifacts.has('clover'), invincible: 2.5, fire: 0, tilt: 0, recoil: 0, muzzle: 0, vx: 0 };
    this.score = 0; this.bestCombo = 0; this.combo = 0; this.comboTime = 0; this.graze = 0; this.kills = 0; this.dropValue = 0;
    this.power = this.artifacts.has('origin') ? 2 : 1; this.powerPoints = 0; this.bombs = Math.min(this.maxBombs,this.loadout.bombs + (this.hero.bombBonus || 0)); this.attackBonus = this.loadout.attack; this.bombTime = 0;
    this.refreshRequirements();
    this.time = 0; this.totalTime = 0; this.realTime = 0; this.phase = 'intro'; this.phaseTime = 0; this.finished = false;
    this.zones = []; this.areaFire = 0; this.scoreBonus = 0; this.rankBonus = 0; this.timeBonus = 0; this.spellBonusTotal = 0; this.bonusesFinalized = false;
    this.shots = []; this.bullets = []; this.enemies = []; this.particles = []; this.pickups = []; this.effects = []; this.hazards = []; this.lasers = []; this.cancels = []; this.timers = [];
    this.fx = { sparks: [], rings: [], debris: [], popups: [], blasts: [], ghosts: [], beams: [] };
    this.cam = { shake: 0, flash: 0, flashColor: '#ffffff', kick: 0 };
    this.hitstop = 0; this.slowTime = 0; this.slowScale = 1; this.timeStop = 0; this.frostTime = 0;
    this.ws = {}; this.bombKind = null; this.trait = newTrait();
    this.stats = { shots: 0, hits: 0, damage: 0, bombs: 0, maxBullets: 0, bossKills: 0, deaths: 0, spellsCaptured: 0, cancelled: 0 };
    if(challenge) {
      if(this.artifacts.has('resurgence'))this.player.lives=this.maxLife;
      if(this.artifacts.has('miracle'))this.bombs=Math.min(this.maxBombs,this.bombs+MIRACLE_BOMBS);
      if(this.artifacts.has('resurgence') || this.artifacts.has('miracle'))this.setMaxPower();
    }
    this.startStage(challenge ? 0 : stage);
  }
  random() { this.seed = (Math.imul(this.seed, 1664525) + 1013904223) >>> 0; return this.seed / 4294967296; }
  // Effects use their own stream so the amount of sparkle never changes the simulation.
  fxRandom() { this.fxSeed = (Math.imul(this.fxSeed, 22695477) + 1) >>> 0; return this.fxSeed / 4294967296; }
  refreshRequirements() {
    this.comboDuration = this.artifacts.has('hourglass') ? 5.6 : 3.6;
    this.powerRequirement = powerNeeded(this.heroIndex, this.artifacts.has('dew'));
  }
  get isAbyss() { return this.mode === 'abyss'; }
  get usesHeroBomb() { return !this.artifacts.has('sun') && !this.artifacts.has('holyflame'); }
  get reviveRemaining() { return Math.max(0, this.loadout.revives - Math.max(this.reviveAttempts, this.reviveUsed ? 1 : 0)); }
  get spell() { return this.boss && this.boss.card >= 0 ? (this.stageSpells?.[this.boss.card] || null) : null; }
  holySwordBonus(enemy) {
    const ratio = clamp(distance(this.player, enemy) / Math.hypot(this.width, this.height), 0, 1);
    return .5 * (1 - ratio * ratio);
  }
  abyssEnemyHpScale(enemy) {
    if (!this.isAbyss) return 1;
    return enemy.miniboss ? (ABYSS_SENTINEL_HP_SCALE[this.stageIndex] ?? 1.20) : (ABYSS_ENEMY_HP_SCALE[this.stageIndex] ?? 1.10);
  }
  abyssBossHpScale() { return this.isAbyss ? (ABYSS_BOSS_HP_SCALE[this.stageIndex] ?? 1.30) : 1; }
  enemyProjectileSpeedScale() { return this.difficulty.speed; }
  emit(type, data = {}) { this.onEvent({ type, ...data }); }

  // ---------- feedback helpers (data only; the renderer draws them) ----------
  shake(amount) { this.cam.shake = Math.max(this.cam.shake, amount); }
  flashScreen(color = '#ffffff', alpha = .5) { this.cam.flash = Math.max(this.cam.flash, alpha); this.cam.flashColor = color; }
  hitStop(seconds) { this.hitstop = Math.max(this.hitstop, seconds); }
  slowMo(seconds, scale = .35) { this.slowTime = Math.max(this.slowTime, seconds); this.slowScale = scale; }
  fxSpark(x, y, color, count = 4, speed = 1, dir = null) {
    const list = this.fx.sparks;
    for (let i = 0; i < count && list.length < 260; i++) {
      const a = dir === null ? this.fxRandom() * TAU : dir + (this.fxRandom() - .5) * 1.4, s = (90 + this.fxRandom() * 260) * speed;
      this.addSpark(x, y, Math.cos(a) * s, Math.sin(a) * s, .16 + this.fxRandom() * .22, .38, color, 1 + this.fxRandom() * 1.6);
    }
  }
  addSpark(x, y, vx, vy, life, max, color, w) {
    const spark = this.free.sparks.pop() || {};
    spark.x = x; spark.y = y; spark.vx = vx; spark.vy = vy;
    spark.life = life; spark.max = max; spark.color = color; spark.w = w;
    this.fx.sparks.push(spark);
  }
  fxRing(x, y, color, radius = 40, life = .35, width = 4) { if (this.fx.rings.length < 60) this.fx.rings.push({ x, y, color, radius, life, max: life, width }); }
  fxBurst(x, y, color, radius = 30) { this.fxRing(x, y, color, radius, .3, 3); this.fxSpark(x, y, color, 6, .8); }
  fxExplosion(x, y, size = 60, color = '#ffd29a', delay = 0) {
    if (this.fx.blasts.length < 48) this.fx.blasts.push({ x, y, size, color, age: -delay, life: .55 + size / 400, rot: this.fxRandom() * TAU });
    if (delay <= 0) {
      this.fxSpark(x, y, color, Math.min(14, 4 + size / 10), 1 + size / 140);
      for (let i = 0; i < Math.min(8, size / 18) && this.fx.debris.length < 90; i++) {
        const a = this.fxRandom() * TAU, s = 80 + this.fxRandom() * 200 * (size / 80);
        const d = this.free.debris.pop() || {};
        d.x = x; d.y = y; d.vx = Math.cos(a) * s; d.vy = Math.sin(a) * s - 60;
        d.life = .5 + this.fxRandom() * .5; d.max = 1; d.rot = this.fxRandom() * TAU;
        d.spin = (this.fxRandom() - .5) * 14; d.size = 2 + this.fxRandom() * 3.5; d.color = color;
        this.fx.debris.push(d);
      }
    }
  }
  fxPopup(x, y, text, color = '#fff3c4', big = false) { if (this.fx.popups.length < 40) this.fx.popups.push({ x, y, text, color, big, life: big ? 1.1 : .7, max: big ? 1.1 : .7 }); }
  fxGhost(x, y, image, alpha = .5, life = .25, size = 82, tint = null) { if (this.fx.ghosts.length < 40) this.fx.ghosts.push({ x, y, image, alpha, life, max: life, size, tint }); }
  fxBeam(x, y, tx, ty, color, width = 8, life = .2, kind = 'bolt') { if (this.fx.beams.length < 50) this.fx.beams.push({ x, y, tx, ty, color, width, life, max: life, kind, seed: this.fxRandom() * 100 }); }
  charge(x, y, color, seconds = .7, radius = 90, follow = null) { this.effect('charge', { x, y, color, life: seconds, radius, follow }); this.emit('charge'); }
  later(seconds, fn) { this.timers.push({ at: this.totalTime + seconds, fn }); }
  sfx(name, data = {}) { this.emit('sfx', { name, ...data }); }

  startStage(index, room = 0) {
    this.stageIndex = index; this.room = room; this.dungeon = DUNGEONS[index];
    this.level = this.dungeon.event ? 5.35 : index;
    const duration = [34, 30, 24][room] + Math.round(Math.min(6, this.level) * 1.2);
    this.stage = { ...this.dungeon, name: this.dungeon.rooms[room], duration };
    this.stageSpells = SPELLS[index];
    this.time = 0; this.phase = 'intro'; this.phaseTime = 0;
    this.wave = 0; this.boss = null; this.bossDefeated = false; this.bossPattern = -1; this.bossClock = 0; this.bossElapsed = 0; this.bossClearTime = Infinity;
    this.sentinelSpawned = false; this.plan = roomPlan(this); this.planIndex = 0; this.scriptClock = 0;
    this.enemies.length = this.bullets.length = this.shots.length = this.hazards.length = this.pickups.length = this.lasers.length = this.cancels.length = this.timers.length = 0;
    this.player.x = this.player.targetX = 225; this.player.y = this.player.targetY = this.height * .79;
    this.zones.length = 0; this.areaFire = 0; this.effects.length = this.particles.length = 0; this.player.fire = 0; this.bombTime = 0; this.bombKind = null;
    for (const list of Object.values(this.fx)) list.length = 0;
    this.pendingArtifacts = null; this.celestialWave = 0; this.timeStop = 0; this.lull = 0; this.bombState = null;
    if(this.artifacts.has('blessing'))this.player.barrier=true;
    this.frostTime = 0; this.orbitHits = [new WeakMap(),new WeakMap()]; this.roomRecovered = false; this.ws = {}; traitRoom(this);
    this.player.invincible = 3; this.emit('stage', { stage: index, room });
  }
  nearest(x, y, range = 1000, exclude = null) {
    let best = null, bestD = range;
    for (const enemy of this.enemies) {
      if (enemy.hp <= 0 || enemy === exclude || enemy.y < 15 || enemy.y > this.height - 75 || enemy.retreating) continue;
      if (enemy.boss && (this.phase !== 'boss' || enemy.invuln > 0)) continue;
      const dx = enemy.x - x, dy = enemy.y - y;
      if (Math.abs(dx) >= bestD || Math.abs(dy) >= bestD) continue;
      const d = Math.hypot(dx, dy);
      if (d < bestD) { bestD = d; best = enemy; }
    }
    return best;
  }
  move(x, y) { this.player.targetX = clamp(x, 20, 430); this.player.targetY = clamp(y, 95, this.height - 74); }
  add(list, object, cap) { if (this[list].length < cap) this[list].push(object); }
  particlesAt(x, y, color, count = 10, force = 1) {
    for (let i = 0; i < count; i++) { const a = this.fxRandom() * TAU, s = (30 + this.fxRandom() * 100) * force;
      // Consume the same FX stream even at the cap.
      const life = .25 + this.fxRandom() * .45, r = 1 + this.fxRandom() * 3;
      if (this.particles.length >= LIMITS.particles) continue;
      const q = this.free.particles.pop() || {};
      q.x = x; q.y = y; q.vx = Math.cos(a) * s; q.vy = Math.sin(a) * s;
      q.color = color; q.life = life; q.max = .7; q.r = r;
      this.particles.push(q);
    }
  }
  effect(type, data) { this.add('effects', { type, age: 0, life: .35, ...data }, LIMITS.effects); }
  shot(angle, damage, type, extra = {}) {
    const p = this.player, speed = extra.speed ?? 760;
    if (this.shots.length >= LIMITS.shots) return null;
    const s = { x: p.x, y: p.y - 26, vx: Math.sin(angle) * speed, vy: -Math.cos(angle) * speed, damage, type, r: 8, life: 2.5, age: 0, hit: null, ...extra };
    this.shots.push(s); this.stats.shots++;
    return s;
  }
  fire(dt) { fireWeapon(this, dt); }
  // Two stopped clocks advance in ticks like a second hand: a quick jump, then a beat of rest.
  orbitAngle(t = this.totalTime) { const beat = t * 2.4, whole = Math.floor(beat), f = beat - whole, eased = f < .32 ? 1 - Math.pow(1 - f / .32, 3) : 1; return (whole + eased) * 1.18; }
  orbitCenters() {
    const base = this.orbitAngle();
    return [0,Math.PI].map(offset => {
      const a=base+offset;
      return {x:this.player.x+Math.cos(a)*115,y:this.player.y-68+Math.sin(a)*85.1};
    });
  }
  updateOrbit(previous) {
    if(this.weapon!=='orbit' || !['wave','boss'].includes(this.phase) || (this.bombTime>0&&this.usesHeroBomb) || !previous)return;
    const centers=this.orbitCenters(),beat=Math.floor(this.totalTime*2.4),ticked=beat!==this.orbitBeat;this.orbitBeat=beat;
    centers.forEach((orb,i)=>{
      // Every tick of the clock stops the bullets under it, so flying up close is worth the danger.
      if(ticked&&cutBullets(this,orb.x,orb.y,52,'#f6c2f2'))this.fxRing(orb.x,orb.y,'#f6c2f2',52,.22,2);
      const from=previous[i],hits=this.orbitHits[i];
      for(const e of [...this.enemies]) {
        if(e.hp<=0 || (hits.get(e)||0)>this.totalTime+1e-9)continue;
        const ax=from.x-(e.prevX??e.x),ay=from.y-(e.prevY??e.y);
        const bx=orb.x-e.x,by=orb.y-e.y,dx=bx-ax,dy=by-ay;
        const q=clamp(-(ax*dx+ay*dy)/(dx*dx+dy*dy||1),0,1);
        if(Math.hypot(ax+dx*q,ay+dy*q)<e.r+50.4) {
          hits.set(e,this.totalTime+.12);
          this.damage(e,weaponDamageBase(this)*BOMB_SPECS.orbitCoefficient,e.x,e.y,'attack',{spark:'#f6c2f2'});
        }
      }
    });
  }
  plantZone(s) {
    if (!s.zone) return;
    s.zone=false;
    const kind=s.zoneKind || 'night', existing=this.zones.find(z=>z.kind===kind && distance(z,s)<60);
    const radius=s.zoneRadius ?? (kind==='haven'?100:90);
    const anchor = kind === 'haven' ? s.anchor || null : null;
    if (existing) { existing.life=3; existing.x=s.x; existing.y=s.y; existing.r=radius; existing.damage=s.zoneDamage; existing.anchor = anchor || existing.anchor; return; }
    this.add('zones',{x:s.x,y:s.y,r:radius,damage:s.zoneDamage,kind,life:3,tick:0,anchor,age:0},8);
    this.fxRing(s.x,s.y,this.hero.color,radius,.5,3);
    this.emit('zone');
  }
  damage(enemy, amount, x, y, kind = 'attack', opts = {}) {
    if (enemy.hp <= 0 || enemy.spawnInvincible > 0 || (enemy.boss && this.phase !== 'boss')) return 0;
    if (enemy.invuln > 0) { if (this.fxRandom() < .15) this.fxSpark(x, y, '#c8d6ff', 1, .6); return 0; }
    const artifactAttack = this.attackBonus - 1
      + (this.artifacts.has('pendant') && this.power === 5 ? .2 : 0)
      + (this.artifacts.has('dragon') && this.player.lives === 1 ? .5 : 0)
      + (this.artifacts.has('chocolate') && (enemy.boss || enemy.miniboss) ? .5 : 0)
      + (this.artifacts.has('witch') && !enemy.boss && !enemy.miniboss && !enemy.elite ? .2 : 0)
      + (this.artifacts.has('silver') && (enemy.elite || enemy.miniboss) ? .3 : 0)
      + (this.artifacts.has('eye') && this.bombs === 0 ? .3 : 0)
      + (this.artifacts.has('startboost') && this.power === 1 ? .5 : 0)
      + (this.artifacts.has('starpowder') && this.player.barrier ? .2 : 0)
      + (this.artifacts.has('holysword') ? this.holySwordBonus(enemy) : 0)
      + (kind === 'attack' ? this.loadout.normalAttack : 0);
    amount *= 1 + artifactAttack;
    // Zeke's grit: on the last life his flames burn hotter.
    if (this.heroIndex === 2 && this.player.lives === 1) amount *= 1.2;
    enemy.hp -= amount; enemy.flash = .065; this.stats.damage += amount; this.stats.hits++;
    enemy.hitPush = Math.min(enemy.boss ? 3 : 7, (enemy.hitPush || 0) + (enemy.boss ? .5 : 1.8) * (opts.push ?? 1));
    if ((enemy.sparkCd || 0) <= 0 || opts.heavy) { enemy.sparkCd = .045; this.fxSpark(x, y, opts.spark || this.hero.color, opts.heavy ? 7 : 2, opts.heavy ? 1.2 : .7, opts.dir ?? -Math.PI / 2); }
    if (opts.heavy) { this.fxPopup(x + (this.fxRandom() - .5) * 20, y - 14, String(Math.round(amount)), opts.spark || '#ffe7b0', amount > 600); this.shake(Math.min(5, 1.5 + amount / 400)); }
    if (enemy.boss) this.emit('bossHit');
    else if ((this.hitTick || 0) <= this.totalTime) { this.hitTick = this.totalTime + .055; this.emit('hit', { heavy: !!opts.heavy }); }
    traitStrike(this, enemy, kind);
    if (enemy.hp > 0) return amount;
    if (enemy.boss && enemy.card < this.stageSpells.length - 1) { this.breakCard('damage'); return amount; }
    this.kills++;
    if (!enemy.boss) { this.combo++; this.comboTime = this.comboDuration; this.bestCombo = Math.max(this.bestCombo, this.combo); }
    const base = enemy.boss ? 15000 : enemy.miniboss ? 5000 : enemy.elite ? 1000 : (ENEMY_SCORE[enemy.kind] ?? 100);
    const points = enemy.boss ? base : base * this.multiplier;
    this.score += Math.round(points);
    this.killFeedback(enemy, x, y, Math.round(points));
    this.emit('kill', { boss: !!enemy.boss, elite: !!enemy.elite, miniboss: !!enemy.miniboss, x, y, points, size: enemy.r });
    if (enemy.boss) {
      this.recoverRoom(); this.stats.bossKills++; this.bossDefeated = true; this.bossClearTime = this.bossElapsed; this.phase = 'clear'; this.phaseTime = 0;
      if (this.challenge) this.awardBossTimeBonus();
      this.captureCard(enemy, 'damage');
      this.cancelBullets(true); this.hazards.length = 0; this.lasers.length = 0;
      for (const e of this.enemies) if (e !== enemy) e.hp = 0;
      this.emit('bossDefeated', { stage: this.stageIndex });
    } else {
      this.specialDeath(enemy);
      enemyDeath(this, enemy); traitKill(this, enemy);
      if (enemy.miniboss) this.emit('sentinelDefeated');
      this.drop(x, y, 'score');
      const ordinary = !enemy.elite && !enemy.miniboss;
      if (this.challenge && ordinary) { if (this.random() < .2) this.drop(x + 12, y, 'power'); }
      else if (!ordinary) { if (this.random() < .9) this.drop(x + 12, y, 'power'); }
      else {
        this.dropValue += enemy.dropValue ?? 1;
        if (this.dropValue >= POWER_DROP_VALUE) { this.dropValue -= POWER_DROP_VALUE; if (this.random() < .9) this.drop(x + 12, y, 'power'); }
      }
      if (this.kills % 37 === 0 && !this.artifacts.has('cursedsword')) this.drop(x - 12, y, 'life');
    }
    return amount;
  }
  killFeedback(enemy, x, y, points) {
    const color = enemy.color || this.stage.color;
    if (enemy.boss) {
      this.slowMo(1.5, .22); this.hitStop(.14); this.shake(18); this.flashScreen('#ffffff', .85);
      for (let i = 0; i < 9; i++) { const a = i * 2.4, r = 20 + i * 9; this.fxExplosion(enemy.x + Math.cos(a) * r, enemy.y + Math.sin(a) * r * .8, 70 + i * 14, i % 2 ? '#ffffff' : color, i * .14); }
      this.fxRing(enemy.x, enemy.y, '#ffffff', 420, 1.2, 10);
      this.fxPopup(enemy.x, enemy.y - 70, `+${points.toLocaleString()}`, '#fff3c4', true);
      return;
    }
    if (enemy.miniboss) {
      this.hitStop(.11); this.slowMo(.7, .3); this.shake(12); this.flashScreen(color, .45);
      for (let i = 0; i < 5; i++) this.fxExplosion(enemy.x + (i - 2) * 16, enemy.y + Math.sin(i * 2) * 14, 80 + i * 16, i % 2 ? '#ffffff' : color, i * .1);
      this.fxRing(enemy.x, enemy.y, color, 260, .8, 7);
      this.cancelBullets(true);
    } else if (enemy.elite) {
      this.hitStop(.06); this.shake(7);
      this.fxExplosion(x, y, 110, color); this.fxExplosion(x + 18, y - 10, 70, '#ffffff', .12);
      this.fxRing(x, y, color, 120, .45, 5);
      this.cancelBullets(true, { x, y, radius: 210 });
    } else {
      this.fxExplosion(x, y, 34 + enemy.r * 1.2, color);
      if (enemy.r > 22) this.shake(2.5);
    }
    this.fxPopup(x, y - 10, String(points), this.multiplier >= 3 ? '#ffd36e' : '#fff3c4', false);
  }
  get multiplier() { return ['warning','boss'].includes(this.phase) ? 1 : 1 + Math.min(4, Math.floor(this.combo / 10)); }
  get rank() { return this.challenge ? (this.stats.deaths <= 5 ? 'S' : this.stats.deaths <= 15 ? 'A' : 'B') : (this.stats.deaths === 0 ? 'S' : this.stats.deaths < 4 ? 'A' : 'B'); }
  bossTimeScore(seconds) { return seconds <= 60 ? 15000 : seconds <= 80 ? 10000 : seconds <= 100 ? 5000 : 0; }
  awardBossTimeBonus() {
    const bonus = this.bossTimeScore(this.bossClearTime);
    this.timeBonus += bonus; this.score += bonus;
  }
  drop(x, y, type) {
    if (type === 'life' && (this.artifacts.has('cursedsword') || this.random() >= RECOVERY_DROP_RATE)) return;
    this.add('pickups', { x, y, type, age: 0, vx: (this.random() - .5) * 45 }, LIMITS.pickups);
  }
  // A bullet becomes one score star. What it is worth is settled here, not when it is collected.
  turnToStar(b, color = b.color, vx = (this.fxRandom() - .5) * 60, vy = -40 - this.fxRandom() * 60) {
    if (this.cancels.length >= 320) return false;
    const star = this.free.stars.pop() || {};
    star.x = b.x; star.y = b.y; star.vx = vx; star.vy = vy; star.age = 0;
    star.color = color; star.value = this.overtime ? 0 : 10; star.dead = false;
    this.cancels.push(star);
    return true;
  }
  // Bullets either vanish (player hit) or turn into score stars that fly home.
  cancelBullets(toStars = true, area = null) {
    const keep = []; let removed = 0;
    for (const b of this.bullets) {
      if (b.dead) continue; // cut earlier in this frame: it already had its star
      if (area && Math.hypot(b.x - area.x, b.y - area.y) > area.radius) { keep.push(b); continue; }
      b.dead = true; removed++;
      if (toStars && this.turnToStar(b)) continue;
      if (this.fxRandom() < .3) this.fxSpark(b.x, b.y, b.color, 1, .5);
    }
    this.bullets = keep; this.stats.cancelled += toStars ? removed : 0;
    if (toStars && removed) this.emit('cancel', { count: removed });
    return removed;
  }
  clearBullets(toStars = false) { this.cancelBullets(toStars); }
  bomb() {
    if (!['wave', 'boss', 'warning'].includes(this.phase) || this.bombTime > 0) return false;
    let paidWithLife = false;
    if (this.bombs > 0) this.bombs--;
    else if (this.artifacts.has('mask') && this.player.lives > 1 && this.maskUses < 3) {
      this.player.lives--; this.maskUses++; paidWithLife = true;
    }
    else return false;
    this.timers = this.timers.filter(t => !t.bomb);
    if (this.artifacts.has('holyflame')) {
      this.bombs = 0; this.power = 1; this.powerPoints = 0;
      this.stats.bombs++; this.bombKind = 'holyflame'; this.bombTime = this.bombDuration = 2;
      this.bombElapsed = this.bombTicks = this.bombDamagePool = 0;
      this.bombInvincibility = 2; this.bombOrigin = {x:this.player.x,y:this.player.y};
      this.player.invincible = Math.max(this.player.invincible, 2); this.cancelBullets(true); this.hazards.length = 0; this.lasers.length = 0;
      this.shake(14); this.flashScreen('#ffb070', .6); this.hitStop(.08);
      for (const enemy of [...this.enemies]) { this.damage(enemy, HOLYFLAME_DAMAGE * this.loadout.bomb, enemy.x, enemy.y, 'bomb', { heavy: true, spark: '#ffb070' }); this.fxExplosion(enemy.x, enemy.y, 120, '#ffb070'); }
      this.emit('bomb', {hero:this.heroIndex,holyflame:true}); return true;
    }
    const corona=this.artifacts.has('sun');
    this.bombKind = corona ? 'corona' : 'hero';
    this.stats.bombs++;
    this.bombOrigin = { x: this.player.x, y: this.player.y };
    if (corona) {
      this.cancelBullets(true); this.hazards.length = 0; this.lasers.length = 0;
      this.bombTime = this.bombDuration = 1; this.bombElapsed = 0; this.bombTicks = 0; this.bombInvincibility = 1; this.bombDamagePool = 0;
      this.player.invincible = Math.max(this.player.invincible, 1);
      this.shake(10); this.flashScreen('#ffe08a', .55);
      for (const e of [...this.enemies]) this.damage(e, CORONA_DAMAGE * this.loadout.bomb, e.x, e.y, 'bomb', { heavy: true, spark: '#ffe08a' });
      this.emit('bomb', { hero: this.heroIndex, corona }); return true;
    }
    startHeroBomb(this, { paidWithLife });
    this.emit('bomb', { hero: this.heroIndex, corona }); return true;
  }
  grantBarrier() {
    if (this.player.barrier) return false;
    this.player.barrier = true; this.emit('barrier'); return true;
  }
  hitPlayer() {
    const p = this.player; if (p.invincible > 0 || this.finished || !['wave', 'boss'].includes(this.phase)) return false;
    if (traitRewind(this)) return true; // undone, so it costs neither a life nor the perfect bonus
    if (this.boss && this.phase === 'boss') this.failCard('hit');
    if (p.barrier) {
      p.barrier = false; p.invincible = this.artifacts.has('cloak') ? 4 : 2.5;
      this.effect('barrierBreak', {x:p.x,y:p.y,radius:48,life:.45,color:'#8cefff'});
      this.fxSpark(p.x,p.y,'#a9f5ff',14,1.2); this.shake(6); this.hitStop(.06); this.cancelBullets(false, { x: p.x, y: p.y, radius: 120 }); this.emit('barrierBreak'); traitHurt(this); return true;
    }
    if (this.artifacts.has('shield') && this.bombs > 0) this.bombs--; else p.lives--;
    if (this.artifacts.has('supernova')) this.bombs = Math.max(0, this.bombs - 1);
    this.stats.deaths++; p.invincible = this.artifacts.has('cloak') ? 4 : 2.5; this.combo = 0; this.comboTime = 0;
    if (!this.artifacts.has('steelshield')) {
      this.power = this.artifacts.has('burningcore') ? 1 : Math.max(1, this.power - 1);
      if (this.artifacts.has('burningcore')) this.powerPoints = 0;
    }
    this.cancelBullets(false); retain(this.lasers, l => l.age < l.warn);
    this.hitStop(.2); this.shake(16); this.flashScreen('#ff5a7a', .6);
    this.fxExplosion(p.x, p.y, 90, this.hero.color); this.fxRing(p.x, p.y, '#ffffff', 160, .6, 6); this.fxSpark(p.x, p.y, '#ffffff', 18, 1.6);
    this.emit('hurt', { lives: p.lives }); if (p.lives > 0) traitHurt(this);
    if (p.lives <= 0) { this.phase = 'defeat'; this.finished = true; this.emit('defeat'); } return true;
  }
  spawnEnemy(x, y, data) {
    if(this.stageIndex===6 && !data.offspring && !data.miniboss && (data.elite || data.special!==undefined)) {
      const patterns=this.room===0?[3,0]:[1,5];
      data={...data,elite:true,special:patterns[this.celestialWave++%2]};
      if(data.kind==='special')data.fireKind=data.special===5?'embryo':'aim3';
    }
    const specialHp = data.special === 3 ? (this.dungeon.event ? EVENT_TELEPORT_HP_MULTIPLIER : this.stageIndex === 3 ? 1.65 : 1) : data.special === 4 && this.stageIndex === 4 ? .9167 : 1;
    const hp = data.hp * this.difficulty.hp * (this.dungeon.event ? 1.40 : DUNGEON_ENEMY_SCALE[this.stageIndex]) * (1 + this.room*.12) * (data.elite || data.miniboss ? 1.2 : 1) * specialHp * this.abyssEnemyHpScale(data);
    const enemy = { x, y, ox: x, oy: y, age: 0, flash: 0, hitPush: 0, kind: 'pop', ...data, hp, maxHp: hp };
    this.add('enemies', enemy, LIMITS.enemies);
    return enemy;
  }
  specialDeath(e) {
    const sealed = this.dungeon.asset === 'behemoth';
    if (e.special === 0) { this.effect('detonation', { x: e.x, y: e.y, radius: sealed ? 120 : 82, wait: sealed ? 1 : .75, life: sealed ? 1.3 : 1.05, fired: false, color: this.stage.color }); this.emit('danger'); }
    if (e.special === 1) for (const side of [-1,0,1]) this.spawnEnemy(clamp(e.x+side*22,25,425),e.y, { hp: 16, r: 12, speed: 170, move: 'curve', side, fire: .65, image: 1, offspring: true, kind: 'pop', spawnInvincible: this.dungeon.asset === 'harmonious' ? .5 : 0 });
  }
  spawnSentinel() {
    this.sentinelSpawned = true; this.cancelBullets(true);
    const e = this.spawnEnemy(225, -80, { miniboss: true, elite: true, hp: 2400 + this.level*380, r: 38, speed: 65, move: 'sentinel', fire: 1.8, kind: 'sentinel', image: this.dungeon.specialType ?? this.stageIndex });
    e.card = SENTINEL_SPELLS[this.stageIndex]; e.cardState = {}; e.cardTime = -1.6;
    this.emit('sentinel', { name: this.dungeon.sentinel, attack: e.card.name, declare: e.card.declare });
  }
  recoverRoom() {
    if(this.roomRecovered)return;
    this.roomRecovered=true;
    if(this.artifacts.has('will'))this.player.lives=Math.min(this.maxLife,this.player.lives+1);
    if(this.artifacts.has('moonlight'))this.bombs=Math.min(this.maxBombs,this.bombs+1);
  }
  clearRoom() {
    if (this.phase !== 'wave') return;
    this.recoverRoom(); this.phase = 'clear'; this.phaseTime = 0; this.cancelBullets(true); this.hazards.length = this.enemies.length = this.effects.length = this.lasers.length = 0;
    this.emit('roomClear', {room:this.room});
  }
  spawnBoss() {
    this.enemies.length = 0; this.cancelBullets(true); this.hazards.length = 0; this.lasers.length = 0;
    this.combo = 0; this.comboTime = 0; this.bossElapsed = 0; this.timers.length = 0;
    const scale = this.difficulty.hp * this.abyssBossHpScale();
    const cards = this.stageSpells.map((_, i) => bossCardHp(this.stageIndex, i) * scale);
    const hp = cards[0];
    this.boss = { boss: true, x: 225, y: -120, age: 0, hp, maxHp: hp, cardHp: cards, totalHp: cards.reduce((a, b) => a + b, 0), r: 42, flash: 0, hitPush: 0, fire: 1.5, image: this.stageIndex,
      card: -1, cardTime: 0, cardState: {}, invuln: 0, spellFailed: false, move: null, wander: 0, nextCard: 0, startAt: Infinity };
    this.enemies.push(this.boss); this.phase = 'warning'; this.phaseTime = 0; this.emit('warning');
  }
  bossMove(x, y, seconds = 1.1) { const b = this.boss; if (!b) return; b.move = { fx: b.x, fy: b.y, tx: clamp(x, 60, 390), ty: clamp(y, 90, Math.min(330, this.height * .4)), t: 0, d: Math.max(.05, seconds) }; }
  declareCard(index) {
    const b = this.boss, spell = this.stageSpells[index];
    b.card = index; b.maxHp = b.hp = b.cardHp[index]; b.cardTime = 0; b.cardState = {}; b.spellFailed = false;
    b.invuln = 1.7; b.startAt = this.bossClock + 1.5; b.started = false;
    this.bossPattern = index; this.bossMove(225, 150, .9);
    this.emit('pattern', { phase: index, name: spell.name });
    this.emit('spellDeclare', { phase: index, total: this.stageSpells.length, name: spell.name, declare: spell.declare, color: this.stage.color });
  }
  // A phase is perfect until the player is hit or the clock runs out. Bombs are allowed.
  failCard(reason) { const b = this.boss; if (!b || b.spellFailed || b.card < 0) return; b.spellFailed = true; this.emit('bonusFailed', { reason }); }
  captureCard(b, reason) {
    const spell = this.stageSpells[b.card];
    if (!spell) return 0;
    const remaining = Math.max(0, (spell.time ?? SPELL_TIME) - b.cardTime);
    let bonus = 0;
    if (reason === 'damage' && !b.spellFailed) { bonus = spellBonus(this.stageIndex, remaining); this.score += bonus; this.spellBonusTotal += bonus; this.stats.spellsCaptured++; }
    this.emit('spellBreak', { phase: b.card, name: spell.name, bonus, timeout: reason === 'timeout', failed: b.spellFailed });
    return bonus;
  }
  breakCard(reason) {
    const b = this.boss;
    this.captureCard(b, reason);
    this.cancelBullets(true); this.hazards.length = 0; this.lasers.length = 0; this.timeStop = 0;
    this.timers = this.timers.filter(t => t.bomb);
    this.hitStop(.12); this.slowMo(.55, .35); this.shake(10); this.flashScreen(this.stage.color, .5);
    this.fxExplosion(b.x, b.y, 150, '#ffffff'); this.fxRing(b.x, b.y, this.stage.color, 300, .7, 8);
    b.hp = Math.max(1, b.hp); b.invuln = 9; b.nextCard = b.card + 1; b.declareAt = this.bossClock + .75; b.card = -1; b.started = false;
  }
  bossAttack(dt) {
    const b = this.boss; if (!b || b.hp <= 0) return;
    this.bossClock += dt;
    // The declaration runs on the boss's own clock, which a chill slows; its guard lasts until the card really starts.
    if (!b.started) b.invuln = Math.max(b.invuln, .1);
    if (b.card < 0) {
      if (this.bossClock >= (b.declareAt ?? 0)) this.declareCard(b.nextCard || 0);
      return;
    }
    const spell = this.stageSpells[b.card];
    if (!b.started) {
      if (this.bossClock < b.startAt) return;
      b.started = true; b.cardTime = 0; b.invuln = 0; spell.start?.(this, b, b.cardState);
    }
    b.cardTime += dt;
    if (b.cardTime >= (spell.time ?? SPELL_TIME)) {
      if (b.card < this.stageSpells.length - 1) { this.breakCard('timeout'); return; }
      // The final card cannot be outlasted: its timer only removes the bonus.
      if (!b.spellFailed) this.failCard('timeout');
    }
    // A boss holds still while its own lasers aim or fire, so a sweep never slides sideways.
    const aiming = this.lasers.some(l => l.follow === b);
    if (aiming) b.move = null;
    if (!b.move && !spell.anchored && !aiming) {
      b.wander -= dt;
      if (b.wander <= 0) { b.wander = 2.6 + this.random() * 1.4; this.bossMove(110 + this.random() * 230, 120 + this.random() * 70, 1.2); }
    }
    if (this.lull > 0) return; // Night's lullaby: the boss dozes for a moment
    spell.tick(this, b, b.cardState, b.cardTime, dt);
    this.emit('enemyShot', { boss: true });
  }
  setMaxPower() {
    this.powerPoints = 0;
    if (this.power >= 5) return false;
    this.power = 5; this.emit('powerup', { power: 5 }); return true;
  }
  completeQuiz(reward = null) {
    if (this.phase !== 'quiz' || !(this.room === 2 ? [null,'score'] : [null,'life','bomb']).includes(reward)) return false;
    if(this.challenge && this.room===2 && this.stageIndex<6) {
      if(reward!==null)return false;
      this.startStage(this.stageIndex+1);return true;
    }
    if (reward === 'score') { this.scoreBonus = Math.round(this.score * .1); this.score += this.scoreBonus; }
    if (reward === 'life') this.player.lives = Math.min(this.maxLife,this.player.lives+1);
    if (reward === 'bomb') this.bombs = Math.min(this.maxBombs,this.bombs+1);
    if(this.room===2){this.finalizeClearBonuses();this.phase='victory';this.finished=true;this.emit('victory');return true;}
    this.startStage(this.stageIndex, this.room+1); return true;
  }
  challengeChoices() {
    if(!this.challenge || this.phase!=='quiz' || this.room!==2 || this.stageIndex>=6 || this.artifacts.size>=9)return [];
    if(!this.pendingArtifacts) {
      const pool=COLLECTIBLE_ARTIFACTS.filter(a=>!this.artifacts.has(a.id));
      this.pendingArtifacts=[];
      while(pool.length && this.pendingArtifacts.length<3)this.pendingArtifacts.push(pool.splice(Math.floor(this.random()*pool.length),1)[0].id);
    }
    return [...this.pendingArtifacts];
  }
  chooseChallengeArtifact(id) {
    if(!this.challenge || this.phase!=='quiz' || this.room!==2 || this.stageIndex>=6 || this.artifacts.size>=9 || !this.pendingArtifacts?.includes(id) || this.artifacts.has(id))return false;
    const old=this.loadout, oldMax=this.maxLife;
    this.artifacts.add(id);this.loadout=loadoutStats([...this.artifacts],this.mode,9);
    this.maxLife=this.loadout.maxLife+(this.hero.lifeBonus||0);
    this.maxBombs=this.loadout.maxBombs+(this.hero.bombBonus||0);
    this.player.lives=clamp(this.player.lives+this.maxLife-oldMax,1,this.maxLife);
    this.player.radius=Math.max(1,(this.hero.radius||5)+this.loadout.radius);
    this.bombs=clamp(this.bombs+this.loadout.bombs-old.bombs,0,this.maxBombs);
    this.attackBonus=this.loadout.attack;
    this.refreshRequirements();
    if(id==='origin')this.power=Math.min(5,this.power+1);
    while(this.powerPoints>=this.powerRequirement && this.power<5){this.powerPoints-=this.powerRequirement;this.power++;}
    if(id==='resurgence'){this.player.lives=this.maxLife;this.setMaxPower();}
    if(id==='miracle'){this.bombs=Math.min(this.maxBombs,this.bombs+MIRACLE_BOMBS);this.setMaxPower();}
    if(id==='clover')this.player.barrier=true;
    this.pendingArtifacts=null;
    return this.completeQuiz();
  }
  finalizeClearBonuses() {
    if (this.bonusesFinalized) return;
    if (!this.challenge) {
      this.timeBonus = this.bossTimeScore(this.bossClearTime);
      this.score += this.timeBonus;
    }
    this.rankBonus = this.challenge ? (this.rank === 'S' ? 10000 : this.rank === 'A' ? 5000 : 0) : (this.rank === 'S' ? 4000 : this.rank === 'A' ? 2000 : 0);
    this.score += this.rankBonus; this.bonusesFinalized = true;
  }
  revive(correct) {
    if (this.phase !== 'defeat' || this.reviveRemaining <= 0) return false;
    this.reviveUsed = true; this.reviveAttempts++;
    if (!correct) return false;
    this.finished = false; this.player.lives = !this.challenge && this.artifacts.has('resurgence') ? this.maxLife : Math.min(2,this.maxLife); this.player.invincible = 4;
    if(!this.challenge && this.artifacts.has('miracle'))this.bombs=Math.min(this.maxBombs,this.bombs+MIRACLE_BOMBS);
    if(!this.challenge && (this.artifacts.has('resurgence') || this.artifacts.has('miracle')))this.setMaxPower();
    this.phase = this.boss && this.boss.hp > 0 ? 'boss' : 'wave'; this.cancelBullets(false); this.hazards.length = 0; this.lasers.length = 0;
    this.emit('revived'); return true;
  }
  advancePlan(dt) {
    const blocked = this.enemies.some(e => e.miniboss && e.hp > 0);
    if (!blocked) this.scriptClock += dt;
    while (this.planIndex < this.plan.length && this.plan[this.planIndex].t <= this.scriptClock) {
      const step = this.plan[this.planIndex++];
      if (step.sentinel) { if (!this.sentinelSpawned) this.spawnSentinel(); }
      else spawnFormation(this, step);
      this.wave++;
    }
  }
  update(dt) {
    if (this.finished || this.phase === 'quiz' || dt <= 0) return;
    dt = Math.min(dt, .05); this.realTime += dt;
    const c = this.cam; c.shake = Math.max(0, c.shake - dt * 38); c.flash = Math.max(0, c.flash - dt * 2.2); c.kick = Math.max(0, c.kick - dt * 30);
    if (this.hitstop > 0) { this.hitstop = Math.max(0, this.hitstop - dt); return; }
    if (this.slowTime > 0) { this.slowTime = Math.max(0, this.slowTime - dt); dt *= this.slowScale; }
    const previousOrbit=this.weapon==='orbit'?this.orbitCenters():null;
    this.frostTime=Math.max(0,this.frostTime-dt); this.timeStop = Math.max(0, this.timeStop - dt); this.lull = Math.max(0, (this.lull || 0) - dt); this.totalTime += dt; this.phaseTime += dt;
    const p = this.player; p.invincible = Math.max(0, p.invincible - dt); p.recoil = Math.max(0, p.recoil - dt * 8); p.muzzle = Math.max(0, p.muzzle - dt);
    const dx = p.targetX - p.x, dy = p.targetY - p.y, len = Math.hypot(dx, dy), step = Math.min(1, Math.max(200,(this.hero.speed || 1250)+this.loadout.speed) * dt / Math.max(1, len));
    const beforeX = p.x;
    p.x += dx * step; p.y += dy * step; p.tilt += (clamp(dx * .008, -.25, .25) - p.tilt) * Math.min(1, dt * 14);
    p.vx = (p.x - beforeX) / dt; traitTick(this, dt);
    if (['wave','boss'].includes(this.phase) && this.enemies.some(e => e.hp > 0 && e.y >= 0 && e.y <= this.height)) {
      this.comboTime = Math.max(0, this.comboTime - dt); if (!this.comboTime) this.combo = 0;
    }
    if (this.phase === 'intro' && this.phaseTime > 2) { this.phase = 'wave'; this.phaseTime = 0; }
    if (this.phase === 'wave') {
      this.time += dt; this.advancePlan(dt);
      if (this.scriptClock >= this.stage.duration && this.planIndex >= this.plan.length) {
        if (this.room === 2) this.spawnBoss();
        else if (this.room === 0) { if (!this.enemies.some(e => e.hp > 0 && !e.boss && (e.elite || e.miniboss))) this.clearRoom(); }
        else if (!this.enemies.some(e=>e.miniboss && e.hp>0)) this.clearRoom();
      }
    }
    if (this.phase === 'warning' && this.phaseTime > 3) { this.phase = 'boss'; this.phaseTime = 0; this.boss.declareAt = this.bossClock; this.boss.invuln = .1; this.emit('bossStart'); }
    if (this.phase === 'boss') this.bossElapsed += dt;
    if (['wave', 'boss'].includes(this.phase)) this.fire(dt);
    const frozen = this.timeStop > 0;
    for (const e of this.enemies) {
      if (e.hp <= 0) continue; e.prevX=e.x;e.prevY=e.y; e.slow = Math.max(0,(e.slow || 0)-dt);
      e.spawnInvincible=Math.max(0,(e.spawnInvincible||0)-dt); e.invuln = Math.max(0, (e.invuln || 0) - dt);
      e.hitPush = Math.max(0, (e.hitPush || 0) - dt * 40); e.sparkCd = (e.sparkCd || 0) - dt;
      e.flash = Math.max(0, e.flash - dt);
      if (frozen && !e.boss) continue;
      const chilled = e.slow > 0 || (this.frostTime > 0);
      e.age += dt * (chilled ? .6 : 1);
      if (e.boss) {
        if (this.phase === 'warning') { e.y += (150 - e.y) * Math.min(1, dt * 1.6); }
        else if (e.move) {
          const m = e.move; m.t += dt * (chilled ? .7 : 1); const q = Math.min(1, m.t / m.d), s = q < .5 ? 2 * q * q : 1 - Math.pow(-2 * q + 2, 2) / 2;
          e.x = m.fx + (m.tx - m.fx) * s; e.y = m.fy + (m.ty - m.fy) * s; if (q >= 1) e.move = null;
        }
        if (this.phase === 'boss') this.bossAttack(dt * (chilled ? .7 : 1));
      } else {
        stepEnemy(this, e, dt * (chilled ? .55 : 1));
        if (e.miniboss && e.card && ['wave','boss'].includes(this.phase)) {
          e.cardTime += dt * (chilled ? .7 : 1);
          if (e.cardTime >= 0) { if (!e.cardStarted) { e.cardStarted = true; e.card.start?.(this, e, e.cardState); } e.card.tick(this, e, e.cardState, e.cardTime, dt * (chilled ? .7 : 1)); }
        }
        if (this.phase === 'wave' && this.room === 0 && this.scriptClock >= this.stage.duration && (e.elite || e.miniboss)) {
          const holdY = Math.min(280, this.height * .42);
          if (e.y > holdY) e.y = holdY;
        }
      }
      if (distance(e, p) < e.r * (e.boss ? .7 : .8) + p.radius) this.hitPlayer();
      if(this.finished)return;
    }
    this.updateOrbit(previousOrbit);
    retain(this.enemies, e => e.hp > 0 && e.y < this.height + 90 && e.y > -260 && e.x > -160 && e.x < 610);
    this.updateShots(dt);
    for (const z of this.zones) {
      z.life-=dt; z.tick-=dt; z.age = (z.age || 0) + dt;
      if (z.anchor) { if (z.anchor.hp > 0) { z.x = z.anchor.x; z.y = z.anchor.y; } else z.anchor = null; }
      if (z.tick<=0 && ['wave','boss'].includes(this.phase)) {
        z.tick+=.15;
        for(const e of [...this.enemies]) if(distance(z,e)<z.r+e.r) this.damage(e,z.damage,e.x,e.y,'attack',{spark: z.kind === 'haven' ? '#ffe4f0' : '#c9a2ff', push: .3});
      }
    }
    retain(this.zones, alive);
    this.updateBullets(dt);
    if(this.finished)return;
    this.updateHazards(dt);
    if(this.finished)return;
    this.updatePickups(dt);
    if (this.bombTime > 0) {
      this.bombElapsed=Math.min(this.bombDuration,this.bombElapsed+dt);
      this.bombTime=Math.max(0,this.bombDuration-this.bombElapsed);
      if (this.bombKind === 'hero') updateHeroBomb(this, dt);
    }
    for (let i = 0; i < this.timers.length; i++) {
      const t = this.timers[i];
      if (t.at <= this.totalTime) { this.timers.splice(i--, 1); t.fn(); if (this.finished) return; }
    }
    for(const [artifact,timer,side] of SUPPORT)if(this.artifacts.has(artifact)&&['wave','boss'].includes(this.phase)) {
      this[timer]-=dt;if(this[timer]<=0){this[timer]=.3;this.shot(0,this.artifacts.has('forgetmenot')?30:15,side===1?'star':'nightstar',{x:p.x+side*44,y:p.y-20,homing:true,r:5});}
    }
    this.updateFx(dt);
    for (const f of this.effects) {
      f.age += dt;
      if (f.follow) { f.x = f.follow.x; f.y = f.follow.y; }
      if(f.type==='detonation' && !f.fired && f.age>(f.wait??.75)) {
        f.fired=true; fan(this,f.x,f.y,10,115,TAU/10); this.shake(f.radius > 100 ? 9 : 5); this.fxExplosion(f.x, f.y, f.radius * 1.4, f.color); this.fxRing(f.x, f.y, '#ffffff', f.radius * 1.3, .4, 6); this.emit('boom', { size: f.radius });
        if(distance(f,p)<f.radius)this.hitPlayer();
      }
    }
    retain(this.effects, unexpired);
    if (this.phase === 'clear' && this.phaseTime > 3.4) {
      this.phase = 'quiz'; this.emit('quiz', { kind: ['vocab','collocation','grammar'][this.room] });
    }
  }
  updateShots(dt) {
    for (const s of this.shots) {
      s.life -= dt; s.age = (s.age || 0) + dt;
      if (s.fuse !== undefined) { s.fuse-=dt; if(s.fuse<=0) {this.plantZone(s);s.life=0;continue;} }
      if (s.launch && s.age < s.launch) { // star letters drift out first, then notice a target
        s.vx *= Math.pow(.02, dt); s.vy *= Math.pow(.02, dt);
      } else if (s.homing) {
        const e = this.nearest(s.x, s.y, 760);
        if (e) { const speed = s.speed ?? 760, d = Math.max(1, distance(e, s)), turn = Math.min(1, dt * (s.turnRate ?? 6)); s.vx += ((e.x - s.x) / d * speed - s.vx) * turn; s.vy += ((e.y - s.y) / d * speed - s.vy) * turn; }
        else if (s.launch) { s.vy -= 1400 * dt; }
      }
      if (s.accel) { const speed = Math.hypot(s.vx, s.vy) || 1, next = Math.min(s.maxSpeed ?? 1200, speed + s.accel * dt); s.vx *= next / speed; s.vy *= next / speed; }
      if (s.curve) { const a = s.curve * dt, cs = Math.cos(a), sn = Math.sin(a), vx = s.vx; s.vx = vx * cs - s.vy * sn; s.vy = vx * sn + s.vy * cs; }
      if (s.stopY !== undefined && !s.frozen && !s.released && s.y + s.vy * dt <= s.stopY) { s.y = s.stopY; s.vx = s.vy = 0; s.frozen = true; this.fxRing(s.x, s.y, '#f6c2f2', 16, .2, 2); }
      s.x += s.vx * dt; s.y += s.vy * dt; if (s.wave) s.x += Math.sin(s.life * 10) * s.wave;
      if (s.trail && (s.trailCd = (s.trailCd || 0) - dt) <= 0) { s.trailCd = .03; if (this.fx.sparks.length < 240) this.addSpark(s.x, s.y, (this.fxRandom() - .5) * 30, 40, .22, .22, s.trail, 1.4); }
      if (s.stopY !== undefined && !s.released) continue; // a stopped hand only strikes once the clock ticks
      for (const e of this.enemies) {
        if (e.hp <= 0 || e.spawnInvincible > 0 || (e.boss && this.phase !== 'boss')) continue;
        const reach = e.r + s.r;
        if (Math.abs(s.y - e.y) >= reach || Math.abs(s.x - e.x) >= reach || s.hit?.has(e)) continue;
        if (distance(s, e) < reach) {
          if (s.pierce || s.bounce > 0) (s.hit ??= new Set()).add(e);
          this.damage(e, s.damage, s.x, s.y, s.damageKind, { spark: s.spark, heavy: s.heavy, dir: Math.atan2(-s.vy, -s.vx) });
          s.onHit?.(this, s, e);
          if (s.zone) { s.anchor = e; this.plantZone(s); }
          if (s.echo) {
            this.fxRing(e.x,e.y,'#f8dfef',s.echoRadius,.3,3);
            for (const other of [...this.enemies]) if(other!==e && distance(e,other)<s.echoRadius) this.damage(other,s.damage*.3,other.x,other.y);
          }
          if (s.slow) e.slow = s.slow;
          if (s.mark && e.hp > 0) {
            e.marks = (e.marks || 0)+1;
            if(e.marks >= 3) {
              e.marks=0; const radius = s.markRadius, amount = s.damage * 2.5, target = e;
              this.effect('clockmark', { x: e.x, y: e.y, radius, life: .42, follow: e, color: '#ffc4e3' }); this.emit('chime');
              this.later(.32, () => { const cx = target.x, cy = target.y; this.fxExplosion(cx, cy, radius * 1.1, '#ffc4e3'); this.fxRing(cx, cy, '#ffffff', radius, .35, 4); this.shake(3); for(const other of [...this.enemies]) if(Math.hypot(cx-other.x,cy-other.y)<radius) this.damage(other,amount,other.x,other.y,'attack',{heavy:other===target,spark:'#ffc4e3'}); });
            }
          }
          if (s.bounce > 0) { const next=this.enemies.find(t=>t.hp>0&&!s.hit.has(t)&&distance(e,t)<300&&!(t.boss&&this.phase!=='boss')); if(next) {s.bounce--; const d=Math.max(1,distance(s,next));s.vx=(next.x-s.x)/d*620;s.vy=(next.y-s.y)/d*620;s.homing=false;this.fxRing(s.x,s.y,'#dff7ff',26,.25,2);this.emit('bounce');break;} }
          if (!s.pierce) { s.life = 0; break; }
        }
      }
    }
    retain(this.shots, s => s.life > 0 && s.y > -90 && s.y < this.height + 40 && s.x > -90 && s.x < 540);
  }
  // Refusing to finish a fight pays nothing: no points for bullets once its time is up,
  // not even for the ones the final blow clears away.
  get overtime() {
    const b = this.boss;
    if (b && b.card >= 0) return b.cardTime >= (this.stageSpells[b.card]?.time ?? SPELL_TIME);
    return this.phase === 'wave' && this.enemies.some(e => e.miniboss && e.age > 45);
  }
  // Brushing past a bullet or a beam.
  brush() {
    this.graze++; if (!this.overtime) this.score += 25 * this.multiplier;
    if (this.artifacts.has('slipper') && this.graze % 20 === 0) this.grantBarrier();
  }
  updateBullets(dt) {
    const p = this.player;
    for (const b of this.bullets) {
      if (b.dead) continue; // cut since the last step (a blade, the stopwatch, a ward): it must not burst any more
      const live = stepBullet(this, b, dt);
      if (b.dead || !live) continue;
      // Invulnerability suppresses hits and grazes, but the petal ward still works.
      const ward = this.weapon === 'petal' && this.ws.ward > 0 ? this.ws.wardRadius : 0;
      const reach = p.invincible > 0 ? ward : Math.max(ward, Math.max(b.r, 22) + p.radius);
      if (!reach || Math.abs(b.y - p.y) >= reach || Math.abs(b.x - p.x) >= reach) continue;
      const d = distance(b, p);
      if (d < b.r + p.radius && p.invincible <= 0) { b.dead = !p.barrier; this.hitPlayer(); }
      else if (d < 22 + p.radius && !b.grazed && p.invincible <= 0) {
        b.grazed = true; this.brush();
        this.fxSpark((b.x + p.x) / 2, (b.y + p.y) / 2, '#ffffff', 2, .7, Math.atan2(p.y - b.y, p.x - b.x));
        traitGraze(this);
        this.emit('graze');
      }
      if(this.finished)return;
      if (d < ward) { b.dead = true; this.turnToStar(b, '#f7dfaa', 0, -30); }
    }
    retain(this.bullets, b => !b.dead && b.age < (b.life ?? 14) && b.y < this.height + 40 && b.y > -160 && b.x > -90 && b.x < 540);
    this.stats.maxBullets = Math.max(this.stats.maxBullets, this.bullets.length);
  }
  updateHazards(dt) {
    const p = this.player;
    for (const h of this.hazards) {
      h.age += dt * (this.timeStop > 0 && h.source !== 'timestop' ? 0 : 1);
      if (h.age <= h.warn) continue;
      if (!h.announced) { h.announced = true; this.emit('hazardFire', { kind: h.kind, style: h.style });
        if (h.kind === 'circle') { this.shake(h.radius > 70 ? 10 : 5); this.fxExplosion(h.x, h.y, h.radius * 1.5, h.color); this.fxRing(h.x, h.y, '#ffffff', h.radius * 1.5, .45, 6); h.onHit?.(this, h); }
        else if (h.kind === 'rect') { this.shake(4); this.fxSpark(h.x + h.w / 2, h.y + h.h, h.color, 8, 1.2); }
        else this.shake(4);
      }
      const active = h.age <= h.warn + (h.activeDuration ?? .85);
      if (!active || p.invincible > 0) continue;
      if (h.kind === 'circle' || h.kind === 'targetBlast') { if (!h.hit && distance(h, p) < h.radius + p.radius && this.hitPlayer()) h.hit = true; }
      else if (h.kind === 'rect') { if (p.x > h.x - p.radius && p.x < h.x + h.w + p.radius && p.y > h.y - p.radius && p.y < h.y + h.h + p.radius) this.hitPlayer(); }
      else if (Math.abs((h.axis==='horizontal'?p.y:p.x) - h.x) < h.width / 2 + p.radius) this.hitPlayer();
      if (this.finished) return;
    }
    retain(this.hazards, unexpired);
    for (const l of this.lasers) {
      const active = stepLaser(this, l, dt);
      if (!active || p.invincible > 0 || l.harmless) continue;
      const d = pointSegmentDistance(p.x, p.y, laserSegment(l)), w = laserHitWidth(l);
      if (w < 2) continue;
      if (d < w * .42 + p.radius) this.hitPlayer();
      else if (d < w * .42 + p.radius + 18 && (l.grazeCd = (l.grazeCd || 0) - dt) <= 0) { l.grazeCd = .2; this.brush(); this.emit('graze'); }
      if (this.finished) return;
    }
    retain(this.lasers, l => l.age < l.warn + l.active + .25);
  }
  updatePickups(dt) {
    const p = this.player;
    for (const d of this.pickups) {
      d.age += dt; const dist = distance(d, p), magnet = dist < Math.max(0,125+this.loadout.attraction) || (!this.artifacts.has('chaoscarnival') && p.y < this.height * .32) || this.phase === 'clear';
      if (magnet) { const speed = Math.min(1, 520 * dt / Math.max(1, dist)); d.x += (p.x - d.x) * speed; d.y += (p.y - d.y) * speed; }
      else { d.y += 52 * dt; d.x += d.vx * dt * Math.exp(-d.age); }
      if (distance(d, p) < 24) { d.dead = true; this.collect(d.type); }
    }
    retain(this.pickups, d => !d.dead && d.y < this.height + 20);
    // Cancelled bullets: a short float, then they stream to the player.
    let collected = 0;
    for (const s of this.cancels) {
      s.age += dt;
      if (s.age < .28) { s.x += s.vx * dt; s.y += s.vy * dt; s.vy += 120 * dt; continue; }
      const dx = p.x - s.x, dy = p.y - s.y, d = Math.max(1, Math.hypot(dx, dy)), speed = 380 + s.age * 900;
      s.x += dx / d * Math.min(d, speed * dt); s.y += dy / d * Math.min(d, speed * dt);
      if (d < 18) { s.dead = true; collected++; this.score += s.value * this.multiplier * (this.artifacts.has('goldcoin') ? 2 : 1); }
    }
    if (collected) { retain(this.cancels, s => !s.dead, this.free.stars); this.emit('starCollect', { count: collected }); }
  }
  updateFx(dt) {
    const fx = this.fx, drag = Math.pow(.02, dt);
    for (const s of fx.sparks) { s.life -= dt; s.x += s.vx * dt; s.y += s.vy * dt; s.vx *= drag; s.vy *= drag; }
    for (const r of fx.rings) r.life -= dt;
    for (const d of fx.debris) { d.life -= dt; d.x += d.vx * dt; d.y += d.vy * dt; d.vy += 420 * dt; d.rot += d.spin * dt; }
    for (const q of fx.popups) { q.life -= dt; q.y -= (q.big ? 22 : 42) * dt; }
    for (const b of fx.blasts) b.age += dt;
    for (const g of fx.ghosts) g.life -= dt;
    for (const b of fx.beams) b.life -= dt;
    retain(fx.sparks, alive, this.free.sparks); retain(fx.rings, alive); retain(fx.debris, alive, this.free.debris);
    retain(fx.popups, alive); retain(fx.blasts, unexpired); retain(fx.ghosts, alive); retain(fx.beams, alive);
    for (const q of this.particles) { q.life -= dt; q.x += q.vx * dt; q.y += q.vy * dt; q.vx *= .97; q.vy *= .97; }
    retain(this.particles, alive, this.free.particles);
  }
  collect(type) {
    if (type === 'power') { if (this.power < 5 && ++this.powerPoints >= this.powerRequirement) { this.power++; this.powerPoints = 0; this.emit('powerup', { power: this.power }); this.fxRing(this.player.x, this.player.y, this.hero.color, 90, .5, 5); this.fxPopup(this.player.x, this.player.y - 50, `POWER ${this.power}`, this.hero.color, true); } else if (this.power >= 5) this.score += 250; }
    if (type === 'life') { this.player.lives = Math.min(this.maxLife, this.player.lives + 1); this.emit('heal'); }
    if (type === 'score') this.score += 50 * this.multiplier * (this.artifacts.has('goldcoin') ? 2 : 1);
    traitPickup(this); this.emit('pickup', { item: type });
  }
}
