// Plays one spell card for its full timer with the dodge bot and reports how
// busy and how dangerous it is. The player is made untouchable and "would-be
// hits" are counted instead (one per .4 s), so a hit never clears the screen
// and two versions of a card see exactly the same situation.
import { Game } from '../engine.js';
import { laserSegment, laserHitWidth, pointSegmentDistance } from '../danmaku.js';
import { createDodgeBot } from './dodge-bot.mjs';

export function auditCard(stage, index, { cards = null, mode = 'normal', seed = 11, hero = 0, weapon = 0, height = 900, bot = createDodgeBot() } = {}) {
  const g = new Game({ hero, weapon, stage, seed, mode, height });
  if (cards) g.stageSpells = cards;
  g.phase = 'wave'; g.room = 2; g.spawnBoss();
  for (let i = 0; i < 400 && g.phase !== 'boss'; i++) g.update(1 / 60);
  const b = g.boss; b.cardHp = b.cardHp.map(() => 1e12);
  g.declareCard(index); b.hp = b.maxHp = 1e12;
  const spell = g.stageSpells[index], limit = spell.time ?? 40;
  g.player.invincible = 1e9;
  const seenL = new WeakSet(), seenH = new WeakSet();
  const out = { stage, index, name: spell.name, hits: 0, frames: 0, bulletSum: 0, maxBullets: 0, lasers: 0, hazards: 0, minLaserWarn: Infinity, minHazardWarn: Infinity, error: null, cardSeconds: 0, causes: {} };
  let cooldown = 0;
  try {
    for (let f = 0; f < 60 * (limit + 3); f++) {
      bot(g); g.update(1 / 60); g.player.invincible = 1e9;
      if (!b.started) continue;
      if (b.card !== index) break;
      out.frames++; out.cardSeconds = b.cardTime;
      out.bulletSum += g.bullets.length; out.maxBullets = Math.max(out.maxBullets, g.bullets.length);
      for (const l of g.lasers) if (!seenL.has(l)) { seenL.add(l); if (!l.harmless) { out.lasers++; out.minLaserWarn = Math.min(out.minLaserWarn, l.warn); } }
      for (const h of g.hazards) if (!seenH.has(h)) { seenH.add(h); out.hazards++; out.minHazardWarn = Math.min(out.minHazardWarn, h.warn); }
      cooldown -= 1 / 60;
      const cause = cooldown <= 0 && wouldHit(g);
      if (cause) { out.hits++; cooldown = .4; out.causes[cause] = (out.causes[cause] || 0) + 1; }
      if (b.cardTime >= limit) break;
    }
  } catch (error) { out.error = String(error.stack || error).split('\n').slice(0, 3).join(' | '); }
  out.avgBullets = out.frames ? Math.round(out.bulletSum / out.frames) : 0;
  out.hitsPerMin = out.cardSeconds ? +(out.hits / out.cardSeconds * 60).toFixed(1) : 0;
  delete out.bulletSum;
  return out;
}

export function wouldHit(g) {
  const p = g.player;
  for (const b of g.bullets) { if (b.dead || (b.delay && b.age < b.delay)) continue; if (Math.hypot(b.x - p.x, b.y - p.y) < b.r + p.radius) return 'bullet:' + b.kind + (b.released ? ':released' : '') + (b.attract ? ':pulled' : ''); }
  for (const l of g.lasers) { const w = laserHitWidth(l); if (l.harmless || w < 2) continue; if (pointSegmentDistance(p.x, p.y, laserSegment(l)) < w * .42 + p.radius) return 'laser' + (l.rot ? ':rotating' : ''); }
  for (const h of g.hazards) {
    if (h.age <= h.warn || h.age > h.warn + (h.activeDuration ?? .85)) continue;
    if ((h.kind === 'circle' || h.kind === 'targetBlast') && Math.hypot(h.x - p.x, h.y - p.y) < h.radius + p.radius) return 'zone';
    if (h.kind === 'rect' && p.x > h.x - p.radius && p.x < h.x + h.w + p.radius && p.y > h.y - p.radius && p.y < h.y + h.h + p.radius) return 'cell';
    if (h.kind === 'line' && Math.abs((h.axis === 'horizontal' ? p.y : p.x) - h.x) < h.width / 2 + p.radius) return 'column';
  }
  for (const e of g.enemies) if (e.hp > 0 && Math.hypot(e.x - p.x, e.y - p.y) < e.r * (e.boss ? .7 : .8) + p.radius) return 'body';
  return false;
}
