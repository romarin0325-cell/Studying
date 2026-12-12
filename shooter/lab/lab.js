// Balance lab page (Claude, 2026-12-11). Real engine, real renderer, measured numbers.
// Built into dist/AstralBloomBalanceLab.html by lab/build-lab.mjs.
import { Game } from '../engine.js';
import { Renderer, loadArt } from '../render.js';
import { DUNGEONS } from '../content.js';
import { DIFFICULTIES } from '../meta.js';
import { SPELLS, SPELL_TIME, bossCardHp } from '../spells.js';
import { createDodgeBot } from '../sim/dodge-bot.mjs';
import { spellMotions, weaponEffects } from '../docs/manual-content.js';
import { AudioDirector } from '../audio.js';
// The game before this overhaul: build-lab.mjs takes these files from git (origin/main ad9ba240).
import { Game as OldGame } from 'base/engine.js';
import { Renderer as OldRenderer, loadArt as loadOldArt } from 'base/render.js';
import { AudioDirector as OldAudio } from 'base/audio.js';
import { DUNGEONS as OLD_DUNGEONS } from 'base/content.js';
import data from './lab-data.json';

const $ = id => document.getElementById(id);
const esc = s => String(s ?? '').replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const num = n => n === null || n === undefined ? '–' : Number(n).toLocaleString('ko-KR', { maximumFractionDigits: 2 });
const WEAPONS = data.heroes.flatMap((h, hero) => h.weapons.map((w, weapon) => ({ ...w, hero, weapon, h })));
const keyOf = w => `${w.hero}-${w.weapon}`, byKey = k => WEAPONS.find(w => keyOf(w) === k);
const SCENES = [['still', '멈춘 보스'], ['sway', '움직이는 보스'], ['crowd', '적 다섯'], ['card', '보스 탄막 속'], ['wave', '일반 구간']];
const state = { tab: 'duel', A: '0-0', B: '1-1', power: 3, scene: 'still', gap: 260, speed: 1, stage: 3, card: 0, mode: 'normal', bossHero: '0-0', sort: 'boss', desc: true, cmpStage: 10, cmpCard: 0, cmpScene: 'card', cmpHero: '0-0' };
// [id, name, what it means, value, lower is better]
const METRICS = [
  ['boss', '보스 거리 DPS', '보스와 싸울 때의 보통 거리(450)에서 파워 3으로 쏜 초당 피해', w => w.boss],
  ['mid', '중간 거리 DPS', '거리 260', w => w.mid],
  ['near', '근접 DPS', '거리 100', w => w.near],
  ['moving', '움직이는 적 DPS', '적이 좌우로 움직이고 나는 가만히 있을 때. 따라가며 조준해야 하는 공격일수록 낮아요.', w => w.moving],
  ['crowd', '적 다섯 합계 DPS', '흩어진 적 다섯에게 준 피해의 합', w => w.crowd],
  ['firstHit', '첫 타격까지(초)', '쏘기 시작해서 처음 맞을 때까지. 짧을수록 손맛이 빨라요.', w => w.firstHit, true],
  ['battle', '실전 DPS', '보스 탄막 세 가지 속에서 피하는 봇이 낸 초당 피해', w => w.battle?.dps],
  ['hits', '실전 피격(분당)', '같은 봇이 맞은 횟수. 낮을수록 안전해요.', w => w.battle?.hits, true],
  ['graze', '스침(분당)', '탄을 아슬아슬하게 피한 횟수', w => w.battle?.graze],
  ['cancelled', '지운 탄(분당)', '공격과 특성이 지운 탄의 수', w => w.battle?.cancelled],
  ['ult', '필살기 피해', '봄 하나가 적 하나에게 준 피해', w => w.h.ultimate.single],
  ['ultCrowd', '필살기 적 다섯 합계', '봄 하나가 적 다섯에게 준 피해의 합', w => w.h.ultimate.crowd]
];
let art, oldArt, arenas = [], sound = null;

