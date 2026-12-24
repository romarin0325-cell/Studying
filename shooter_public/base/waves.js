// Rooms are scripted like a shooter stage: formations sweep in, hold, fire and
// leave, with a swell, a spike (an elite or the sentinel) and a breath between.
// Every enemy belongs to a family with a readable silhouette and attack.
import { TAU, aimAt, dense, shoot, ring, fan, stack, laser } from './danmaku.js';
import { clamp } from './content.js';

export const ENEMY_SCORE = { pop: 100, gunner: 200, turret: 400, diver: 150, sniper: 300, special: 500, carrier: 1000, sentinel: 5000 };
const DROP_VALUE = { pop: 1, gunner: 2, diver: 1, turret: 4, sniper: 3, special: 3 };
const HP = { pop: [30, 7], gunner: [55, 12], turret: [150, 30], diver: [40, 9], sniper: [85, 16], carrier: [300, 70], special: [115, 35] };
const RADIUS = { pop: 17, gunner: 21, turret: 26, diver: 19, sniper: 22, carrier: 30, special: 25 };

const speedOf = g => 105 + Math.min(6, g.level) * 10;
const imageOf = g => g.dungeon.specialType ?? g.stageIndex;
const unit = (g, kind, extra = {}) => ({ kind, r: RADIUS[kind], hp: HP[kind][0] + HP[kind][1] * g.level, image: imageOf(g), dropValue: DROP_VALUE[kind] ?? 1, ...extra });
const ease = q => 1 - Math.pow(1 - q, 3);

// ------------------------------------------------------------------ plans
// [time, formation, options]. Times are for the shortest room and stretch with
// the room's duration so later dungeons keep the same shape.
const PLANS = [
  [[.5, 'snake', { side: 1 }], [3, 'snake', { side: -1 }], [6, 'vee'], [9, 'column'], [11.5, 'loop', { side: 1 }], [13, 'special'],
    [15, 'turret'], [19, 'snake', { side: 1, count: 8 }], [21, 'pincer'], [24, 'vee'], [25.5, 'divers'], [27.5, 'carrier'], [30.5, 'loop', { side: -1 }], [31.5, 'special']],
  [[.5, 'vee'], [2.5, 'snake', { side: -1 }], [4, 'snake', { side: 1 }], [6.5, 'sniper'], [8.5, 'loop', { side: 1 }], [10, 'special'], [11, 'pincer'], [13.5, 'sentinel'],
    [14.5, 'column'], [17, 'divers'], [19.5, 'turret'], [22, 'snake', { side: -1, count: 8 }], [24, 'special'], [25, 'carrier']],
  [[.5, 'column'], [2.5, 'loop', { side: 1 }], [4.5, 'loop', { side: -1 }], [7, 'turret'], [9.5, 'special'], [10, 'snake', { side: 1, count: 8 }],
    [13, 'divers'], [13.5, 'sniper'], [16.5, 'vee'], [18.5, 'pincer'], [20.5, 'loop', { side: 1 }]]
];
const BASE_DURATION = [34, 30, 24];

export function roomPlan(g) {
  const scale = g.stage.duration / BASE_DURATION[g.room];
  return PLANS[g.room].map(([t, kind, opts]) => kind === 'sentinel' ? { t: t * scale, sentinel: true } : { t: t * scale, kind, ...(opts || {}) });
}

