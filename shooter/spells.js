// Spell cards. Every boss declares three named cards; each card is one idea you
// can recognise across the room (a prism of lasers, a closing cage, a flower
// that opens) with one "big moment" every few seconds. Rules for every card:
// lasers warn >= .75 s, zones >= .9 s, walls keep a gap >= 60 px, densities go
// through dense() and intervals through cadence().
import { TAU, aimAt, dense, cadence, shoot, ring, fan, stack, laser, zone, column, row, cell, every } from './danmaku.js';
import { EVENT_SPELLS } from './spells-event.js';

export const SPELL_TIME = 40;
const BOSS_TOTAL_HP = [14000, 16000, 18500, 20500, 22500, 25000, 30000];
const EVENT_TOTAL_HP = 23000;
const CARD_WEIGHT = [.30, .33, .37];
export function bossCardHp(stage, index) {
  const total = stage >= 7 ? EVENT_TOTAL_HP : BOSS_TOTAL_HP[stage] ?? BOSS_TOTAL_HP[0];
  return Math.round(total * (CARD_WEIGHT[index] ?? .33));
}

const clampX = x => Math.max(12, Math.min(438, x));
const big = (g, b, color, seconds = .85, radius = 100) => { g.charge(b.x, b.y, color, seconds, radius, b); g.sfx('charge'); };
const impact = (g, color, shake = 7, flash = .22) => { g.shake(shake); g.flashScreen(color, flash); g.sfx('boom'); };
const RAINBOW = ['#ff6b81', '#ffa94d', '#ffe066', '#69db7c', '#4dabf7', '#8c7bff', '#e599f7'];

// ------------------------------------------------------------------ 0 인조마신
const MAJIN = [
  { name: '아이스빔', sign: '빙결의 장', declare: '광선 셋. 회전을 개시한다.', time: 40, backdrop: 'prism',
    start(g) { g.bossMove(225, 140, .8); },
    tick(g, b, s, t) {
      every(s, 'beam', t, cadence(g, 4.6), n => {
        const dir = n % 2 ? -1 : 1, base = aimAt(g, b.x, b.y); big(g, b, '#9ff4ff', .9, 90);
        for (let i = -1; i <= 1; i++) laser(g, b.x, b.y, base + i * .72, { follow: b, warn: .95, active: 2.4, width: 20, rot: dir * .32, color: '#8ff0ff' });
        g.later(.95, () => { g.shake(5); g.flashScreen('#bff8ff', .16); });
      }, .4);
      every(s, 'rice', t, cadence(g, .8), n => fan(g, b.x, b.y + 20, dense(g, 5), 140 + (n % 3) * 18, .17, aimAt(g, b.x, b.y), { kind: 'rice', color: '#c9f8ff' }), 1.6);
      every(s, 'snow', t, cadence(g, 1.6), n => ring(g, b.x, b.y, dense(g, 14), 80, n * .21, { kind: 'crystal', color: '#7de4f5' }), 2.2);
    } },
  { name: '프리즘 세례', sign: '분광의 장', declare: '정지 완료. 결정 분해 개시.', time: 40, backdrop: 'prism',
    tick(g, b, s, t) {
      const cols = ['#ff8fb1', '#a6ffbf', '#8fd8ff'];
      every(s, 'prism', t, cadence(g, 1.9), n => {
        const cnt = dense(g, 15);
        for (let i = 0; i < cnt; i++) shoot(g, b.x, b.y, n * .37 + i * TAU / cnt, 170, { kind: 'crystal', color: cols[i % 3], stopAt: .55, releaseAt: 1.2, release: 'aim', releaseSpread: (i % 3 - 1) * .16, releaseSpeed: 150 + (i % 3) * 25 });
        g.fxRing(b.x, b.y, '#e8fbff', 110, .45, 3); g.sfx('chime');
      }, .3);
      every(s, 'dust', t, cadence(g, .2), n => shoot(g, b.x, b.y, n * .53, 95, { kind: 'small', color: '#dffaff' }), 1);
      every(s, 'burst', t, cadence(g, 7), () => { big(g, b, '#ffffff', .9, 110); g.later(.9, () => { cols.forEach((c, k) => ring(g, b.x, b.y, dense(g, 22), 120 + k * 28, k * .09, { kind: 'rice', color: c })); impact(g, '#e8fbff'); }); }, 3.5);
    } },
  { name: '파괴의 형태', sign: '재현의 장', declare: '별의 형상 재현. 소원은 공란.', time: 45, backdrop: 'prism', anchored: true,
    start(g) { g.bossMove(225, 175, 1); },
    tick(g, b, s, t) {
      every(s, 'star', t, cadence(g, 5.2), n => {
        const R = 150, r = 60, rot = -Math.PI / 2 + n * .31, pts = [], per = dense(g, 5);
        for (let k = 0; k < 10; k++) { const rad = k % 2 ? r : R, a = rot + k * Math.PI / 5; pts.push({ x: b.x + Math.cos(a) * rad, y: b.y + Math.sin(a) * rad }); }
        for (let k = 0; k < 10; k++) { const A = pts[k], B = pts[(k + 1) % 10];
          for (let j = 0; j < per; j++) { const q = j / per, x = A.x + (B.x - A.x) * q, y = A.y + (B.y - A.y) * q, out = Math.atan2(y - b.y, x - b.x);
            shoot(g, x, y, out, 0, { kind: 'star', color: k % 2 ? '#ffffff' : '#7de4f5', delay: .25 + (k * per + j) * .012, stopAt: 0, armAt: 1.25, releaseAt: 1.55, release: out, releaseSpeed: 85 + (k % 2 ? 0 : 45) }); } }
        g.sfx('chime'); g.later(1.55, () => impact(g, '#bff8ff', 6, .18));
      }, .3);
      every(s, 'pent', t, cadence(g, 5.2), n => { for (let k = 0; k < 5; k++) laser(g, b.x, b.y, -Math.PI / 2 + Math.PI / 5 + k * TAU / 5 + n * .31, { follow: b, warn: 1, active: 1.6, width: 14, rot: (n % 2 ? 1 : -1) * .22, color: '#bff8ff' }); }, 2.8);
      every(s, 'rice', t, cadence(g, 1.1), () => fan(g, b.x, b.y, dense(g, 3), 190, .2, aimAt(g, b.x, b.y), { kind: 'rice', color: '#e9fdff' }), 1.2);
    } }
];

