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

## 명세: 화면을 못 그려도 게임이 계속 진행된다

### 증상
`Renderer.render()`가 도중에 오류를 내면 그 뒤에 그릴 것이 모두 빠진다. app.js는 이 오류를 삼키고 게임을 계속 진행한다. 그래서 탄이나 적이 안 보이는 채로 맞을 수 있다. 그리다 만 캔버스 상태(clip, 투명도, 회전)가 다음 프레임까지 남기도 한다.

### 바라는 동작
1. `renderer.render(g, dt)`는 그리는 단계(`drawWorld`, `drawBlasts`, `drawBullets` 등)가 오류를 내도 예외를 던지지 않는다. 한 단계가 실패해도 나머지 단계는 모두 그린다.
2. 실패한 단계가 남긴 캔버스 상태(되돌리지 않은 `save()`, clip, `globalAlpha`, 합성 방식, 변환)는 다음 단계와 다음 프레임에 영향을 주지 않는다. 실패 뒤에 그리는 단계도 게임 좌표로 그려진다.
3. **위험한 것**은 적(`drawEnemies`), 장판(`drawHazards`), 광선(`drawLasers`), 탄(`drawBullets`), 플레이어(`drawPlayer`), 그리고 `type`이 `'detonation'`인 효과(`drawEffect`)다. 이 가운데 하나라도 **3프레임 연속**으로 그리지 못하면 게임을 일시 정지한다. 한두 프레임만 실패하면 멈추지 않는다.
4. 그 밖은 **장식**이다. 장식은 계속 실패해도 게임을 멈추지 않는다. 장식 효과(`drawEffect`) 하나가 실패해도 다른 효과는 그려진다.
5. 이때의 일시 정지 창은 `pauseGame()`의 창과 같되 제목(`h2`)은 `게임을 멈췄어요`, 본문(`intro-copy`)은 `화면을 제대로 그리지 못했어요.<br>계속해도 다시 멈추면 출격 화면으로 나가 주세요.`로 바꾼다. 버튼은 평소와 같다.
6. `계속 날아가기`를 누르면 평소처럼 이어진다. 여전히 못 그리면 다시 멈춘다.
7. 같은 단계의 오류는 콘솔에 한 번만 남긴다.

### 바꾸면 안 되는 것
- 일시 정지 버튼이나 Esc로 멈췄을 때의 창(제목 `잠시, 숨 고르기`).
- 오류가 없을 때의 그리는 순서와 결과.

### 고쳐도 되는 파일
render.js, app.js

## 지금 코드 (발췌)