// ---------------------------------------------------------------- live arena
class Arena {
  constructor(canvas, group, side, old = false) {
    Object.assign(this, { canvas, group, side, old, g: null, samples: new Float64Array(241), sampleCount: 0, token: 0, manual: 0, t: 0 });
    this.renderer = old ? new OldRenderer(canvas, oldArt) : new Renderer(canvas, art);
    for (const type of ['pointerdown', 'pointermove']) canvas.addEventListener(type, e => this.steer(e));
  }
  steer(e) {
    if (e.type === 'pointermove' && e.pointerType === 'touch' && !e.buttons) return;
    const r = this.canvas.getBoundingClientRect(), x = (e.clientX - r.left) / r.width * 450, y = (e.clientY - r.top) / r.height * this.renderer.height;
    for (const arena of arenas) if (arena.g) { arena.manual = 1.5; arena.g.move(x, y); }
  }
  async start(options) {
    const token = ++this.token; Object.assign(this, { options, g: null, samples: new Float64Array(241), sampleCount: 0, manual: 0, t: 0, bot: null });
    const { hero, weapon, scene, stage, card, mode, power, gap } = options;
    const old = this.old; await (old ? oldArt : art).ensureGameplay({ stage, hero, challenge: false }); if (token !== this.token) return;
    const r = this.renderer; r.resize(); r.cutin = r.declareCut = r.breakFx = null; r.warnBanner = 0;
    const onEvent = e => { r.feedback(e.type, e); if (sound?.side === this.side) sound.director.event(e); };
    const g = new (old ? OldGame : Game)({ hero, weapon, stage, mode, height: r.height, seed: 41, onEvent });
    if (old) g.lasers = [];
    g.costumeIndex = -1; g.startStage(stage, scene === 'wave' ? 0 : 2); g.power = power;
    const home = g.height - 150; g.player.x = g.player.targetX = 225; g.player.y = g.player.targetY = home;
    if (scene === 'wave') this.bot = createDodgeBot();
    else if (scene === 'crowd') { g.phase = 'boss'; for (const [x, dy] of [[85, 300], [155, 370], [225, 320], [295, 390], [365, 310]]) g.spawnEnemy(x, home - dy, { hp: 1e9, r: 22, speed: 0, fire: 1e9, image: 0 }); }
    else {
      g.spawnBoss(); g.phase = 'boss'; g.boss.x = 225; g.boss.y = 150; if (!old) g.boss.cardHp = g.boss.cardHp.map(() => 1e9);
      if (scene === 'card') { if (!old) g.declareCard(card); this.bot = createDodgeBot(); }
      else { g.bossAttack = () => {}; g.boss.invuln = 0; g.boss.y = Math.max(100, home - gap); }
      g.boss.hp = g.boss.maxHp = 1e9;
    }
    this.home = home; this.g = g;
  }
  step(dt) {
    const g = this.g; if (!g) return; const { scene, power, stage } = this.options;
    this.t += dt; g.power = power; g.player.lives = 3; g.finished = false;
    if (['clear', 'quiz', 'defeat', 'victory'].includes(g.phase)) { g.startStage(stage, 0); this.sampleCount = 0; }
    if (scene !== 'card' && scene !== 'wave') g.player.invincible = Math.max(g.player.invincible, .05);
    if (scene === 'sway' && g.boss) g.boss.x = 225 + Math.sin(this.t * 1.3) * 130;
    if (this.manual > 0) this.manual -= dt; else if (this.bot) this.bot(g); else g.move(225, this.home);
    if (g.boss && scene === 'card') {
      // Keep the fight on the chosen card (the old game chose its pattern by remaining health).
      if (this.old) g.boss.hp = g.boss.maxHp * [1, .6, .3][this.options.card];
      else if (g.boss.cardTime + dt >= (g.spell.time ?? SPELL_TIME)) { g.declareCard(this.options.card); g.boss.hp = g.boss.maxHp = 1e9; }
      else g.boss.hp = g.boss.maxHp;
    }
    g.update(dt);
    this.samples[this.sampleCount++ % this.samples.length] = g.stats.damage;
  }
  get dps() {
    if (this.sampleCount < 30) return null;
    const end = this.sampleCount - 1, start = Math.max(0, end - 240);
    const samples = this.samples;
    return (samples[end % samples.length] - samples[start % samples.length]) * 60 / (end - start);
  }
  bomb() { if (!this.g) return; this.g.bombs = Math.max(1, this.g.bombs); this.g.bomb(); }
}

