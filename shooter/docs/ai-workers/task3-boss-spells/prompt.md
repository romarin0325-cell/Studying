# 작업: 슈팅게임 「별의 잔향」 이벤트 보스 3명의 스펠카드 탄막 코드 작성

## 배경
모바일 세로 판타지 탄막 슈팅게임이다. 화면은 논리 좌표 가로 450, 세로 `g.height`(650~1100, 보통 900). 위쪽이 y=0. 플레이어는 아래쪽에서 손가락으로 움직이며 피격 판정은 반지름 4~6의 작은 점이다.
보스는 체력 구간마다 동방 프로젝트처럼 **이름 있는 스펠카드**를 선언하고, 카드마다 확실히 다른 모양의 탄막을 쓴다. 기존 탄막은 "패턴이 있다는 걸 알아볼 수는 있지만 재미있어 보이지 않고 시각적 임팩트가 없다"는 평가를 받았다. 이번에는 **보는 것만으로 "엄청난 걸 피하고 있다"는 느낌**이 들도록, 하지만 **공정하게(항상 피할 길이 보이게)** 만든다.

너의 일: 아래 API만 써서 보스 3명 × 카드 3장 = **9개의 스펠카드 객체**를 쓴다.

## 출력 형식 (반드시 지킬 것)
설명 없이 JavaScript 코드 블록 하나만 출력한다. import 문은 쓰지 않는다(아래 함수들은 이미 범위 안에 있다).

```js
export const EVENT_SPELLS = {
  8:  [ /* 골드드래곤 카드 3장 */ ],
  10: [ /* 베히모스 카드 3장 */ ],
  11: [ /* 시간의지배자 카드 3장 */ ]
};
```

스펠카드 객체 모양:
```js
{
  name: '황금 비늘',          // 아래에 준 이름을 그대로
  time: 40,                   // 제한 시간(초). 38~45
  backdrop: 'gold',           // 배경 연출 키. 아래 목록 중 하나
  anchored: false,            // true면 엔진이 보스를 자동으로 떠돌게 하지 않음(직접 bossMove로 움직일 때)
  start(g, b, s) {},          // 카드 시작 때 한 번. s는 이 카드 전용 상태 객체(빈 객체로 시작)
  tick(g, b, s, t, dt) {}     // 매 프레임(1/60초). t = 카드 시작 후 경과 초
}
```
backdrop 키: `'gold' | 'earth' | 'clock' | 'stars' | 'ember' | 'abyss'`

## 쓸 수 있는 API
좌표계: 각도 0 = 오른쪽, π/2 = 아래쪽(화면 아래로 향함). 속도 단위 px/초.

```js
TAU                          // 2π
aimAt(g, x, y)               // (x,y)에서 플레이어를 향한 각도
dense(g, n)                  // 난이도에 맞춘 탄 개수 (쉬움 0.72배 ~ 심연 1.32배). 링·부채꼴 개수는 반드시 이걸 거친다
cadence(g, sec)              // 난이도에 맞춘 발사 간격 (어려울수록 짧아짐). 반복 간격은 반드시 이걸 거친다
every(s, key, t, interval, fn, offset = 0)
                             // t가 offset, offset+interval, ... 을 지날 때마다 fn(n) 호출 (n = 0,1,2...). s[key]에 다음 시각 저장

shoot(g, x, y, angle, speed, o)   // 탄 하나. 반환값은 탄 객체(나중에 .dead = true 로 지울 수 있음)
ring(g, x, y, count, speed, rotation, o)    // 원형. o.gapAngle·o.gapWidth로 빈 틈을 만들 수 있음
fan(g, x, y, count, speed, spread, aim, o)  // 부채꼴. spread = 탄 사이 각도
stack(g, x, y, count, angle, base, step, o) // 같은 방향, 속도만 다른 줄(창처럼 보임)

// 탄 옵션 o:
//   kind: 'orb'|'small'|'rice'|'knife'|'needle'|'star'|'heart'|'petal'|'big'|'crystal'|'bubble'|'flame'|'coin'|'giant'|'sword'
//         (big 반지름 12, giant 22, sword 9 길쭉, 나머지 3~7)
//   color: '#rrggbb'
//   accel: 초당 속도 변화(px/s²), min, max: 속도 하한·상한
//   turn: 초당 회전(rad/s) — 휘어지는 탄
//   gravity: 아래 방향 가속(px/s²) — 포물선
//   delay: 이 시간 동안 제자리에서 '맺히는' 중(무해, 깜빡이며 커짐) 뒤 출발
//   stopAt, releaseAt, release: stopAt초에 멈췄다가 releaseAt초에 다시 출발. release: 'aim'(그때 플레이어 조준) | 'reverse'(반대로) | 각도. releaseSpeed: 재출발 속도
//   ricochet: 이 시간(초) 동안 화면 가장자리에서 반사
//   split: { at: 초, near: 플레이어와의 거리, count, speed, kind, color } — 터져서 링으로 갈라짐
//   attract: { x, y, force } 또는 { follow: 객체, force } — 그 점으로 끌려감(가까워지면 사라짐)
//   wave: { amp, freq } — 좌우로 일렁임
//   emit: { every: 초, fn(g, bullet) } — 날아가며 다른 탄을 뿌림
//   life: 수명(초, 기본 14)

laser(g, x, y, angle, o)     // 예고선 → 광선. o: warn(예고 시간, 0.75 이상), active(지속), width(굵기), length,
                             //   rot(활성 중 회전 rad/s), warnRot(예고 중 회전), follow(따라갈 객체, 예: b), offsetX, offsetY, color
zone(g, x, y, radius, o)     // 원형 위험 지대. 크고 굵은 예고 뒤 터짐. o: warn(0.9 이상), active, style('slam'|'blast'), color,
                             //   onHit(g, h) — 터지는 순간 호출(충격파 탄 등을 여기서 뿌림)
column(g, x, width, o)       // 세로 기둥 위험 지대. o: warn(1.0 이상), active
row(g, y, width, o)          // 가로 띠 위험 지대
cell(g, x, y, w, h, o)       // 사각 칸 위험 지대(왼쪽 위 기준)
```

