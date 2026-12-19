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
const baseline = [
  ['homing', [116.495, 116.495, 245.821333, 244.6395, 422.421, 419.382], [168, 168, 252, 252, 336, 336]],
  ['laser', [282.923625, 282.923625, 396.093075, 396.093075, 509.262525, 509.262525], [0, 0, 0, 0, 0, 0]],
  ['dagger', [256.821667, 223.161667, 359.550333, 312.426333, 462.279, 401.691], [434, 434, 434, 434, 434, 434]],
  ['melee', [306, 306, 428.4, 428.4, 550.8, 550.8], [0, 0, 0, 0, 0, 0]],
  ['spread', [371.745, 371.745, 674.289, 520.443, 866.943, 669.141], [324, 324, 540, 540, 540, 540]],
  ['lance', [237.25625, 237.25625, 332.15875, 332.15875, 427.06125, 427.06125], [35, 35, 35, 35, 35, 35]],
  ['chain', [143.313333, 143.313333, 200.638667, 200.638667, 257.964, 257.964], [0, 0, 0, 0, 0, 0]],
  ['petal', [249.725, 247.346667, 349.615, 346.285333, 449.505, 445.224], [252, 252, 252, 252, 252, 252]],
  ['frost', [196.625, 196.625, 275.275, 275.275, 353.925, 353.925], [540, 536, 540, 536, 540, 536]],
  ['snowflake', [119.15, 119.15, 166.81, 166.81, 214.47, 214.47], [72, 72, 72, 72, 72, 72]],
  ['glass', [276.25, 272, 386.75, 380.8, 497.25, 489.6], [156, 156, 156, 156, 156, 156]],
  ['midnight', [239.075, 242.35, 334.705, 339.29, 430.335, 436.23], [120, 120, 120, 120, 120, 120]],
  ['nightfall', [195.39, 202.626667, 273.546, 283.677333, 351.702, 364.728], [33, 33, 33, 33, 33, 33]],
  ['dreamfield', [130.633333, 129.891667, 182.886667, 181.848333, 235.14, 233.805], [114, 114, 114, 114, 114, 114]],
  ['promise', [234.025, 237.416667, 327.635, 332.383333, 421.245, 427.35], [168, 168, 168, 168, 168, 168]],
  ['haven', [238.75, 238.75, 334.25, 334.25, 429.75, 429.75], [42, 42, 42, 42, 42, 42]],
  ['stillhand', [162, 405, 226.8, 567, 291.6, 729], [108, 108, 108, 108, 108, 108]],
  ['orbit', [328.6, 328.6, 460.04, 460.04, 591.48, 591.48], [0, 0, 0, 0, 0, 0]]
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
