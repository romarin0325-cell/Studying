// Event boss cards (8 골드드래곤, 10 베히모스, 11 시간의지배자).
// Draft: GPT 6.2 Sol (docs/ai-workers/task3-boss-spells/gpt-raw.txt). Claude kept GPT's fairness
// geometry (computed gaps, pre-marked paths, escape arcs) and added the layers marked "Claude:"
// so each card reads as a picture: coin fountain, wing strokes, sun corona, ground cracks,
// snapping chains, falling rocks, a minute dial and a star field that visibly freezes.
import { TAU, aimAt, dense, cadence, shoot, ring, fan, stack, laser, zone, column, every } from './danmaku.js';
export const EVENT_SPELLS = {
  8: [
    {
      name: '황금 비늘',
      time: 40,
      backdrop: 'gold',
      anchored: true,
      start(g, b, s) {
        g.bossMove(133, 154, .65);
      },
      tick(g, b, s, t, dt) {
        const period = Math.min(5, Math.max(4.35, cadence(g, 4.7)));
        const spacing = Math.max(.18, cadence(g, .26));

        every(s, 'rain', t, period, n => {
          const side = n % 2 ? 1 : -1;
          g.bossMove(g.width / 2 + side * 92, 154, .62);
          g.charge(b.x, b.y, '#ffda66', .86, 85, b);
          g.sfx('charge');

          // Claude: the hoard erupts upward as a fountain, arcs over and rains down
          // across the whole width (GPT's version was a .2 rad trickle).
          for (let wave = 0; wave < 3; wave++) {
            g.later(.86 + wave * spacing, () => {
              const coins = wave !== 1;
              const count = dense(g, coins ? 13 : 11);
              const x = b.x + side * wave * 7;
              const angle = -Math.PI / 2 + side * (.12 + wave * .05);
              const color = ['#ffce52', '#76ead5', '#fff0ad'][wave];

              // Uneven throw speeds spill the coins into a shower, not a row.
              for (let i = 0; i < count; i++) {
                shoot(g, x, b.y, angle + (i - (count - 1) / 2) * 1.05 / Math.max(1, count - 1), 138 + wave * 16 + ((i * 7) % 5) * 11, {
                  kind: coins ? 'coin' : 'crystal',
                  color, gravity: 150, fall: 104 + wave * 14 + ((i * 3) % 4) * 9, airDrag: .36, life: 10
                });
              }
              g.fxRing(x, b.y, color, 43 + wave * 13, .42, 3);

              if (wave === 0) {
                g.shake(5);
                g.flashScreen('#ffe191', .23);
                g.sfx('chime');
              }
            });
          }

          // Claude: shed scales, one slow full ring between fountains.
          g.later(period * .45, () => {
            ring(g, b.x, b.y, dense(g, 20), 105, n * .27, { kind: 'crystal', color: '#a1f7e2', life: 8 });
            g.fxRing(b.x, b.y, '#a1f7e2', 90, .4, 3);
            g.sfx('pop');
          });

          g.later(period * .70, () => {
            const y = b.y + 13;
            g.fxBurst(b.x, y, '#a1f7e2', 25);
            stack(g, b.x, y, 3, aimAt(g, b.x, y), 182, 23, {
              kind: 'crystal', color: '#a1f7e2', life: 4.25
            });
          });
        }, .35);
      }
    },
    {
      name: '드래곤 윙',
      time: 42,
      backdrop: 'gold',
      anchored: true,
      start(g, b, s) {
        g.bossMove(96, 145, .65);
      },
      tick(g, b, s, t, dt) {
        const period = Math.min(5, Math.max(4.25, cadence(g, 4.65)));

        every(s, 'wing', t, period, n => {
          const direction = n % 2 ? -1 : 1;
          const edge = direction > 0 ? 16 : g.width - 16;
          const opening = g.height * (n % 2 ? .74 : .55);
          const rows = Math.max(2, dense(g, 25));

          g.bossMove(direction > 0 ? 96 : g.width - 96, 145, .62);
          g.charge(b.x, b.y, '#8cffe1', 1.09, 94, b);
          g.sfx('charge');

          g.later(.24, () => {
            // Claude: the wings themselves, two feathered arcs that sweep down from the boss.
            for (const w of [-1, 1]) {
              fan(g, b.x + w * 30, b.y, dense(g, 9), 150, .11, w > 0 ? -.35 : Math.PI + .35, {
                kind: 'coin', color: '#ffe58f', turn: w * .5, life: 4.6
              });
            }
            for (let i = 0; i < rows; i++) {
              const u = i / (rows - 1);
              const y = 56 + u * (g.height - 80);
              const feather = Math.sin(Math.PI * u);

              for (let layer = 0; layer < 2; layer++) {
                const featherY = y + layer * 8;
                if (Math.abs(featherY - opening) < 88) continue;

                const x = edge + direction * (52 * feather - 12 * layer);
                shoot(g, x, featherY, direction > 0 ? 0 : Math.PI,
                  188 + layer * 11, {
                    kind: layer ? 'crystal' : 'coin',
                    color: layer ? '#67e5cb' : '#ffdb70',
                    delay: .85 + (1 - feather) * .24 + layer * .13,
                    life: 3.65
                  });
              }
            }
          });

          g.later(1.09, () => {
            g.fxRing(b.x, b.y, '#b7ffe9', 133, .57, 5);
            g.shake(7);
            g.flashScreen('#c0ffea', .23);
            g.sfx('whoosh');
          });

          g.later(period * .69, () => {
            g.charge(b.x, b.y, '#ffac4f', .82, 65, b);
            g.sfx('charge');
            g.later(.82, () => {
              const y = b.y + 18;
              g.fxBurst(b.x, y, '#ffdc8a', 46);
              g.sfx('roar');
              stack(g, b.x, y, 3, aimAt(g, b.x, y), 278, 43, {
                kind: 'flame', color: '#ffb94f', life: 3.8
              });
            });
          });
        }, .45);
      }
    },
    {
      name: '태양의 보물',
      time: 44,
      backdrop: 'ember',
      anchored: true,
      start(g, b, s) {
        g.bossMove(g.width / 2, 138, .72);
      },
      tick(g, b, s, t, dt) {
        const period = Math.min(5, Math.max(4.5, cadence(g, 4.9)));

        every(s, 'sun', t, period, n => {
          const side = n % 2 ? -1 : 1;
          const warn = 1.05;

          g.charge(b.x, b.y, '#ffdf75', warn, 112, b);
          g.sfx('charge');
          laser(g, b.x, b.y, Math.PI / 2 - side * .61, {
            follow: b, warn, active: 2.2, width: 32,
            length: Math.hypot(g.width, g.height),
            rot: side * .34, color: '#ffe786'
          });

          g.later(warn, () => {
            g.shake(8);
            g.flashScreen('#fff0ad', .29);
            g.fxRing(b.x, b.y, '#ffdc73', 146, .58, 5);
            g.sfx('roar');
            // Claude: sun rays, a slow ring of coins that drifts out behind the beam.
            ring(g, b.x, b.y, dense(g, 16), 70, n * .4, { kind: 'coin', color: '#ffe7a0', life: 6.5 });
          });

          g.later(2.15, () => {
            const x = g.width / 2 + side * 117;
            const y = Math.min(320, g.height * .34);
            const flight = 1.1;
            const dx = x - b.x;
            const dy = y - b.y;
            const sun = shoot(g, b.x, b.y, Math.atan2(dy, dx),
              Math.hypot(dx, dy) / flight, {
                kind: 'giant', color: '#ffd054', life: 1.28,
                // Claude: the sun sheds a two-armed corona spiral as it flies.
                emit: { every: .075, fn(world, sb) {
                  const a = sb.age * 7;
                  for (const k of [0, Math.PI]) shoot(world, sb.x, sb.y, a + k, 55, { kind: 'coin', color: '#ffe7a0', life: 3.2 });
                } }
              });

            g.later(flight, () => {
              if (sun.dead) return;
              sun.dead = true;
              const gapAngle = Math.atan2(g.height * .78 - sun.y, g.width / 2 - sun.x);

              g.fxBurst(sun.x, sun.y, '#fff5b4', 87);
              g.fxRing(sun.x, sun.y, '#ffd454', 117, .55, 5);
              g.sfx('boom');

              ring(g, sun.x, sun.y, dense(g, 25), 204, n * .31, {
                kind: 'coin', color: '#ffd454', gapAngle, gapWidth: 1.44, life: 4.05
              });
              ring(g, sun.x, sun.y, dense(g, 18), 158, n * .31 + .12, {
                kind: 'crystal', color: '#80ead0', gapAngle, gapWidth: 1.44, life: 5.1
              });
            });
          });
        }, .68);
      }
    }
  ],

  10: [
    {
      name: '대지의 맥동',
      time: 41,
      backdrop: 'earth',
      anchored: true,
      start(g, b, s) {
        g.bossMove(g.width / 2, 150, .68);
      },
      tick(g, b, s, t, dt) {
        const period = Math.min(5, Math.max(4.25, cadence(g, 4.65)));
        const spacing = Math.max(.30, cadence(g, .43));

        every(s, 'tremor', t, period, n => {
          const exits = [98, 342, 198, 318, 130, 257];
          const gapAngle = Math.atan2(g.height * .78 - b.y,
            exits[n % exits.length] - b.x);
          const gapWidth = 2 * Math.atan2(64, g.height * .52 - b.y);

          g.charge(b.x, b.y, '#d8eb81', .91, 105, b);
          g.sfx('charge');

          // Claude: the ground splits first (two cracks away from the exit), then the rings come.
          const exitX = exits[n % exits.length];
          for (const x of [60, 390, 150, 300].filter(x => Math.abs(x - exitX) > 110).slice(0, 2)) {
            column(g, x, 54, { warn: 1.15, active: .5, color: '#ffb05a', style: 'crack' });
          }

          for (let wave = 0; wave < 3; wave++) {
            g.later(.91 + wave * spacing, () => {
              const color = ['#ffb568', '#cfe582', '#ae875e'][wave];
              const count = dense(g, [29, 33, 35][wave]);

              ring(g, b.x, b.y, count, 216 - wave * 24,
                gapAngle + wave * TAU / (4 * count), {
                  kind: wave === 0 ? 'big' : 'orb', color,
                  gapAngle, gapWidth, life: 5.05 + wave * .82
                });
              g.fxRing(b.x, b.y, color, 150 - wave * 24, .56, 6 - wave);

              if (wave === 0) {
                g.shake(10);
                g.flashScreen('#ffbd79', .26);
                g.sfx('boom');
              }
            });
          }

          // Claude, 2026-12-12: a player who stood still was never touched (0 hits/min).
          // An aftershock now splits the ground under wherever the player is standing.
          g.later(period * .38, () => {
            column(g, Math.max(30, Math.min(g.width - 30, g.player.x)), 50, { warn: 1.1, active: .45, color: '#ffb05a', style: 'crack' });
          });

          g.later(period * .73, () => {
            for (const side of [-1, 1]) {
              shoot(g, b.x, b.y, gapAngle + side * (gapWidth / 2 + .23), 129, {
                kind: 'big', color: '#be865b', gravity: 15, life: 5.7
              });
            }
          });
        }, .55);
      }
    },
    {
      name: '끊어진 사슬',
      time: 43,
      backdrop: 'abyss',
      anchored: true,
      start(g, b, s) {
        g.bossMove(g.width / 2, 158, .65);
      },
      tick(g, b, s, t, dt) {
        const period = Math.min(5, Math.max(4.3, cadence(g, 4.7)));

        every(s, 'chains', t, period, n => {
          const side = n % 2 ? -1 : 1;
          // Claude: five chains shoot out along marked lines, hang still, then snap:
          // every link flies off sideways. GPT's single curling whip formed a solid
          // sweeping wall (dodge bot 9.8 hits/min); straight rays keep real gaps.
          const base = Math.PI / 2 + side * .21, step = .44;
          g.charge(b.x, b.y, '#d8ee91', 1.02, 107, b);
          g.sfx('charge');
          for (let i = 0; i < 5; i++) {
            laser(g, b.x, b.y, base + (i - 2) * step, { follow: b, warn: 1.02, active: 0, width: 8, harmless: true, color: '#d8ee91' });
          }

          g.later(1.02, () => {
            const links = dense(g, 13);
            for (let i = 0; i < 5; i++) {
              const a = base + (i - 2) * step;
              for (let k = 0; k < links; k++) {
                shoot(g, b.x, b.y, a, 120 + k * 19, {
                  kind: k % 2 ? 'small' : 'orb', color: k % 2 ? '#dfab70' : '#dcf591',
                  stopAt: 1, releaseAt: 1.5, release: a + (k % 2 ? .95 : -.95), releaseSpeed: 62 + (k % 3) * 10, life: 7
                });
              }
            }
            g.fxRing(b.x, b.y, '#edf7b8', 132, .5, 4);
            g.shake(7);
            g.flashScreen('#e3f2ae', .22);
            g.sfx('whoosh');
          });
          g.later(2.52, () => {
            g.shake(5);
            g.flashScreen('#f3ffd0', .18);
            g.sfx('slash');
            // Claude, 2026-12-12: the snap also whips three links straight at the player.
            for (let k = 0; k < 2; k++) g.later(k * .3, () => fan(g, b.x, b.y + 14, 3, 165, .16, aimAt(g, b.x, b.y + 14), { kind: 'orb', color: '#dcf591' }));
          });

          g.later(period * .65, () => {
            g.fxBurst(b.x, b.y, '#df9b62', 45);
            const count = dense(g, 5);
            fan(g, b.x, b.y + 16, count, 136, .70 / Math.max(1, count - 1),
              Math.PI / 2 + side * .24, {
                kind: 'big', color: '#d69a61', gravity: 16, life: 5.45
              });
          });
        }, .56);
      }
    },
    {
      name: '거인의 각성',
      time: 45,
      backdrop: 'earth',
      anchored: true,
      start(g, b, s) {
        g.bossMove(g.width / 2, 172, .7);
      },
      tick(g, b, s, t, dt) {
        const period = Math.min(5, Math.max(4.45, cadence(g, 4.85)));
        const beat = Math.min(1.16, Math.max(.94, cadence(g, 1.08)));

        every(s, 'fists', t, period, n => {
          const hits = n % 2 ? 3 : 2;
          const marks = [.42, .42 + beat, .42 + beat * 1.76];

          g.charge(b.x, b.y, '#ff9c48', 1.15, 113, b);
          g.sfx('charge');

          for (let hit = 0; hit < hits; hit++) {
            g.later(marks[hit], () => {
              const x = g.player.x;
              const y = g.player.y;
              const radius = 94 + hit * 3;
              const warn = 1.24 - hit * .11;
              const gapAngle = x < g.width / 2 ? 0 : Math.PI;

              g.sfx('tick');
              g.fxRing(x, y, '#fff1a0', radius, .46, 6);
              zone(g, x, y, radius, {
                warn, active: .20, style: 'slam', color: '#ff9c43',
                onHit(world, h) {
                  world.shake(8 + 2 * hit);
                  world.flashScreen('#ffb96b', .23 + hit * .035);
                  world.fxBurst(x, y, '#ffe19a', radius);
                  world.fxRing(x, y, '#ffbf72', radius + 48, .54, 6);
                  world.sfx('boom');
                  // Claude: the ceiling shakes loose; rocks fall away from the slam.
                  for (let k = 0; k < dense(world, 4); k++) {
                    let rx = 24 + world.random() * 402;
                    if (Math.abs(rx - x) < 80) rx = rx < x ? Math.max(24, x - 80 - world.random() * 60) : Math.min(426, x + 80 + world.random() * 60);
                    shoot(world, rx, -20, Math.PI / 2, 40, { kind: 'big', color: '#9c7a55', gravity: 160, fall: 190, life: 7 });
                  }
                  ring(world, x, y, dense(world, 16 + hit * 2), 136 + hit * 14,
                    gapAngle + hit * .17, {
                      kind: hit === hits - 1 ? 'big' : 'orb',
                      color: hit === hits - 1 ? '#d4e68a' : '#bf8e58',
                      gapAngle, gapWidth: 1.54, life: 1.78
                    });
                }
              });
            });
          }

          g.later(period * .84, () => {
            const count = dense(g, 5);
            fan(g, b.x, b.y + 14, count, 154, .70 / Math.max(1, count - 1),
              Math.PI / 2 + (n % 2 ? -.24 : .24), {
                kind: 'orb', color: '#b88b5c', gravity: 13, life: 5.2
              });
          });
        }, .58);
      }
    }
  ],

  11: [
    {
      name: '시계의 정원',
      time: 41,
      backdrop: 'clock',
      anchored: true,
      start(g, b, s) {
        g.bossMove(g.width / 2, 205, .7);
      },
      tick(g, b, s, t, dt) {
        const period = Math.min(5, Math.max(4.35, cadence(g, 4.65)));

        every(s, 'dial', t, period, n => {
          const turn = n % 2 ? -.76 : .76;
          const phase = n % 2 ? TAU / 24 : 0;
          const windup = .84;
          const stopAt = 1.03;
          const releaseAt = 2.16;

          g.charge(b.x, b.y, '#bbdcff', windup, 108, b);
          g.sfx('charge');

          g.later(windup, () => {
            for (let hour = 0; hour < 12; hour++) {
              const angle = phase - Math.PI / 2 + hour * TAU / 12;
              const accent = hour % 3 === 0;
              const count = dense(g, accent ? 3 : 2);

              for (let i = 0; i < count; i++) {
                const fraction = i / Math.max(1, count - 1);
                shoot(g, b.x, b.y, angle, 136 + 47 * fraction, {
                  kind: accent ? 'knife' : 'crystal',
                  color: accent ? '#edecff' : '#98d9ff',
                  stopAt, releaseAt, release: angle + turn,
                  releaseSpeed: 151 + 17 * fraction, life: 8.05
                });
              }
            }

            g.fxRing(b.x, b.y, '#d2ecff', 185, .65, 4);
            g.flashScreen('#c8e7ff', .23);
            g.shake(4);
            g.sfx('chime');
          });

          g.later(windup + stopAt, () => {
            g.fxRing(b.x, b.y, '#e8ddff', 194, .47, 2);
            g.sfx('tick');
          });

          // Claude: minute marks gather into an inner dial, then open like a pinwheel
          // after the hour knives have gone.
          g.later(windup + .35, () => {
            const marks = dense(g, 30);
            for (let i = 0; i < marks; i++) {
              const a = i * TAU / marks + n * .05;
              shoot(g, b.x, b.y, a, 110, {
                kind: 'small', color: '#c9e6ff', stopAt: 1, releaseAt: 2.6,
                release: a + Math.sign(turn) * .7, releaseSpeed: 72, life: 9
              });
            }
          });
          g.later(windup + 2.95, () => { g.fxRing(b.x, b.y, '#c9e6ff', 120, .4, 2); g.sfx('chime'); });

          g.later(windup + releaseAt, () => {
            g.fxBurst(b.x, b.y, '#dccaff', 78);
            g.sfx('whoosh');
            // Claude, 2026-12-12: when the hands turn, the clock points one at the player.
            stack(g, b.x, b.y + 12, 3, aimAt(g, b.x, b.y + 12), 160, 28, { kind: 'needle', color: '#edecff' });
          });

          g.later(period * .79, () => {
            const count = dense(g, 5);
            fan(g, b.x, b.y + 15, count, 181, .66 / Math.max(1, count - 1),
              Math.PI / 2 + turn * .36, {
                kind: 'star', color: '#d1b7ff', life: 5.15
              });
          });
        }, .58);
      }
    },
    {
      name: '정지한 문장',
      time: 43,
      backdrop: 'stars',
      anchored: true,
      start(g, b, s) {
        g.bossMove(g.width / 2, 155, .68);
      },
      tick(g, b, s, t, dt) {
        const period = Math.min(5, Math.max(4.45, cadence(g, 4.8)));

        // Claude: a slow three-armed star spiral keeps turning, so stopped time is
        // something you see (every star hangs in the air), not just a timer.
        if (!(g.timeStop > 0)) {
          every(s, 'drift', t, cadence(g, .42), k => {
            for (const arm of [0, TAU / 3, 2 * TAU / 3]) shoot(g, b.x, b.y, arm + k * .23, 78, { kind: 'star', color: '#b9c8ff', life: 9 });
          }, .2);
        }

        if (s.stasis && !(g.timeStop > 0)) {
          const { x, y, knives } = s.stasis;
          s.stasis = null;
          g.flashScreen('#eff4ff', .36);
          g.fxRing(x, y, '#e1d9ff', 151, .52, 4);
          g.sfx('whoosh');

          g.later(1.47, () => {
            for (const knife of knives) knife.dead = true;
          });
          g.later(1.56, () => {
            const count = dense(g, 5);
            fan(g, b.x, b.y + 14, count, 186, .74 / Math.max(1, count - 1),
              aimAt(g, b.x, b.y + 14), {
                kind: 'star', color: '#b9e1ff', life: 4.85
              });
          });
        }

        every(s, 'stasisBeat', t, period, n => {
          g.charge(b.x, b.y, '#dfcaff', .85, 117, b);
          g.sfx('charge');

          g.later(.85, () => {
            const x = g.player.x;
            const y = g.player.y;
            const escape = x < g.width / 2 ? 0 : Math.PI;
            const halfGap = .94;
            const knives = [];
            const colors = ['#eff4ff', '#a5dcff', '#dfbaff'];

            s.stasis = { x, y, knives };
            g.flashScreen('#c3caff', .34);
            g.shake(4);
            g.sfx('tick');
            g.timeStop = 1.23;

            for (let arc = 0; arc < 3; arc++) {
              const radius = 110 + 41 * arc;
              const count = dense(g, arc === 2 ? 17 : 15);
              const offset = .18 + ((arc + n) % 3) * .21;

              for (let i = 0; i < count; i++) {
                const angle = escape + halfGap + (TAU - 2 * halfGap) * (i + offset) / count;
                const knifeX = x + Math.cos(angle) * radius;
                const knifeY = y + Math.sin(angle) * radius;
                if (knifeX < 11 || knifeX > g.width - 11 ||
                    knifeY < 11 || knifeY > g.height - 11) continue;

                knives.push(shoot(g, knifeX, knifeY, angle + Math.PI, radius / .9, {
                  kind: 'knife', color: colors[arc], delay: .45, life: 1.98
                }));
              }
            }
          });
        }, .6);
      }
    },
    {
      // Claude, 2026-12-11: act 3 used to leave a wide safe lane right under the boss, so a player who
      // stayed still there was never touched. Now the clock moves its lane every turn, the spot where
      // you stood comes back as a blast ("the past catches up"), and the paused ring is sent at you.
      name: '다시 흐르는 시간',
      time: 45,
      backdrop: 'clock',
      anchored: true,
      start(g, b, s) {
        g.bossMove(g.width / 2, 157, .7);
      },
      tick(g, b, s, t, dt) {
        const period = Math.min(5, Math.max(4.5, cadence(g, 4.85)));

        every(s, 'rewind', t, period, n => {
          const minuteSide = n % 2 ? 1 : -1;
          // The lane follows the boss: it swings to the other side each turn.
          const laneX = g.width / 2 + (n === 0 ? 0 : -minuteSide * 64);
          const travelTime = .42;
          g.bossMove(laneX, 157, travelTime);
          g.sfx('tick');

          // Lasers follow the boss and stop it from moving, so they start once it has arrived.
          g.later(travelTime + .03, () => {
            const targetY = g.height - 42;
            const depth = targetY - b.y;
            const opening = 98;
            const edge = Math.atan2(opening, depth);
            const minuteSpeed = .51;
            const hourSpeed = .19;
            const minuteActive = 2.16;
            const warn = 1.12;
            const length = Math.hypot(g.width, g.height);

            g.charge(b.x, b.y, '#dbddff', warn, 113, b);
            g.sfx('charge');

            laser(g, b.x, b.y,
              Math.PI / 2 + minuteSide * (edge + .065 + minuteSpeed * minuteActive), {
                follow: b, warn, active: minuteActive, width: 15, length,
                rot: -minuteSide * minuteSpeed, color: '#9ae3ff'
              });
            laser(g, b.x, b.y, Math.PI / 2 - minuteSide * (edge + .10), {
              follow: b, warn, active: 2.36, width: 28, length,
              rot: -minuteSide * hourSpeed, color: '#dec7ff'
            });

            // The moment the player settles into the lane is written down…
            g.later(.42, () => {
              const p = g.player, x = p.x, y = p.y;
              g.fxRing(x, y, '#dfe3ff', 40, .5, 2);
              g.sfx('tick');
              // …and comes back a little later as a blast on that spot.
              g.later(.7, () => {
                zone(g, x, y, 36, { warn: .95, active: .22, color: '#c9b8ff', style: 'blast' });
              });
            });

            g.later(warn, () => {
              g.shake(6);
              g.flashScreen('#dde9ff', .27);
              g.fxRing(b.x, b.y, '#dfd4ff', 145, .6, 4);
              g.sfx('chime');

              // The clock face pauses, then every star is released at the player at once.
              ring(g, b.x, b.y, dense(g, 18), 123, n * .22, {
                kind: 'star', color: '#ded7ff', stopAt: .62, releaseAt: 1.22,
                release: 'aim', releaseSpeed: 158, life: 6
              });

              const count = Math.max(2, dense(g, 29));
              const travel = depth / 205;
              const pause = .31;

              for (let i = 0; i < count; i++) {
                const x = 17 + (g.width - 34) * i / (count - 1);
                const dx = x - b.x;
                if (Math.abs(dx) < opening) continue;

                // shoot() scales speed by difficulty; divide it out so the hands reach the floor on every difficulty.
                const speed = Math.hypot(dx, depth) / travel / g.enemyProjectileSpeedScale();
                shoot(g, b.x, b.y, Math.atan2(depth, dx), speed, {
                  kind: i % 3 === 0 ? 'knife' : 'crystal',
                  color: i % 3 === 0 ? '#eadcff' : '#a4ddff',
                  stopAt: travel, releaseAt: travel + pause,
                  // The lane has moved by the time they turn back, so they only flicker back a little
                  // and vanish: nothing should come at the player from below.
                  release: 'reverse', releaseSpeed: speed,
                  life: travel + pause + .3
                });
              }

              // While the hands sweep, the second hand ticks: narrow volleys inside the lane.
              for (let k = 0; k < 4; k++) g.later(.25 + k * cadence(g, .5), () => {
                fan(g, b.x, b.y + 12, 3, 150, .13, aimAt(g, b.x, b.y + 12), { kind: 'needle', color: '#e6ecff' });
                g.sfx('tick');
              });

              g.later(travel + pause, () => {
                g.fxRing(b.x - opening - 34, targetY, '#aadfff', 59, .42, 3);
                g.fxRing(b.x + opening + 34, targetY, '#dec7ff', 59, .42, 3);
                g.sfx('tick');
              });
            });
          });

          g.later(period * .8, () => {
            const y = b.y + 15;
            stack(g, b.x, y, 4, aimAt(g, b.x, y), 172, 26, {
              kind: 'star', color: '#f1eaff', life: 4.42
            });
          });
        }, .57);
      }
    }
  ]
};