// ------------------------------------------------------------- 1 사랑의 여신
const HEART = q => ({ x: 16 * Math.sin(q) ** 3, y: -(13 * Math.cos(q) - 5 * Math.cos(2 * q) - 2 * Math.cos(3 * q) - Math.cos(4 * q)) });
const LOVE = [
  { name: '홀리 레이', sign: '연심의 장', declare: '고개 들어요. 제 빛이 내려와요.', time: 40, backdrop: 'rose',
    tick(g, b, s, t) {
      every(s, 'rays', t, cadence(g, 3.6), n => {
        const lane = 70 + ((n * 157) % 310);
        for (let x = 40; x <= 410; x += 74) if (Math.abs(x - lane) >= 70) column(g, x, 34, { warn: 1.1, active: .5, color: '#ffd6ea', style: 'holy' });
        g.sfx('charge'); g.later(1.1, () => { g.shake(4); g.flashScreen('#fff0f8', .14); });
      }, .5);
      every(s, 'hearts', t, cadence(g, .5), n => { for (const side of [-1, 1]) shoot(g, b.x, b.y, Math.PI / 2 + side * (.4 + Math.sin(n * .45) * .5), 130, { kind: 'heart', color: '#ff9ccc', turn: -side * .35 }); }, 1);
      every(s, 'aim', t, cadence(g, 1.8), () => fan(g, b.x, b.y, dense(g, 7), 150, .13, aimAt(g, b.x, b.y), { kind: 'heart', color: '#ffffff' }), 2);
    } },
  { name: '소울 드레인', sign: '귀환의 장', declare: '마음은 결국 제게 돌아와요.', time: 40, backdrop: 'rose',
    tick(g, b, s, t) {
      every(s, 'drain', t, cadence(g, 2.4), n => {
        const cnt = dense(g, 16), R = Math.min(330, g.height * .4);
        for (let i = 0; i < cnt; i++) { const a = n * .2 + i * TAU / cnt, x = b.x + Math.cos(a) * R, y = b.y + Math.sin(a) * R * 1.2;
          if (y < 20 || x < 10 || x > 440) continue;
          shoot(g, x, y, a + Math.PI, 0, { kind: 'heart', color: i % 2 ? '#ff9ccc' : '#ffd6ea', delay: .45, attract: { follow: b, force: 120 }, life: 8 }); }
        g.fxRing(b.x, b.y, '#ffb4da', R, .8, 3); g.sfx('whoosh');
      }, .2);
      every(s, 'pulse', t, cadence(g, 1.25), n => ring(g, b.x, b.y, dense(g, 12), 110, n * .26, { kind: 'orb', color: '#ff7fb8' }), .8);
      every(s, 'kiss', t, cadence(g, 6), () => { big(g, b, '#ffc2e0'); g.later(.85, () => { for (let k = 0; k < 3; k++) g.later(k * .18, () => fan(g, b.x, b.y, dense(g, 9), 170 + k * 20, .1, aimAt(g, b.x, b.y), { kind: 'heart', color: '#ff5f9f' })); impact(g, '#ffd6ea', 6, .16); }); }, 3);
    } },
  { name: '더 홀리', sign: '새장의 장', declare: '조금 더 가까이… 거기 있어요.', time: 45, backdrop: 'rose',
    tick(g, b, s, t) {
      every(s, 'cage', t, cadence(g, 4.4), n => {
        const cx = g.player.x, cy = g.player.y, R = 200, cnt = dense(g, 34), gapA = -Math.PI / 2 + (n % 2 ? .9 : -.9) + (g.random() - .5) * .6;
        for (let i = 0; i < cnt; i++) { const a = i * TAU / cnt; if (Math.abs(Math.atan2(Math.sin(a - gapA), Math.cos(a - gapA))) < .42) continue;
          shoot(g, cx + Math.cos(a) * R, cy + Math.sin(a) * R, a + Math.PI, 0, { kind: 'heart', color: '#ffc2e0', delay: .6, stopAt: 0, releaseAt: 1.2, release: a + Math.PI, releaseSpeed: 50, turn: .12, life: 8 }); }
        g.fxRing(cx, cy, '#ffb4da', R, .7, 4); g.sfx('chime');
      }, .5);
      every(s, 'heart', t, cadence(g, 4.4), n => {
        big(g, b, '#ff5f9f', .7, 80);
        g.later(.7, () => { const cnt = dense(g, 30); for (let i = 0; i < cnt; i++) { const h = HEART(i / cnt * TAU), a = Math.atan2(h.y, h.x) + (n % 2 ? .25 : -.25) * 0, sp = Math.hypot(h.x, h.y) * 7; shoot(g, b.x, b.y, a, sp, { kind: 'heart', color: i % 3 ? '#ff5f9f' : '#ffffff', life: 9 }); } impact(g, '#ffd6ea', 6, .15); });
      }, 2.7);
      every(s, 'aim', t, cadence(g, 1.3), () => shoot(g, b.x, b.y, aimAt(g, b.x, b.y), 175, { kind: 'orb', color: '#ffffff' }), 1.4);
    } }
];

