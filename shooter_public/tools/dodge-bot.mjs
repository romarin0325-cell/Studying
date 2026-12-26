// A reading bot for balance work: every frame it looks up to .72 s ahead at bullets,
// lasers, warning zones and enemy bodies and steps to the safest nearby spot,
// preferring to stay under its target. It is not a perfect player; it is a
// fixed yardstick so two versions of a pattern can be compared fairly.
import { laserSegment, pointSegmentDistance } from '../base/danmaku.js';

const RINGS = [0, 14, 30, 52, 80, 120];
const DIRS = 16;
const HORIZON = [.06, .14, .24, .36, .52, .72];

export function createDodgeBot({ seek = true, margin = 5, preferY = .76 } = {}) {
  // Candidate order decides ties. Reuse the same coordinates and trajectory
  // buffers across frames, including the lab's two simultaneous arenas.
  const candidates = [];
  for (const r of RINGS) for (let k = 0; k < (r ? DIRS : 1); k++) {
    const a = k * Math.PI * 2 / DIRS;
    candidates.push({ dx: Math.cos(a) * r, dy: Math.sin(a) * r });
  }
  for (let x = 30; x <= 420; x += 30) for (const dy of [-110, 0, 110]) candidates.push({ x, dy, far: true });
  const paths = [];
  return function step(g) {
    const p = g.player, pr = p.radius, H = g.height;
    let targetX = 225;
    if (seek) { const t = g.boss && g.boss.hp > 0 && g.phase === 'boss' ? g.boss : g.nearest(p.x, p.y, 900); if (t) targetX = t.x; }
    // The projected points are independent of which candidate is scored.
    // Only positions within 220 units of a candidate enter the original test.
    let count = 0;
    for (const b of g.bullets) {
      if (b.dead || b.y < Math.max(110, p.y - 120) - 221 || b.y > Math.min(H - 80, p.y + 120) + 221) continue;
      const path = paths[count] ??= { points: new Float64Array(HORIZON.length * 2) };
      count++;
      path.x = b.x; path.y = b.y; path.r = b.r; path.length = 0;
      const stopped = b.stopAt !== undefined && !b.released && b.age >= b.stopAt && b.age < b.releaseAt;
      const scale = stopped || g.timeStop > 0 ? 0 : g.frostTime > 0 ? .35 : 1;
      const vx = b.vx * scale, vy = b.vy * scale;
      const range = b.r + pr + Math.max(22, margin) + 1;
      path.range = range;
      for (let i = 0; i < HORIZON.length; i++) {
        const tau = HORIZON[i];
        if (b.delay && b.age + tau < b.delay) continue;
        path.points[i * 2] = b.x + vx * tau;
        path.points[i * 2 + 1] = b.y + vy * tau;
        path.length++;
      }
    }
    const beams = g.lasers.map(l => laserSegment(l));
    let best = null, bestScore = Infinity;
    const speed = Math.max(200, (g.hero.speed || 1250) + g.loadout.speed);
    candidate: for (const c of candidates) {
      if (!c.far) c.x = Math.max(20, Math.min(430, p.x + c.dx));
      c.y = Math.max(110, Math.min(H - 80, p.y + c.dy));
      let danger = 0;
      // Moving takes time: anything active along the way counts too.
      const dist = Math.hypot(c.x - p.x, c.y - p.y);
      const home = Math.abs(c.x - targetX) * .05 + Math.abs(c.y - H * preferY) * .03 + dist * (c.far ? .02 : .01);
      // Every risk contribution is nonnegative. Equal scores keep the first candidate.
      if (home >= bestScore) continue;
      if (dist > 40) {
        const steps = Math.ceil(dist / 30);
        for (let k = 1; k < steps; k++) {
          const q = k / steps, mx = p.x + (c.x - p.x) * q, my = p.y + (c.y - p.y) * q, tau = dist * q / speed;
          for (let i = 0; i < beams.length; i++) { const l = g.lasers[i]; if (l.harmless || l.age + tau + .03 < l.warn || l.age > l.warn + l.active) continue; if (pointSegmentDistance(mx, my, beams[i]) < l.width * .42 + pr + 6) { danger += 6000; break; } }
          for (const b of g.bullets) { if (b.dead || Math.abs(b.x - mx) > 40 || Math.abs(b.y - my) > 40) continue; if (Math.hypot(b.x + b.vx * tau - mx, b.y + b.vy * tau - my) < b.r + pr + 3) danger += 800; }
          if (danger + home >= bestScore) continue candidate;
        }
      }
      for (let i = 0; i < count; i++) {
        const path = paths[i];
        if (Math.abs(path.x - c.x) > 220 || Math.abs(path.y - c.y) > 220) continue;
        // Formation can only skip a prefix of the ascending sample times.
        for (let k = HORIZON.length - path.length; k < HORIZON.length; k++) {
          const dx = path.points[2 * k] - c.x, dy = path.points[2 * k + 1] - c.y;
          if (Math.abs(dx) > path.range || Math.abs(dy) > path.range) continue;
          const d = Math.hypot(dx, dy) - path.r - pr;
          if (d < margin) danger += 1000 / (1 + HORIZON[k] * 4);
          else if (d < 22) danger += (22 - d) * .6;
          if (danger + home >= bestScore) continue candidate;
        }
      }
      for (let i = 0; i < beams.length; i++) {
        const l = g.lasers[i];
        if (l.harmless) continue;
        // Exact sweep: the angles the beam covers from now to .5 s ahead (only while it burns).
        const from = Math.max(l.age, l.warn - .05), to = Math.min(l.warn + l.active, l.age + .5);
        if (to <= from) continue;
        const frozen = g.timeStop > 0 ? 0 : 1;
        const angleAt = age => l.angle + frozen * (age <= l.warn ? l.warnRot * (age - l.age) : (l.age < l.warn ? l.warnRot * (l.warn - l.age) + l.rot * (age - l.warn) : l.rot * (age - l.age)));
        const seg = beams[i], ox = seg.x, oy = seg.y, r = Math.hypot(c.x - ox, c.y - oy);
        if (r > l.length + 10) continue;
        const margin = r < 1 ? Math.PI : Math.asin(Math.min(1, (l.width * .42 + pr + 10) / r));
        const a1 = angleAt(from), a2 = angleAt(to), lo = Math.min(a1, a2) - margin, hi = Math.max(a1, a2) + margin, ac = Math.atan2(c.y - oy, c.x - ox);
        let inside = false;
        for (const k of [-2, -1, 0, 1, 2]) { const a = ac + k * Math.PI * 2; if (a >= lo && a <= hi) { inside = true; break; } }
        if (inside) danger += 4000 / (1 + Math.max(0, from - l.age) * 3);
      }
      for (const h of g.hazards) {
        if (h.age < h.warn - .55 || h.age > h.warn + (h.activeDuration ?? .85)) continue;
        let inside = false;
        if (h.kind === 'circle' || h.kind === 'targetBlast') inside = Math.hypot(c.x - h.x, c.y - h.y) < h.radius + pr + 8;
        else if (h.kind === 'rect') inside = c.x > h.x - pr - 8 && c.x < h.x + h.w + pr + 8 && c.y > h.y - pr - 8 && c.y < h.y + h.h + pr + 8;
        else inside = Math.abs((h.axis === 'horizontal' ? c.y : c.x) - h.x) < h.width / 2 + pr + 8;
        if (inside) danger += 5000;
      }
      for (const e of g.enemies) if (e.hp > 0 && Math.hypot(e.x - c.x, e.y - c.y) < e.r + pr + 16) danger += 3000;
      if (g.effects) for (const f of g.effects) if (f.type === 'detonation' && !f.fired && Math.hypot(c.x - f.x, c.y - f.y) < f.radius + 10) danger += 5000;
      const score = danger + home;
      if (score < bestScore) { bestScore = score; best = c; }
    }
    g.move(best.x, best.y);
  };
}