// ------------------------------------------------------------- formations
const FORMATIONS = {
  // A line of small fighters dips down in a U and climbs out the far side.
  snake(g, st) {
    const s = st.side ?? 1, x0 = 225 - s * 165, x1 = 225 + s * 165, n = (st.count ?? 6) + Math.floor(g.level / 3);
    const depth = Math.min(360, g.height * .4);
    for (let i = 0; i < n; i++) g.spawnEnemy(x0, -30, unit(g, 'pop', { move: 'bezier', bz: [[x0, -30], [x0, depth], [x1, depth], [x1, -80]], bzT: 4.6, age: -i * .28, fireKind: 'aim', fire: 1 + (i % 3) * .5, fireEvery: 2.4 }));
  },
  // Five gunners drop into a V, hold and fire aimed triples, then leave.
  vee(g) {
    for (let i = 0; i < 5; i++) { const tx = 225 + (i - 2) * 62, ty = 120 + Math.abs(i - 2) * 32;
      g.spawnEnemy(tx, -40 - Math.abs(i - 2) * 20, unit(g, 'gunner', { move: 'hover', tx, ty, enterT: .9, holdT: 3.6, exitX: i < 2 ? -1 : i > 2 ? 1 : 0, fireKind: 'aim3', fire: 1 + i * .12, fireEvery: 1.5, age: -Math.abs(i - 2) * .12 })); }
  },
  // Fast fighters stream down both edges: speed, not danger.
  column(g) {
    for (const x of [70, 380]) for (let i = 0; i < 5; i++) g.spawnEnemy(x, -40 - i * 48, unit(g, 'pop', { move: 'fall', speed: 230, sway: 22, swayF: 3, fireKind: i === 2 ? 'aim' : 'none', fire: .8, fireEvery: 9 }));
  },
  // A swoop from one corner that loops near the middle; each fires a stop-and-go ring once.
  loop(g, st) {
    const s = st.side ?? 1, xs = s > 0 ? -30 : 480, n = 7;
    for (let i = 0; i < n; i++) g.spawnEnemy(xs, 110, unit(g, 'pop', { move: 'bezier', bz: [[xs, 110], [225 + s * 40, Math.min(560, g.height * .6)], [225 + s * 170, 20], [450 - xs, 260]], bzT: 5, age: -i * .26, fireKind: 'stopgo', fire: 1.6 + i * .05, fireEvery: 9 }));
  },
  // Two rows cross the screen from both sides, dropping falling sparks.
  pincer(g) {
    for (const [s, y] of [[1, 150], [-1, 215]]) for (let i = 0; i < 4; i++) {
      const x0 = s > 0 ? -30 : 480, x3 = s > 0 ? 480 : -30;
      g.spawnEnemy(x0, y, unit(g, 'pop', { move: 'bezier', bz: [[x0, y], [225 - s * 60, y + 40], [225 + s * 60, y + 40], [x3, y]], bzT: 5.2, age: -i * .4, fireKind: 'drop', fire: .7, fireEvery: .9 }));
    }
  },
  // Sturdy turrets settle in and spin a two-armed stream for a while.
  turret(g) {
    for (const tx of [125, 325]) g.spawnEnemy(tx, -50, unit(g, 'turret', { move: 'hover', tx, ty: 150, enterT: 1.2, holdT: 6.5, exitX: 0, fireKind: 'spiral', fire: 1.4, fireEvery: .14, spinDir: tx < 225 ? 1 : -1 }));
  },
  // Snipers draw a thin line first, then fire a fast needle spear down it.
  sniper(g) {
    for (const tx of [62, 388]) g.spawnEnemy(tx, -40, unit(g, 'sniper', { move: 'hover', tx, ty: 92, enterT: 1, holdT: 6, exitX: tx < 225 ? -1 : 1, fireKind: 'sniper', fire: 1.3 + (tx > 225 ? 1.2 : 0), fireEvery: 2.5 }));
  },
  // Divers hover, lock the player's position (shown as a line) and ram it.
  divers(g) {
    [110, 225, 340].forEach((tx, i) => g.spawnEnemy(tx, -40, unit(g, 'diver', { move: 'diver', tx, ty: 100 + (i % 2) * 30, enterT: .8, hoverT: .6 + i * .45, fireKind: 'none', fire: 9, fireEvery: 9 })));
  },
  // The room's elite: hovers in the middle and cycles three attacks.
  carrier(g) {
    g.spawnEnemy(225, -60, unit(g, 'carrier', { elite: true, move: 'hover', tx: 225, ty: 150, enterT: 1.4, holdT: 40, exitX: 0, fireKind: 'carrier', fire: 1.6, fireEvery: 1.5, sway: 70 }));
  },
  // The dungeon's signature enemy (see DUNGEONS[].mechanic).
  special(g) {
    const code = imageOf(g), x = 80 + g.random() * 290;
    g.spawnEnemy(x, -60, { kind: 'special', special: code, elite: code === 4, r: RADIUS.special, hp: HP.special[0] + HP.special[1] * g.level, image: code, dropValue: 3,
      move: 'hover', tx: x, ty: 130 + g.random() * 60, enterT: 1.4, holdT: 11, exitX: 0, fireKind: code === 4 ? 'ricochet' : code === 5 ? 'embryo' : 'aim3', fire: 1.6, fireEvery: code === 4 ? 1.5 : 2.4, countdown: 3 });
  }
};

export function spawnFormation(g, step) { (FORMATIONS[step.kind] || FORMATIONS.snake)(g, step); g.emit('wave', { wave: g.wave, kind: step.kind }); }

