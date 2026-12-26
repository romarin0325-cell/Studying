// Hero weapons and ultimates. Each weapon is a motion first (how it leaves the
// hand, where it goes, what it does on contact) and a number second: the
// coefficients in WEAPON_COEF are tuned by the balance lab so every hero lands
// in the same damage band while moving completely differently.
import { TAU } from './danmaku.js';
import { clamp } from './content.js';

// Per-projectile multipliers of weaponDamageBase(). Calibrated with
// `node docs/generate-manual.mjs` (single target, boss fixture).
// 2026-12-25, at the owner's request: weapons the player has to aim were raised 10% (orbit's
// number is BOMB_SPECS.orbitCoefficient below), and petal and dreamfield, which only partly
// follow, 5%. Weapons that follow by themselves and darkglass (bomb damage) did not change.
export const WEAPON_COEF = {
  homing: 1.013, laser: 1.0769, laserFlare: 4.1536,
  dagger: 0.9823, crescent: 0.8228, flurry: 0.7304,
  melee: 7.92, meleeShadow: 15.84, moon: 2.31,
  spreadMid: 2.2814, spreadSide: 1.3376, wing: 0.7326,
  lance: 6.237, scar: 3.5805,
  chainFirst: 3.071, chainHop: 1.869,
  bud: 1.49835, petalShard: 0.546,
  frost: 0.8327, frostShard: 0.4488,
  snow: 2.383,
  glass: 2.805, glassFocus: 1.155,
  midnight: 1.572,
  nightmoon: 9.5524, crater: 3.9611,
  nightstar: 0.987, seed: 0.9345, field: 0.7245,
  promise: 2.035,
  haven: 1.9, havenField: 2.2,
  stillhand: 5.94,
  darkglass: 8.3
};
const C = WEAPON_COEF;

export function weaponDamageBase(g) {
  const boost = g.heroIndex === 2 && g.usesHeroBomb && g.bombTime > 0 && g.bombKind === 'hero' ? 1.75 : 1;
  return (10 + g.power * 2.5) * boost * (g.heroIndex === 2 ? 1.1 : 1);
}

const live = g => ['wave', 'boss'].includes(g.phase);
export const near = (g, x, y, radius, fn) => { for (const e of [...g.enemies]) if (e.hp > 0 && Math.hypot(e.x - x, e.y - y) < radius + e.r && !(e.boss && g.phase !== 'boss')) fn(e); };
// Turn the bullets inside a circle into score stars (used by slashes, wards and bombs).
export function cutBullets(g, x, y, radius, color = '#ffffff') {
  let n = 0;
  for (const b of g.bullets) {
    if (b.dead || Math.abs(b.x - x) > radius || Math.abs(b.y - y) > radius || Math.hypot(b.x - x, b.y - y) > radius) continue;
    b.dead = true; n++;
    g.turnToStar(b, b.color || color, (g.fxRandom() - .5) * 50, -30 - g.fxRandom() * 40);
  }
  if (n) { g.stats.cancelled += n; g.emit('cancel', { count: n }); }
  return n;
}
const strongest = g => g.enemies.filter(e => e.hp > 0 && !(e.boss && g.phase !== 'boss') && e.y > -20).sort((a, b) => (b.boss ? 3 : b.miniboss ? 2 : b.elite ? 1 : 0) - (a.boss ? 3 : a.miniboss ? 2 : a.elite ? 1 : 0) || b.hp - a.hp);

// The Assassin's blade: a short fan in front of her, always the same size and in the same place.
// She aims it by flying. It moves only while an enemy is within it, in one fixed beat: two quick
// cuts, a heavy one, then a breath. Every cut also turns the bullets it touches into stars, so
// flying in opens a way and the breath is when she must slip aside. With five moon-shadow steps
// her shadow cuts during the breath. Out of reach she only tosses small crescents.
// The renderer draws exactly this fan, so what she seems to reach is what she reaches.
export const MELEE = { back: 20, half: .84, reach: 180, turn: .09, hit: .05, rest: [.27, .27, .8], force: [1, 1, 3], cover: .42, toss: .3, quick: .04 };
// Measured from the point the blade turns around, `back` behind her.
export const meleeReach = g => MELEE.reach + g.power * 5;
// True when a body (an enemy or a bullet) touches the fan.
export const inMeleeArc = (g, e, reach = meleeReach(g)) => {
  const p = g.player, dx = Math.abs(e.x - p.x), up = p.y + MELEE.back - e.y, side = Math.sin(MELEE.half), ahead = Math.cos(MELEE.half);
  if (up > 0 && dx * ahead <= up * side) return Math.hypot(dx, up) < reach + e.r;
  const along = clamp(dx * side + up * ahead, 0, reach); return Math.hypot(dx - along * side, up - along * ahead) < e.r;
};
// Whom the blade answers to: only enemies that can be seen and hurt right now.
export const meleeTarget = (g, e, reach) => e.hp > 0 && !(e.age < 0) && !(e.spawnInvincible > 0) && !(e.invuln > 0) && !(e.boss && g.phase !== 'boss')
  && e.y > -e.r && e.x > -e.r && e.x < 450 + e.r && inMeleeArc(g, e, reach);
