import { TAU, aimAt, dense, cadence, shoot, ring, fan, stack, laser, zone, column, row, cell, every } from '../../../danmaku.js';
export const EVENT_SPELLS = {
  8: [
    // 1. 황금 비늘 — 포물선 소나기, 좌우 번갈아
    {
      name: '황금 비늘', time: 40, backdrop: 'gold', anchored: false,
      start(g, b, s) { g.bossMove(225, 150, .9); s.side = 0; },
      tick(g, b, s, t, dt) {
        every(s, 'rain', t, cadence(g, .55), n => {
          s.side = (s.side + 1) % 2;
          const fromLeft = s.side === 0;
          const ox = fromLeft ? 40 : g.width - 40;
          const oy = 60 + (n * 37) % 80;
          const cnt = dense(g, 4);
          for (let i = 0; i < cnt; i++) {
            const ang = (fromLeft ? 1 : -1) * (0.35 + i * 0.09) + (g.random() - .5) * .1;
            const sp = 120 + g.random() * 60;
            shoot(g, ox, oy, ang, sp, {
              kind: 'coin', color: i % 3 === 0 ? '#ffe27a' : '#ffcf3a',
              gravity: 260, life: 6, wave: { amp: 14, freq: 2.2 }
            });
          }
        }, .3);
        // 보조: 청록 결정 부채
        every(s, 'crys', t, cadence(g, 2.4), n => {
          fan(g, b.x, b.y + 18, dense(g, 7), 130, .22, aimAt(g, b.x, b.y), { kind: 'crystal', color: '#7ff0d8' });
        }, 1.4);
        // 큰 순간: 황금 폭우
        every(s, 'big', t, cadence(g, 6.5), n => {
          g.charge(b.x, b.y, '#ffd24a', .9, 90, b); g.sfx('charge');
          g.later(.9, () => {
            g.shake(6); g.sfx('boom'); g.flashScreen('#ffe9a0', .28);
            for (let k = 0; k < dense(g, 14); k++) {
              const x = 30 + (k / dense(g, 14)) * (g.width - 60);
              shoot(g, x, 40, Math.PI / 2 + (g.random() - .5) * .2, 100 + g.random() * 50, {
                kind: 'coin', color: '#fff0a8', gravity: 300, life: 6
              });
            }
            g.fxRing(b.x, b.y, '#ffe27a', 120, .6, 4);
          });
        }, 3.2);
      }
    },
    // 2. 드래곤 윙 — 좌우에서 쓸어오는 벽 + 조준 화염 숨결
    {
      name: '드래곤 윙', time: 42, backdrop: 'gold', anchored: false,
      start(g, b, s) { g.bossMove(225, 130, .8); s.dir = 1; },
      tick(g, b, s, t, dt) {
        // 좌→우 / 우→좌 쓸기 (틈 있음)
        every(s, 'sweep', t, cadence(g, 3.2), n => {
          s.dir = -s.dir;
          const fromLeft = s.dir > 0;
          const gapY = 120 + g.random() * (g.height - 260);
          const gapH = 90;
          const rows = Math.floor((g.height - 40) / 26);
          for (let r = 0; r < rows; r++) {
            const y = 20 + r * 26;
            if (Math.abs(y - gapY) < gapH / 2) continue;
            const ang = fromLeft ? 0 : Math.PI;
            shoot(g, fromLeft ? -10 : g.width + 10, y, ang, 150, {
              kind: 'orb', color: '#ffd24a', life: 5
            });
          }
          g.sfx('whoosh');
        }, .5);
        // 조준 화염 숨결 (charge 예고 후 stack)
        every(s, 'breath', t, cadence(g, 4.2), n => {
          g.charge(b.x, b.y, '#ff9a3a', .8, 70, b); g.sfx('charge');
          g.later(.8, () => {
            const a = aimAt(g, b.x, b.y);
            stack(g, b.x, b.y, dense(g, 6), a, 130, 22, { kind: 'flame', color: '#ff8a2a', accel: 40, max: 260 });
            g.sfx('roar');
          });
        }, 2.6);
        // 보조: 청록 비늘 링 (틈)
        every(s, 'ring', t, cadence(g, 2.8), n => {
          ring(g, b.x, b.y, dense(g, 16), 110, n * .4, {
            kind: 'coin', color: '#7ff0d8', gapAngle: g.random() * TAU, gapWidth: 1.0
          });
        }, 1.2);
      }
    },
    // 3. 태양의 보물 — giant 구체 분열 + 휩쓰는 숨결 레이저
    {
      name: '태양의 보물', time: 44, backdrop: 'gold', anchored: false,
      start(g, b, s) { g.bossMove(225, 140, .9); },
      tick(g, b, s, t, dt) {
        // 큰 황금 구체
        every(s, 'orb', t, cadence(g, 3.6), n => {
          g.charge(b.x, b.y, '#ffd24a', .7, 80, b); g.sfx('charge');
          g.later(.7, () => {
            const a = aimAt(g, b.x, b.y);
            const sp = 90;
            const ob = shoot(g, b.x, b.y, a, sp, {
              kind: 'giant', color: '#ffcf3a', life: 4,
              split: { at: 1.6, near: 9999, count: dense(g, 14), speed: 120, kind: 'coin', color: '#ffe27a' }
            });
            g.fxBurst(b.x, b.y, '#ffe9a0', 40);
          });
        }, 1.2);
        // 휩쓰는 숨결 레이저 (천천히 회전)
        every(s, 'laser', t, cadence(g, 5.5), n => {
          const base = aimAt(g, b.x, b.y) + (n % 2 ? .5 : -.5);
          g.charge(b.x, b.y, '#ffb84a', .9, 100, b); g.sfx('charge');
          g.later(.9, () => {
            g.shake(5); g.sfx('boom');
            laser(g, b.x, b.y, base, { follow: b, warn: 1.0, active: 2.6, width: 22, rot: (n % 2 ? 1 : -1) * .28, color: '#ffd24a' });
          });
        }, 3.0);
        // 보조: 비늘 부채
        every(s, 'fan', t, cadence(g, 1.6), n => {
          fan(g, b.x, b.y + 20, dense(g, 5), 140, .18, aimAt(g, b.x, b.y), { kind: 'crystal', color: '#7ff0d8' });
        }, .8);
      }
    }
  ],
  10: [
    // 1. 대지의 맥동 — 틈 있는 충격파 고리 연속
    {
      name: '대지의 맥동', time: 40, backdrop: 'earth', anchored: false,
      start(g, b, s) { g.bossMove(225, 150, .9); },
      tick(g, b, s, t, dt) {
        every(s, 'pulse', t, cadence(g, 1.5), n => {
          g.shake(6); g.sfx('boom');
          const gap = g.random() * TAU;
          ring(g, b.x, b.y, dense(g, 22), 130 + (n % 3) * 20, n * .3, {
            kind: 'orb', color: n % 2 ? '#c98a3a' : '#8a5a2a',
            gapAngle: gap, gapWidth: 1.15
          });
          g.fxRing(b.x, b.y, '#c98a3a', 60, .5, 3);
        }, .6);
        // 보조: 떨어지는 바위
        every(s, 'rock', t, cadence(g, 1.2), n => {
          const x = 40 + g.random() * (g.width - 80);
          shoot(g, x, 30, Math.PI / 2, 90, { kind: 'big', color: '#a06a3a', gravity: 220, life: 6 });
        }, .3);
        // 큰 순간: 대지 분쇄
        every(s, 'big', t, cadence(g, 7), n => {
          g.charge(b.x, b.y, '#ff8a3a', 1.0, 110, b); g.sfx('charge');
          g.later(1.0, () => {
            g.shake(10); g.flashScreen('#ffb060', .3); g.sfx('roar');
            for (let k = 0; k < 3; k++) {
              g.later(k * .25, () => {
                ring(g, b.x, b.y, dense(g, 24), 160, k * .5, {
                  kind: 'orb', color: '#ff9a4a', gapAngle: g.random() * TAU, gapWidth: 1.1
                });
              });
            }
          });
        }, 3.4);
      }
    },
    // 2. 끊어진 사슬 — 휘둘리는 사슬 + 떨어지는 바위
    {
      name: '끊어진 사슬', time: 42, backdrop: 'earth', anchored: false,
      start(g, b, s) { g.bossMove(225, 160, .9); },
      tick(g, b, s, t, dt) {
        // 사슬 예고 후 회전
        every(s, 'chain', t, cadence(g, 4.5), n => {
          const dir = n % 2 ? 1 : -1;
          const startAng = g.random() * TAU;
          g.charge(b.x, b.y, '#ffb060', .9, 90, b); g.sfx('charge');
          g.later(.9, () => {
            g.sfx('whoosh');
            const links = dense(g, 18);
            for (let i = 0; i < links; i++) {
              const a = startAng + i * .18;
              const sp = 90 + i * 6;
              shoot(g, b.x, b.y, a, sp, {
                kind: 'small', color: '#c98a3a', turn: dir * .9, life: 3.5
              });
            }
          });
        }, 1.5);
        // 바위 낙하
        every(s, 'rock', t, cadence(g, .8), n => {
          const x = 40 + g.random() * (g.width - 80);
          shoot(g, x, 30, Math.PI / 2, 100, { kind: 'big', color: '#8a5a2a', gravity: 240, life: 6 });
        }, .4);
        // 보조: 사슬 조각 부채
        every(s, 'fan', t, cadence(g, 2.2), n => {
          fan(g, b.x, b.y + 20, dense(g, 6), 140, .2, aimAt(g, b.x, b.y), { kind: 'small', color: '#ffb060' });
        }, 1.0);
      }
    },
    // 3. 거인의 각성 — zone slam 연타 + onHit 충격파
    {
      name: '거인의 각성', time: 44, backdrop: 'earth', anchored: false,
      start(g, b, s) { g.bossMove(225, 140, .9); },
      tick(g, b, s, t, dt) {
        // 주먹 연타 (점점 빨라짐)
        every(s, 'slam', t, cadence(g, 2.6), n => {
          const px = g.player.x, py = g.player.y; // 생성 순간 고정
          const cx = Math.max(60, Math.min(g.width - 60, px));
          const cy = Math.max(120, Math.min(g.height - 80, py));
          g.charge(cx, cy, '#ff8a3a', .9, 90, null); g.sfx('charge');
          g.later(.9, () => {
            zone(g, cx, cy, 90, {
              warn: 1.0, active: .35, style: 'slam', color: '#ff9a4a',
              onHit: (gg, h) => {
                gg.shake(9); gg.sfx('boom'); gg.flashScreen('#ffb060', .25);
                ring(gg, cx, cy, dense(gg, 20), 150, 0, {
                  kind: 'orb', color: '#c98a3a', gapAngle: gg.random() * TAU, gapWidth: 1.1
                });
                ring(gg, cx, cy, dense(gg, 16), 110, .3, {
                  kind: 'big', color: '#8a5a2a', gapAngle: gg.random() * TAU, gapWidth: 1.2
                });
              }
            });
          });
        }, .8);
        // 보조: 사슬 부채
        every(s, 'fan', t, cadence(g, 1.8), n => {
          fan(g, b.x, b.y + 20, dense(g, 5), 130, .2, aimAt(g, b.x, b.y), { kind: 'small', color: '#ffb060' });
        }, .5);
        // 큰 순간: 3연타
        every(s, 'combo', t, cadence(g, 8), n => {
          g.sfx('roar');
          for (let k = 0; k < 3; k++) {
            g.later(k * .55, () => {
              const px = g.player.x, py = g.player.y;
              const cx = Math.max(60, Math.min(g.width - 60, px));
              const cy = Math.max(120, Math.min(g.height - 80, py));
              zone(g, cx, cy, 95, {
                warn: 1.0, active: .3, style: 'slam', color: '#ffb060',
                onHit: (gg) => {
                  gg.shake(10); gg.sfx('boom');
                  ring(gg, cx, cy, dense(gg, 22), 170, 0, {
                    kind: 'orb', color: '#ff9a4a', gapAngle: gg.random() * TAU, gapWidth: 1.05
                  });
                }
              });
            });
          }
        }, 4.0);
      }
    }
  ],
  11: [
    // 1. 시계의 정원 — 12방향 정지 후 재출발
    {
      name: '시계의 정원', time: 42, backdrop: 'clock', anchored: false,
      start(g, b, s) { g.bossMove(225, 150, .9); },
      tick(g, b, s, t, dt) {
        every(s, 'clock', t, cadence(g, 2.2), n => {
          const base = n * .26;
          for (let i = 0; i < 12; i++) {
            const a = base + i * (TAU / 12);
            shoot(g, b.x, b.y, a, 130, {
              kind: 'crystal', color: i % 2 ? '#a8d8ff' : '#d8b8ff',
              stopAt: .9, releaseAt: 1.7, release: a + Math.PI / 2, releaseSpeed: 150, life: 4
            });
          }
          g.sfx('tick');
        }, .5);
        // 보조: 별 부채
        every(s, 'star', t, cadence(g, 1.4), n => {
          fan(g, b.x, b.y + 20, dense(g, 5), 140, .2, aimAt(g, b.x, b.y), { kind: 'star', color: '#c8e8ff' });
        }, .7);
        // 큰 순간: 시계 폭발
        every(s, 'big', t, cadence(g, 6.5), n => {
          g.charge(b.x, b.y, '#a8d8ff', .9, 90, b); g.sfx('charge');
          g.later(.9, () => {
            g.shake(6); g.flashScreen('#c8e8ff', .3); g.sfx('chime');
            for (let i = 0; i < 12; i++) {
              const a = i * (TAU / 12);
              shoot(g, b.x, b.y, a, 160, {
                kind: 'crystal', color: '#d8b8ff', stopAt: 1.0, releaseAt: 2.0, release: a, releaseSpeed: 180, life: 4
              });
            }
          });
        }, 3.2);
      }
    },
    // 2. 정지한 문장 — timeStop 중 칼 배치, 재개 시 일제 발사
    {
      name: '정지한 문장', time: 44, backdrop: 'clock', anchored: false,
      start(g, b, s) { g.bossMove(225, 140, .9); },
      tick(g, b, s, t, dt) {
        every(s, 'freeze', t, cadence(g, 5.5), n => {
          g.charge(b.x, b.y, '#c8e8ff', .8, 90, b); g.sfx('charge');
          g.later(.8, () => {
            g.flashScreen('#c8e8ff', .35); g.sfx('chime');
            g.timeStop = 1.8;
            // 정지 동안 플레이어 주위에 칼 배치
            const px = g.player.x, py = g.player.y;
            for (let i = 0; i < dense(g, 14); i++) {
              const a = (i / dense(g, 14)) * TAU;
              const r = 90 + (i % 3) * 30;
              const kx = Math.max(20, Math.min(g.width - 20, px + Math.cos(a) * r));
              const ky = Math.max(20, Math.min(g.height - 20, py + Math.sin(a) * r));
              const ang = Math.atan2(py - ky, px - kx);
              shoot(g, kx, ky, ang, 0, {
                kind: 'knife', color: '#d8b8ff', delay: 1.8, life: 3
              });
            }
            // 보스 주변 별 탄도 정지
            ring(g, b.x, b.y, dense(g, 16), 120, n * .3, {
              kind: 'star', color: '#a8d8ff', stopAt: .01, releaseAt: 1.8, release: 'aim', releaseSpeed: 160, life: 3
            });
          });
        }, 1.5);
        // 보조: 부채
        every(s, 'fan', t, cadence(g, 2.0), n => {
          fan(g, b.x, b.y + 20, dense(g, 5), 130, .2, aimAt(g, b.x, b.y), { kind: 'crystal', color: '#c8e8ff' });
        }, 1.0);
      }
    },
    // 3. 다시 흐르는 시간 — 되감기는 탄 + 두 시계 레이저
    {
      name: '다시 흐르는 시간', time: 44, backdrop: 'clock', anchored: false,
      start(g, b, s) { g.bossMove(225, 150, .9); },
      tick(g, b, s, t, dt) {
        // 퍼졌다 되돌아오는 탄
        every(s, 'rewind', t, cadence(g, 2.4), n => {
          const cnt = dense(g, 16);
          for (let i = 0; i < cnt; i++) {
            const a = (i / cnt) * TAU + n * .3;
            shoot(g, b.x, b.y, a, 140, {
              kind: 'crystal', color: i % 2 ? '#a8d8ff' : '#d8b8ff',
              stopAt: 1.2, releaseAt: 2.2, release: 'reverse', releaseSpeed: 140, life: 4
            });
          }
          g.sfx('whoosh');
        }, .5);
        // 시침·분침 레이저
        every(s, 'hands', t, cadence(g, 4.5), n => {
          g.charge(b.x, b.y, '#c8e8ff', .9, 90, b); g.sfx('charge');
          g.later(.9, () => {
            g.sfx('chime');
            laser(g, b.x, b.y, n * .5, { follow: b, warn: 1.0, active: 3.0, width: 16, rot: .5, color: '#a8d8ff' });
            laser(g, b.x, b.y, n * .5 + Math.PI, { follow: b, warn: 1.0, active: 3.0, width: 12, rot: -.9, color: '#d8b8ff' });
          });
        }, 2.0);
        // 보조: 별 부채
        every(s, 'star', t, cadence(g, 1.6), n => {
          fan(g, b.x, b.y + 20, dense(g, 5), 140, .2, aimAt(g, b.x, b.y), { kind: 'star', color: '#c8e8ff' });
        }, .8);
        // 큰 순간: 시간 파동
        every(s, 'big', t, cadence(g, 7), n => {
          g.charge(b.x, b.y, '#d8b8ff', 1.0, 110, b); g.sfx('charge');
          g.later(1.0, () => {
            g.shake(7); g.flashScreen('#d8b8ff', .3); g.sfx('chime');
            ring(g, b.x, b.y, dense(g, 20), 160, 0, {
              kind: 'crystal', color: '#a8d8ff', attract: { x: b.x, y: b.y, force: 40 }, life: 3
            });
          });
        }, 3.6);
      }
    }
  ]
};
