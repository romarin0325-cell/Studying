# 작업: 웹 슈팅게임의 버그 하나 고치기

너는 구현 담당이다. 아래 명세대로 코드를 고친다.

게임은 라이브러리 없는 순수 JavaScript(ES 모듈)다. 1초에 60번 `game.update(1 / 60)`을 부르고 그 뒤 화면을 그린다.
맨 아래 발췌가 참고할 수 있는 코드의 전부다. **파일을 열거나 명령을 실행하지 말고** 이 글만 보고 답한다.

## 출력 형식 (반드시 지킬 것)

설명 없이 교체 블록만 낸다. 여러 개를 이어서 낼 수 있다. 모양은 아래와 같다.

=== engine.js
<<<<
바꿀 원래 코드
====
새 코드
>>>>

- 원래 코드는 발췌에서 들여쓰기까지 **그대로 복사**한다. 그 파일 전체에서 딱 한 번만 나오는 조각이어야 한다. 짧아서 여러 번 나올 것 같으면 앞뒤 줄을 더 넣는다.
- 여러 블록은 위에서부터 차례로 적용된다.
- `=== 파일이름`은 블록마다 적는다. `<<<<`, `====`, `>>>>`는 각각 한 줄에 그것만 적는다.
- 고칠 필요가 없는 코드는 건드리지 않는다.

채점은 자동 시험으로 한다. 명세의 "바라는 동작"과 "바꾸면 안 되는 것"을 모두 시험한다.

## 명세: 탄 하나가 점수 별을 두 개 준다

### 배경
탄을 지우면 별(`this.cancels`의 원소)이 되어 플레이어에게 날아가 점수가 된다. 무기나 특성이 탄을 지우면 `dead = true`로 표시만 하고, 배열에서는 나중에 `updateBullets()`가 걸러 낸다.

### 증상
무기가 탄을 지운 뒤 같은 프레임에 정예 적이 죽으면 `cancelBullets()`가 불린다. 이때 이미 지워진 탄이 다시 별이 되고, `stats.cancelled`도 두 번 오른다.

### 바라는 동작
1. 탄 하나는 별을 하나만 준다. 이미 `dead`인 탄은 **어느 경로로 다시 지워져도** 별을 주지 않고, `stats.cancelled`, `cancel` 이벤트의 `count`, `cancelBullets()`의 반환값에 세지 않는다.
2. 새로 지워진 탄이 하나도 없으면 `cancel` 이벤트를 내지 않는다.
3. 별은 어느 경로로 생기든 화면에 320개를 넘지 않는다(지금은 한 곳에 이 제한이 빠져 있다).

### 바꾸면 안 되는 것
- 살아 있는 탄을 지울 때의 별 개수, `stats.cancelled`, 이벤트.
- `cancelBullets(false)`는 별 없이 탄만 지우고 `stats.cancelled`를 올리지 않는다.
- `area`를 주면 그 원 밖의 살아 있는 탄은 그대로 남는다.

### 고쳐도 되는 파일
engine.js, arsenal.js

## 지금 코드 (발췌)