function meleeSwing(g, p, amount, beat, shadow = false) {
  const heavy = beat === 2, reach = meleeReach(g);
  g.effect('slash', { x: p.x, y: p.y, follow: p, radius: reach, life: heavy || shadow ? .36 : .24, beat, shadow, color: g.hero.color });
  g.later(MELEE.hit, () => {
    if (!live(g)) return;
    const hit = g.enemies.filter(e => meleeTarget(g, e, reach)); let cut = 0;
    for (const [i, e] of hit.entries()) {
      if (i < 10) g.effect('wound', { x: e.x, y: e.y, follow: e, radius: clamp(e.r, 24, 46) * (heavy ? 2.1 : 1.5), delay: 0, life: heavy ? .42 : .28, angle: Math.atan2(e.x - p.x, p.y - e.y) + (beat % 2 ? -.6 : .6), deep: heavy, shadow, color: '#d9c4ff' });
      g.damage(e, amount, e.x, e.y, 'attack', { heavy: heavy || shadow, spark: shadow ? '#d58cff' : '#e8dcff', push: heavy ? 3 : 1 });
    }
    for (const b of g.bullets) if (!b.dead && inMeleeArc(g, b, reach)) { b.dead = true; cut++; g.turnToStar(b, '#cdb5ff', (g.fxRandom() - .5) * 60, -40); }
    if (cut) {
      g.stats.cancelled += cut; g.emit('cancel', { count: cut });
      if (heavy) { g.ws.step = Math.min(5, (g.ws.step || 0) + 1); g.ws.stepTime = 1.6; } // bullets she cuts can no longer be grazed
    }
    if (hit.length) { g.hitStop(heavy ? .045 : .015); g.shake(heavy ? 3.5 : 1.2); }
  });
  g.sfx('slash', { heavy });
}
// True while an enemy is within the fan; she tosses nothing then.
function bladeWork(g, p, ws, dt) {
  ws.rest = Math.max(0, (ws.rest || 0) - dt); ws.beatTime = Math.max(0, (ws.beatTime || 0) - dt);
  if (!live(g) || !g.enemies.some(e => meleeTarget(g, e))) return false;
  if (ws.rest > 0) return true;
  const steps = ws.step || 0, pace = 1 - steps * MELEE.quick, beat = ws.beatTime > 0 ? ws.beat : 0, d = weaponDamageBase(g);
  ws.rest = MELEE.rest[beat] * pace; ws.beat = (beat + 1) % 3; ws.beatTime = ws.rest + .5; // left alone for half a second, she starts over
  meleeSwing(g, p, d * C.melee * MELEE.force[beat], beat);
  if (beat === 2 && steps >= 5) g.later(MELEE.cover * pace, () => { if (live(g) && g.enemies.some(e => meleeTarget(g, e))) meleeSwing(g, p, d * C.meleeShadow, 1, true); });
  p.recoil = 1; return true;
}