### render.js
```js
  constructor(element, art) {
    this.canvas = element; this.c = element.getContext('2d', { alpha: false }); this.art = art;
    this.width = 450; this.height = 900; this.quality = 1; this.slowFrames = 0;
    this.glows = new Map(); this.bulletSprites = new Map(); this.tints = new Map(); this.silhouettes = new WeakMap(); this.hatches = new Map(); this.shotSprites = new Map();
    this.spellFade = 0; this.spellKey = null; this.trail = []; this.trailClock = 0; this.cutin = null; this.declareCut = null; this.hurt = 0; this.warnBanner = 0; this.breakFx = null; this.lightTrails = [[], []];
    this.motes = Array.from({ length: 40 }, (_, i) => ({ x: hash(i) * 450, y: hash(i + 50) * 1100, r: .6 + hash(i + 9) * 1.6, speed: 14 + hash(i + 3) * 30 }));
    this.streaks = Array.from({ length: 22 }, (_, i) => ({ x: hash(i + 200) * 450, y: hash(i + 300) * 1300, len: 50 + hash(i + 400) * 120, speed: 700 + hash(i + 500) * 900, w: .6 + hash(i + 600) * 1.3 }));
    this.resize();
  }
  resize() {
    const box = this.canvas.getBoundingClientRect();
    this.height = clamp(450 * box.height / Math.max(1, box.width), 650, 1100);
    const ratio = Math.min(globalThis.devicePixelRatio || 1, this.quality ? 1.75 : 1);
    this.canvas.width = Math.round(box.width * ratio); this.canvas.height = Math.round(box.height * ratio);
    this.scaleX = this.canvas.width / 450; this.scaleY = this.canvas.height / this.height;
  }
  // Called for every game event (app.js passes the event object too).
  feedback(type, event = {}) {
    if (type === 'hurt') this.hurt = 1;
    if (type === 'bomb') this.cutin = { t: 0, kind: event.holyflame ? 'holy' : event.corona ? 'corona' : 'hero' };
    if (type === 'spellDeclare') this.declareCut = { t: 0 };
    if (type === 'warning') this.warnBanner = 3;
    if (type === 'spellBreak') this.breakFx = { t: 0, bonus: event.bonus || 0, failed: !!event.failed, timeout: !!event.timeout };
    if (type === 'stage') { this.spellFade = 0; this.trail.length = 0; }
  }
  observeFrame(dt) {
    this.slowFrames = dt > .026 ? this.slowFrames + 1 : Math.max(0, this.slowFrames - .3);
    if (this.slowFrames > 75 && this.quality) { this.quality = 0; this.resize(); }
  }

// …(생략)…

  // ------------------------------------------------------------ frame
  render(g, dt = 1 / 60) {
    const c = this.c, h = this.height, t = g.totalTime;
    c.setTransform(this.scaleX, 0, 0, this.scaleY, 0, 0);
    c.globalAlpha = 1; c.globalCompositeOperation = 'source-over';
    c.fillStyle = '#070d1b'; c.fillRect(0, 0, 450, h);
    this.hurt = Math.max(0, this.hurt - dt * 1.8); this.warnBanner = Math.max(0, this.warnBanner - dt);
    if (g.phase !== 'warning') this.warnBanner = Math.min(this.warnBanner, .3);
    c.save();
    const amp = Math.min(18, g.cam.shake || 0);
    if (amp > .05) { const k = Math.floor(t * 60); c.translate((hash(k) * 2 - 1) * amp, (hash(k + 7.3) * 2 - 1) * amp * .65); }
    this.drawWorld(g, t);
    this.drawSpellField(g, t, dt);
    this.drawHazards(g, t);
    this.drawZones(g, t);
    this.drawSights(g, t);
    this.drawEnemies(g, t);
    this.drawPickups(g, t);
    c.globalCompositeOperation = 'lighter';
    if (g.weapon === 'orbit' && (g.bombTime <= 0 || !g.usesHeroBomb)) for (const orb of g.orbitCenters()) { c.globalCompositeOperation = 'source-over'; this.sprite(this.art.sigil, orb.x, orb.y, 100.8, -t * 2, 1, .8); c.globalCompositeOperation = 'lighter'; }
    this.drawSunBeam(g, t);
    for (const s of g.shots) this.drawShot(s, g, t);
    c.globalCompositeOperation = 'source-over';
    for (const f of g.effects) this.drawEffect(f, g, t, true);
    this.drawBlasts(g, t);
    this.drawCancels(g, t);
    this.drawTrait(g, t);
    this.drawPlayer(g, t, dt);
    for (const f of g.effects) this.drawEffect(f, g, t, false);
    this.drawBomb(g, t);
    this.drawLasers(g, t);
    this.drawBullets(g, t);
    this.drawSparks(g);
    this.drawPopups(g);
    c.restore();
    this.drawOverlays(g, t, dt);
  }

  // ------------------------------------------------------------ world and spell fields
  drawWorld(g, t) {

// …(생략)…

  drawEffect(f, g, t, under) {
    const UNDER = { pillar: 1, blanket: 1, phoenix: 1, midnightclock: 1, eclipse: 1, constellation: 1, infinity: 1, detonation: 1, ward: 1 };
    if (!!UNDER[f.type] !== under) return;
```
### app.js
```js
let difficulty = normalizeDifficulty(preferences.mode);
audio.enabled = preferences.sound !== false;
let art, renderer, game = null, paused = false, raf = 0, last = 0, accumulator = 0, hudTimer = 0, assetLoadPending = false;
let announcementTimer = 0, toastTimer = 0, pointer = null, keys = new Set(), frameSamples = [], startingStage = 0;
let runCount = 0;
let menus;
let chosenChallenge = false;
let chosenRandom = preferences.random === true;
let runRewardDate;
const sortieScroll={top:0,roster:0};
let renderErrors = 0;

// …(생략)…

function frame(now) {
  if (!game || paused) return;
  const delta = last ? Math.min((now - last) / 1000, .1) : 1 / 60; last = now;
  if (delta > 0) { frameSamples.push(delta); if (frameSamples.length > 120) frameSamples.shift(); }
  if (keys.size && !game.finished && game.phase !== 'quiz') {
    const x = Number(keys.has('ArrowRight') || keys.has('d')) - Number(keys.has('ArrowLeft') || keys.has('a'));
    const y = Number(keys.has('ArrowDown') || keys.has('s')) - Number(keys.has('ArrowUp') || keys.has('w'));
    const speedScale=Math.max(200,(game.hero.speed||1250)+game.loadout.speed)/(game.hero.speed||1250);
    const rate = (keys.has('Shift') ? 160 : 390)*speedScale, norm = x && y ? Math.SQRT1_2 : 1;
    game.move(game.player.x + x * rate * delta * norm, game.player.y + y * rate * delta * norm);
  }
  accumulator += delta; let ticks = 0;
  while (accumulator >= 1 / 60 && ticks++ < 5) { game.update(1 / 60); accumulator -= 1 / 60; }
  if (ticks >= 5) accumulator = 0;
  audio.setFrozen?.(game.timeStop > 0);
  // A drawing mistake must never freeze a run: report it and keep flying.
  try { renderer.render(game, delta); } catch (error) { if (!renderErrors++) console.error(error); }
  hudTimer += delta;
  if (hudTimer >= .085) { renderHud(); hudTimer = 0; }
  renderer.observeFrame(delta);
  if (!paused && !game.finished && game.phase !== 'quiz') raf = requestAnimationFrame(frame);
}
function pauseGame() {
  if (!game || game.finished || game.phase === 'quiz' || paused) return;
  paused = true; cancelAnimationFrame(raf); audio.pause(); keys.clear(); pointer = null; bombPointerId = null; hideAnnouncement();
  setModal(`<span class="small-caps">A MOMENT BETWEEN STARS</span><h2>잠시, 숨 고르기</h2><p class="intro-copy">${game.stage.name}<br>별들은 여기서 기다리고 있어요.</p><button class="primary" id="resume">계속 날아가기</button>${game.challenge?'<button class="secondary" id="pause-artifacts">현재 적용 유물</button>':''}<button class="secondary" id="restart">${game.challenge?'챌린지':'던전'} 처음부터 다시 시작</button><button class="secondary" id="return">출격 화면으로</button><p class="tiny-note">${game.challenge?'다시 시작하면 마도제국부터 시작하며 이번에 얻은 유물은 사라져요.':'다시 시작하면 현재 던전의 1스테이지를 생명·화력·점수 초기 상태로 플레이해요.'}</p>`);
  if($('pause-artifacts'))$('pause-artifacts').onclick=()=>menus.runArtifacts(game,()=>{paused=false;pauseGame();});
  $('resume').onclick = resumeGame; $('restart').onclick = () => startGame(game.stageIndex); $('return').onclick = showSortie;
}
function resumeGame() { if (!game || !paused) return; paused = false; closeModal(); audio.start(); last = 0; accumulator = 0; raf = requestAnimationFrame(frame); }
function continueFlight() {closeModal();audio.start();renderHud();last=0;accumulator=0;keys.clear();pointer=null;bombPointerId=null;raf=requestAnimationFrame(frame);}

// …(생략)…

$('pause').onclick = pauseGame;
$('run-artifacts').onclick=()=>{if(game&&!game.finished&&game.phase!=='quiz'){pauseGame();menus.runArtifacts(game,resumeGame);}};

// …(생략)…

  if (event.key === 'Escape') { if (paused) resumeGame(); else pauseGame(); return; }

// …(생략)…

document.addEventListener('visibilitychange', () => { if (document.hidden) { pauseGame(); audio.pause(); } });
```