// ------------------------------------------------------------------ motion
const MOVES = {
  bezier(g, e, dt) {
    const T = e.bzT, P = e.bz;
    if (e.age < T) {
      const q = clamp(e.age / T, 0, 1), u = 1 - q, at = i => u * u * u * P[0][i] + 3 * u * u * q * P[1][i] + 3 * u * q * q * P[2][i] + q * q * q * P[3][i];
      const nx = at(0), ny = at(1);
      if (dt > 0 && e.age > 0) { e.vx = (nx - e.x) / dt; e.vy = (ny - e.y) / dt; }
      e.x = nx; e.y = ny;
    } else { e.exiting = true; e.x += (e.vx || 0) * dt; e.y += (e.vy || -120) * dt; }
  },
  hover(g, e, dt) {
    const a = e.age; if (a < 0) return;
    if (a < e.enterT) { const q = ease(a / e.enterT); e.x = e.ox + (e.tx - e.ox) * q; e.y = e.oy + (e.ty - e.oy) * q; }
    else if (a < e.enterT + e.holdT) { const h = a - e.enterT; e.x = e.tx + Math.sin(h * (e.sway ? .7 : 1.3) + e.tx) * (e.sway ?? 8); e.y = e.ty + Math.sin(h * 2.1) * 4; }
    else { e.exiting = true; const k = a - e.enterT - e.holdT; e.y -= (60 + k * 260) * dt; e.x += (e.exitX || 0) * (60 + k * 200) * dt; }
  },
  fall(g, e, dt) { e.y += e.speed * dt; if (e.sway) e.x = e.ox + Math.sin(e.age * (e.swayF || 2)) * e.sway; },
  diver(g, e, dt) {
    const a = e.age; if (a < 0) return;
    if (a < e.enterT) { const q = ease(a / e.enterT); e.x = e.ox + (e.tx - e.ox) * q; e.y = e.oy + (e.ty - e.oy) * q; return; }
    if (!e.diving) {
      if (a < e.enterT + e.hoverT) return;
      if (!e.aimPoint) { e.aimPoint = { x: g.player.x, y: g.player.y }; e.telegraph = .7; g.sfx('lock'); }
      e.telegraph -= dt; e.x += Math.sin(a * 40) * .6;
      if (e.telegraph <= 0) { e.diving = true; const d = Math.max(1, Math.hypot(e.aimPoint.x - e.x, e.aimPoint.y - e.y)); e.vx = (e.aimPoint.x - e.x) / d * 140; e.vy = (e.aimPoint.y - e.y) / d * 140; g.sfx('whoosh'); }
      return;
    }
    const sp = Math.hypot(e.vx, e.vy) || 1, next = Math.min(600, sp + 1100 * dt); e.vx *= next / sp; e.vy *= next / sp;
    e.x += e.vx * dt; e.y += e.vy * dt;
    if ((e.trailCd = (e.trailCd || 0) - dt) <= 0) { e.trailCd = .03; g.fxSpark(e.x, e.y, g.stage.color, 1, .4, Math.atan2(-e.vy, -e.vx)); }
  },
  sentinel(g, e, dt) {
    if (e.y < 150) e.y += Math.max(40, (150 - e.y) * 1.8) * dt;
    else e.x += (225 + Math.sin(e.age * .45) * 105 - e.x) * Math.min(1, dt * 2);
  },
  // Legacy motions for spawned offspring and fixtures.
  curve(g, e, dt) { e.y += e.speed * dt; e.x = clamp(e.ox + Math.sin(e.age * 1.4) * 95 * (e.side || 1), 25, 425); },
  zigzag(g, e, dt) { e.y += e.speed * dt; e.x = clamp(e.ox + Math.sin(e.age * 2.3) * 55, 25, 425); },
  drift(g, e, dt) { e.y += e.speed * dt; e.x = e.ox + Math.sin(e.age) * 18; },
  dive(g, e, dt) { e.y += e.speed * 1.4 * dt; },
  sentry(g, e, dt) { e.y += e.speed * dt; if (e.y > 155) e.y -= e.speed * dt * (e.miniboss ? 1 : .85); }
};