// ------------------------------------------------------------- 2 저주의 여신
const CURSE = [
  { name: '프레임 샷', sign: '색유리의 장', declare: '어느 빛깔에 먼저 베일까?', time: 40, backdrop: 'glass',
    tick(g, b, s, t) {
      every(s, 'frame', t, cadence(g, .95), n => fan(g, b.x, b.y, dense(g, 9), 150 + (n % 3) * 20, .12, aimAt(g, b.x, b.y) + (n % 2 ? .5 : -.5), { kind: 'knife', color: RAINBOW[n % 7], turn: (n % 2 ? -1 : 1) * .5 }), .4);
      every(s, 'pane', t, cadence(g, 3.2), n => {
        const gap = 70 + ((n * 131) % 310);
        for (let x = 25; x <= 425; x += 30) { if (Math.abs(x - gap) < 45) continue; const c = Math.round(x / 30) + n;
          shoot(g, x, -10, Math.PI / 2, 95, { kind: 'crystal', color: RAINBOW[c % 7] }); shoot(g, x, -40, Math.PI / 2, 95, { kind: 'crystal', color: RAINBOW[(c + 3) % 7] }); }
        g.sfx('chime');
      }, 2);
      every(s, 'shatter', t, cadence(g, 6.4), () => { big(g, b, '#ffffff', .8, 90); g.later(.8, () => { for (let k = 0; k < 7; k++) ring(g, b.x, b.y, dense(g, 7), 120 + k * 9, k * TAU / 49, { kind: 'crystal', color: RAINBOW[k] }); impact(g, '#f3e6ff', 6, .2); }); }, 4.2);
    } },
  { name: '금단의 회랑', sign: '금사슬의 장', declare: '틈이 보였어? 벌써 옮겼는데.', time: 42, backdrop: 'glass',
    tick(g, b, s, t) {
      const c = 225 + Math.sin(t * .5) * 115 + Math.sin(t * 1.27) * 28, half = Math.max(58, 92 - t * .6);
      every(s, 'wall', t, cadence(g, .14), n => { if (n % 9 === 4) return; for (const side of [-1, 1]) { shoot(g, c + side * half, -6, Math.PI / 2, 200, { kind: 'rice', color: side < 0 ? '#cea1ff' : '#ffc9f0' }); shoot(g, c + side * (half + 18), -6, Math.PI / 2, 200, { kind: 'small', color: '#ffffff' }); } });
      every(s, 'ash', t, cadence(g, .3), () => { const x = 10 + g.random() * 430; if (Math.abs(x - c) > half + 40) shoot(g, x, -6, Math.PI / 2 + (g.random() - .5) * .3, 120, { kind: 'small', color: '#9a76cf' }); });
      every(s, 'knife', t, cadence(g, 1.7), () => { g.charge(b.x, b.y, '#e6ccff', .45, 60, b); g.later(.45, () => stack(g, b.x, b.y, dense(g, 4), aimAt(g, b.x, b.y), 190, 30, { kind: 'knife', color: '#ffffff' })); }, 1.5);
    } },
  { name: '아포칼립스', sign: '칠색의 장', declare: '일곱 빛 중에 네 마지막을 골라 봐.', time: 45, backdrop: 'glass',
    tick(g, b, s, t) {
      const k = Math.floor(t / 2.2) % 7, mods = [{}, { accel: 60, max: 240 }, { turn: .6 }, { turn: -.6 }, { wave: { amp: 60, freq: 5 } }, { accel: -45, min: 45 }, { gravity: 30 }];
      every(s, 'sp', t, cadence(g, .1), n => { const a = n * .37 * (k % 2 ? -1 : 1); for (let arm = 0; arm < 3; arm++) shoot(g, b.x, b.y, a + arm * TAU / 3, 120, { kind: k % 2 ? 'rice' : 'orb', color: RAINBOW[k], ...mods[k] }); }, .5);
      every(s, 'seven', t, cadence(g, 7), n => {
        big(g, b, '#ffffff', 1.1, 120);
        for (let i = 0; i < 7; i++) laser(g, b.x, b.y, Math.PI / 2 + (i - 3) * .32, { follow: b, warn: 1.1, active: 1.4, width: 12, rot: (n % 2 ? 1 : -1) * .25, color: RAINBOW[i] });
        g.later(1.1, () => impact(g, '#ffffff', 8, .22));
      }, 3);
    } }
];

// ------------------------------------------------------------------ 3 플로라
const FLORA = [
  { name: '꽃잎의 윤무', sign: '쌍륜의 장', declare: '엇갈려도 함께 춤출 수 있어요.', time: 40, backdrop: 'garden',
    tick(g, b, s, t) {
      const arms = dense(g, 4);
      every(s, 'a', t, cadence(g, .18), n => { for (let k = 0; k < arms; k++) shoot(g, b.x, b.y, n * .23 + k * TAU / arms, 115, { kind: 'petal', color: '#ffb4de', turn: .38, life: 7 }); }, .3);
      every(s, 'b', t, cadence(g, .18), n => { for (let k = 0; k < arms; k++) shoot(g, b.x, b.y, -n * .23 + k * TAU / arms + .4, 115, { kind: 'petal', color: '#b4ffd7', turn: -.38, life: 7 }); }, .39);
      every(s, 'bloom', t, cadence(g, 5), () => { big(g, b, '#ffe0f0', .7, 80); g.later(.7, () => { ring(g, b.x, b.y, dense(g, 24), 150, 0, { kind: 'petal', color: '#ffffff' }); g.fxRing(b.x, b.y, '#ffd6ee', 140, .5, 4); g.sfx('chime'); }); }, 2.5);
    } },
  { name: '봄의 미로', sign: '씨앗의 장', declare: '발끝의 씨앗도 곧 꽃이 되어요.', time: 42, backdrop: 'garden',
    tick(g, b, s, t) {
      every(s, 'seed', t, cadence(g, 1), n => {
        const nearPlayer = n % 3 === 2, ang = n * 2.4;
        const x = nearPlayer ? clampX(g.player.x + Math.cos(ang) * 95) : 50 + (n * 137) % 350, y = nearPlayer ? Math.max(120, g.player.y + Math.sin(ang) * 80 - 40) : 150 + (n * 89) % Math.max(160, g.height * .38);
        const seed = shoot(g, b.x, b.y, Math.atan2(y - b.y, x - b.x), Math.hypot(x - b.x, y - b.y) / .9, { kind: 'big', color: '#ffc6e6', stopAt: .9, releaseAt: 99, life: 2.2 });
        g.later(1.9, () => { if (seed.dead) return; seed.dead = true; ring(g, seed.x, seed.y, dense(g, 10), 85, n * .3, { kind: 'petal', color: nearPlayer ? '#ffffff' : '#ffb4de' }); g.fxBurst(seed.x, seed.y, '#ffd6ee', 34); g.sfx('pop'); });
      });
      every(s, 'vine', t, cadence(g, 1.6), n => fan(g, b.x, b.y, dense(g, 3), 120, .25, aimAt(g, b.x, b.y), { kind: 'rice', color: '#9df2c5', wave: { amp: 40, freq: 4 } }), .8);
    } },
  { name: '만개', sign: '개화의 장', declare: '이제 온 뜰이 한 송이예요.', time: 45, backdrop: 'garden', anchored: true,
    start(g) { g.bossMove(225, 170, 1); },
    tick(g, b, s, t) {
      every(s, 'bloom', t, cadence(g, 2.6), n => {
        const petals = 5 + (n % 3), cnt = dense(g, 40), rot = n * .4;
        for (let i = 0; i < cnt; i++) { const q = i / cnt * TAU, rr = .3 + .7 * Math.abs(Math.cos(petals * q / 2)); shoot(g, b.x, b.y, q + rot, 155 * rr, { kind: 'petal', color: rr > .82 ? '#ffffff' : '#ffb4de' }); }
        g.fxRing(b.x, b.y, '#ffd6ee', 90, .45, 3); g.sfx('chime');
      }, .4);
      every(s, 'giant', t, cadence(g, 7.8), () => { big(g, b, '#fff0f8', 1, 120); g.later(1, () => { shoot(g, b.x, b.y, aimAt(g, b.x, b.y), 70, { kind: 'giant', color: '#ffd6ee', split: { at: 1.6, near: 130, count: dense(g, 20), speed: 120, kind: 'petal', color: '#ff8cc6' } }); impact(g, '#fff0f8', 6, .18); }); }, 4);
      every(s, 'vine', t, cadence(g, 1.2), () => shoot(g, b.x, b.y, aimAt(g, b.x, b.y), 185, { kind: 'rice', color: '#9df2c5' }), 1.1);
    } }
];