// ---------------------------------------------------------------- weapons
const WEAPONS = {
  // Star letters are tossed backwards, hang for a breath, then streak to a target.
  homing(g, p, d, ws) {
    const n = 2 + Math.floor(g.power / 2); p.fire = .2; ws.n = (ws.n || 0) + 1;
    for (let i = 0; i < n; i++) {
      const side = i % 2 ? 1 : -1, k = Math.floor(i / 2), a = side * (1.85 + k * .38 + (ws.n % 3) * .05), s = 300 + k * 40;
      g.shot(a, d * C.homing, 'star', { x: p.x + side * 10, y: p.y - 4, vx: Math.sin(a) * s, vy: -Math.cos(a) * s, homing: true, launch: .2, speed: 720, turnRate: 7.5, r: 7, trail: '#bdf6ff', life: 2.6 });
    }
  },
  // Sun lance: a continuous column. The longer it stays on one enemy the hotter
  // (wider, whiter, stronger) it gets; at full heat it flares on the target.
  laser(g, p, d, ws) {
    p.fire = .075; const width = 13 + g.power * 3;
    const beam = ws.beam = { on: .12, width, heat: Math.max(0, (ws.beam?.heat || 0) - .1), top: -20 };
    for (const e of g.enemies) {
      if (e.hp <= 0 || e.y >= p.y || Math.abs(e.x - p.x) >= e.r + width / 2 || (e.boss && g.phase !== 'boss')) continue;
      if (e.lastLaserHit === undefined || g.totalTime - e.lastLaserHit > .15) e.lock = 0;
      e.lastLaserHit = g.totalTime; e.lock = Math.min(3.25, (e.lock || 0) + .075);
      const heat = Math.min(.65, e.lock * .2); beam.heat = Math.max(beam.heat, heat / .65);
      g.damage(e, d * C.laser * (1 + heat), e.x + (g.fxRandom() - .5) * e.r, e.y + e.r * .4, 'attack', { spark: heat > .6 ? '#ffffff' : '#ffe9a0', push: .35 });
      if (e.lock >= 3.25 && (e.flareAt || 0) <= g.totalTime && e.hp > 0) {
        e.flareAt = g.totalTime + 1.1; const x = e.x, y = e.y;
        g.effect('flare', { x, y, radius: 74, life: .4, color: '#fff1b0' }); g.shake(3); g.sfx('flare');
        near(g, x, y, 74, o => g.damage(o, d * C.laserFlare, o.x, o.y, 'attack', { heavy: o === e, spark: '#fff1b0' }));
      }
    }
    return 'quiet';
  },
  // Twin moon knives. Grazing builds "steps" (up to 5) that speed her up; at 5 a
  // shadow joins from behind. Every fifth volley is a crescent.
  dagger(g, p, d, ws) {
    const st = ws.step || 0; p.fire = .1 * (1 - st * .07); ws.vol = (ws.vol || 0) + 1;
    for (const x of [-9, 9]) g.shot(0, d * C.dagger, 'dagger', { x: p.x + x, vx: 0, vy: -1000, pierce: true, r: 8, trail: st >= 5 ? '#e4d2ff' : null });
    if (ws.vol % 5 === 0) for (const i of [-2, -1, 1, 2]) g.shot(i * .15, d * C.crescent, 'crescent', { speed: 900, pierce: true, r: 9 });
    if (st >= 5) for (const s of [-1, 1]) g.shot(s * .2, d * C.flurry, 'shadowknife', { x: p.x + s * 30, y: p.y + 14, speed: 980, pierce: true, r: 8 });
  },
  // Assassin, out of reach: a small crescent straight ahead. Her blade is bladeWork above.
  melee(g, p, d) {
    p.fire = MELEE.toss; g.shot(0, d * C.moon, 'moon', { vx: 0, vy: -620, r: 15 });
  },
  // Wing flames leave slowly and roar forward; at power 3 two side wings curl in.
  spread(g, p, d) {
    p.fire = .15;
    for (let i = -1; i <= 1; i++) g.shot(i * .22, d * (i ? C.spreadSide : C.spreadMid), 'fire', { r: 9, speed: 320, accel: 2600, maxSpeed: 1150 });
    if (g.power >= 3) for (const s of [-1, 1]) g.shot(s * .62, d * C.wing, 'wing', { x: p.x + s * 18, r: 7, speed: 520, curve: -s * 2.3, accel: 900, maxSpeed: 900, life: 1.4 });
  },
  // A heavy flame sword: a short wind-up, then a piercing strike that leaves a
  // burning scar on everything it passes. Scars burst a moment later.
  lance(g, p, d, ws) {
    p.fire = .5; g.effect('windup', { x: p.x, y: p.y - 30, radius: 34, life: .14, color: '#ffb27e', follow: p });
    g.later(.12, () => {
      if (!live(g)) return; const q = g.player;
      g.shot(0, d * C.lance, 'lance', { x: q.x, y: q.y - 34, vx: 0, vy: -1150, pierce: true, r: 21, heavy: true, spark: '#ffb27e',
        onHit: (g2, s, e) => {
          g2.effect('scar', { x: e.x, y: e.y, life: .42, color: '#ff8a4a', follow: e });
          g2.later(.35, () => { const x = e.hp > 0 ? e.x : s.x, y = e.hp > 0 ? e.y : s.y; g2.fxExplosion(x, y, 72, '#ff9a55'); g2.shake(2); near(g2, x, y, 60, o => g2.damage(o, d * C.scar, o.x, o.y, 'attack', { spark: '#ffd0a0' })); g2.sfx('boom', { small: true }); });
        } });
      q.recoil = 1.8; g.shake(1.5); g.emit('shot', { weapon: 'lance', heavy: true });
    });
    return 'quiet';
  },
  // Lightning first falls from the sky onto the target, then hops enemy to enemy.
  chain(g, p, d) {
    const target = g.nearest(p.x, p.y - 70, 560);
    if (!target) { p.fire = .05; p.recoil = 0; return false; }
    p.fire = .26;
    g.fxBeam(target.x + (g.fxRandom() - .5) * 60, -20, target.x, target.y, '#f2feff', 11, .2, 'bolt');
    g.fxBeam(p.x, p.y - 20, target.x, target.y, '#bff4ff', 3, .12, 'bolt');
    g.damage(target, d * C.chainFirst, target.x, target.y, 'attack', { spark: '#e8fdff', push: 1.6 });
    const hops = 2 + Math.floor(g.power / 2), hit = new Set([target]); let from = target, broken = false;
    for (let i = 1; i <= hops; i++) g.later(.055 * i, () => {
      if (broken || !live(g)) return;
      // Chain hops may reach enemies entering the screen. Keep the earlier
      // enemy on ties, just like the stable sort used for the original hops.
      let next = null, best = 220;
      for (const enemy of g.enemies) {
        if (enemy.hp <= 0 || hit.has(enemy) || (enemy.boss && g.phase !== 'boss')) continue;
        const distance = Math.hypot(enemy.x - from.x, enemy.y - from.y);
        if (distance < best) { best = distance; next = enemy; }
      }
      if (!next) { broken = true; return; }
      g.fxBeam(from.x, from.y, next.x, next.y, '#bff4ff', 6, .16, 'bolt'); g.damage(next, d * C.chainHop, next.x, next.y, 'attack', { spark: '#d3faff' });
      hit.add(next); from = next; g.sfx('zap');
    });
  },
  // Buds fly a short way and bloom into five petals. Every 2.2 s a ward pulse
  // turns bullets around her into stars.
  petal(g, p, d) {
    p.fire = .2;
    for (let i = -1; i <= 1; i++) {
      const bud = g.shot(i * .16, d * C.bud, 'bud', { r: 10, speed: 560, life: 1.2 });
      if (!bud) continue;
      g.later(.3, () => {
        if (bud.life <= 0 || !live(g)) return; bud.life = 0; const dir = Math.atan2(bud.vx, -bud.vy);
        g.fxRing(bud.x, bud.y, '#fff1c8', 20, .25, 2);
        for (let k = -2; k <= 2; k++) g.shot(dir + k * .2, d * C.petalShard * (g.power >= 5 ? .75 : 1), 'petal', { x: bud.x, y: bud.y, r: 8, speed: 640, homing: g.power >= 5, turnRate: 3, life: 1.5 });
      });
    }
  },
  // Twin ice lances; whatever they first strike sheds two shards sideways.
  frost(g, p, d) {
    p.fire = .19;
    for (const x of [-12, 12]) g.shot(0, d * C.frost, 'ice', { x: p.x + x, vx: 0, vy: -640, pierce: true, slow: g.power === 5 ? 2 : 1.6, r: 8,
      onHit: (g2, s, e) => { if (s.shed) return; s.shed = true; for (const k of [-1, 1]) g2.shot(0, d * C.frostShard, 'iceshard', { x: e.x, y: e.y, vx: k * 420, vy: -360, r: 6, life: .55 }); } });
  },
  snowflake(g, p, d) { p.fire = .24; g.shot(0, d * C.snow, 'snow', { homing: true, bounce: g.power === 5 ? 4 : 3, r: 13, speed: 640, turnRate: 6 }); },
  // Two glass shards cross about 200 px ahead: hits near the crossing are crits.
  glass(g, p, d) {
    p.fire = .23; const w = g.power === 5 ? 30 : 26;
    for (const s of [-1, 1]) g.shot(-s * .13, d * C.glass, 'glass', { x: p.x + s * w, speed: 700, pierce: true, r: 12 * (g.power === 5 ? 1.1 : 1),
      onHit: (g2, shot, e) => { const run = shot.age * 700; if (run > 150 && run < 270) { g2.damage(e, d * C.glassFocus, shot.x, shot.y, 'attack', { heavy: true, spark: '#ffe6f6' }); g2.fxRing(shot.x, shot.y, '#ffffff', 26, .2, 2); } } });
  },
  midnight(g, p, d) { p.fire = .14; g.shot(Math.sin(g.totalTime * 5) * .18, d * C.midnight, 'clock', { homing: true, mark: true, markRadius: g.power === 5 ? 120 : 100, r: 10 }); },
  // The moon leaves slowly, then drops forward hard and craters what it hits.
  nightfall(g, p, d) {
    p.fire = .5;
    g.shot(0, d * C.nightmoon, 'nightmoon', { r: 28.8 + (g.power === 5 ? 10 : 0), vx: 0, vy: -90, accel: 1500, maxSpeed: 980, heavy: true, spark: '#e5c6ff',
      onHit: (g2, s, e) => { g2.effect('dreampulse', { x: e.x, y: e.y, radius: 74, life: .4, color: '#cfa3ff' }); g2.shake(2.5); g2.hitStop(.02); near(g2, e.x, e.y, 70, o => { if (o !== e) g2.damage(o, d * C.crater, o.x, o.y, 'attack', { spark: '#e5c6ff' }); }); } });
  },
  dreamfield(g, p, d) {
    p.fire = .18; g.shot(0, d * C.nightstar, 'nightstar', { r: 7, vx: 0, vy: -620 });
    if (g.totalTime >= g.areaFire) { g.areaFire = g.totalTime + 1.15; g.shot(0, d * C.seed, 'seed', { r: 14, vx: 0, vy: -400, homing: true, speed: 420, zone: true, zoneDamage: d * C.field, zoneRadius: g.power === 5 ? 100 : 90, fuse: 1.45 }); }
  },
  // Two lights wind around each other like a promise thread, then echo.
  promise(g, p, d) {
    p.fire = .2;
    for (const side of [-1, 1]) g.shot(side * .12, d * C.promise, 'promise', { x: p.x + side * 20, homing: true, speed: 620, r: 10, wave: side * 2.4, echo: true, echoRadius: g.power === 5 ? 96 : 80 });
  },
  haven(g, p, d) { p.fire = .42; g.shot(0, d * C.haven, 'promise', { r: 16, homing: true, speed: 560, zone: true, zoneDamage: d * C.havenField, zoneRadius: g.power === 5 ? 110 : 100, fuse: 1, zoneKind: 'haven' }); },
  // Stopped second hands: each hand flies a short way and freezes in the air.
  // Every STILL_BEAT seconds the clock ticks and every frozen hand runs forward
  // at once. Moving paints a wall, standing still stacks a column. It does not
  // block bullets: the delay is the risk, the volley is the reward.
  stillhand(g, p, d, ws) {
    p.fire = .15; ws.k = (ws.k || 0) + 1;
    const side = ws.k % 2 ? 1 : -1, reach = 30 + (ws.k % 5) * 30;
    g.shot(0, d * C.stillhand, 'timehand', { x: p.x + side * 9, r: 11, pierce: true, speed: 1150, stopY: Math.max(24, p.y - 26 - reach), life: 99 });
    return 'quiet';
  },
  orbit(g, p) { p.fire = .12; return false; }
};

