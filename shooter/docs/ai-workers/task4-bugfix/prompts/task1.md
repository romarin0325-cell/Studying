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

## 명세: 감속된 보스가 스펠카드를 선언하는 동안 피해를 받는다

### 증상
보스는 스펠카드를 선언하고 1.5초 뒤에 카드를 시작한다. 선언하는 동안은 무적이어야 한다. 그런데 보스가 감속 상태면 선언 중에 피해가 들어간다.
재현: 선언 직후부터 매 프레임 `g.frostTime = 1`(또는 `g.boss.slow = 1`)로 두면, 선언 뒤 1.72초부터 2.15초까지 피해가 들어간다. 이때 카드를 깨면 시작하지도 않은 카드의 보너스를 최대로 받는다.

### 바라는 동작
1. 보스전이 시작된 순간(`phase`가 `'boss'`로 바뀐 바로 그 프레임 포함)부터 카드가 실제로 시작될 때(`spell.start`를 부르는 자리)까지, 보스는 어떤 피해도 받지 않는다. 둘째·셋째 카드를 선언할 때도 같다.
2. 카드가 시작되면 그 프레임이 끝난 뒤부터 바로 피해를 받는다.

### 바꾸면 안 되는 것
- 감속되지 않은 보스의 선언 시간(1.5초). 감속된 보스의 선언이 더 길어지는 것(보스 시계가 0.7배로 감)은 의도한 것이므로 그대로 둔다.
- 허수아비 시험: `bossAttack`을 빈 함수로 바꾸고 `g.boss.invuln = 0`으로 둔 보스는 계속 피해를 받아야 한다.

### 고쳐도 되는 파일
engine.js

## 지금 코드 (발췌)