// ---------------------------------------------------------------- duel tab
const weaponOptions = key => data.heroes.map((h, i) => `<optgroup label="${esc(h.name)}${h.hidden ? ' (숨은 캐릭터)' : ''}">${h.weapons.map((w, j) => `<option value="${i}-${j}"${key === `${i}-${j}` ? ' selected' : ''}>${esc(h.name)} · ${esc(w.name)}</option>`).join('')}</optgroup>`).join('');
const options = (list, current) => list.map(([v, n]) => `<option value="${v}"${v === current ? ' selected' : ''}>${esc(n)}</option>`).join('');
const speedOptions = () => options([.25, .5, 1, 2].map(v => [v, `${v}배`]), state.speed);

function sideHtml(side) {
  return `<div class="side"><h2><i class="chip" style="background:var(--${side.toLowerCase()})"></i>${side}</h2><select data-pick="${side}" aria-label="${side} 공격 고르기">${weaponOptions(state[side])}</select><canvas data-side="${side}"></canvas><div class="live"><span>지금 DPS</span><b data-dps="${side}">–</b></div><div class="motion" data-motion="${side}"></div></div>`;
}
function buildDuel() {
  $('duel').innerHTML = `<div class="controls"><label>상황<select id="scene">${options(SCENES, state.scene)}</select></label>
    <label>파워<select id="power">${options([1, 2, 3, 4, 5].map(p => [p, p]), state.power)}</select></label>
    <label id="gap-label">거리<select id="gap">${options([[100, '가까이'], [260, '중간'], [450, '멀리']], state.gap)}</select></label>
    <label>빠르기<select id="speed">${speedOptions()}</select></label>
    <button class="btn primary" id="ult">필살기 쓰기</button><button class="btn" id="restart">다시 시작</button><button class="btn" id="swap">A와 B 바꾸기</button></div>
    <div class="duel">${sideHtml('A')}${sideHtml('B')}</div><p class="note">화면을 끌면 두 캐릭터가 함께 움직여요. ‘보스 탄막 속’과 ‘일반 구간’에서는 봇이 알아서 피합니다.</p>
    <div id="duel-data"></div>`;
  arenas = [...$('duel').querySelectorAll('canvas')].map(c => new Arena(c, 'duel', c.dataset.side));
  $('duel').querySelectorAll('[data-pick]').forEach(el => { el.onchange = () => { state[el.dataset.pick] = el.value; startDuel(); }; });
  for (const [id, parse] of [['scene', String], ['power', Number], ['gap', Number]]) $(id).onchange = e => { state[id] = parse(e.target.value); startDuel(); };
  $('speed').onchange = e => { state.speed = Number(e.target.value); };
  $('restart').onclick = startDuel; $('swap').onclick = () => { [state.A, state.B] = [state.B, state.A]; buildDuel(); };
  $('ult').onclick = () => arenas.forEach(a => a.bomb());
  startDuel();
}
function startDuel() {
  $('gap-label').hidden = !['still', 'sway'].includes(state.scene);
  for (const a of arenas) {
    const w = byKey(state[a.side]), card = state.scene === 'card';
    a.start({ hero: w.hero, weapon: w.weapon, power: state.power, scene: state.scene, stage: card ? 5 : 0, card: 1, mode: 'normal', gap: state.gap });
    document.querySelector(`[data-motion="${a.side}"]`).innerHTML = `<p><b>${esc(w.tag)}</b> ${esc(weaponEffects[w.id] || w.text)}</p><p><b>특성 · ${esc(w.h.trait.name)}</b> ${esc(w.h.trait.text)}</p><p><b>필살기 · ${esc(w.h.bombName)}</b> ${esc(w.h.bombText)}</p>`;
  }
  drawComparison();
}
function drawComparison() {
  const A = byKey(state.A), B = byKey(state.B), name = w => `${w.h.name} · ${w.name}`;
  const rows = METRICS.map(([, label, help, get, low]) => {
    const max = Math.max(...WEAPONS.map(w => get(w) ?? 0), .001), va = get(A), vb = get(B);
    const bar = (v, other, color) => `<div class="bar${v != null && other != null && v !== other && (low ? v < other : v > other) ? ' win' : ''}"><i style="width:${Math.max(.5, (v || 0) / max * 72)}%;background:var(--${color})"></i><b>${num(v)}</b></div>`;
    return `<div class="metric" data-tip="${esc(`${label}: ${help} — A ${num(va)}, B ${num(vb)}`)}"><div>${label}${low ? ' <small>(낮을수록 좋음)</small>' : ''}</div><div class="bars">${bar(va, vb, 'a')}${bar(vb, va, 'b')}</div></div>`;
  }).join('');
  const stat = (label, fn) => `<tr><td>${label}</td><td>${fn(A)}</td><td>${fn(B)}</td></tr>`;
  $('duel-data').innerHTML = `<div class="two"><section class="card"><h3>측정값</h3><p>막대 길이는 공격 18종 가운데 가장 큰 값을 기준으로 합니다.</p><div class="legend"><span><i class="chip" style="background:var(--a)"></i>A ${esc(name(A))}</span><span><i class="chip" style="background:var(--b)"></i>B ${esc(name(B))}</span></div>${rows}</section>
    <div><section class="card"><h3>파워에 따른 DPS (거리 260)</h3><div class="legend"><span><i class="chip" style="background:var(--a)"></i>A ${esc(A.name)}</span><span><i class="chip" style="background:var(--b)"></i>B ${esc(B.name)}</span></div>${powerChart(A, B)}</section>
    <section class="card"><h3>캐릭터 기본값</h3><table class="plain"><thead><tr><th></th><th>A ${esc(A.h.name)}</th><th>B ${esc(B.h.name)}</th></tr></thead><tbody>
    ${stat('맞는 크기(반경)', w => w.h.radius)}${stat('따라오는 속도', w => num(w.h.speed))}${stat('파워업에 필요한 P', w => `${w.h.powerNeed}개`)}${stat('시작 생명 / 최대', w => `${w.h.lives} / ${w.h.maxLife}`)}${stat('시작 봄', w => w.h.bombs)}${stat('필살기 시간', w => `${w.h.ultimate.duration}초`)}${stat('필살기 무적', w => `${w.h.ultimate.invuln}초`)}
    </tbody></table></section></div></div><p class="note">측정 조건: 유물 없음, 보통 난이도, 파워 3(파워 그래프 제외), 초당 60번 계산. 실전 값은 봇이 탄막 세 종류를 ${data.seeds.length}번씩 30초 버틴 평균입니다. 근접 공격인 어쌔신과 멈춰 버린 내일은 봇이 보스 가까이 올라가서 싸운 값입니다.</p>`;
}
function powerChart(A, B) {
  const W = 400, H = 190, L = 42, R = 24, T = 10, B0 = 26, max = Math.ceil(Math.max(...WEAPONS.flatMap(w => w.power)) / 200) * 200, x = i => L + (W - L - R) * i / 4, y = v => T + (H - T - B0) * (1 - v / max);
  const line = (w, c) => `<path d="${w.power.map((v, i) => `${i ? 'L' : 'M'}${x(i).toFixed(1)} ${y(v).toFixed(1)}`).join('')}" fill="none" stroke="var(--${c})" stroke-width="2"/>${w.power.map((v, i) => `<circle cx="${x(i).toFixed(1)}" cy="${y(v).toFixed(1)}" r="4.5" fill="var(--${c})" stroke="var(--panel)" stroke-width="2"/>`).join('')}`;
  return `<svg viewBox="0 0 ${W} ${H}" width="100%" role="img" aria-label="파워별 초당 피해 비교">${[0, .5, 1].map(k => `<line x1="${L}" x2="${W - R}" y1="${y(max * k)}" y2="${y(max * k)}" stroke="#ffffff14"/><text x="${L - 8}" y="${y(max * k) + 4}" text-anchor="end">${num(max * k)}</text>`).join('')}${[0, 1, 2, 3, 4].map(i => `<text x="${x(i)}" y="${H - 6}" text-anchor="middle">파워 ${i + 1}</text>`).join('')}${line(A, 'a')}${line(B, 'b')}${[0, 1, 2, 3, 4].map(i => `<rect x="${x(i) - 40}" y="0" width="80" height="${H}" fill="transparent" data-tip="파워 ${i + 1}: A ${num(A.power[i])}, B ${num(B.power[i])}"/>`).join('')}</svg>`;
}