export const STILL_BEAT = 3, STILL_HALT = .6;
function tickStillHands(g, ws, dt) {
  const held = g.shots.filter(s => s.frozen);
  for (const s of held) {
    // An ordinary enemy that walks into a stopped hand stops too, for a moment.
    for (const e of g.enemies) {
      if (e.hp <= 0 || e.boss || e.miniboss || (e.haltCd || 0) > g.totalTime || Math.hypot(e.x - s.x, e.y - s.y) > s.r + e.r) continue;
      e.halt = STILL_HALT; e.haltCd = g.totalTime + 2.5; g.fxRing(e.x, e.y, '#f6c2f2', e.r + 10, .3, 2);
    }
  }
  ws.beat = (ws.beat ?? STILL_BEAT / 2) - dt; // the first tick comes sooner
  if (ws.beat > 0) return;
  ws.beat += STILL_BEAT;
  if (!held.length) return;
  for (const s of held) { s.frozen = false; s.released = true; s.hit = null; s.vx = 0; s.vy = -1350; s.life = 1.4; }
  g.fxRing(g.player.x, g.player.y - 40, '#f6c2f2', 46, .3, 3); g.sfx('tick'); g.emit('shot', { weapon: 'stillhand' });
}

export function fireWeapon(g, dt) {
  const p = g.player, ws = g.ws;
  if (ws.stepTime > 0) { ws.stepTime -= dt; if (ws.stepTime <= 0) ws.step = 0; }
  if (ws.beam) { ws.beam.on -= dt; if (ws.beam.on <= 0) ws.beam = null; }
  if (g.weapon === 'petal') {
    ws.ward = Math.max(0, (ws.ward || 0) - dt); ws.wardCd = (ws.wardCd ?? 1) - dt;
    if (ws.wardCd <= 0) { ws.wardCd = 2.2; ws.ward = .45; ws.wardRadius = 72 + g.power * 4; g.effect('ward', { x: p.x, y: p.y, radius: ws.wardRadius, life: .45, color: '#ffe9b0', follow: p }); g.emit('ward'); }
  }
  if (g.weapon === 'stillhand') tickStillHands(g, ws, dt);
  if (g.weapon === 'melee' && bladeWork(g, p, ws, dt)) { p.fire = Math.max(p.fire, .12); return; }
  p.fire -= dt; if (p.fire > 0) return;
  const d = weaponDamageBase(g);
  if (g.heroIndex === 8 && g.usesHeroBomb && g.bombTime > 0 && g.bombKind === 'hero') {
    p.fire = .16; p.recoil = 1; p.muzzle = .07;
    for (const side of [-1, 1]) g.shot(side * .055, d * C.darkglass * g.loadout.bomb, 'darkglass', { x: p.x + side * 14, r: 17, pierce: true, vx: Math.sin(side * .055) * 760, vy: -760, damageKind: 'bomb', spark: '#ff9ce6' });
    g.emit('shot', { weapon: 'darkglass' }); return;
  }
  const result = WEAPONS[g.weapon]?.(g, p, d, ws);
  if (result === false) return;
  p.recoil = 1; p.muzzle = .06;
  if (result !== 'quiet' || (ws.shotSound = (ws.shotSound || 0) + 1) % 2 === 0) g.emit('shot', { weapon: g.weapon });
}

