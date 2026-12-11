// A reading bot for balance work: every frame it looks .4 s ahead at bullets,
// lasers, warning zones and enemy bodies and steps to the safest nearby spot,
// preferring to stay under its target. It is not a perfect player; it is a
// fixed yardstick so two versions of a pattern can be compared fairly.
import { laserSegment, pointSegmentDistance } from '../danmaku.js';

const RINGS = [0, 14, 30, 52, 80, 120];
const DIRS = 16;
const HORIZON = [.06, .14, .24, .36, .52, .72];

export function createDodgeBot({ seek = true, margin = 5, preferY = .76 } = {}) {
  return function step(g) {
    const p = g.player, pr = p.radius, H = g.height;
    let targetX = 225;
    if (seek) { const t = g.boss && g.boss.hp > 0 && g.phase === 'boss' ? g.boss : g.nearest(p.x, p.y, 900); if (t) targetX = t.x; }
    const cands = [];
    for (const r of RINGS) for (let k = 0; k < (r ? DIRS : 1); k++) { const a = k * Math.PI * 2 / DIRS; cands.push({ x: Math.max(20, Math.min(430, p.x + Math.cos(a) * r)), y: Math.max(110, Math.min(H - 80, p.y + Math.sin(a) * r)) }); }
    // A human sees the whole screen: also consider any column at this height and a step up or down.
    for (let x = 30; x <= 420; x += 30) for (const dy of [-110, 0, 110]) cands.push({ x, y: Math.max(110, Math.min(H - 80, p.y + dy)), far: true });
    let best = null, bestScore = Infinity;
    const speed = Math.max(200, (g.hero.speed || 1250) + g.loadout.speed);
    for (const c of cands) {
      let danger = 0;
      // Moving takes time: anything active along the way counts too.
      const dist = Math.hypot(c.x - p.x, c.y - p.y);
      if (dist > 40) {
        const steps = Math.ceil(dist / 30);
        for (let k = 1; k < steps; k++) {
          const q = k / steps, mx = p.x + (c.x - p.x) * q, my = p.y + (c.y - p.y) * q, tau = dist * q / speed;
          for (const l of g.lasers) { if (l.harmless || l.age + tau + .03 < l.warn || l.age > l.warn + l.active) continue; if (pointSegmentDistance(mx, my, laserSegment(l)) < l.width * .42 + pr + 6) { danger += 6000; break; } }
          for (const b of g.bullets) { if (b.dead || Math.abs(b.x - mx) > 40 || Math.abs(b.y - my) > 40) continue; if (Math.hypot(b.x + b.vx * tau - mx, b.y + b.vy * tau - my) < b.r + pr + 3) danger += 800; }
        }
      }
      for (const b of g.bullets) {
        if (b.dead) continue;
        const forming = b.delay && b.age < b.delay;
        const stopped = b.stopAt !== undefined && !b.released && b.age >= b.stopAt && b.age < b.releaseAt;
        const vx = stopped || g.timeStop > 0 ? 0 : b.vx * (g.frostTime > 0 ? .35 : 1), vy = stopped || g.timeStop > 0 ? 0 : b.vy * (g.frostTime > 0 ? .35 : 1);
        if (Math.abs(b.x - c.x) > 220 || Math.abs(b.y - c.y) > 220) continue;
        for (const tau of HORIZON) {
          if (forming && b.age + tau < b.delay) continue;
          const bx = b.x + vx * tau, by = b.y + vy * tau, d = Math.hypot(bx - c.x, by - c.y) - b.r - pr;
          if (d < margin) danger += 1000 / (1 + tau * 4);
          else if (d < 22) danger += (22 - d) * .6;
        }
      }
      for (const l of g.lasers) {
        if (l.harmless) continue;
        // Exact sweep: the angles the beam covers from now to .5 s ahead (only while it burns).
        const from = Math.max(l.age, l.warn - .05), to = Math.min(l.warn + l.active, l.age + .5);
        if (to <= from) continue;
        const frozen = g.timeStop > 0 ? 0 : 1;
        const angleAt = age => l.angle + frozen * (age <= l.warn ? l.warnRot * (age - l.age) : (l.age < l.warn ? l.warnRot * (l.warn - l.age) + l.rot * (age - l.warn) : l.rot * (age - l.age)));
        const seg = laserSegment(l), ox = seg.x, oy = seg.y, r = Math.hypot(c.x - ox, c.y - oy);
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
      const home = Math.abs(c.x - targetX) * .05 + Math.abs(c.y - H * preferY) * .03 + Math.hypot(c.x - p.x, c.y - p.y) * (c.far ? .02 : .01);
      const score = danger + home;
      if (score < bestScore) { bestScore = score; best = c; }
    }
    g.move(best.x, best.y);
  };
}