// ---------------------------------------------------------------- table tab
function buildTable() {
  const sort = METRICS.find(c => c[0] === state.sort) || METRICS[0];
  const rows = [...WEAPONS].sort((a, b) => ((sort[3](a) ?? -1) - (sort[3](b) ?? -1)) * (state.desc ? -1 : 1));
  const maxOf = Object.fromEntries(METRICS.map(([id, , , get]) => [id, Math.max(...WEAPONS.map(w => get(w) ?? 0), .001)]));
  const head = METRICS.map(([id, label, help]) => `<th scope="col"${state.sort === id ? ` aria-sort="${state.desc ? 'descending' : 'ascending'}"` : ''} data-tip="${esc(help)}"><button data-sort="${id}">${label}${state.sort === id ? (state.desc ? ' ▼' : ' ▲') : ''}</button></th>`).join('');
  const body = rows.map(w => `<tr><td>${esc(w.name)}<small>${esc(w.h.name)} · ${esc(w.tag)}</small></td>${METRICS.map(([id, , , get]) => `<td><div class="cell"><span>${num(get(w))}</span><i style="width:${Math.max(1, (get(w) || 0) / maxOf[id] * 100)}%"></i></div></td>`).join('')}<td class="text">${esc(weaponEffects[w.id] || w.text)}</td></tr>`).join('');
  $('table').innerHTML = `<p class="note" style="margin:0 0 10px">제목을 누르면 그 값으로 정렬합니다. 파워 3, 유물 없음 기준입니다.</p><div class="scroll"><table><thead><tr><th scope="col">공격</th>${head}<th scope="col" style="text-align:left">움직임</th></tr></thead><tbody>${body}</tbody></table></div>`;
  $('table').querySelectorAll('[data-sort]').forEach(b => { b.onclick = () => { if (state.sort === b.dataset.sort) state.desc = !state.desc; else { state.sort = b.dataset.sort; state.desc = true; } const s = $('table').querySelector('.scroll').scrollLeft; buildTable(); $('table').querySelector('.scroll').scrollLeft = s; }; });
}

