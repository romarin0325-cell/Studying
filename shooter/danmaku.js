// Danmaku primitives. Every boss, sentinel and enemy pattern is built from these
// pieces so that the engine owns one physics loop and one collision rule.
// All functions take the Game as the first argument and never consume the
// renderer: drawing reads the same objects later.
export const TAU = Math.PI * 2;
const clampN = (n, a, b) => Math.max(a, Math.min(b, n));

// Visual bullet families. `r` is the real hit radius; the renderer draws a
// larger glow around it, so a bullet always looks a little bigger than it hurts.
export const BULLET_KINDS = Object.freeze({
  orb: { r: 5.5, size: 15 }, small: { r: 3.6, size: 10 }, rice: { r: 3.8, size: 15, long: true },
  knife: { r: 4, size: 20, long: true }, needle: { r: 2.8, size: 18, long: true }, star: { r: 5, size: 17, spin: 5 },
  heart: { r: 5.5, size: 17 }, petal: { r: 4.6, size: 16, long: true }, big: { r: 12, size: 34 },
  crystal: { r: 5, size: 17, long: true }, bubble: { r: 7, size: 20 }, flame: { r: 5.5, size: 18, long: true },
  coin: { r: 5, size: 15, spin: 7 }, giant: { r: 22, size: 58 }, sword: { r: 9, size: 72, long: true }
});

export function aimAt(g, x, y, target = g.player) { return Math.atan2(target.y - y, target.x - x); }

// Difficulty density: how many bullets a ring or fan should contain.
export function dense(g, count) {
  const factor = { easy: .72, normal: 1, hard: 1.18, abyss: 1.32 }[g.difficulty.id] ?? 1;
  return Math.max(1, Math.round(count * factor));
}
// Difficulty cadence: multiply an interval by this.
export function cadence(g, seconds) { return seconds * g.difficulty.interval; }

export function shoot(g, x, y, angle, speed, o = {}) {
  const kind = BULLET_KINDS[o.kind] ? o.kind : 'orb';
  const scale = g.enemyProjectileSpeedScale();
  const b = {
    x, y, vx: Math.cos(angle) * speed * scale, vy: Math.sin(angle) * speed * scale, angle,
    r: BULLET_KINDS[kind].r, age: 0, color: o.color || g.stage.color, shape: kind,
    ...o, kind, speedScale: scale
  };
  if (o.r !== undefined) b.r = o.r;
  if (o.accel) { b.min = (o.min ?? 0) * scale; b.max = (o.max ?? 900) * scale; b.accel = o.accel * scale; }
  if (o.gravity) b.gravity = o.gravity * scale;
  if (o.fall) b.fall = o.fall * scale; // terminal falling speed for gravity bullets
  if (g.bullets.length < g.limits.bullets) g.bullets.push(b);
  return b;
}
export function ring(g, x, y, count, speed, rotation = 0, o = {}) {
  const out = [];
  for (let i = 0; i < count; i++) {
    const a = rotation + i * TAU / count;
    if (o.gapAngle !== undefined && Math.abs(Math.atan2(Math.sin(a - o.gapAngle), Math.cos(a - o.gapAngle))) < (o.gapWidth ?? .3)) continue;
    out.push(shoot(g, x, y, a, speed, o));
  }
  return out;
}
export function fan(g, x, y, count, speed, spread, aim = Math.PI / 2, o = {}) {
  const out = [];
  for (let i = 0; i < count; i++) out.push(shoot(g, x, y, aim + (i - (count - 1) / 2) * spread, speed, o));
  return out;
}
// A straight line of bullets: a stream with increasing speed reads as one spear.
export function stack(g, x, y, count, angle, base, step, o = {}) {
  const out = [];
  for (let i = 0; i < count; i++) out.push(shoot(g, x, y, angle, base + i * step, o));
  return out;
}