// --------------------------------------------------------------- 4 포세이돈
const SEA = [
  { name: '해류의 창', sign: '격랑의 장', declare: '창끝이 돌아올 때까지 버텨라.', time: 40, backdrop: 'sea',
    tick(g, b, s, t) {
      every(s, 'spear', t, cadence(g, 1.4), n => {
        const a = aimAt(g, b.x, b.y) + (n % 2 ? .25 : -.25); g.charge(b.x, b.y, '#c8f6ff', .35, 50, b);
        g.later(.35, () => { stack(g, b.x, b.y, dense(g, 6), a, 170, 30, { kind: 'needle', color: '#e6fbff', stopAt: 1.3, releaseAt: 1.85, release: 'reverse', releaseSpeed: 150 }); g.sfx('whoosh'); });
      }, .5);
      every(s, 'current', t, cadence(g, .4), n => { const left = n % 2 === 0; shoot(g, left ? -5 : 455, 90 + ((n * 97) % Math.max(200, g.height * .45)), left ? 0 : Math.PI, 90, { kind: 'bubble', color: '#77e6ff', wave: { amp: 50, freq: 3 } }); }, .2);
      every(s, 'trident', t, cadence(g, 6), () => { big(g, b, '#9ff0ff'); g.later(.85, () => { for (const o of [-.35, 0, .35]) stack(g, b.x, b.y, dense(g, 7), aimAt(g, b.x, b.y) + o, 150, 26, { kind: 'needle', color: '#ffffff' }); impact(g, '#c8f6ff', 6, .16); }); }, 3);
    } },
  { name: '해신의 십자', sign: '십자의 장', declare: '두 물길이 만날 곳에 네가 있구나.', time: 42, backdrop: 'sea',
    tick(g, b, s, t) {
      every(s, 'cross', t, cadence(g, 3.2), () => {
        const px = g.player.x, py = g.player.y;
        laser(g, -10, py, 0, { warn: 1, active: .6, width: 26, length: 480, color: '#9ff0ff' });
        laser(g, px, -10, Math.PI / 2, { warn: 1, active: .6, width: 26, length: g.height + 20, color: '#9ff0ff' });
        g.sfx('charge');
        // The two currents run outward along the arms the player has just left.
        g.later(1, () => { g.shake(6); for (let k = 0; k < 4; k++) stack(g, px, py, dense(g, 4), k * Math.PI / 2, 110, 45, { kind: 'bubble', color: '#d5fbff' }); });
      }, .5);
      every(s, 'tide', t, cadence(g, .9), n => fan(g, b.x, b.y, dense(g, 4), 130, .3, Math.PI / 2 + Math.sin(n * .5) * .6, { kind: 'orb', color: '#77e6ff' }), 1.5);
    } },
  { name: '대해일', sign: '해일의 장', declare: '파도에 난 길을 읽을 수 있느냐?', time: 45, backdrop: 'sea',
    tick(g, b, s, t) {
      every(s, 'wave', t, cadence(g, 2.3), n => {
        const surge = n % 4 === 3, gap = 70 + ((n * 149 + 40) % 310), cnt = 19;
        const wall = (gx, dy) => { for (let i = 0; i <= cnt; i++) { const x = i * 24; if (Math.abs(x - gx) < 48) continue; shoot(g, x, -10 - dy - Math.sin(i * .5) * 12, Math.PI / 2, 105, { kind: i % 3 ? 'orb' : 'bubble', color: i % 2 ? '#77e6ff' : '#d5fbff', wave: { amp: 26, freq: 2.2 } }); } };
        wall(gap, 0); if (surge) { big(g, b, '#d5fbff', .6, 80); wall(clampX(gap + (gap > 225 ? -100 : 100)), 70); g.later(.6, () => impact(g, '#c8f6ff', 7, .15)); }
        g.sfx('whoosh');
      }, .3);
      every(s, 'spray', t, cadence(g, 1.3), () => fan(g, b.x, b.y, dense(g, 4), 120, .35, aimAt(g, b.x, b.y), { kind: 'bubble', color: '#b4f2ff', ricochet: 3 }), 1);
    } }
];