// ---------------------------------------------------------------- ultimates
// Each ultimate is a short timeline. Its timers are marked `bomb` so a spell
// card break never cancels them. Damage is per enemy and scaled by relics.
export const BOMB_SPECS = {
  orbitCoefficient: 8.184,
  heroes: [
    { id: 'rumi', duration: 4, invuln: 4, motion: '별자리를 그린 뒤 유성 8개가 차례로 떨어져요', meteor: 290, finale: 475 },
    { id: 'luna', duration: 2.4, invuln: 2.6, motion: '시간이 멈춘 사이 베기 선이 그려지고, 다시 흐를 때 한꺼번에 베여요', cut: 325 },
    { id: 'zeke', duration: 3, invuln: 3, motion: '불사조 띠가 아래에서 위로 쓸고 지나가며 불을 붙여요', sweep: 1500, burn: 125 },
    { id: 'jasmine', duration: 3, invuln: 3, motion: '플레이어 위로 빛기둥이 내려와 그 안만 정화해요', pillar: 120, finale: 255 },
    { id: 'snow', duration: 3, invuln: 3, motion: '눈보라가 화면 전체를 얼리고 8초간 탄이 느려져요', blizzard: 115, shatter: 735 },
    { id: 'cinderella', duration: 3.6, invuln: 3.6, motion: '열두 번 종이 울릴 때마다 유리가 터지고 자정에 크게 폭발해요', chime: 177, midnight: 680 },
    { id: 'night', duration: 3, invuln: 3, motion: '담요가 덮여 적이 잠들고 보스는 공격을 멈춰요 (파워 1 소모)', pulse: 365, finale: 1100 },
    { id: 'sisters', duration: 4, invuln: 4, motion: '두 빛이 ∞ 모양으로 돌며 지나가는 적을 맞혀요', touch: 97, finale: 860 },
    { id: 'time', duration: 10, invuln: 2, motion: '약한 전체 공격 뒤 10초 동안 검은 유리 공격으로 변신해요', hit: 300 }
  ]
};

