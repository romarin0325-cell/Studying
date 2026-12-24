import test from 'node:test';
import assert from 'node:assert/strict';
import { Game } from '../engine.js';
import { HEROES } from '../content.js';

// The 2026-12-11 combat overhaul gave every weapon a motion of its own (homing
// letters that pause, a moon that drops, clock hands that stop and tick forward together ...). Damage was
// then fitted back to the old manual at P3 / 200 px (the assassin was raised for her risk), so this table pins both the
// new totals and the new cadence. Rows: P1/P3/P5 at gaps 80/200, three seconds of
// warmup, then 15 seconds at 60 Hz, seed 41, no artifacts. The assassin's blade (redesigned
// 2026-12-20) throws nothing at these gaps: both are within its reach.
// 2026-12-25: every weapon the player has to aim was raised 10%, and petal and dreamfield,
// which only partly follow, 5%. The other six rows and every cadence are the old ones.
const baseline = [
  ['homing', [116.495, 116.495, 245.821333, 244.6395, 422.421, 419.382], [168, 168, 252, 252, 336, 336]],
  ['laser', [311.215988, 311.215988, 435.702382, 435.702382, 560.188778, 560.188778], [0, 0, 0, 0, 0, 0]],
  ['dagger', [282.503834, 245.477834, 395.505366, 343.668966, 508.5069, 441.8601], [434, 434, 434, 434, 434, 434]],
  ['melee', [336.6, 336.6, 471.24, 471.24, 605.88, 605.88], [0, 0, 0, 0, 0, 0]],
  ['spread', [408.9195, 408.9195, 741.7179, 572.4873, 953.6373, 736.0551], [324, 324, 540, 540, 540, 540]],
  ['lance', [260.981875, 260.981875, 365.374625, 365.374625, 469.767375, 469.767375], [35, 35, 35, 35, 35, 35]],
  ['chain', [143.313333, 143.313333, 200.638667, 200.638667, 257.964, 257.964], [0, 0, 0, 0, 0, 0]],
  ['petal', [262.21125, 259.714, 367.09575, 363.5996, 471.98025, 467.4852], [252, 252, 252, 252, 252, 252]],
  ['frost', [216.2875, 216.2875, 302.8025, 302.8025, 389.3175, 389.3175], [540, 536, 540, 536, 540, 536]],
  ['snowflake', [119.15, 119.15, 166.81, 166.81, 214.47, 214.47], [72, 72, 72, 72, 72, 72]],
  ['glass', [303.875, 299.2, 425.425, 418.88, 546.975, 538.56], [156, 156, 156, 156, 156, 156]],
  ['midnight', [239.075, 242.35, 334.705, 339.29, 430.335, 436.23], [120, 120, 120, 120, 120, 120]],
  ['nightfall', [214.929, 222.889334, 300.9006, 312.045066, 386.8722, 401.2008], [33, 33, 33, 33, 33, 33]],
  ['dreamfield', [137.165, 136.38625, 192.031, 190.94075, 246.897, 245.49525], [114, 114, 114, 114, 114, 114]],
  ['promise', [234.025, 237.416667, 327.635, 332.383333, 421.245, 427.35], [168, 168, 168, 168, 168, 168]],
  ['haven', [238.75, 238.75, 334.25, 334.25, 429.75, 429.75], [42, 42, 42, 42, 42, 42]],
  ['stillhand', [178.2, 445.5, 249.48, 623.7, 320.76, 801.9], [108, 108, 108, 108, 108, 108]],
  ['orbit', [361.46, 361.46, 506.044, 506.044, 650.628, 650.628], [0, 0, 0, 0, 0, 0]]
];
const tick = (g, seconds) => { for (let i = 0; i < seconds * 60; i++) g.update(1 / 60); };
const near = (actual, expected, label) => assert.ok(Math.abs(actual - expected) < 1e-6, `${label}: ${actual} != ${expected}`);
function fixture(hero, weapon, power, gap, mode) {
  const g = new Game({ hero, weapon, mode, height: 900, seed: 41, artifacts: [] });
  g.phase = 'boss'; g.power = power; g.player.invincible = 1e6;
  g.player.x = g.player.targetX = 225; g.player.y = g.player.targetY = 700;
  g.spawnEnemy(225, 700 - gap, { hp: 1e9, r: 38, speed: 0, fire: 1e6, image: 0 });
  return g;
}

for (const mode of ['easy', 'normal', 'hard', 'abyss']) {
  test(`weapon damage and cadence stay pinned at all sampled powers and distances in ${mode}`, () => {
    assert.deepEqual(baseline.map(row => row[0]), HEROES.flatMap(hero => hero.weapons.map(w => w.id)));
    for (const [id, damage, shots] of baseline) {
      const hero = HEROES.findIndex(h => h.weapons.some(w => w.id === id));
      const weapon = HEROES[hero].weapons.findIndex(w => w.id === id);
      let sample = 0;
      for (const power of [1, 3, 5]) for (const gap of [80, 200]) {
        const g = fixture(hero, weapon, power, gap, mode), label = `${id} P${power} gap ${gap}`;
        tick(g, 3); const before = g.stats.damage; tick(g, 15);
        assert.ok(Math.abs((g.stats.damage - before) / 15 - damage[sample]) < 1e-4, `${label}: ${(g.stats.damage - before) / 15} != ${damage[sample]}`);
        assert.equal(g.stats.shots, shots[sample++], `${label}: firing cadence changed`);
      }
    }
  });
  test(`Dark Cinderella deals the same damage whichever ordinary weapon she left behind in ${mode}`, () => {
    for (const power of [1, 3, 5]) for (const weapon of [0, 1]) {
      const g = fixture(8, weapon, power, 200, mode), fire = g.fire.bind(g), damage = g.damage.bind(g);
      let direct = 0, transformed = 0;
      g.fire = dt => { if (g.bombTime > 0) fire(dt); };
      g.damage = (enemy, amount, x, y, kind, opts) => {
        const before = g.stats.damage; damage(enemy, amount, x, y, kind, opts);
        if (kind === 'bomb') {
          if (g.bombElapsed > 0) transformed += g.stats.damage - before;
          else direct += g.stats.damage - before;
        }
      };
      assert.ok(g.bomb()); tick(g, 13);
      near(direct, 300, 'initial hit');
      near(transformed, ({ 1: 12450, 3: 17430, 5: 22410 })[power], 'transformed hits');
      assert.equal(g.stats.shots, 120); assert.equal(g.bombDuration, 10); assert.equal(g.bombInvincibility, 2);
      assert.equal(g.bombTime, 0); assert.equal(g.shots.length, 0);
    }
  });
}