// Telegraphed laser. The warning line is harmless; the active beam hurts.
// `rot` turns the beam (rad/s) during the active part, `warnRot` while warning.
export function laser(g, x, y, angle, o = {}) {
  const l = { x, y, angle, length: o.length ?? 1500, width: o.width ?? 18, warn: o.warn ?? .85, active: o.active ?? 1,
    rot: o.rot ?? 0, warnRot: o.warnRot ?? 0, follow: o.follow || null, offsetX: o.offsetX ?? 0, offsetY: o.offsetY ?? 0,
    color: o.color || g.stage.color, age: 0, source: o.source || 'pattern', harmless: !!o.harmless };
  if (g.lasers.length < 24) g.lasers.push(l);
  if (l.follow && l.follow.move) l.follow.move = null; // plant before firing
  return l;
}

// Area hazards with an unmissable warning. shape: 'circle' | 'column' | 'row' | 'rect'.
export function zone(g, x, y, radius, o = {}) {
  const h = { kind: 'circle', x, y, radius, age: 0, warn: o.warn ?? 1.1, activeDuration: o.active ?? .22, style: o.style || 'blast',
    color: o.color || '#ff5470', life: (o.warn ?? 1.1) + (o.active ?? .22) + .45, hit: false, source: o.source || 'pattern', onHit: o.onHit, shards: o.shards };
  if (g.hazards.length < 14) g.hazards.push(h);
  return h;
}
export function column(g, x, width, o = {}) {
  const h = { kind: 'line', axis: 'vertical', x, width, age: 0, warn: o.warn ?? 1.2, activeDuration: o.active ?? .55,
    life: (o.warn ?? 1.2) + (o.active ?? .55) + .3, color: o.color || '#ff5470', source: o.source || 'pattern', style: o.style || 'beam' };
  if (g.hazards.length < 14) g.hazards.push(h);
  return h;
}
export function row(g, y, width, o = {}) { const h = column(g, y, width, o); h.axis = 'horizontal'; return h; }
export function cell(g, x, y, w, h, o = {}) {
  const z = { kind: 'rect', x, y, w, h, age: 0, warn: o.warn ?? 1, activeDuration: o.active ?? .35, life: (o.warn ?? 1) + (o.active ?? .35) + .3,
    color: o.color || '#ffe19a', source: o.source || 'pattern', style: o.style || 'pillar' };
  if (g.hazards.length < 14) g.hazards.push(z);
  return z;
}

// Interval helper for pattern scripts: runs fn each time `t` crosses a multiple of `every`.
export function every(state, key, t, interval, fn, offset = 0) {
  const next = state[key] ?? offset;
  if (t + 1e-9 < next) return false;
  state[key] = next + interval;
  fn(Math.round(next / interval));
  return true;
}