// ---------------------------------------------------------------- boss tab
function buildBoss() {
  $('boss').innerHTML = `<div class="controls"><label>보스<select id="b-stage">${options(DUNGEONS.map(d => [d.id, `${d.boss} (${d.name})`]), state.stage)}</select></label><label>난이도<select id="b-mode">${options(DIFFICULTIES.map(d => [d.id, d.name]), state.mode)}</select></label><label>캐릭터<select id="b-hero">${weaponOptions(state.bossHero)}</select></label><label>빠르기<select id="b-speed">${speedOptions()}</select></label><button class="btn primary" id="b-ult">필살기 쓰기</button><button class="btn" id="b-restart">다시 시작</button></div>
    <div class="boss"><div><canvas></canvas><p class="note">화면을 끌면 직접 피할 수 있고, 손을 떼면 봇이 피합니다.</p></div><div id="b-info"></div></div>`;
  const a = new Arena($('boss').querySelector('canvas'), 'boss', ''); arenas = [a];
  const start = () => {
    const w = byKey(state.bossHero);
    a.start({ hero: w.hero, weapon: w.weapon, power: state.power, scene: 'card', stage: state.stage, card: state.card, mode: state.mode });
    $('b-info').innerHTML = `<section class="card" style="margin-top:0"><h3>${esc(DUNGEONS[state.stage].boss)}의 스펠카드</h3><div class="controls" style="margin-top:8px">${SPELLS[state.stage].map((c, i) => `<button class="btn${i === state.card ? ' primary' : ''}" data-card="${i}">${i + 1}. ${esc(c.name)}</button>`).join('')}</div>${SPELLS[state.stage].map((c, i) => `<p style="margin:10px 0"><b>${esc(c.sign)} 「${esc(c.name)}」</b><br>“${esc(c.declare)}”<br>${esc(spellMotions[state.stage]?.[i])}<br><span style="color:var(--ink3)">제한 ${c.time ?? SPELL_TIME}초 · 보통 난이도 체력 ${num(bossCardHp(state.stage, i))}</span></p>`).join('')}</section>`;
    $('b-info').querySelectorAll('[data-card]').forEach(b => { b.onclick = () => { state.card = Number(b.dataset.card); start(); }; });
  };
  $('b-stage').onchange = e => { state.stage = Number(e.target.value); state.card = 0; start(); };
  $('b-mode').onchange = e => { state.mode = e.target.value; start(); };
  $('b-hero').onchange = e => { state.bossHero = e.target.value; start(); };
  $('b-speed').onchange = e => { state.speed = Number(e.target.value); };
  $('b-restart').onclick = start; $('b-ult').onclick = () => a.bomb();
  start();
}

