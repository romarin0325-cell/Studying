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

## 명세: 제한 시간이 지난 뒤 보스를 잡으면 탄막 점수가 들어온다

### 배경
탄을 지우면 별(`this.cancels`의 원소)이 되어 플레이어에게 날아오고, 모으면 점수가 된다. 제한 시간이 지나면(`overtime`) 탄막으로 점수를 벌 수 없어야 한다.

### 증상
제한 시간이 지난 뒤 마지막 카드를 깨 보스를 잡으면 `phase`가 `'clear'`로 바뀌면서 `overtime`이 거짓이 된다. 그래서 그때 화면의 탄이 변한 별이 모두 점수가 된다.

### 바라는 동작
1. 별의 점수는 **별이 생기는 순간** 정해진다. 시간이 지난 뒤에 생긴 별은 언제 모아도 0점이다. 시간 안에 생긴 별은 언제 모아도(시간이 지난 뒤에 모아도) 제 점수를 준다.
2. 시간이 지난 뒤 보스를 잡을 때 탄이 변한 별도 0점이다.
3. 제한 시간이 다 되어 자동으로 넘어가는 카드(`breakCard('timeout')`)에서 탄이 변한 별도 0점이다.
4. 중간보스(`miniboss`)가 나온 지 45초가 지난 뒤 잡을 때 탄이 변한 별도 0점이다.
5. 시간 안에 카드를 깨거나, 보스나 중간보스를 잡을 때 생긴 별은 지금처럼 점수를 준다.

### 바꾸면 안 되는 것
- 처치 점수, 카드 보너스, 스치기(`brush`) 점수 규칙.
- 0점짜리 별도 똑같이 날아와 사라지고 `starCollect` 이벤트를 낸다.

### 참고
별을 만드는 자리는 engine.js 두 곳, arsenal.js 네 곳이고 발췌에 모두 있다. arsenal.js의 `g`는 Game 객체다.

### 고쳐도 되는 파일
engine.js, arsenal.js

## 지금 코드 (발췌)