// Physics for every enemy bullet. Returns nothing; marks `dead` bullets.
export function stepBullet(g, b, dt) {
  b.age += dt;
  if (b.delay && b.age < b.delay) return false; // still forming: harmless and still
  if (b.stopAt !== undefined && !b.released) {
    if (b.age >= b.stopAt && b.age < b.releaseAt) { b.stopped = true; return !(b.age < b.armAt); } // armAt: still being drawn, cannot hurt yet
    if (b.age >= b.releaseAt) {
      b.released = true; b.stopped = false;
      const speed = (b.releaseSpeed ?? Math.hypot(b.vx, b.vy)) * (b.releaseSpeed ? b.speedScale : 1);
      let angle = Math.atan2(b.vy, b.vx);
      if (b.release === 'aim') angle = aimAt(g, b.x, b.y) + (b.releaseSpread || 0);
      else if (b.release === 'reverse') angle += Math.PI;
      else if (typeof b.release === 'number') angle = b.release;
      b.vx = Math.cos(angle) * speed; b.vy = Math.sin(angle) * speed;
      if (b.onRelease) b.onRelease(g, b);
    }
  }
  if (b.turn) {
    const a = b.turn * dt, c = Math.cos(a), s = Math.sin(a), vx = b.vx;
    b.vx = vx * c - b.vy * s; b.vy = vx * s + b.vy * c;
  }
  if (b.accel) {
    // A bullet that hangs still first needs a nudge along its own heading, or it would hang forever.
    if (!b.vx && !b.vy) { const a = b.angle ?? Math.PI / 2; b.vx = Math.cos(a); b.vy = Math.sin(a); }
    const speed = Math.hypot(b.vx, b.vy) || 1, next = clampN(speed + b.accel * dt, b.min, b.max);
    b.vx *= next / speed; b.vy *= next / speed;
  }
  if (b.gravity) { b.vy += b.gravity * dt; if (b.fall !== undefined && b.vy > b.fall) b.vy = b.fall; }
  if (b.airDrag) b.vx *= Math.exp(-b.airDrag * dt); // sideways drift dies down (thrown coins, falling rocks)
  if (b.attract) { // pulled toward a point (e.g. back to the boss)
    const p = b.attract.follow || b.attract, dx = p.x - b.x, dy = p.y - b.y, d = Math.max(30, Math.hypot(dx, dy));
    b.vx += dx / d * b.attract.force * dt; b.vy += dy / d * b.attract.force * dt;
    if (d < 34 && b.age > .6) b.dead = true;
  }
  const calm = g.trait?.aura > 0 && Math.hypot(b.x - g.player.x, b.y - g.player.y) < g.trait.aura;
  const slow = g.timeStop > 0 ? 0 : g.frostTime > 0 ? .35 : calm ? .55 : 1;
  b.x += b.vx * dt * slow; b.y += b.vy * dt * slow;
  if (b.wave) b.x += Math.cos(b.age * b.wave.freq) * b.wave.amp * dt * slow;
  if (b.ricochet && b.age < b.ricochet) {
    if (b.x < b.r && b.vx < 0 || b.x > 450 - b.r && b.vx > 0) { b.vx = -b.vx; b.x = clampN(b.x, b.r, 450 - b.r); g.fxSpark(b.x, b.y, b.color, 3); }
    if (b.y < b.r && b.vy < 0 || b.y > g.height - b.r && b.vy > 0) { b.vy = -b.vy; b.y = clampN(b.y, b.r, g.height - b.r); g.fxSpark(b.x, b.y, b.color, 3); }
  }
  if (b.emit && b.age >= (b.emitNext ?? b.emit.every)) { b.emitNext = b.age + b.emit.every; b.emit.fn(g, b); }
  if (b.split && (b.age >= (b.split.at ?? 99) || (b.split.near && Math.hypot(b.x - g.player.x, b.y - g.player.y) < b.split.near))) {
    const s = b.split; b.dead = true; b.split = null;
    ring(g, b.x, b.y, s.count ?? 9, s.speed ?? 120, s.rotation ?? (s.aim ? aimAt(g, b.x, b.y) : Math.PI / 2), { kind: s.kind || 'small', color: s.color || b.color, ...(s.extra || {}) });
    g.fxBurst(b.x, b.y, b.color, 26);
  }
  return true;
}

// Hit width of a beam right now: full while it burns, tapering to nothing over
// its last .15 s so the end of a beam reads clearly (the renderer draws the same).
export function laserHitWidth(l) {
  if (!(l.age > l.warn && l.age < l.warn + l.active)) return 0;
  const left = l.warn + l.active - l.age;
  return l.width * Math.min(1, left / .15);
}
export function laserSegment(l) {
  const x = l.follow ? l.follow.x + l.offsetX : l.x, y = l.follow ? l.follow.y + l.offsetY : l.y;
  return { x, y, tx: x + Math.cos(l.angle) * l.length, ty: y + Math.sin(l.angle) * l.length };
}
export function pointSegmentDistance(px, py, s) {
  const dx = s.tx - s.x, dy = s.ty - s.y, q = clampN(((px - s.x) * dx + (py - s.y) * dy) / (dx * dx + dy * dy || 1), 0, 1);
  return Math.hypot(px - (s.x + dx * q), py - (s.y + dy * q));
}
export function stepLaser(g, l, dt) {
  l.age += dt;
  const active = l.age > l.warn && l.age < l.warn + l.active;
  l.angle += (active ? l.rot : l.age <= l.warn ? l.warnRot : 0) * dt * (g.timeStop > 0 ? 0 : 1);
  if (active && !l.fired) { l.fired = true; g.emit('laserFire'); }
  return active;
}