const bombTimer = (g, t, fn) => g.timers.push({ at: g.totalTime + t, fn, bomb: true });
const bombHit = (g, e, amount, color, heavy = true) => g.damage(e, amount * g.loadout.bomb, e.x, e.y, 'bomb', { heavy, spark: color, push: 2 });
const everyone = g => g.enemies.filter(e => e.hp > 0 && !(e.boss && g.phase !== 'boss'));

export function startHeroBomb(g, { paidWithLife = false } = {}) {
  const spec = BOMB_SPECS.heroes[g.heroIndex] || BOMB_SPECS.heroes[0], p = g.player, color = g.hero.color;
  g.bombTime = g.bombDuration = spec.duration; g.bombElapsed = 0; g.bombTicks = 0; g.bombDamagePool = 0; g.bombInvincibility = spec.invuln;
  g.bombState = { hit: new Set(), next: 0 };
  p.invincible = Math.max(p.invincible, spec.invuln);
  cutBullets(g, p.x, p.y, 170, color); g.lasers.length = 0; g.hazards.length = 0;
  g.hitStop(.06); g.flashScreen(color, .35);
  const st = g.bombState;
  switch (spec.id) {
    case 'rumi': {
      const targets = strongest(g); const pts = [];
      for (let i = 0; i < 8; i++) { const t = targets.length ? targets[i % targets.length] : null; pts.push(t ? { x: t.x, y: t.y, target: t } : { x: 60 + ((i * 137) % 330), y: 90 + ((i * 89) % Math.max(120, g.height * .35)) }); }
      g.effect('constellation', { points: pts.map(q => ({ x: q.x, y: q.y })), life: 3.7, color: '#bff6ff' });
      g.cancelBullets(true);
      pts.forEach((q, i) => bombTimer(g, 1 + i * .24, () => {
        const x = q.target?.hp > 0 ? q.target.x : q.x, y = q.target?.hp > 0 ? q.target.y : q.y;
        g.effect('meteor', { x, y, life: .2, color: '#dffaff' });
        bombTimer(g, .18, () => { g.fxExplosion(x, y, 110, '#bff6ff'); g.fxRing(x, y, '#ffffff', 90, .35, 4); g.shake(5); g.sfx('boom'); near(g, x, y, 85, e => bombHit(g, e, spec.meteor, '#bff6ff')); g.cancelBullets(true, { x, y, radius: 120 }); });
      }));
      bombTimer(g, 3.3, () => { g.flashScreen('#e9fdff', .6); g.shake(10); g.sfx('boom'); for (const e of everyone(g)) bombHit(g, e, spec.finale, '#ffffff'); g.cancelBullets(true); });
      break;
    }
    case 'luna': {
      g.timeStop = 1.3; g.flashScreen('#1a0f2e', .55); g.effect('eclipse', { x: p.x, y: p.y, life: 2.2, color: '#c7a4ff' });
      const targets = strongest(g), lines = [];
      for (let i = 0; i < 8; i++) {
        const t = targets.length ? targets[i % targets.length] : { x: 225, y: 220 }, a = i * 1.9 + .4, L = 150 + (i % 3) * 40;
        const line = { x1: t.x - Math.cos(a) * L, y1: t.y - Math.sin(a) * L, x2: t.x + Math.cos(a) * L, y2: t.y + Math.sin(a) * L };
        lines.push(line); bombTimer(g, .08 + i * .12, () => { g.effect('slashline', { ...line, life: 1.4 - i * .1, color: '#e8dcff' }); g.sfx('tick'); });
      }
      bombTimer(g, 1.32, () => {
        g.hitStop(.12); g.shake(14); g.flashScreen('#ffffff', .7); g.sfx('slash', { big: true }); g.cancelBullets(true);
        for (const line of lines) {
          g.effect('slashcut', { ...line, life: .46, color: '#ffffff' });
          for (const e of everyone(g)) { const dx = line.x2 - line.x1, dy = line.y2 - line.y1, q = Math.max(0, Math.min(1, ((e.x - line.x1) * dx + (e.y - line.y1) * dy) / (dx * dx + dy * dy))); if (Math.hypot(e.x - line.x1 - dx * q, e.y - line.y1 - dy * q) < 26 + e.r) bombHit(g, e, spec.cut, '#e8dcff'); }
        }
      });
      break;
    }
    case 'zeke':
      g.effect('phoenix', { x: 225, y: g.height + 80, life: 1.5, color: '#ffb27e', band: 140 }); g.shake(6); g.sfx('roar');
      st.bandFrom = g.height + 80; st.bandTo = -120; st.bandTime = 1.3;
      break;
    case 'jasmine':
      if (!paidWithLife) { p.lives = Math.min(g.maxLife, p.lives + 1); g.emit('heal'); }
      st.pillarX = p.x; g.effect('pillar', { x: p.x, y: 0, life: 3, color: '#fff1c8', follow: null, width: 120 }); g.sfx('chime');
      break;
    case 'snow':
      g.frostTime = spec.duration + 5; g.cancelBullets(true); g.effect('blizzard', { x: 225, y: g.height / 2, life: 3, color: '#dff7ff' }); g.sfx('whoosh');
      bombTimer(g, 2.95, () => { g.flashScreen('#e8fbff', .55); g.shake(9); g.sfx('boom'); for (const e of everyone(g)) { bombHit(g, e, spec.shatter, '#dff7ff'); g.fxExplosion(e.x, e.y, 80, '#dff7ff'); } });
      break;
    case 'cinderella': {
      g.effect('midnightclock', { x: 225, y: Math.min(260, g.height * .3), life: 3.6, color: '#ffc4e3' });
      for (let i = 0; i < 12; i++) bombTimer(g, .55 + i * .24, () => {
        const targets = strongest(g), t = targets.length ? targets[i % targets.length] : null; g.sfx('chime', { step: i });
        g.cancelBullets(true, { x: p.x, y: p.y, radius: 200 });
        if (!t) return; const x = t.x + Math.cos(i * 2.1) * 18, y = t.y + Math.sin(i * 2.1) * 14;
        g.fxExplosion(x, y, 70, i % 2 ? '#ffffff' : '#ffc4e3'); g.fxRing(x, y, '#ffe2f2', 60, .3, 3); near(g, x, y, 70, e => bombHit(g, e, spec.chime, '#ffc4e3'));
      });
      bombTimer(g, 3.3, () => { g.flashScreen('#fff0fa', .75); g.shake(12); g.hitStop(.08); g.sfx('boom', { big: true }); g.cancelBullets(true); for (const e of everyone(g)) { bombHit(g, e, spec.midnight, '#ffffff'); g.fxExplosion(e.x, e.y, 120, '#ffc4e3'); } });
      break;
    }
    case 'night':
      g.power = Math.max(1, g.power - 1); g.powerPoints = 0; g.lull = 3; g.cancelBullets(true);
      for (const e of g.enemies) if (!e.boss) e.sleep = 4;
      g.effect('blanket', { x: 225, y: 0, life: 3, color: '#dcadff' }); g.sfx('lullaby');
      bombTimer(g, 2.9, () => { g.flashScreen('#b98cff', .3); g.shake(8); g.effect('dreamfinale', { x: 225, y: g.height * .3, life: 1, color: '#dcadff' }); for (const e of everyone(g)) bombHit(g, e, spec.finale, '#dcadff'); });
      break;
    case 'sisters': {
      const t = strongest(g)[0]; st.cx = t ? t.x : 225; st.cy = t ? t.y : Math.min(260, g.height * .3);
      g.effect('infinity', { x: st.cx, y: st.cy, life: 4, color: '#e3c4fa', a: 165 }); g.cancelBullets(true); g.sfx('chime');
      bombTimer(g, 3.75, () => { g.flashScreen('#f6eaff', .6); g.shake(10); g.sfx('boom', { big: true }); for (const e of everyone(g)) bombHit(g, e, spec.finale, '#ffffff'); g.cancelBullets(true); });
      break;
    }
    case 'time':
      g.cancelBullets(true); g.flashScreen('#2a1033', .5); g.effect('darkcinder', { x: p.x, y: p.y, life: 1, color: '#efa5ed', follow: p });
      for (const e of everyone(g)) bombHit(g, e, spec.hit, '#efa5ed', false);
      g.sfx('roar');
      break;
  }
}