// ------------------------------------------------------------------ firing
const FIRE = {
  none: () => 9,
  aim(g, e) { shoot(g, e.x, e.y + 8, aimAt(g, e.x, e.y), speedOf(g), { kind: 'small', color: g.stage.color }); },
  aim3(g, e) { fan(g, e.x, e.y + 10, dense(g, 3), speedOf(g) + 15, .2, aimAt(g, e.x, e.y), { kind: 'rice', color: e.elite ? '#ffc184' : g.stage.color }); },
  drop(g, e) { shoot(g, e.x, e.y + 8, Math.PI / 2 + (g.random() - .5) * .5, 35, { kind: 'small', color: '#ffffff', gravity: 130, life: 8 }); },
  spiral(g, e) {
    e.spin = (e.spin || 0) + .36 * (e.spinDir || 1);
    for (const k of [0, Math.PI]) shoot(g, e.x, e.y, e.spin + k, speedOf(g) * .8, { kind: 'rice', color: '#ffe3a8' });
    if (e.age - e.enterT > 3.4 && !e.ringed) { e.ringed = true; ring(g, e.x, e.y, dense(g, 14), speedOf(g) * .7, e.spin, { kind: 'orb', color: g.stage.color }); }
  },
  sniper(g, e) {
    const a = aimAt(g, e.x, e.y);
    laser(g, e.x, e.y, a, { warn: .75, active: .1, width: 3, harmless: true, color: '#ff6b8a' }); g.sfx('lock');
    g.later(.75, () => { if (e.hp <= 0 || !['wave', 'boss'].includes(g.phase)) return; stack(g, e.x, e.y, dense(g, 5), a, 240, 28, { kind: 'needle', color: '#ffd1dc' }); g.fxBurst(e.x, e.y, '#ffd1dc', 20); });
  },
  stopgo(g, e) { ring(g, e.x, e.y, dense(g, 8), 130, g.random() * TAU, { kind: 'small', color: g.stage.color, stopAt: .45, releaseAt: 1.1, release: 'aim', releaseSpeed: speedOf(g) }); },
  carrier(g, e) {
    const n = (e.volley = (e.volley || 0) + 1) % 3;
    if (n === 1) { for (let k = 0; k < 2; k++) g.later(k * .22, () => { if (e.hp > 0) ring(g, e.x, e.y, dense(g, 16), speedOf(g) * .85, k * .2 + e.age, { kind: 'orb', color: '#ffc184' }); }); }
    else if (n === 2) fan(g, e.x, e.y + 14, dense(g, 5), speedOf(g) + 40, .14, aimAt(g, e.x, e.y), { kind: 'knife', color: '#ffffff' });
    else shoot(g, e.x, e.y + 14, aimAt(g, e.x, e.y), 70, { kind: 'big', color: '#ffb27e', split: { near: 120, count: dense(g, 10), speed: 110, kind: 'small' } });
    return n === 1 ? 1.7 : 1.3;
  },
  ricochet(g, e) { fan(g, e.x, e.y, 4, 130, .3, aimAt(g, e.x, e.y), { kind: 'bubble', r: 6, ricochet: 5, color: g.stage.color }); },
  embryo(g, e) { shoot(g, e.x, e.y, aimAt(g, e.x, e.y), 58, { kind: 'big', r: 17, color: g.stage.color, split: { near: 130, at: 4, count: dense(g, 9), speed: 115, kind: 'crystal' } }); }
};

export function stepEnemy(g, e, dt) {
  if (e.sleep > 0) { e.sleep = Math.max(0, e.sleep - dt); return; }
  if (e.halt > 0) { e.halt = Math.max(0, e.halt - dt); return; } // caught by a stopped second hand
  (MOVES[e.move] || MOVES.fall)(g, e, dt);
  const live = ['wave', 'boss'].includes(g.phase);
  if (e.special === 3 && e.y > 35 && live) {
    e.teleportClock = (e.teleportClock || 0) + dt;
    if (e.teleportClock >= 2.3 && !e.teleportTarget) { e.teleportTarget = { x: 55 + g.random() * 340, y: 70 + g.random() * Math.min(260, g.height * .35) }; g.effect('teleport', { ...e.teleportTarget, radius: 32, life: .75, color: g.stage.color }); }
    if (e.teleportClock >= 3) { e.x = e.ox = e.tx = e.teleportTarget.x; e.y = e.ty = e.teleportTarget.y; e.prevX = e.x; e.prevY = e.y; e.teleportClock = 0; e.teleportTarget = null; g.fxBurst(e.x, e.y, g.stage.color, 40); }
  }
  if (e.special === 2 && e.y > 0 && live) {
    e.countdown -= dt;
    if (e.countdown <= 0) { ring(g, e.x, e.y, 20, 145, 0, { kind: 'crystal' }); e.countdown = 3; g.shake(3); g.emit('curseBurst'); }
  }
  if (e.miniboss || !live || e.age < 0 || e.y < 30 || e.y > g.height * .62) return;
  e.fire -= dt; if (e.fire > 0) return;
  // A dungeon's signature enemy keeps its signature attack however it was spawned.
  const next = (FIRE[e.fireKind] || (e.special === 4 ? FIRE.ricochet : e.special === 5 ? FIRE.embryo : FIRE.aim))(g, e);
  e.fire = (next ?? e.fireEvery ?? 2.6) * (e.fireKind === 'spiral' ? 1 : g.difficulty.interval);
}

// On harder skies popcorn answers back when it dies.
export function enemyDeath(g, e) {
  if (e.elite || e.miniboss || e.kind === 'special') return;
  if (g.difficulty.id === 'abyss') ring(g, e.x, e.y, 5, 85, g.random() * TAU, { kind: 'small', color: '#ffd1dc', delay: .12 });
  else if (g.difficulty.id === 'hard' && g.random() < .35) shoot(g, e.x, e.y, aimAt(g, e.x, e.y), 95, { kind: 'small', color: '#ffd1dc', delay: .12 });
}