// ---------------------------------------------------------------- before / after tab
const CHANGES = [
  ['위험 표시', '배경에 묻히는 옅은 띠와 얇은 점선이었어요.', '빗금이 찬 경고판이 차오르고, 다 차는 순간 터져요. 광선은 터지기 전에 가는 선으로 길을 먼저 그려요.'],
  ['보스', '체력이 줄면 탄을 쏘는 방식만 조용히 바뀌었어요.', '보스마다 이름 있는 스펠카드 3장을 선언해요. 카드마다 피하는 법이 달라요.'],
  ['공격', '날아가는 모양이 비슷하고 숫자 차이가 컸어요.', '별은 뒤로 튀었다가 날아가고, 시곗바늘은 멈췄다가 되돌아오고, 그림자는 적에게 뛰어들어요.'],
  ['타격감', '맞은 적이 잠깐 하얘질 뿐, 맞는 소리나 밀림이 없었어요.', '맞은 적이 밀리고 번쩍여요. 큰 적이 쓰러질 때는 화면이 멈칫하고 파편과 피해 숫자가 튀어요.'],
  ['캐릭터', '공격 두 가지와 수치가 차이의 거의 전부였어요.', '캐릭터마다 고유 특성이 하나씩 있고, 필살기마다 컷인과 움직임이 달라요.'],
  ['음악', '여린 멜로디와 저음이 작은 소리로 이어졌어요.', '드럼·베이스·멜로디가 있는 곡이 스테이지와 보스마다 따로 나와요.']
];
async function buildCompare() {
  $('compare').innerHTML = `<div class="controls"><label>장면<select id="c-scene">${options([['card', '보스 탄막'], ['wave', '일반 구간'], ['still', '공격과 필살기']], state.cmpScene)}</select></label><label>던전<select id="c-stage">${options(DUNGEONS.map(d => [d.id, `${d.boss} (${d.name})`]), state.cmpStage)}</select></label><label id="c-card-label">단계<select id="c-card">${options([0, 1, 2].map(i => [i, `${i + 1}단계`]), state.cmpCard)}</select></label><label>캐릭터<select id="c-hero">${weaponOptions(state.cmpHero)}</select></label><label>빠르기<select id="c-speed">${speedOptions()}</select></label><button class="btn primary" id="c-ult">필살기 쓰기</button><button class="btn" id="c-restart">다시 시작</button></div>
    <div class="controls"><span style="color:var(--ink2);font-size:13px">소리</span><button class="btn" data-sound="old">이전 소리 듣기</button><button class="btn" data-sound="new">이후 소리 듣기</button><button class="btn" data-sound="">끄기</button></div>
    <div class="duel"><div class="side"><h2>이전</h2><canvas data-side="old"></canvas><div class="motion" id="c-old"></div></div><div class="side"><h2>이후</h2><canvas data-side="new"></canvas><div class="motion" id="c-new"></div></div></div>
    <section class="card"><h3>무엇이 달라졌나</h3><table class="plain"><thead><tr><th style="text-align:left"></th><th style="text-align:left">이전</th><th style="text-align:left">이후</th></tr></thead><tbody>${CHANGES.map(r => `<tr><td style="white-space:nowrap">${r[0]}</td><td style="text-align:left">${r[1]}</td><td style="text-align:left">${r[2]}</td></tr>`).join('')}</tbody></table></section>`;
  oldArt ||= await loadOldArt(); if (state.tab !== 'compare') return;
  arenas = [...$('compare').querySelectorAll('canvas')].map(c => new Arena(c, 'compare', c.dataset.side, c.dataset.side === 'old'));
  const start = () => {
    const w = byKey(state.cmpHero), stage = state.cmpStage; $('c-card-label').hidden = state.cmpScene !== 'card';
    for (const a of arenas) a.start({ hero: w.hero, weapon: w.weapon, power: state.power, scene: state.cmpScene, stage, card: state.cmpCard, mode: 'normal', gap: 380 });
    const card = SPELLS[stage][state.cmpCard];
    $('c-old').textContent = state.cmpScene === 'card' ? OLD_DUNGEONS.length && oldPattern(stage, state.cmpCard) : ''; $('c-new').innerHTML = state.cmpScene === 'card' ? `<b>${esc(card.sign)} 「${esc(card.name)}」</b> ${esc(spellMotions[stage]?.[state.cmpCard])}` : '';
    if (sound) tune();
  };
  for (const [id, key, parse] of [['c-scene', 'cmpScene', String], ['c-stage', 'cmpStage', Number], ['c-card', 'cmpCard', Number], ['c-hero', 'cmpHero', String], ['c-speed', 'speed', Number]]) $(id).onchange = e => { state[key] = parse(e.target.value); if (id !== 'c-speed') start(); };
  $('c-restart').onclick = start; $('c-ult').onclick = () => arenas.forEach(a => a.bomb());
  $('compare').querySelectorAll('[data-sound]').forEach(b => { b.onclick = () => listen(b.dataset.sound); });
  start();
}
const oldPattern = (stage, card) => { const g = new OldGame({ stage }); return g.stage.pattern?.[card] || ''; };
const directors = {};
function tune() {
  const d = OLD_DUNGEONS[state.cmpStage]; sound.director.boss = state.cmpScene === 'card';
  sound.director.stage = sound.side === 'old' ? Math.min(6, d?.specialType ?? state.cmpStage) : state.cmpStage;
}
function listen(side) {
  if (sound) { sound.director.pause(); sound = null; }
  document.querySelectorAll('[data-sound]').forEach(b => b.classList.toggle('primary', !!side && b.dataset.sound === side));
  if (!side) return;
  sound = { side, director: directors[side] ||= side === 'old' ? new OldAudio() : new AudioDirector() }; tune(); sound.director.start();
}