게임 객체 g와 보스 b:
```js
g.player            // { x, y } 플레이어 위치
g.width             // 450
g.height            // 화면 세로(650~1100)
g.random()          // 0~1 결정론적 난수. Math.random 금지
g.stage.color       // 이 던전의 대표 색
g.bossMove(x, y, seconds)   // 보스를 부드럽게 이동 (x 60~390, y 90~330로 제한됨)
g.charge(x, y, color, seconds, radius, follow)  // 힘을 모으는 연출(빛이 모여듦). 큰 공격 직전에 쓴다
g.shake(px)                 // 화면 흔들림(큰 순간에만, 4~12)
g.flashScreen(color, alpha) // 화면 번쩍(0.2~0.5)
g.later(seconds, fn)        // 일정 시간 뒤 실행 (카드가 끝나면 자동 취소됨)
g.timeStop = seconds        // 시간 정지: 그동안 탄·레이저 회전·위험 지대 진행이 멈춤(플레이어만 움직임)
g.fxRing(x, y, color, radius, life, width)      // 퍼지는 고리 연출(피해 없음)
g.fxBurst(x, y, color, radius)                  // 작은 섬광 연출(피해 없음)
g.sfx(name)                 // 'charge' | 'boom' | 'roar' | 'chime' | 'tick' | 'whoosh'
b.x, b.y, b.age             // 보스 위치
```

## 예시 (이 형식을 따라 쓰되 내용은 베끼지 말 것)
```js
// 인조마신 「아이스빔」: 회전하는 프리즘 광선 셋 + 조준 쌀탄
{
  name: '아이스빔', time: 40, backdrop: 'stars',
  start(g, b, s) { g.bossMove(225, 140, .8); },
  tick(g, b, s, t) {
    every(s, 'beam', t, cadence(g, 4.2), n => {
      const dir = n % 2 ? -1 : 1, base = aimAt(g, b.x, b.y);
      g.charge(b.x, b.y, '#9ff4ff', .8, 80, b); g.sfx('charge');
      for (let i = -1; i <= 1; i++) laser(g, b.x, b.y, base + i * .62, { follow: b, warn: .9, active: 2.2, width: 20, rot: dir * .34, color: '#8ff0ff' });
    }, .4);
    every(s, 'rice', t, cadence(g, .9), n => fan(g, b.x, b.y + 20, dense(g, 5), 150 + n % 3 * 15, .16, aimAt(g, b.x, b.y), { kind: 'rice', color: '#c9f8ff' }), 1.6);
  }
}
// 플로라 「봄의 미로」: 씨앗이 내려앉았다가 꽃 고리로 피어남
{
  name: '봄의 미로', time: 42, backdrop: 'stars',
  tick(g, b, s, t) {
    every(s, 'seed', t, cadence(g, 1.1), n => {
      const x = 50 + (n * 137) % 350, y = 150 + (n * 89) % 300;
      const seed = shoot(g, b.x, b.y, Math.atan2(y - b.y, x - b.x), Math.hypot(x - b.x, y - b.y) / .9, { kind: 'big', color: '#ffc6e6', stopAt: .9, releaseAt: 99, life: 2.2 });
      g.later(1.9, () => { if (!seed.dead) { seed.dead = true; ring(g, seed.x, seed.y, dense(g, 10), 85, n * .3, { kind: 'petal', color: '#ffb4de' }); g.fxBurst(seed.x, seed.y, '#ffd6ee', 34); } });
    });
  }
}
```