### engine.js
```js
  damage(enemy, amount, x, y, kind = 'attack', opts = {}) {
    if (enemy.hp <= 0 || enemy.spawnInvincible > 0 || (enemy.boss && this.phase !== 'boss')) return 0;
    if (enemy.invuln > 0) { if (this.fxRandom() < .15) this.fxSpark(x, y, '#c8d6ff', 1, .6); return 0; }

// …(생략)…

  spawnBoss() {
    this.enemies.length = 0; this.cancelBullets(true); this.hazards.length = 0; this.lasers.length = 0;
    this.combo = 0; this.comboTime = 0; this.bossElapsed = 0; this.timers.length = 0;
    const scale = this.difficulty.hp * this.abyssBossHpScale();
    const cards = this.stageSpells.map((_, i) => bossCardHp(this.stageIndex, i) * scale);
    const hp = cards[0];
    this.boss = { boss: true, x: 225, y: -120, age: 0, hp, maxHp: hp, cardHp: cards, totalHp: cards.reduce((a, b) => a + b, 0), r: 42, flash: 0, hitPush: 0, fire: 1.5, image: this.stageIndex,
      card: -1, cardTime: 0, cardState: {}, invuln: 0, spellFailed: false, move: null, wander: 0, nextCard: 0, startAt: Infinity };
    this.enemies.push(this.boss); this.phase = 'warning'; this.phaseTime = 0; this.emit('warning');
  }
  bossMove(x, y, seconds = 1.1) { const b = this.boss; if (!b) return; b.move = { fx: b.x, fy: b.y, tx: clamp(x, 60, 390), ty: clamp(y, 90, Math.min(330, this.height * .4)), t: 0, d: Math.max(.05, seconds) }; }
  declareCard(index) {
    const b = this.boss, spell = this.stageSpells[index];
    b.card = index; b.maxHp = b.hp = b.cardHp[index]; b.cardTime = 0; b.cardState = {}; b.spellFailed = false; b.failedReason = null;
    b.invuln = 1.7; b.startAt = this.bossClock + 1.5; b.started = false;
    this.bossPattern = index; this.bossMove(225, 150, .9);
    this.emit('pattern', { phase: index, name: spell.name });
    this.emit('spellDeclare', { phase: index, name: spell.name, sign: spell.sign, declare: spell.declare, color: this.stage.color });
  }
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
    const aiming = this.lasers.some(l => l.follow === b);
    if (aiming) b.move = null;
    if (!b.move && !spell.anchored && !aiming) {
      b.wander -= dt;
      if (b.wander <= 0) { b.wander = 2.6 + this.random() * 1.4; this.bossMove(110 + this.random() * 230, 120 + this.random() * 70, 1.2); }
    }
    if (this.lull > 0) return; // Night's lullaby: the boss dozes for a moment
    spell.tick(this, b, b.cardState, b.cardTime, dt);
    this.emit('enemyShot', { boss: true });
  }
  addHazard(x, width, axis='vertical') { if (this.hazards.length < 14) this.hazards.push({ kind: 'line', x, width, axis, age: 0, warn: 1.4, activeDuration: .85, life: 2.25, color: '#ff5470' }); }
  eventSubpatternKind() { return null; }

// …(생략)…

  update(dt) {
    if (this.finished || this.phase === 'quiz' || dt <= 0) return;
    dt = Math.min(dt, .05); this.realTime += dt;
    const c = this.cam; c.shake = Math.max(0, c.shake - dt * 38); c.flash = Math.max(0, c.flash - dt * 2.2); c.kick = Math.max(0, c.kick - dt * 30);
    if (this.hitstop > 0) { this.hitstop = Math.max(0, this.hitstop - dt); return; }
    if (this.slowTime > 0) { this.slowTime = Math.max(0, this.slowTime - dt); dt *= this.slowScale; }
    const previousOrbit=this.weapon==='orbit'?this.orbitCenters():null;
    this.frostTime=Math.max(0,this.frostTime-dt); this.timeStop = Math.max(0, this.timeStop - dt); this.lull = Math.max(0, (this.lull || 0) - dt); this.totalTime += dt; this.phaseTime += dt;

// …(생략)…

    if (this.phase === 'warning' && this.phaseTime > 3) { this.phase = 'boss'; this.phaseTime = 0; this.boss.declareAt = this.bossClock; this.emit('bossStart'); }
    if (this.phase === 'boss') this.bossElapsed += dt;
    if (['wave', 'boss'].includes(this.phase)) this.fire(dt);
    const frozen = this.timeStop > 0;
    for (const e of this.enemies) {
      if (e.hp <= 0) continue; e.prevX=e.x;e.prevY=e.y; e.slow = Math.max(0,(e.slow || 0)-dt);
      e.spawnInvincible=Math.max(0,(e.spawnInvincible||0)-dt); e.invuln = Math.max(0, (e.invuln || 0) - dt);
      e.hitPush = Math.max(0, (e.hitPush || 0) - dt * 40); e.sparkCd = (e.sparkCd || 0) - dt;
      e.flash = Math.max(0, e.flash - dt);
      if (frozen && !e.boss) continue;
      const chilled = e.slow > 0 || (this.frostTime > 0);
      e.age += dt * (chilled ? .6 : 1);
      if (e.boss) {
        if (this.phase === 'warning') { e.y += (150 - e.y) * Math.min(1, dt * 1.6); }
        else if (e.move) {
          const m = e.move; m.t += dt * (chilled ? .7 : 1); const q = Math.min(1, m.t / m.d), s = q < .5 ? 2 * q * q : 1 - Math.pow(-2 * q + 2, 2) / 2;
          e.x = m.fx + (m.tx - m.fx) * s; e.y = m.fy + (m.ty - m.fy) * s; if (q >= 1) e.move = null;
        }
        if (this.phase === 'boss') this.bossAttack(dt * (chilled ? .7 : 1));
      } else {
        stepEnemy(this, e, dt * (chilled ? .55 : 1));
        if (e.miniboss && e.card && ['wave','boss'].includes(this.phase)) {
          e.cardTime += dt * (chilled ? .7 : 1);
          if (e.cardTime >= 0) { if (!e.cardStarted) { e.cardStarted = true; e.card.start?.(this, e, e.cardState); } e.card.tick(this, e, e.cardState, e.cardTime, dt * (chilled ? .7 : 1)); }
        }
        if (this.phase === 'wave' && this.room === 0 && this.scriptClock >= this.stage.duration && (e.elite || e.miniboss)) {
```