### engine.js
```js
    traitStrike(this, enemy, kind);
    if (enemy.hp > 0) return amount;
    if (enemy.boss && enemy.card < this.stageSpells.length - 1) { this.breakCard('damage'); return amount; }
    this.kills++;
    if (!enemy.boss) { this.combo++; this.comboTime = this.comboDuration; this.bestCombo = Math.max(this.bestCombo, this.combo); }
    const base = enemy.boss ? 15000 : enemy.miniboss ? 5000 : enemy.elite ? 1000 : (ENEMY_SCORE[enemy.kind] ?? 100);
    const points = enemy.boss ? base : base * this.multiplier;
    this.score += Math.round(points);
    this.killFeedback(enemy, x, y, Math.round(points));
    this.emit('kill', { boss: !!enemy.boss, elite: !!enemy.elite, miniboss: !!enemy.miniboss, x, y, points, size: enemy.r });
    if (enemy.boss) {
      this.recoverRoom(); this.stats.bossKills++; this.bossDefeated = true; this.bossClearTime = this.bossElapsed; this.phase = 'clear'; this.phaseTime = 0;
      if (this.challenge) this.awardBossTimeBonus();
      this.captureCard(enemy, 'damage');
      this.cancelBullets(true); this.hazards.length = 0; this.lasers.length = 0;
      for (const e of this.enemies) if (e !== enemy) e.hp = 0;
      this.emit('bossDefeated', { stage: this.stageIndex });
    } else {
      this.specialDeath(enemy);
      enemyDeath(this, enemy); traitKill(this, enemy);
      if (enemy.miniboss) this.emit('sentinelDefeated');
      this.drop(x, y, 'score');
      const ordinary = !enemy.elite && !enemy.miniboss;
      if (this.challenge && ordinary) { if (this.random() < .2) this.drop(x + 12, y, 'power'); }
      else if (!ordinary) { if (this.random() < .9) this.drop(x + 12, y, 'power'); }
      else {
        this.dropValue += enemy.dropValue ?? 1;
        if (this.dropValue >= POWER_DROP_VALUE) { this.dropValue -= POWER_DROP_VALUE; if (this.random() < .9) this.drop(x + 12, y, 'power'); }
      }
      if (this.kills % 37 === 0 && !this.artifacts.has('cursedsword')) this.drop(x - 12, y, 'life');
    }
    return amount;

// …(생략)…

      this.fxRing(enemy.x, enemy.y, '#ffffff', 420, 1.2, 10);
      this.fxPopup(enemy.x, enemy.y - 70, `+${points.toLocaleString()}`, '#fff3c4', true);
      return;
    }
    if (enemy.miniboss) {
      this.hitStop(.11); this.slowMo(.7, .3); this.shake(12); this.flashScreen(color, .45);
      for (let i = 0; i < 5; i++) this.fxExplosion(enemy.x + (i - 2) * 16, enemy.y + Math.sin(i * 2) * 14, 80 + i * 16, i % 2 ? '#ffffff' : color, i * .1);
      this.fxRing(enemy.x, enemy.y, color, 260, .8, 7);
      this.cancelBullets(true);
    } else if (enemy.elite) {
      this.hitStop(.06); this.shake(7);

// …(생략)…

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

  failCard(reason) { const b = this.boss; if (!b || b.spellFailed || b.card < 0) return; b.spellFailed = true; b.failedReason = reason; this.emit('bonusFailed', { reason }); }
  captureCard(b, reason) {
    const spell = this.stageSpells[b.card];
    if (!spell) return 0;
    const remaining = Math.max(0, (spell.time ?? SPELL_TIME) - b.cardTime);
    let bonus = 0;
    if (reason === 'damage' && !b.spellFailed) { bonus = Math.round((4000 + this.stageIndex * 700 + remaining * 160) / 10) * 10; this.score += bonus; this.spellBonusTotal += bonus; this.stats.spellsCaptured++; }
    this.emit('spellBreak', { phase: b.card, name: spell.name, bonus, timeout: reason === 'timeout', failed: b.spellFailed });
    return bonus;
  }
  breakCard(reason) {
    const b = this.boss;
    this.captureCard(b, reason);
    this.cancelBullets(true); this.hazards.length = 0; this.lasers.length = 0; this.timeStop = 0;
    this.timers = this.timers.filter(t => t.bomb);
    this.hitStop(.12); this.slowMo(.55, .35); this.shake(10); this.flashScreen(this.stage.color, .5);
    this.fxExplosion(b.x, b.y, 150, '#ffffff'); this.fxRing(b.x, b.y, this.stage.color, 300, .7, 8);
    b.hp = Math.max(1, b.hp); b.invuln = 9; b.nextCard = b.card + 1; b.declareAt = this.bossClock + .75; b.card = -1; b.started = false;
  }
  bossAttack(dt) {
    const b = this.boss; if (!b || b.hp <= 0) return;
    this.bossClock += dt;
    if (b.card < 0) {
      if (this.bossClock >= (b.declareAt ?? 0)) this.declareCard(b.nextCard || 0);
      return;
    }
    const spell = this.stageSpells[b.card];
    if (!b.started) {
      if (this.bossClock < b.startAt) return;
      b.started = true; b.cardTime = 0; b.invuln = 0; spell.start?.(this, b, b.cardState);
      if (this.bombTime > 0) this.failCard('bomb'); // a bomb still burning from before the declaration counts as used here
    }
    b.cardTime += dt;
    if (b.cardTime >= (spell.time ?? SPELL_TIME)) {
      if (b.card < this.stageSpells.length - 1) { this.breakCard('timeout'); return; }
      // The final card cannot be outlasted: its timer only removes the bonus.
      if (!b.spellFailed) this.failCard('timeout');
    }
    // A boss holds still while its own lasers aim or fire, so a sweep never slides sideways.

// …(생략)…

  }
  // Refusing to finish a fight pays nothing: no points for bullets once its time is up.
  get overtime() {
    const b = this.boss;
    if (this.phase === 'boss' && b && b.card >= 0) return b.cardTime >= (this.stageSpells[b.card]?.time ?? SPELL_TIME);
    return this.phase === 'wave' && this.enemies.some(e => e.miniboss && e.hp > 0 && e.age > 45);
  }
  // Brushing past a bullet or a beam.
  brush() {
    this.graze++; if (!this.overtime) this.score += 25 * this.multiplier;
    if (this.artifacts.has('slipper') && this.graze % 20 === 0) this.grantBarrier();
  }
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