// --------------------------------------------------------------- 5 벨제뷔트
const DEMON = [
  { name: '다크니스', sign: '흑태양의 장', declare: '꺼져 가는 별을 보아라. 그것이 너희다.', time: 40, backdrop: 'abyss', anchored: true,
    start(g) { g.bossMove(225, 190, 1); },
    tick(g, b, s, t) {
      every(s, 'pull', t, cadence(g, .14), n => { const a = n * 2.39996, R = 420, x = b.x + Math.cos(a) * R, y = b.y + Math.sin(a) * R * .9; if (y < -20) return;
        shoot(g, clampX(x), Math.min(g.height - 10, y), 0, 0, { kind: 'star', color: '#ffd6ff', delay: .35, attract: { follow: b, force: 90 }, life: 8 }); }, .3);
      every(s, 'ring', t, cadence(g, 1.6), n => ring(g, b.x, b.y, dense(g, 18), 95, n * .17, { kind: 'orb', color: '#ed9bff' }), .8);
      every(s, 'eclipse', t, cadence(g, 6), () => { big(g, b, '#2a0d3a', 1, 140); g.later(1, () => { for (let k = 0; k < 3; k++) ring(g, b.x, b.y, dense(g, 26), 90 + k * 30, k * .12, { kind: k === 1 ? 'big' : 'orb', color: k === 1 ? '#6b2a8f' : '#ed9bff' }); impact(g, '#ffd6ff', 9, .25); }); }, 3);
    } },
  { name: '멸망의 왕관', sign: '왕관의 장', declare: '여덟 빛이 마지막 밤을 받든다.', time: 42, backdrop: 'abyss',
    tick(g, b, s, t) {
      every(s, 'crown', t, cadence(g, 5), n => { const dir = n % 2 ? 1 : -1; big(g, b, '#ffd1ff', 1.1, 120);
        for (let i = 0; i < 8; i++) laser(g, b.x, b.y, i * TAU / 8 + n * .2, { follow: b, warn: 1.25, active: 3, width: 14, rot: dir * .31, color: i % 2 ? '#ffd1ff' : '#b66bff' });
        g.later(1.25, () => impact(g, '#ffd1ff', 8, .2)); }, .5);
      every(s, 'kn', t, cadence(g, .45), n => fan(g, b.x, b.y, dense(g, 3), 160, .2, aimAt(g, b.x, b.y) + Math.sin(n * .7) * .4, { kind: 'knife', color: '#ffffff' }), 1.6);
    } },
  { name: '제노사이드', sign: '종말의 장', declare: '한 점에 모여라. 함께 스러져라.', time: 45, backdrop: 'abyss',
    tick(g, b, s, t) {
      every(s, 'conv', t, cadence(g, 2.2), n => {
        const cx = g.player.x, cy = g.player.y, R = 260, cnt = dense(g, 24), T = 2.1, exit = cx < 225 ? .35 : Math.PI - .35;
        g.fxRing(cx, cy, '#ff6ad5', 36, .9, 3);
        for (let i = 0; i < cnt; i++) { const a = i * TAU / cnt + n * .11; if (Math.abs(Math.atan2(Math.sin(a - exit), Math.cos(a - exit))) < .3) continue; shoot(g, cx + Math.cos(a) * R, cy + Math.sin(a) * R, a + Math.PI, R / T, { kind: 'rice', color: i % 2 ? '#ed9bff' : '#ffffff', delay: .7 }); }
        g.sfx('whoosh');
      }, .4);
      every(s, 'giant', t, cadence(g, 3.4), () => shoot(g, b.x, b.y, aimAt(g, b.x, b.y) + (g.random() - .5) * .6, 75, { kind: 'giant', color: '#6b2a8f', split: { near: 105, at: 5, count: dense(g, 12), speed: 120, kind: 'orb', color: '#ed9bff' } }), 1.8);
      every(s, 'end', t, cadence(g, 8), () => { big(g, b, '#ffffff', 1.1, 150); g.later(1.1, () => { ring(g, b.x, b.y, dense(g, 40), 150, 0, { kind: 'rice', color: '#ffffff', gapAngle: aimAt(g, b.x, b.y), gapWidth: .22 }); impact(g, '#ffd6ff', 10, .3); }); }, 4.6);
    } }
];

// ------------------------------------------------------------- 6 창조신 아스테아
const CREATOR = [
  { name: '앱솔루트 라이트', sign: '여명의 장', declare: '빛이 처음 뻗던 날을 보렴.', time: 42, backdrop: 'dawn',
    tick(g, b, s, t) {
      every(s, 'dawn', t, cadence(g, 4.4), n => { big(g, b, '#fff3c8', 1, 120); const side = n % 2 ? -1 : 1, base = Math.PI / 2 + side * .9;
        for (let i = 0; i < 5; i++) laser(g, b.x, b.y, base + (i - 2) * .24, { follow: b, warn: 1.2, active: 1.9, width: 16, rot: -side * .42, color: '#fff0b8' });
        g.later(1.2, () => impact(g, '#fff8e0', 7, .22)); }, .6);
      every(s, 'stars', t, cadence(g, .62), n => ring(g, b.x, b.y, dense(g, 20), 105 + (n % 2) * 25, n * .157, { kind: 'star', color: n % 2 ? '#ffe1a3' : '#ffffff' }), 1);
    } },
  { name: '디바인 블레이드', sign: '천검의 장', declare: '하늘의 검에도 길이 있단다.', time: 44, backdrop: 'dawn',
    tick(g, b, s, t) {
      every(s, 'swords', t, cadence(g, 2.6), n => { const lane = 60 + ((n * 173) % 330);
        for (let x = 30; x <= 420; x += 48) { if (Math.abs(x - lane) < 56) continue; shoot(g, x, 34, Math.PI / 2, 0, { kind: 'sword', color: '#fff4cf', delay: .95, accel: 520, max: 560, life: 5 }); }
        g.sfx('charge'); g.later(.95, () => { g.shake(4); g.sfx('whoosh'); }); }, .4);
      every(s, 'blades', t, cadence(g, 1.2), n => fan(g, b.x, b.y, dense(g, 5), 165, .16, aimAt(g, b.x, b.y), { kind: 'knife', color: '#ffe1a3' }), 1.4);
      every(s, 'judge', t, cadence(g, 7.8), () => { big(g, b, '#ffffff', 1, 120); const x = g.player.x; column(g, clampX(x), 70, { warn: 1.15, active: .6, color: '#fff0b8', style: 'holy' }); g.later(1.15, () => impact(g, '#fffbe8', 8, .25)); }, 5);
    } },
  { name: '저지먼트', sign: '명암의 장', declare: '어둠에도 네가 설 자리가 있단다.', time: 48, backdrop: 'dawn',
    tick(g, b, s, t) {
      every(s, 'judge', t, cadence(g, 3.1), n => { const left = n % 3 === 2 ? g.player.x < 225 : n % 2 === 0;
        cell(g, left ? 0 : 225, 0, 225, g.height, { warn: 1.3, active: .6, color: '#fff0b8', style: 'judgment' }); g.sfx('charge');
        g.later(1.3, () => { impact(g, '#fffbe8', 8, .3); ring(g, b.x, b.y, dense(g, 16), 120, n * .2, { kind: 'star', color: '#ffe1a3' }); }); }, .8);
      every(s, 'mercy', t, cadence(g, .7), n => fan(g, b.x, b.y, dense(g, 2), 140, .5, Math.PI / 2 + Math.sin(n * .9) * .9, { kind: 'orb', color: '#ffffff' }), 1.2);
    } }
];

