// Guardian traits. One habit per hero that rewards playing like that person:
// the sage connects stars, the assassin courts bullets, the rabbit stays calm.
// Traits react to what the player does (kills, grazes, pickups, stillness), so
// they never touch the plain weapon damage table.
import { weaponDamageBase, cutBullets, near } from './arsenal.js';

const CONSTELLATION = 5, PRAYER = 40, CHIME = 12, STILL_SPEED = 95, STILL_SECONDS = .7, WITCH_COOLDOWN = 8, WITCH_REACH = 9;

export const newTrait = () => ({ stars: [], starAt: -9, prayer: 0, chime: 0, still: 0, aura: 0, speed: 0, readyAt: 0, sleepAt: 0 });

// A room begins: unfinished constellations fade, and the pair covers each other
// before every boss.
export function traitRoom(g) {
  g.trait.stars.length = 0; g.trait.still = 0; g.trait.aura = 0; g.trait.speed = 0; g.trait.readyAt = 0;
  if (g.heroIndex === 7 && g.room === 2) g.player.barrier = true;
}

function plantStar(g, x, y) {
  const t = g.trait; if (t.stars.length >= CONSTELLATION) return;
  t.stars.push({ x, y: Math.max(40, y) }); g.fxRing(x, y, '#bdf6ff', 18, .3, 2);
  if (t.stars.length === CONSTELLATION) drawConstellation(g);
}
// Join the five stars (and the boss, if there is one) with a line of light.
function drawConstellation(g) {
  const left = [...g.trait.stars], points = [left.shift()]; g.trait.stars.length = 0;
  while (left.length) {
    const from = points[points.length - 1];
    left.sort((a, b) => Math.hypot(a.x - from.x, a.y - from.y) - Math.hypot(b.x - from.x, b.y - from.y)); points.push(left.shift());
  }
  if (g.boss?.hp > 0 && g.phase === 'boss') points.push({ x: g.boss.x, y: g.boss.y });
  const hit = new Set(), amount = weaponDamageBase(g) * 7;
  g.effect('starline', { x: points[0].x, y: points[0].y, points, life: .9, color: '#bdf6ff' });
  g.later(.22, () => {
    for (let i = 1; i < points.length; i++) {
      const a = points[i - 1], b = points[i], steps = Math.max(1, Math.ceil(Math.hypot(b.x - a.x, b.y - a.y) / 26));
      for (let k = 0; k <= steps; k++) {
        const x = a.x + (b.x - a.x) * k / steps, y = a.y + (b.y - a.y) * k / steps;
        cutBullets(g, x, y, 34, '#bdf6ff');
        near(g, x, y, 24, e => { if (!hit.has(e)) { hit.add(e); g.damage(e, amount, e.x, e.y, 'attack', { heavy: true, spark: '#e8fdff' }); } });
      }
    }
    g.shake(3); g.sfx('flare');
  });
}

export function traitKill(g, enemy) {
  if (enemy.boss) return;
  if (g.heroIndex === 0) plantStar(g, enemy.x, enemy.y);
  if (g.heroIndex === 6 && cutBullets(g, enemy.x, enemy.y, 78, '#dcadff')) g.fxRing(enemy.x, enemy.y, '#dcadff', 78, .4, 3);
}

// Anything the Night Rabbit's light touches grows drowsy: slower to move, slower to shoot.
export function traitStrike(g, enemy, kind) {
  if (g.heroIndex !== 6 || kind !== 'attack' || enemy.boss || enemy.hp <= 0) return;
  enemy.slow = Math.max(enemy.slow || 0, .9);
  if (g.trait.sleepAt <= g.totalTime) { g.trait.sleepAt = g.totalTime + .45; g.fxPopup(enemy.x + 12, enemy.y - 16, 'z', '#e5c6ff'); }
}

export function traitGraze(g, bullet, gap) {
  const t = g.trait, p = g.player;
  if (g.heroIndex === 0 && g.totalTime - t.starAt > .6) { t.starAt = g.totalTime; plantStar(g, p.x, p.y); }
  if (g.heroIndex === 1) { g.ws.step = Math.min(5, (g.ws.step || 0) + 1); g.ws.stepTime = 1.6; }
  if (g.heroIndex === 5 && ++t.chime >= CHIME) {
    t.chime = 0; cutBullets(g, p.x, p.y, 135, '#ffc4e3'); g.fxRing(p.x, p.y, '#ffe6f6', 135, .5, 5); g.emit('chime');
    for (let i = 0; i < CHIME; i++) { const a = i * Math.PI / 6; g.shot(a, weaponDamageBase(g) * 1.1, 'glass', { x: p.x, y: p.y, vx: Math.sin(a) * 620, vy: -Math.cos(a) * 620, pierce: true, r: 9, life: .9 }); }
  }
  // A whisker away from the core: the clock stops for the one who wanted it to.
  if (g.heroIndex === 8 && gap < WITCH_REACH && g.totalTime >= t.readyAt && g.timeStop <= 0) {
    t.readyAt = g.totalTime + WITCH_COOLDOWN; g.timeStop = .9; cutBullets(g, p.x, p.y, 64, '#efa5ed');
    g.fxRing(p.x, p.y, '#ffffff', 190, .6, 5); g.flashScreen('#2a1440', .3); g.emit('chime'); g.fxPopup(p.x, p.y - 46, '시간 정지', '#ffd9fb', true);
  }
}

export function traitPickup(g) {
  if (g.heroIndex !== 3) return;
  g.trait.prayer = Math.min(PRAYER, g.trait.prayer + 1);
}

// Zeke answers a blow with fire.
export function traitHurt(g) {
  if (g.heroIndex !== 2) return;
  const p = g.player; g.fxExplosion(p.x, p.y, 240, '#ff9a55'); g.fxRing(p.x, p.y, '#ffd0a0', 200, .5, 8);
  near(g, p.x, p.y, 200, e => g.damage(e, weaponDamageBase(g) * 14, e.x, e.y, 'attack', { heavy: true, spark: '#ffd0a0' }));
}

export function traitTick(g, dt) {
  const t = g.trait, p = g.player;
  if (g.heroIndex === 3 && t.prayer >= PRAYER && g.grantBarrier()) { t.prayer = 0; g.fxRing(p.x, p.y, '#f5dba2', 90, .6, 5); }
  if (g.heroIndex === 4) {
    const moved = t.lastX === undefined ? 0 : Math.hypot(p.x - t.lastX, p.y - t.lastY) / dt;
    t.lastX = p.x; t.lastY = p.y; t.speed += (moved - t.speed) * Math.min(1, dt * 9);
    t.still = t.speed < STILL_SPEED ? Math.min(STILL_SECONDS, t.still + dt) : Math.max(0, t.still - dt * 3);
    t.aura = t.still >= STILL_SECONDS ? Math.min(112, t.aura + dt * 340) : Math.max(0, t.aura - dt * 300);
  }
}

// Little lights under the hero: how close the trait is to firing.
export function traitMeter(g) {
  const t = g.trait;
  switch (g.heroIndex) {
    case 0: return { value: t.stars.length, max: CONSTELLATION };
    case 1: return { value: g.ws.step || 0, max: 5 };
    case 3: return { value: Math.floor(t.prayer / PRAYER * 8), max: 8 };
    case 4: return { value: Math.round(t.still / STILL_SECONDS * 4), max: 4 };
    case 5: return { value: t.chime, max: CHIME };
    case 8: return { value: g.totalTime >= t.readyAt ? 6 : Math.floor((1 - (t.readyAt - g.totalTime) / WITCH_COOLDOWN) * 6), max: 6 };
    default: return null;
  }
}