### engine.js
```js
  // Bullets either vanish (player hit) or turn into score stars that fly home.
  cancelBullets(toStars = true, area = null) {
    const keep = [];
    for (const b of this.bullets) {
      if (area && Math.hypot(b.x - area.x, b.y - area.y) > area.radius) { keep.push(b); continue; }
      b.dead = true;
      if (toStars && this.cancels.length < 320) this.cancels.push({ x: b.x, y: b.y, vx: (this.fxRandom() - .5) * 60, vy: -40 - this.fxRandom() * 60, age: 0, color: b.color, value: 10 });
      else if (this.fxRandom() < .3) this.fxSpark(b.x, b.y, b.color, 1, .5);
    }
    const removed = this.bullets.length - keep.length;
    this.bullets = keep; this.stats.cancelled += toStars ? removed : 0;
    if (toStars && removed) this.emit('cancel', { count: removed });
    return removed;
  }
  clearBullets(toStars = false) { this.cancelBullets(toStars); }

// …(생략)…

  updateBullets(dt) {
    const p = this.player;
    for (const b of this.bullets) {
      const live = stepBullet(this, b, dt);
      if (b.dead || !live) continue;
      const d = distance(b, p);
      if (d < b.r + p.radius && p.invincible <= 0) { b.dead = !p.barrier; this.hitPlayer(); }
      else if (d < 22 + p.radius && !b.grazed && p.invincible <= 0) {
        b.grazed = true; this.brush();
        this.fxSpark((b.x + p.x) / 2, (b.y + p.y) / 2, '#ffffff', 2, .7, Math.atan2(p.y - b.y, p.x - b.x));
        traitGraze(this, b, d - b.r - p.radius);
        this.emit('graze');
      }
      if(this.finished)return;
      if (this.weapon === 'petal' && this.ws.ward > 0 && d < this.ws.wardRadius) { b.dead = true; this.cancels.push({ x: b.x, y: b.y, vx: 0, vy: -30, age: 0, color: '#f7dfaa', value: 10 }); }
    }
    this.bullets = this.bullets.filter(b => !b.dead && b.age < (b.life ?? 14) && b.y < this.height + 40 && b.y > -160 && b.x > -90 && b.x < 540);
    this.stats.maxBullets = Math.max(this.stats.maxBullets, this.bullets.length);

// …(생략)…

  updatePickups(dt) {
    const p = this.player;
    for (const d of this.pickups) {
      d.age += dt; const dist = distance(d, p), magnet = dist < Math.max(0,125+this.loadout.attraction) || (!this.artifacts.has('chaoscarnival') && p.y < this.height * .32) || this.phase === 'clear';
      if (magnet) { const speed = Math.min(1, 520 * dt / Math.max(1, dist)); d.x += (p.x - d.x) * speed; d.y += (p.y - d.y) * speed; }
      else { d.y += 52 * dt; d.x += d.vx * dt * Math.exp(-d.age); }
      if (distance(d, p) < 24) { d.dead = true; this.collect(d.type); }
    }
    this.pickups = this.pickups.filter(d => !d.dead && d.y < this.height + 20);
    // Cancelled bullets: a short float, then they stream to the player.
    let collected = 0;
    for (const s of this.cancels) {
      s.age += dt;
      if (s.age < .28) { s.x += s.vx * dt; s.y += s.vy * dt; s.vy += 120 * dt; continue; }
      const dx = p.x - s.x, dy = p.y - s.y, d = Math.max(1, Math.hypot(dx, dy)), speed = 380 + s.age * 900;
      s.x += dx / d * Math.min(d, speed * dt); s.y += dy / d * Math.min(d, speed * dt);
      if (d < 18) { s.dead = true; collected++; if (!this.overtime) this.score += s.value * this.multiplier * (this.artifacts.has('goldcoin') ? 2 : 1); }
    }
    if (collected) { this.cancels = this.cancels.filter(s => !s.dead); this.emit('starCollect', { count: collected }); }
  }
```
### arsenal.js
```js
export const near = (g, x, y, radius, fn) => { for (const e of [...g.enemies]) if (e.hp > 0 && Math.hypot(e.x - x, e.y - y) < radius + e.r && !(e.boss && g.phase !== 'boss')) fn(e); };
// Turn the bullets inside a circle into score stars (used by slashes, wards and bombs).
export function cutBullets(g, x, y, radius, color = '#ffffff') {
  let n = 0;
  for (const b of g.bullets) {
    if (b.dead || Math.hypot(b.x - x, b.y - y) > radius) continue;
    b.dead = true; n++;
    if (g.cancels.length < 320) g.cancels.push({ x: b.x, y: b.y, vx: (g.fxRandom() - .5) * 50, vy: -30 - g.fxRandom() * 40, age: 0, color: b.color || color, value: 10 });
  }
  if (n) { g.stats.cancelled += n; g.emit('cancel', { count: n }); }
  return n;
}

// …(생략)…

      g.sfx('slash');
    }
    // Her guard: bullets in front of her are cut on every swing.
    const before = g.bullets.length; let cut = 0;
    for (const b of g.bullets) if (!b.dead && b.y < p.y && Math.hypot(b.x - p.x, b.y - p.y) < reach * .6) { b.dead = true; cut++; if (g.cancels.length < 320) g.cancels.push({ x: b.x, y: b.y, vx: (g.fxRandom() - .5) * 60, vy: -40, age: 0, color: '#cdb5ff', value: 10 }); }
    if (cut) { g.stats.cancelled += cut; g.emit('cancel', { count: cut }); }
    void before;
    g.shot(0, d * C.moon, 'moon', { vx: 0, vy: -470, r: 15 });

// …(생략)…


export function updateHeroBomb(g, dt) {
  const spec = BOMB_SPECS.heroes[g.heroIndex], st = g.bombState || {}, t = g.bombElapsed;
  if (!spec) return;
  switch (spec.id) {
    case 'rumi': case 'snow': case 'sisters':
      if ((st.clear = (st.clear || 0) - dt) <= 0) { st.clear = .25; g.cancelBullets(true); }
      break;
  }
  if (spec.id === 'zeke') {
    const q = Math.min(1, t / st.bandTime), y = st.bandFrom + (st.bandTo - st.bandFrom) * (1 - Math.pow(1 - q, 1.6));
    st.bandY = y;
    if (q < 1) {
      for (const e of everyone(g)) if (!st.hit.has(e) && Math.abs(e.y - y) < 70 + e.r) { st.hit.add(e); bombHit(g, e, spec.sweep, '#ffb27e'); e.burnT = 1.6; e.burnTick = .2; g.fxExplosion(e.x, e.y, 90, '#ff9a55'); }
      const keep = [];
      for (const b of g.bullets) { if (Math.abs(b.y - y) < 80) { b.dead = true; if (g.cancels.length < 320) g.cancels.push({ x: b.x, y: b.y, vx: 0, vy: -40, age: 0, color: '#ffb27e', value: 10 }); } else keep.push(b); }
      g.bullets = keep;
    }
    for (const e of everyone(g)) if (e.burnT > 0) { e.burnT -= dt; e.burnTick -= dt; if (e.burnTick <= 0) { e.burnTick += .2; bombHit(g, e, spec.burn, '#ffcf9a', false); g.fxSpark(e.x, e.y, '#ffb27e', 3, .8, -Math.PI / 2); } }
  }
  if (spec.id === 'jasmine') {
    st.pillarX += (g.player.x - st.pillarX) * Math.min(1, dt * 3.2);
    const fx = g.effects.find(f => f.type === 'pillar'); if (fx) fx.x = st.pillarX;
    if ((st.tick = (st.tick ?? 0) - dt) <= 0) {
      st.tick += .25;
      for (const e of everyone(g)) if (Math.abs(e.x - st.pillarX) < 60 + e.r) { bombHit(g, e, spec.pillar, '#fff1c8', false); g.fxSpark(e.x, e.y, '#fff7d8', 4, 1, -Math.PI / 2); }
      for (const b of g.bullets) if (!b.dead && Math.abs(b.x - st.pillarX) < 64) { b.dead = true; if (g.cancels.length < 320) g.cancels.push({ x: b.x, y: b.y, vx: 0, vy: -30, age: 0, color: '#fff1c8', value: 10 }); }
    }
    if (!st.final && t >= 2.85) { st.final = true; g.flashScreen('#fffbe8', .6); g.shake(9); g.sfx('boom'); g.cancelBullets(true); for (const e of everyone(g)) bombHit(g, e, spec.finale, '#fff1c8'); }
  }
```