// ------------------------------------------------------------- 7 하모니어스
const CANDY = ['#ff8fc0', '#fff0a8', '#a8e6ff', '#c8f5c0'];
const HARMONY = [
  { name: '슈가 왈츠', sign: '세 박자의 장', declare: '스위트-! 하나 둘 셋, 빙글!', time: 40, backdrop: 'candy',
    tick(g, b, s, t) {
      every(s, 'beat', t, cadence(g, .55), n => { const k = n % 3;
        if (k === 0) { ring(g, b.x, b.y, dense(g, 18), 120, n * .1, { kind: 'heart', color: '#ff8fc0' }); g.sfx('chime'); g.fxRing(b.x, b.y, '#ffd6ea', 60, .3, 3); }
        else ring(g, b.x, b.y, dense(g, 9), 90 + k * 15, n * .1 + k * .35, { kind: 'small', color: k === 1 ? '#fff0a8' : '#a8e6ff', turn: k === 1 ? .4 : -.4 }); }, .4);
      every(s, 'twirl', t, cadence(g, 3.3), n => g.bossMove(n % 2 ? 130 : 320, 140 + (n % 3) * 20, 1.1), 1);
      // Claude, 2026-12-12: on every fourth bar the dancer points a three-heart step at the player.
      every(s, 'step', t, cadence(g, 2.2), () => fan(g, b.x, b.y, 3, 150, .2, aimAt(g, b.x, b.y), { kind: 'heart', color: '#ff8fc0' }), 1.6);
    } },
  { name: '마카롱 리본', sign: '물결의 장', declare: '꼬아 묶으면 달콤한 매듭!', time: 42, backdrop: 'candy',
    tick(g, b, s, t) {
      every(s, 'rib', t, cadence(g, .09), () => { for (const side of [-1, 1]) shoot(g, b.x + side * 20, b.y, Math.PI / 2 + side * .15, 150, { kind: 'heart', color: side < 0 ? '#ff9cc8' : '#a8e6ff', wave: { amp: side * 160, freq: 2.4 } }); }, .4);
      every(s, 'mac', t, cadence(g, 1.9), n => shoot(g, b.x, b.y, aimAt(g, b.x, b.y) + (g.random() - .5) * .5, 85, { kind: 'big', color: CANDY[n % 4], split: { near: 110, at: 4, count: dense(g, 10), speed: 110, kind: 'heart' } }), 1);
    } },
  { name: '스위트 하모니', sign: '화음의 장', declare: '간식도 별빛도 한입에 냠!', time: 45, backdrop: 'candy',
    tick(g, b, s, t) {
      every(s, 'fount', t, cadence(g, .1), n => shoot(g, b.x, b.y, -Math.PI / 2 + Math.sin(n * .31) * 1.1, 190 + (n * 37) % 60, { kind: n % 2 ? 'star' : 'small', color: CANDY[n % 4], gravity: 110, life: 9 }), .5);
      every(s, 'rings', t, cadence(g, 1.6), n => ring(g, b.x, b.y, dense(g, 12), 100, n * .3, { kind: 'heart', color: '#ffb8d6' }), 1);
      // Claude, 2026-12-12: a candy-star skewer at the player, so standing still is never safe.
      every(s, 'skewer', t, cadence(g, 3.6), () => stack(g, b.x, b.y, 3, aimAt(g, b.x, b.y), 150, 30, { kind: 'star', color: '#fff0a8' }), 1.8);
      every(s, 'cake', t, cadence(g, 5.5), () => { big(g, b, '#fff0a8', .8, 110); g.later(.8, () => { shoot(g, b.x, b.y, Math.PI / 2, 80, { kind: 'giant', color: '#ffd6ea', split: { at: 1.3, count: dense(g, 24), speed: 125, kind: 'heart', color: '#ff8fc0' } }); impact(g, '#fff0f8', 6, .18); }); }, 3);
    } }
];