export function updateHeroBomb(g, dt) {
  const spec = BOMB_SPECS.heroes[g.heroIndex], st = g.bombState || {}, t = g.bombElapsed;
  if (!spec) return;
  switch (spec.id) {
    case 'rumi': case 'snow': case 'sisters':
      if ((st.clear = (st.clear || 0) - dt) <= 0) { st.clear = .25; g.cancelBullets(true); }
      break;
  }
  if (spec.id === 'zeke') {
    const q = Math.min(1, t / st.bandTime), y = st.bandFrom + (st.bandTo - st.bandFrom) * (1 - Math.pow(1 - q, 1.6));
    st.bandY = y;
    if (q < 1) {
      for (const e of everyone(g)) if (!st.hit.has(e) && Math.abs(e.y - y) < 70 + e.r) { st.hit.add(e); bombHit(g, e, spec.sweep, '#ffb27e'); e.burnT = 1.6; e.burnTick = .2; g.fxExplosion(e.x, e.y, 90, '#ff9a55'); }
      const keep = [];
      for (const b of g.bullets) { if (Math.abs(b.y - y) >= 80) keep.push(b); else if (!b.dead) { b.dead = true; g.turnToStar(b, '#ffb27e', 0, -40); } }
      g.bullets = keep;
    }
    for (const e of everyone(g)) if (e.burnT > 0) { e.burnT -= dt; e.burnTick -= dt; if (e.burnTick <= 0) { e.burnTick += .2; bombHit(g, e, spec.burn, '#ffcf9a', false); g.fxSpark(e.x, e.y, '#ffb27e', 3, .8, -Math.PI / 2); } }
  }
  if (spec.id === 'jasmine') {
    st.pillarX += (g.player.x - st.pillarX) * Math.min(1, dt * 3.2);
    const fx = g.effects.find(f => f.type === 'pillar'); if (fx) fx.x = st.pillarX;
    if ((st.tick = (st.tick ?? 0) - dt) <= 0) {
      st.tick += .25;
      for (const e of everyone(g)) if (Math.abs(e.x - st.pillarX) < 60 + e.r) { bombHit(g, e, spec.pillar, '#fff1c8', false); g.fxSpark(e.x, e.y, '#fff7d8', 4, 1, -Math.PI / 2); }
      for (const b of g.bullets) if (!b.dead && Math.abs(b.x - st.pillarX) < 64) { b.dead = true; g.turnToStar(b, '#fff1c8', 0, -30); }
    }
    if (!st.final && t >= 2.85) { st.final = true; g.flashScreen('#fffbe8', .6); g.shake(9); g.sfx('boom'); g.cancelBullets(true); for (const e of everyone(g)) bombHit(g, e, spec.finale, '#fff1c8'); }
  }
  if (spec.id === 'snow' && (st.tick = (st.tick ?? .25) - dt) <= 0) { st.tick += .25; for (const e of everyone(g)) bombHit(g, e, spec.blizzard, '#dff7ff', false); }
  if (spec.id === 'night' && (st.tick = (st.tick ?? .5) - dt) <= 0) { st.tick += .5; g.cancelBullets(true); for (const e of everyone(g)) { bombHit(g, e, spec.pulse, '#dcadff', false); g.effect('dreampulse', { x: e.x, y: e.y, radius: clamp(e.r, 22, 60) * 1.7, life: .46, color: '#efdcff' }); } }
  if (spec.id === 'sisters') {
    // Two lights trace a figure of eight through the strongest enemy.
    for (const phase of [0, Math.PI]) {
      const u = t * 3.9 + phase, den = 1 + Math.sin(u) ** 2, x = st.cx + 165 * Math.cos(u) / den, y = st.cy + 165 * Math.sin(u) * Math.cos(u) / den;
      if (phase === 0) { st.ax = x; st.ay = y; } else { st.bx = x; st.by = y; }
      for (const e of everyone(g)) { const key = `${phase}`; e.sisterCd = e.sisterCd || {}; if ((e.sisterCd[key] || 0) > g.totalTime) continue; if (Math.hypot(e.x - x, e.y - y) < 58 + e.r) { e.sisterCd[key] = g.totalTime + .22; bombHit(g, e, spec.touch, '#f6eaff', false); g.fxSpark(x, y, '#ffffff', 4, 1); } }
    }
  }
}

