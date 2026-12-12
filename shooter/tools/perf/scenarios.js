// Bench scenarios shared by bench.html and compare.html. Each one sets a fixed scene up on a
// fresh Game and may poke it every frame (each), always the same way for the same frame index.
export function scenarios(LIMITS, shoot) {
  const scenes = {
    // Ordinary flying: the opening of a chapter with its waves, the hero flying and firing.
    wave: { hero: 0, stage: 0, setup(g) { g.phase = 'wave'; g.phaseTime = 0; } },
    // The old stress fixture: a boss, every bullet slot filled, eight fields, particles each frame.
    dense: { hero: 7, stage: 5, artifacts: ['leaf', 'mirror', 'core'], setup(g) {
      g.spawnBoss(); g.phase = 'boss'; g.boss.hp = g.boss.maxHp = 9e5; g.boss.y = 180; g.power = 5;
    }, each(g, i) {
      g.player.invincible = 9000;
      while (g.zones.length < 8) g.zones.push({ x: 60 + g.zones.length * 45, y: 250 + g.zones.length % 3 * 90, r: 90, damage: 1, kind: 'haven', life: 3, tick: 0 });
      let k = 0; while (g.bullets.length < LIMITS.bullets) { k++; shoot(g, 20 + ((i * 37 + k * 53) % 410), 140, Math.PI / 2, 50, { color: ['#efb1ff', '#ffb677', '#a7e9ff'][k % 3], kind: k % 2 ? 'crystal' : 'orb' }); }
      g.particlesAt(225, 300, '#ffd6ae', 8);
    } },
    // A declared spell card: darkened field with its rotating backdrop, the real pattern.
    spell: { hero: 2, stage: 5, setup(g) {
      g.spawnBoss(); g.phase = 'boss'; g.boss.y = 150; g.declareCard(1); g.boss.hp = g.boss.maxHp = 1e9; g.boss.cardHp = g.boss.cardHp.map(() => 1e9); g.power = 4;
    } },
    // Ultimates back to back during a wave (the hero is chosen with ?hero=).
    bomb: { hero: 0, stage: 2, setup(g) { g.phase = 'wave'; g.power = 4; }, each(g) { g.bombs = 9; if (g.bombTime <= 0) g.bomb(); } },
    // Laser boss: a fan of wide rainbow lasers and a slow star of five, sweeping, kept topped up.
    laser: { hero: 1, stage: 1, setup(g) {
      g.spawnBoss(); g.phase = 'boss'; g.boss.hp = g.boss.maxHp = 9e5; g.boss.y = 170; g.power = 4;
    }, each(g, i) {
      g.player.invincible = 9000;
      const add = (angle, o) => g.lasers.push({ x: g.boss.x, y: g.boss.y, angle, length: 1500, warn: .3, active: 1.8, rot: 0, warnRot: 0, follow: g.boss, offsetX: 0, offsetY: 0, age: 0, source: 'bench', harmless: false, ...o });
      if (i % 120 === 0) for (let k = 0; k < 7; k++) add(Math.PI / 2 + (k - 3) * .32, { width: 12, rot: (i / 120 % 2 ? 1 : -1) * .25, color: ['#ff8a8a', '#ffc07a', '#fff08a', '#9dff9a', '#8ff0ff', '#9aa8ff', '#e09aff'][k] });
      if (i % 120 === 60) for (let k = 0; k < 5; k++) add(-Math.PI / 2 + Math.PI / 5 + k * Math.PI * 2 / 5, { width: 20, rot: .3, color: '#8ff0ff' });
    } },
    // Chain explosions: blasts, rings, sparks and debris going off all over the field.
    chain: { hero: 4, stage: 3, setup(g) { g.phase = 'wave'; g.power = 5; }, each(g, i) {
      if (i % 6 === 0) for (let k = 0; k < 3; k++) { const n = i * 3 + k; g.fxExplosion(40 + (n * 97) % 370, 120 + (n * 131) % 520, 50 + (n * 17) % 90, ['#ffd29a', '#ff8fc4', '#9fe8ff'][n % 3]); }
      if (i % 4 === 0) g.fxRing(225, 300, '#ffffff', 120, .4, 5);
    } }
  };
  scenes.extreme = {
    ...scenes.dense,
    each(g, i) {
      scenes.dense.each(g, i);
      scenes.chain.each(g, i);
      g.player.invincible = 0;
      if (i % 90 === 0) g.fxExplosion(g.player.x, g.player.y, 90, g.hero.color);
    }
  };
  return scenes;
}