// --------------------------------------------------------- 9 에인션트소울
const SOUL = [
  { name: '혼령의 메아리', sign: '잔향의 장', declare: '한 번 더 들리는군. 그날처럼.', time: 40, backdrop: 'ember',
    tick(g, b, s, t) {
      every(s, 'v', t, cadence(g, 1.5), () => { const a = aimAt(g, b.x, b.y), x = b.x, y = b.y, mx = 450 - x;
        fan(g, x, y, dense(g, 7), 140, .16, a, { kind: 'orb', color: '#ffc184' });
        g.later(.7, () => { g.fxGhost(mx, y, 'boss', .45, .6, 120, '#9fd0ff'); fan(g, mx, y, dense(g, 7), 140, .16, Math.PI - a, { kind: 'orb', color: '#9fd0ff', delay: .15 }); g.sfx('echo'); }); }, .4);
      every(s, 'ring', t, cadence(g, 2.2), n => { const k = n * .3, x = b.x, y = b.y; ring(g, x, y, dense(g, 16), 100, k, { kind: 'rice', color: '#ffd9b0' }); g.later(.6, () => ring(g, 450 - x, y, dense(g, 16), 100, -k, { kind: 'rice', color: '#b9dcff', delay: .1 })); }, 1.2);
    } },
  { name: '속삭이는 나선', sign: '도깨비불의 장', declare: '길 잃은 밤엔 저 불빛을 따랐지.', time: 42, backdrop: 'ember',
    tick(g, b, s, t) {
      every(s, 'sp', t, cadence(g, .13), n => { for (let k = 0; k < 3; k++) shoot(g, b.x, b.y, n * .29 + k * TAU / 3, 80, { kind: 'flame', color: '#ffb070', turn: .9, accel: 25, max: 170, life: 8 }); }, .3);
      every(s, 'lantern', t, cadence(g, 2.4), () => { for (const side of [-1, 1]) shoot(g, b.x + side * 60, b.y, Math.PI / 2 + side * .6, 60, { kind: 'big', color: '#ffe0a8', stopAt: .9, releaseAt: 1.45, release: 'aim', releaseSpeed: 165 }); g.sfx('whoosh'); }, 1);
    } },
  { name: '영원의 불씨', sign: '잔불의 장', declare: '꺼진 줄 알았지. 나도 그랬어.', time: 45, backdrop: 'ember',
    tick(g, b, s, t) {
      every(s, 'emb', t, cadence(g, .1), () => shoot(g, b.x, b.y, -Math.PI / 2 + (g.random() - .5) * 2.2, 150 + g.random() * 90, { kind: 'flame', color: g.random() < .5 ? '#ffc184' : '#ff8a5c', gravity: 95, life: 9 }), .3);
      every(s, 'rekindle', t, cadence(g, 3.2), n => { ring(g, b.x, b.y, dense(g, 20), 140, n * .2, { kind: 'orb', color: '#ffe9c4', stopAt: .8, releaseAt: 1.7, release: 'aim', releaseSpeed: 125 }); g.later(1.7, () => { g.sfx('flare'); g.shake(3); }); }, .8);
      every(s, 'pyre', t, cadence(g, 7), () => { big(g, b, '#ffb070', 1, 120); g.later(1, () => { for (let k = 0; k < 4; k++) g.later(k * .2, () => ring(g, b.x, b.y, dense(g, 18), 110 + k * 15, k * .17, { kind: 'flame', color: k % 2 ? '#ffffff' : '#ff8a5c' })); impact(g, '#ffd9b0', 8, .22); }); }, 4);
    } }
];

const withText = (cards, texts) => cards.map((card, i) => ({ ...card, ...(texts?.[i] || {}) }));
const EVENT_TEXT = {
  8: [{ sign: '금비늘의 장', declare: '비늘마다 볕을 담아 두었단다.' }, { sign: '날개의 장', declare: '날개를 펴마. 바람을 타 보아라.' }, { sign: '햇살의 장', declare: '가장 귀한 볕을 네게 보여 주마.' }],
  10: [{ sign: '지진의 장', declare: '좋아! 땅부터 한바탕 울려 볼까!' }, { sign: '사슬의 장', declare: '하하! 이 사슬, 이제 내 거다!' }, { sign: '철권의 장', declare: '거기! 내 주먹이 먼저 간다!' }],
  11: [{ sign: '시계의 장', declare: '후아암… 열두 눈금이 잠들었네.' }, { sign: '정지의 장', declare: '쉼표 뒤엔 한꺼번에 읽어 줄게.' }, { sign: '회귀의 장', declare: '지나간 순간이 더 볼 만하겠어.' }]
};

// Order matches DUNGEONS: 0-5 main, 6 creator, 7-11 weekly events.
export const SPELLS = [MAJIN, LOVE, CURSE, FLORA, SEA, DEMON, CREATOR, HARMONY,
  withText(EVENT_SPELLS[8], EVENT_TEXT[8]), SOUL, withText(EVENT_SPELLS[10], EVENT_TEXT[10]), withText(EVENT_SPELLS[11], EVENT_TEXT[11])];