// ---------------------------------------------------------------- shell
function show(tab) {
  state.tab = tab; arenas = []; listen('');
  for (const id of ['duel', 'table', 'boss', 'compare']) { $(id).hidden = id !== tab; if (id !== tab) $(id).innerHTML = ''; }
  document.querySelectorAll('[data-tab]').forEach(b => b.setAttribute('aria-selected', String(b.dataset.tab === tab)));
  ({ duel: buildDuel, table: buildTable, boss: buildBoss, compare: buildCompare })[tab]();
}
const tip = $('tip');
addEventListener('pointermove', e => {
  const el = e.target.closest?.('[data-tip]'); tip.classList.toggle('on', !!el); if (!el) return;
  tip.textContent = el.dataset.tip; tip.style.left = Math.min(innerWidth - 295, e.clientX + 14) + 'px'; tip.style.top = Math.min(innerHeight - 80, e.clientY + 16) + 'px';
});
document.addEventListener('visibilitychange', () => { if (document.hidden) listen(''); });
addEventListener('resize', () => arenas.forEach(a => a.renderer.resize()));
let last = performance.now(), acc = 0, meter = 0;
function frame(now) {
  const dt = Math.min(.05, (now - last) / 1000); last = now; acc += dt * state.speed; let n = 0;
  while (acc >= 1 / 60 && n++ < 8) { for (const a of arenas) a.step(1 / 60); acc -= 1 / 60; }
  if (n >= 8) acc = 0;
  for (const a of arenas) if (a.g) a.renderer.render(a.g, dt * state.speed);
  if ((meter += dt) > .2) { meter = 0; for (const a of arenas) { const el = document.querySelector(`[data-dps="${a.side}"]`); if (el) { const value = a.dps === null ? '–' : Math.round(a.dps).toLocaleString(); if (el.textContent !== value) el.textContent = value; } } }
  requestAnimationFrame(frame);
}
globalThis.lab = { state, show, get arenas() { return arenas; }, step: s => { for (let i = 0; i < s * 60; i++) for (const a of arenas) a.step(1 / 60); for (const a of arenas) if (a.g) a.renderer.render(a.g, 1 / 60); } };
(async () => {
  try { art = await loadArt(); } catch (error) { $('loading').textContent = `그림을 불러오지 못했어요: ${error.message}`; return; }
  $('loading').hidden = true; document.querySelectorAll('[data-tab]').forEach(b => { b.onclick = () => show(b.dataset.tab); });
  show('duel'); requestAnimationFrame(frame);
})();