## 공정성·성능 규칙 (지키지 않으면 채택하지 않음)
- 화면 전체를 덮는 공격(벽·해일·고리 연속 등)은 **반드시 지나갈 틈**이 있다. 틈 너비는 60px 이상.
- 레이저 warn ≥ 0.75초, zone warn ≥ 0.9초, column/row/cell warn ≥ 1.0초. 예고 없이 즉시 맞는 광선·지대 금지.
- 일반 탄속 70~240. 240 넘는 빠른 탄(최대 380)은 플레이어 조준 단발·짧은 줄만, 그리고 직전에 charge 연출로 예고.
- 화면에 동시에 살아 있는 탄이 보통 난이도 기준 대략 250개를 넘지 않게 간격을 잡는다(엔진 상한 520).
- 링·부채꼴 개수는 dense(), 반복 간격은 cadence()를 거친다.
- 플레이어 위치를 겨누는 지대(zone 등)는 생성 순간 위치에 고정되어야 한다(따라다니면 안 됨).
- 난수는 g.random()만. 전역 변수·DOM·Math.random 금지. 카드 상태는 s에만 저장.
- 한 카드 안에서도 리듬이 있게: 주 공격과 보조 공격이 번갈아 오고, 3~5초 주기로 "큰 순간"(charge → 큰 공격 + shake/flash/sfx)이 있다.

## 만들 카드 (이름은 그대로 쓴다)
### 8 골드드래곤 — 용의둥지의 왕. 인자한 용. 금빛·청록. 탄은 비늘(coin, crystal), 화염(flame).
1. 「황금 비늘」: 금빛 비늘이 포물선을 그리며 소나기처럼 쏟아진다(gravity). 좌우로 번갈아 뿌린다.
2. 「드래곤 윙」: 날갯짓처럼 양쪽에서 넓은 탄막이 좌→우, 우→좌로 쓸어 오고, 사이사이 플레이어를 노린 빠른 화염 숨결(charge 예고 후 stack).
3. 「태양의 보물」: 커다란 황금 구체(giant)가 날아가다 터져 고리로 갈라지고, 용의 숨결 광선(laser)이 화면을 천천히 휩쓴다.

### 10 베히모스 — 신들이 봉인한 전설의 마물. 일격으로 대지를 분쇄. 흙빛·연두·주황. 탄은 바위(big, orb), 사슬(small 줄).
1. 「대지의 맥동」: 보스가 땅을 울릴 때마다(shake) 틈이 있는 충격파 고리가 연달아 퍼진다. 고리의 틈 위치가 매번 바뀐다.
2. 「끊어진 사슬」: 탄을 일렬로 이어 붙인 '사슬'이 보스를 축으로 크게 휘둘러져 전장을 쓸어 간다(예고 후). 사슬 사이로 바위가 떨어진다.
3. 「거인의 각성」: 플레이어가 있던 자리에 커다란 원형 지대(zone, 반지름 80~100, style 'slam')로 거인의 주먹이 예고되고, 내리찍히는 순간(onHit) 그 자리에서 바위 충격파 고리가 퍼진다. 주먹은 점점 빨라지는 박자로 2~3연타. **이 예고는 화면에서 가장 눈에 띄어야 하는 위험 표시**다.

### 11 시간의지배자 — 시간을 다스리는 마녀. 나른하고 고고함. 하늘색·은빛·연보라. 탄은 crystal, knife, star.
1. 「시계의 정원」: 열두 방향(시계 눈금)에서 탄이 나갔다가 멈추고(stopAt), 잠시 뒤 다시 흐른다(release). 흐를 때 방향이 바뀐다.
2. 「정지한 문장」: 시간이 멈춘다(g.timeStop). 멈춘 동안 보스가 칼(knife) 탄을 플레이어 주위 곳곳에 '놓고'(delay나 stopAt 활용), 시간이 다시 흐르면 한꺼번에 움직인다. 정지 전후에 flash·sfx로 분명히 알린다.
3. 「다시 흐르는 시간」: 퍼져 나간 탄이 되감기듯 보스 쪽으로 되돌아오고(attract 또는 release:'reverse'), 보스를 축으로 시침·분침 두 레이저가 서로 다른 속도로 돈다.

출력은 코드 블록 하나뿐. 9장을 모두 빠짐없이 쓴다.