// ------------------------------------------------------------------ sentinels
// Mid-room guardians: one card each, shorter and simpler than a boss card.
export const SENTINEL_SPELLS = [
  { name: '굴절 집행', declare: '굴절각 확인. 통행을 차단한다.', tick(g, e, s, t) {
    every(s, 'l', t, cadence(g, 3.4), n => { for (const o of [-.5, .5]) laser(g, e.x, e.y, aimAt(g, e.x, e.y) + o, { follow: e, warn: .9, active: 1.1, width: 14, rot: -o * .3, color: '#9ff4ff' }); g.sfx('charge'); }, .4);
    every(s, 'c', t, cadence(g, 1.2), () => fan(g, e.x, e.y, dense(g, 5), 125, .3, aimAt(g, e.x, e.y), { kind: 'crystal', color: '#c9f8ff', ricochet: 2 }), 1); } },
  { name: '장미 가시진', declare: '여신의 뜰을 가시로 지키겠습니다.', tick(g, e, s, t) {
    every(s, 'r', t, cadence(g, 1.8), n => ring(g, e.x, e.y, dense(g, 16), 150, n * .2, { kind: 'rice', color: '#ff9ccc', stopAt: .5, releaseAt: 1.1, release: 'aim', releaseSpeed: 135 }), .4);
    every(s, 'h', t, cadence(g, .7), n => shoot(g, e.x, e.y, Math.PI / 2 + Math.sin(n) * .7, 110, { kind: 'heart', color: '#ffd6ea' }), 1); } },
  { name: '황혼의 단죄', declare: '남은 빛 한 줄기까지 거두겠다.', tick(g, e, s, t) {
    every(s, 'col', t, cadence(g, 2.6), () => { column(g, clampX(g.player.x), 46, { warn: 1.1, active: .5, color: '#cea1ff', style: 'beam' }); g.sfx('charge'); }, .5);
    every(s, 'k', t, cadence(g, .9), n => fan(g, e.x, e.y, dense(g, 4), 150, .22, aimAt(g, e.x, e.y) + (n % 2 ? .3 : -.3), { kind: 'knife', color: RAINBOW[n % 7] }), 1); } },
  { name: '뿌리 울타리', declare: '어린 싹을 밟지 말아 주세요.', tick(g, e, s, t) {
    every(s, 'fence', t, cadence(g, 2.2), n => { const gap = 70 + ((n * 113) % 310); for (let x = 20; x <= 430; x += 26) if (Math.abs(x - gap) >= 44) shoot(g, x, -10, Math.PI / 2, 90, { kind: 'petal', color: n % 2 ? '#9df2c5' : '#ffb4de' }); }, .5);
    every(s, 'a', t, cadence(g, 1.4), () => shoot(g, e.x, e.y, aimAt(g, e.x, e.y), 160, { kind: 'big', color: '#ffc6e6' }), 1.2); } },
  { name: '산호 방벽', declare: '이 방패 너머는 해신의 성역이다.', tick(g, e, s, t) {
    every(s, 'b', t, cadence(g, 1.3), n => fan(g, e.x, e.y, dense(g, 5), 120, .35, Math.PI / 2 + (n % 2 ? .3 : -.3), { kind: 'bubble', color: '#77e6ff', ricochet: 4 }), .5);
    every(s, 'n', t, cadence(g, 2.4), () => stack(g, e.x, e.y, dense(g, 5), aimAt(g, e.x, e.y), 150, 26, { kind: 'needle', color: '#e6fbff' }), 1.5); } },
  { name: '심연의 빗장', declare: '이 문의 손잡이는 안쪽에만 있다.', tick(g, e, s, t) {
    every(s, 'x', t, cadence(g, 4), n => { for (let k = 0; k < 4; k++) laser(g, e.x, e.y, k * Math.PI / 2 + Math.PI / 4 + n * .3, { follow: e, warn: 1, active: 2, width: 12, rot: (n % 2 ? 1 : -1) * .35, color: '#ed9bff' }); g.sfx('charge'); }, .5);
    every(s, 'o', t, cadence(g, 1), n => ring(g, e.x, e.y, dense(g, 10), 100, n * .3, { kind: 'orb', color: '#ffd6ff' }), 1); } },
  { name: '광휘의 문턱', declare: '문이 열리면 빛이 네 이름을 묻는다.', tick(g, e, s, t) {
    every(s, 's', t, cadence(g, .9), n => ring(g, e.x, e.y, dense(g, 14), 110, n * .21, { kind: 'star', color: n % 2 ? '#ffe1a3' : '#ffffff' }), .4);
    every(s, 'g', t, cadence(g, 2.2), () => fan(g, e.x, e.y, dense(g, 5), 190, .1, aimAt(g, e.x, e.y), { kind: 'knife', color: '#fff4cf' }), 1.4); } },
  { name: '설탕 왕관', declare: '왕관이 부서지면 설탕비가 와요!', tick(g, e, s, t) {
    every(s, 'sp', t, cadence(g, .15), n => shoot(g, e.x, e.y, -Math.PI / 2 + Math.sin(n * .4) * 1.1, 180, { kind: n % 2 ? 'star' : 'small', color: CANDY[n % 4], gravity: 115, life: 8 }), .4);
    every(s, 'h', t, cadence(g, 1.8), () => fan(g, e.x, e.y, dense(g, 5), 140, .2, aimAt(g, e.x, e.y), { kind: 'heart', color: '#ff8fc0' }), 1); } },
  { name: '금린의 방패', declare: '왕의 둥지는 이 비늘로 지킨다.', tick(g, e, s, t) {
    every(s, 'c', t, cadence(g, 1.1), n => fan(g, e.x, e.y, dense(g, 6), 130, .28, Math.PI / 2 + (n % 2 ? .4 : -.4), { kind: 'coin', color: '#ffdc7d', ricochet: 3 }), .4);
    every(s, 'r', t, cadence(g, 2.6), n => ring(g, e.x, e.y, dense(g, 14), 105, n * .3, { kind: 'crystal', color: '#76ead5' }), 1.3); } },
  { name: '잿불 장벽', declare: '재를 밟거든 그 아래의 숨을 들어라.', tick(g, e, s, t) {
    every(s, 'w', t, cadence(g, 2.8), () => { const y = Math.min(g.height - 120, g.player.y); row(g, y, 40, { warn: 1.1, active: .5, color: '#ff8a5c', style: 'ember' }); g.sfx('charge'); }, .6);
    every(s, 'e', t, cadence(g, .2), () => shoot(g, e.x, e.y, -Math.PI / 2 + (g.random() - .5) * 2, 150, { kind: 'flame', color: '#ffc184', gravity: 90, life: 8 }), .3); } },
  { name: '쇠고리 형틀', declare: '한 고리씩 죄어 주마.', tick(g, e, s, t) {
    every(s, 'cage', t, cadence(g, 3.6), n => { const cx = g.player.x, cy = g.player.y, R = 160, cnt = dense(g, 26), gapA = -Math.PI / 2 + (n % 2 ? .8 : -.8);
      for (let i = 0; i < cnt; i++) { const a = i * TAU / cnt; if (Math.abs(Math.atan2(Math.sin(a - gapA), Math.cos(a - gapA))) < .4) continue; shoot(g, cx + Math.cos(a) * R, cy + Math.sin(a) * R, a + Math.PI, 0, { kind: 'small', color: '#c6ed8b', delay: .6, stopAt: 0, releaseAt: 1, release: a + Math.PI, releaseSpeed: 60, life: 6 }); }
      g.fxRing(cx, cy, '#c6ed8b', R, .6, 3); g.sfx('chime'); }, .5);
    every(s, 'r', t, cadence(g, 1.4), () => shoot(g, e.x, e.y, aimAt(g, e.x, e.y), 150, { kind: 'big', color: '#a5c46a' }), 1.2); } },
  { name: '초침의 각인', declare: '이 순간은 네 발밑에 기록하겠다.', tick(g, e, s, t) {
    every(s, 'tick', t, cadence(g, 1.6), n => { laser(g, e.x, e.y, Math.PI / 2 + Math.sin(n * 1.3) * .9, { follow: e, warn: .95, active: .5, width: 12, color: '#b9d4ff' }); g.sfx('tick'); }, .4);
    every(s, 'sg', t, cadence(g, 2), n => ring(g, e.x, e.y, dense(g, 12), 140, n * .26, { kind: 'crystal', color: '#d8b8ff', stopAt: .6, releaseAt: 1.3, release: 'aim', releaseSpeed: 130 }), 1); } }
];
