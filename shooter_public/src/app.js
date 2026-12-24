// The flow of the public edition: title → flight → what it gave → the next flight, one tap at a time.
// Input, HUD and frame loop follow the original's app.js; the combat is base/ and is not changed here.
import { HEROES, DUNGEONS, clamp } from '../base/content.js';
import { COSTUMES, COLLECTIBLE_ARTIFACTS, costumeForHero } from '../base/meta.js';
import { icon } from '../base/icons.js';
import { SPELL_TIME } from '../base/spells.js';
import { powerNeeded, spellBonus } from '../base/engine.js';
import { Renderer, loadArt } from '../base/render.js';
import { AudioDirector } from '../base/audio.js';
import { RELEASE } from './release.js';
import { PublicGame, rested } from './game.js';
import { SAVE_KEY, JOURNEY, CHALLENGE, LEVELS, readSave, settle, nextFlight, dungeonOpen, challengeOpen, eventOpen, eventWon, eventLeft, currentEvent, journeyCount, cleared, guardians, guardianSource, lossesAt, rewardsOf, canDress, buyCostume } from './campaign.js';
import { Menus, popup, levelName } from './menus.js';
import { createCounts, createNotes, createRanking } from './online.js';
import { minutesBand, flightsBand, waitBand } from './online-schema.js';
import { esc, iga, eul, clock } from './words.js';

const $ = id => document.getElementById(id);
const app = $('app'), screen = $('screen'), titleScreen = $('title'), modal = $('modal'), hud = $('hud'), world = $('world'), coach = $('coach');
const audio = new AudioDirector();
const calmMotion = () => matchMedia('(prefers-reduced-motion: reduce)').matches;

// ---------- save ----------
let saved, storageAvailable = true;
try { saved = readSave(JSON.parse(localStorage.getItem(SAVE_KEY) || '{}')); }
catch { saved = readSave({}); storageAvailable = false; }
const profile = saved.profile, settings = saved.settings;
audio.enabled = settings.sound !== false;
let hero = guardians(profile).includes(settings.hero) ? settings.hero : 0, weapon = settings.weapon === 1 ? 1 : 0;
let target = nextFlight(profile);
function save() {
  saved.settings = { ...settings, hero, weapon, sound: audio.enabled };
  if (!storageAvailable) return false;
  try { localStorage.setItem(SAVE_KEY, JSON.stringify(saved)); return true; } catch { storageAvailable = false; counts.count('trouble', { code: 'save_unavailable' }); return false; }
}

// ---------- play counts: no name, no device, no address (docs/WEB_RELEASE.md) ----------
const counts = createCounts();
const opened = Date.now();
const stepsSeen = new Set(Array.isArray(settings.steps) ? settings.steps : []);
function step(name) { if (stepsSeen.has(name)) return; stepsSeen.add(name); settings.steps = [...stepsSeen]; save(); counts.count('step', { step: name }); }
// Where the player is now: the dungeon, the stage and whether the boss is there.
const spot = () => game && flight ? { place: placeOf(flight.target), stage: game.room + 1, boss: !!game.boss } : { place: 'none', stage: 0, boss: false };
const placeOf = t => t.challenge ? 'challenge' : DUNGEONS[t.dungeon].event ? 'event' : String(t.dungeon);

let art, renderer, menus, game = null, flight = null, paused = false, raf = 0, last = 0, accumulator = 0, hudTimer = 0, loadingArt = false, launching = 0;
let spellBannerTimer = 0, announcementTimer = 0, toastTimer = 0, pointer = null, keys = new Set(), frameSamples = [], sampleIndex = 0;
let where = 'title', blindFrames = 0, frameError = null, runCount = 0, after = null;

const costumeIndex = who => { const costume = costumeForHero(profile, who); return costume ? COSTUMES.findIndex(item => item.id === costume.id) : -1; };
const heroArt = who => menus.heroArt(who);
function bombDetails(who, active = false) {
  const has = id => active && game ? game.artifacts.has(id) : profile.equipped.includes(id);
  if (has('holyflame')) return { bomb: '홀리플레임', bombInfo: '모든 적에게 기본 피해 20000 · 무적 2초. 남은 봄을 모두 쓰고 화력과 모은 P가 처음으로 돌아가요.' };
  return has('sun') ? { bomb: '코로나', bombInfo: '황금의 태양이 모든 적에게 피해를 줘요. 지속시간과 무적시간은 1초예요.' } : HEROES[who];
}

// ---------- small pieces ----------
function toast(text) { clearTimeout(toastTimer); $('toast').textContent = text; $('toast').classList.add('visible'); toastTimer = setTimeout(() => $('toast').classList.remove('visible'), 1900); }
function announce(eyebrow, title, copy = '', duration = 2400, kind = '') {
  clearTimeout(announcementTimer); const el = $('announcement');
  el.innerHTML = `${eyebrow ? `<small>${eyebrow}</small>` : ''}<h2>${title}</h2>${copy ? `<p>${copy}</p>` : ''}`;
  el.className = `visible ${kind}`; announcementTimer = setTimeout(() => el.classList.remove('visible'), duration);
}
function hideAnnouncement() { clearTimeout(announcementTimer); $('announcement').className = ''; }
let modalOpener = null, guardTimer = 0;
// guard: a window that opens under a moving thumb ignores the first taps.
function setModal(html, { menuKind = '', compact = false, guard = false } = {}) {
  const entering = menuKind && (modal.hidden || modal.dataset.menuKind !== menuKind);
  if (modal.hidden) modalOpener = document.activeElement;
  modal.classList.toggle('menu-modal', !!menuKind); modal.dataset.menuKind = menuKind;
  const classes = menuKind ? ` menu-panel ${menuKind}-panel${compact ? ' compact-panel' : ''}${entering ? ' menu-enter' : ''}` : '';
  modal.innerHTML = `<section class="panel${classes}" role="dialog" aria-modal="true" tabindex="-1">${html}</section>`;
  modal.hidden = false; const panel = modal.querySelector('.panel');
  clearTimeout(guardTimer);
  if (guard) { panel.inert = true; guardTimer = setTimeout(() => { panel.inert = false; panel.focus({ preventScroll: true }); }, 380); } else panel.focus({ preventScroll: true });
  coach.className = ''; holdBack();
}
function closeModal() {
  if (modal.hidden) return;
  clearTimeout(guardTimer); modal.hidden = true; modal.innerHTML = ''; modal.classList.remove('menu-modal'); delete modal.dataset.menuKind;
  if (modalOpener?.isConnected) modalOpener.focus({ preventScroll: true }); modalOpener = null;
}
modal.addEventListener('keydown', event => {
  if (event.key === 'Escape') { const dismiss = modal.querySelector('[data-dismiss]'); if (dismiss) { event.preventDefault(); event.stopPropagation(); dismiss.click(); } return; }
  if (event.key !== 'Tab') return;
  const controls = [...modal.querySelectorAll('button:not(:disabled),input:not(:disabled),textarea,[tabindex="0"]')].filter(el => el.getClientRects().length), first = controls[0], end = controls.at(-1); if (!first) return;
  if (event.shiftKey && (document.activeElement === first || document.activeElement === modal.querySelector('.panel'))) { event.preventDefault(); end.focus(); }
  else if (!event.shiftKey && document.activeElement === end) { event.preventDefault(); first.focus(); }
});
// The phone's back gesture closes what is open instead of leaving. A second one leaves: nobody is held here.
let backHeld = false;
function holdBack() { if (backHeld) return; try { history.pushState({ astral: true }, ''); backHeld = true; } catch { /* some embedded pages refuse; the gesture then leaves as usual */ } }
window.addEventListener('popstate', () => {
  if (!backHeld) return; backHeld = false;
  if (!modal.hidden) { const dismiss = modal.querySelector('[data-dismiss]'); if (dismiss) dismiss.click(); return; }
  if (game && !paused && !game.finished) pauseGame();
});
function syncSound() { document.querySelectorAll('.sound-toggle').forEach(b => { b.innerHTML = icon(audio.enabled ? 'soundOn' : 'soundOff'); b.setAttribute('aria-label', audio.enabled ? '소리 끄기' : '소리 켜기'); b.setAttribute('aria-pressed', String(audio.enabled)); }); }
function bindSounds() { document.querySelectorAll('.sound-toggle').forEach(b => { b.onclick = () => { audio.setEnabled(!audio.enabled); if (audio.enabled && !paused) audio.start(); save(); syncSound(); }; }); syncSound(); }
function syncFullscreen() { const b = $('fullscreen'); if (!b) return; const on = !!document.fullscreenElement; b.innerHTML = icon(on ? 'shrink' : 'expand'); b.setAttribute('aria-label', on ? '전체화면 나가기' : '전체화면'); }
async function toggleFullscreen() {
  try {
    if (document.fullscreenElement) await document.exitFullscreen();
    else if (document.documentElement.requestFullscreen) await document.documentElement.requestFullscreen({ navigationUI: 'hide' }).catch(() => document.documentElement.requestFullscreen());
    else toast('이 브라우저는 전체화면이 안 돼요. 홈 화면에 추가하면 넓게 볼 수 있어요.');
  } catch { toast('전체화면으로 바꾸지 못했어요.'); }
  syncFullscreen();
}
document.addEventListener('fullscreenchange', syncFullscreen);
function stopFlight() { cancelAnimationFrame(raf); game = null; flight = null; paused = false; keys.clear(); pointer = null; bombPointerId = null; audio.boss = false; coach.className = ''; $('bomb').classList.remove('calling'); clearTimeout(spellBannerTimer); $('spell-banner').className = ''; hideAnnouncement(); hud.hidden = true; world.style.display = 'none'; }
const nameOf = t => t.challenge ? '일곱 하늘' : DUNGEONS[t.dungeon].name;
const pictureOf = t => art.urls.worlds[t.challenge ? CHALLENGE : t.dungeon];

// ---------- title: the first thing anyone sees. One button. ----------
function showTitle() {
  stopFlight(); closeModal(); screen.hidden = true; titleScreen.hidden = false; where = 'title';
  const going = saved.flight;
  app.style.setProperty('--accent', HEROES[0].color); $('ambient').style.backgroundImage = `url("${art.urls.worlds[0]}")`;
  titleScreen.style.setProperty('--sky-art', `url("${art.urls.worlds[0]}")`);
  titleScreen.innerHTML = `<div class="title-sky"></div><div class="title-top"><button class="round-button sound-toggle" aria-label="소리 끄기"></button></div>
    <img class="title-boss" src="${art.urls.bosses[1]}" alt=""><img class="title-ally left" src="${art.urls.heroes[1]}" alt=""><img class="title-ally right" src="${art.urls.heroes[2]}" alt=""><div class="title-shots" aria-hidden="true"><i></i><i></i><i></i></div><img class="title-hero" src="${art.urls.heroes[0]}" alt="루미">
    <div class="title-name"><h1>${RELEASE.title.name}</h1><p>${RELEASE.title.sub}</p></div>
    <div class="title-start"><button class="launch" id="title-start"><span>${going ? '이어서 하기' : '바로 시작'}</span>${icon('next')}</button><p>꾹 누르고 움직이면 돼요. 공격은 알아서 나가요.</p></div>`;
  $('title-start').onclick = () => { audio.start(); if (saved.flight) resumeSaved(); else launch({ dungeon: 0, level: 'normal', challenge: false }, { entry: 'first' }); };
  bindSounds();
}

// ---------- home ----------
const TRAIT_LINES = HEROES.map(h => h.trait.text), stack = (id, texts) => `<span class="live" id="${id}"></span>${texts.map(t => `<span class="sizer" aria-hidden="true">${t}</span>`).join('')}`;
function buildHome() {
  screen.innerHTML = `<section class="sortie home">
    <div class="sortie-top"><img class="stage-ghost" id="stage-ghost" alt="">
      <header class="masthead"><div class="wallets"><span class="pill"><span class="sr-only">꿈의결정 </span><img src="${art.urls.shopItems[0]}" alt=""><b id="wallet-shards"></b></span></div><div class="masthead-actions"><button class="round-button" id="records" aria-label="기록">${icon('trophy')}</button><button class="round-button" id="fullscreen" aria-label="전체화면"></button><button class="round-button" id="help" aria-label="플레이 방법">${icon('question')}</button><button class="round-button sound-toggle" aria-label="소리 끄기"></button></div></header>
      <button class="hero-portrait" id="wardrobe-hotspot"><span class="hero-float"><img class="hero-large" id="hero-large"></span></button>
      <div class="hero-heading"><span class="hero-title" id="hero-title"></span><h1 id="hero-name"></h1><p class="hero-quote stack">${stack('hero-quote', HEROES.map(h => h.quote))}</p></div>
      <div class="hero-trait"><b><small>특성</small><span id="trait-name"></span></b><span class="stack">${stack('trait-text', TRAIT_LINES)}</span></div>
    </div>
    <div class="sortie-controls">
      <nav class="journey" aria-label="던전">${[...JOURNEY, CHALLENGE].map(id => `<button data-sky="${id}" style="--node:url('${art.urls.worlds[id]}')"><i></i><b></b></button>`).join('')}</nav>
      <nav class="roster long" aria-label="캐릭터 선택">${HEROES.map((h, i) => `<button data-hero="${i}" style="--tone:${h.color}"><img alt=""><i class="lock" hidden>${icon('lock')}</i><span></span></button>`).join('')}</nav>
      <div class="weapons" role="group" aria-label="공격 스타일">${[0, 1].map(i => `<button class="weapon-card" data-weapon="${i}"><strong></strong><small></small></button>`).join('')}</div>
      <p class="weapon-description stack">${stack('weapon-text', HEROES.flatMap(h => h.weapons.map(w => w.description)))}</p>
      <nav class="route" aria-label="출격 준비"><button id="equipment">${icon('relic')}<b>유물함</b><small id="route-relics"></small><i class="badge" id="ticket-badge" hidden></i></button><button id="wardrobe-open">${icon('hanger')}<b>의상실</b><small id="route-costumes"></small><i class="badge" id="costume-badge" hidden>!</i></button><button id="event-open">${icon('star')}<b>이벤트</b><small id="route-event"></small><i class="badge" id="event-badge" hidden>!</i></button></nav>
      <button class="resume-strip" id="resume-flight" hidden></button>
      <div class="depart"><button class="destination" id="dungeons"><small id="route-mode"></small><b id="route-name"></b><em id="route-best"></em>${icon('swap')}</button><button class="launch" id="launch"><span>출격</span>${icon('next')}</button></div>
    </div></section>`;
  screen.querySelectorAll('[data-hero]').forEach(b => b.onclick = () => {
    const i = Number(b.dataset.hero);
    if (!guardians(profile).includes(i)) { const from = guardianSource(i); return toast(from ? from.level === 'hard' ? `어려움으로 ${eul(DUNGEONS[from.dungeon].name)} 깨면 만나요` : `${eul(DUNGEONS[from.dungeon].name)} 깨면 만나요` : '아직 만나지 못했어요'); }
    if (hero !== i) { hero = i; weapon = 0; } save(); showHome();
  });
  screen.querySelectorAll('[data-weapon]').forEach(b => b.onclick = () => { weapon = Number(b.dataset.weapon); save(); showHome(); });
  $('dungeons').onclick = () => { where = 'menu'; menus.dungeons(target, next => { target = next; showHome(); }); };
  screen.querySelectorAll('[data-sky]').forEach(b => b.onclick = () => {
    const id = Number(b.dataset.sky), level = target.level;
    if (id === CHALLENGE ? !challengeOpen(profile) : !dungeonOpen(profile, id)) return toast(id === CHALLENGE ? '던전 여섯 개를 깨면 열려요' : '앞 던전을 깨면 열려요');
    target = id === CHALLENGE ? { dungeon: 0, level, challenge: true } : { dungeon: id, level: dungeonOpen(profile, id, level) ? level : 'normal', challenge: false }; showHome();
  });
  $('equipment').onclick = () => { if (profile.tickets) menus.draw({ next: showHome, home: showHome }); else menus.equipment(showHome); };
  $('wardrobe-hotspot').onclick = $('wardrobe-open').onclick = () => menus.wardrobe(showHome, hero);
  $('event-open').onclick = () => { if (!eventOpen(profile)) return toast(`던전 ${RELEASE.event.unlockAfter}개를 깨면 열려요`); target = { dungeon: currentEvent().id, level: eventWon(profile, 'normal') && cleared(profile, 'normal', JOURNEY.at(-1)) && !eventWon(profile, 'hard') ? 'hard' : 'normal', challenge: false }; showHome(); };
  $('records').onclick = () => menus.records(showHome); $('help').onclick = showHelp; $('fullscreen').onclick = toggleFullscreen;
  $('resume-flight').onclick = () => { audio.start(); resumeSaved(); };
  $('launch').onclick = () => { audio.start(); launch(target, { entry: 'home' }); };
}
const write = (id, text) => { const el = $(id); if (el.textContent !== text) el.textContent = text; };
const setSource = (img, src) => { if (img.getAttribute('src') !== src) img.src = src; };
const press = (b, on, name) => { b.classList.toggle(name, on); b.setAttribute('aria-pressed', String(on)); };
function showHome() {
  noteNext('home'); stopFlight(); closeModal(); titleScreen.hidden = true; screen.hidden = false; where = 'home';
  if (!screen.firstElementChild) buildHome();
  if (!target.challenge && DUNGEONS[target.dungeon].event) target = { ...target, dungeon: currentEvent().id };
  if (target.challenge ? !challengeOpen(profile) : !dungeonOpen(profile, target.dungeon, target.level)) target = nextFlight(profile);
  const h = HEROES[hero], here = guardians(profile), source = heroArt(hero), large = $('hero-large'), arriving = large.dataset.face && large.dataset.face !== source;
  app.style.setProperty('--accent', h.color); $('ambient').style.backgroundImage = `url("${pictureOf(target)}")`;
  large.dataset.face = source; setSource(large, source); setSource($('stage-ghost'), source); large.alt = h.name;
  if (arriving && !calmMotion()) { large.getAnimations().forEach(a => a.cancel()); large.animate([{ opacity: 0, transform: 'translateX(34px)' }, { opacity: 1, transform: 'none' }], { duration: 190, easing: 'cubic-bezier(.16,.9,.3,1)' }); }
  $('wardrobe-hotspot').setAttribute('aria-label', `${h.name} 의상실 열기`);
  write('hero-title', h.title); write('hero-name', h.name); write('hero-quote', h.quote); write('trait-name', h.trait.name); write('trait-text', h.trait.text);
  screen.querySelector('.home').classList.toggle('long-name', h.name.length > 4);
  screen.querySelectorAll('[data-hero]').forEach(b => {
    const i = Number(b.dataset.hero), open = here.includes(i), shown = open || !HEROES[i].hidden;
    press(b, i === hero, 'active'); b.classList.toggle('locked', !open); b.querySelector('.lock').hidden = open;
    b.querySelector('span:last-child').textContent = shown ? HEROES[i].name : '???'; b.classList.toggle('small-name', shown && HEROES[i].name.length > 4); setSource(b.querySelector('img'), heroArt(i));
    b.setAttribute('aria-label', open ? `${HEROES[i].name} 선택` : `${shown ? HEROES[i].name : '숨겨진 수호자'} · 아직 만나지 못했어요`);
  });
  screen.querySelector(`[data-hero="${hero}"]`).scrollIntoView({ block: 'nearest', inline: 'nearest' });
  screen.querySelectorAll('[data-weapon]').forEach((b, i) => { press(b, i === weapon, 'selected'); b.firstChild.textContent = h.weapons[i].name; b.lastChild.textContent = h.weapons[i].tag; });
  write('weapon-text', h.weapons[weapon].description);
  write('wallet-shards', profile.shards.toLocaleString()); write('route-relics', profile.tickets ? '지금 뽑기' : `모은 유물 ${profile.owned.length}`);
  write('ticket-badge', String(profile.tickets)); $('ticket-badge').hidden = !profile.tickets;
  const costumesLeft = COSTUMES.length - profile.costumesOwned.length, dressable = canDress(profile);
  write('route-costumes', !costumesLeft ? '다 모았어요' : dressable ? '새 옷 뽑기' : `결정 ${profile.shards}/${RELEASE.costumeCost}`); $('costume-badge').hidden = !dressable;
  const event = eventOpen(profile), fresh = event && !eventWon(profile, 'normal');
  $('event-open').hidden = !RELEASE.event.enabled; $('event-open').classList.toggle('shut', !event); $('event-badge').hidden = !fresh;
  write('route-event', !event ? '잠겨 있어요' : `${eventLeft()}분 남음`);
  const ahead = JOURNEY.find(id => !cleared(profile, target.level, id));
  screen.querySelectorAll('[data-sky]').forEach(b => {
    const id = Number(b.dataset.sky), star = id === CHALLENGE, open = star ? challengeOpen(profile) : dungeonOpen(profile, id), rank = star ? '' : profile.clears[target.level][id]?.rank ?? '';
    press(b, star ? target.challenge : !target.challenge && target.dungeon === id, 'active'); b.classList.toggle('shut', !open); b.classList.toggle('done', !!rank || star && !!profile.challenge[target.level]?.done); b.classList.toggle('ahead', id === ahead && open);
    b.querySelector('i').innerHTML = !open ? icon('lock') : star ? icon('star') : rank; b.querySelector('b').textContent = star ? '챌린지' : String(id + 1);
    b.setAttribute('aria-label', `${star ? '챌린지' : `던전 ${id + 1} ${DUNGEONS[id].name}`}${!open ? ' · 잠김' : rank ? ` · ${rank}랭크` : ''}`);
  });
  const strip = $('resume-flight'), going = saved.flight; strip.hidden = !going; screen.querySelector('.home').classList.toggle('resuming', !!going);
  if (going) strip.innerHTML = `<span><b>하던 판 이어서 하기</b><small>${esc(nameOf(going))} ${flightStage(going)} · ${HEROES[going.hero].name}</small></span>${icon('next')}`;
  const reward = rewardsOf(profile, target), destination = $('dungeons'); destination.classList.toggle('challenge-route', target.challenge); destination.style.setProperty('--route-art', `url("${pictureOf(target)}")`);
  write('route-mode', `${target.challenge ? '챌린지' : DUNGEONS[target.dungeon].event ? '이벤트' : `던전 ${target.dungeon + 1}`} · ${levelName(target.level)}`); write('route-name', nameOf(target));
  const best = target.challenge ? profile.challenge[target.level]?.score : profile.clears[target.level][target.dungeon]?.score;
  write('route-best', reward.guardian !== null ? `${iga(HEROES[reward.guardian].name)} 기다려요` : reward.tickets ? `이기면 유물 ${reward.tickets}개` : `최고 ${Number(best || 0).toLocaleString()}`);
  save(); bindSounds(); syncFullscreen(); void art.ensureStage(target.challenge ? 0 : target.dungeon).catch(() => {});
}
const flightStage = f => f.challenge ? `${f.entry.stage * 3 + f.entry.room + 1}/21` : `${f.entry.room + 1}/3`;
function showHelp() {
  const bomb = bombDetails(hero), h = HEROES[hero], row = (name, title, text) => `<div><em>${icon(name)}</em><span><b>${title}</b>${text}</span></div>`;
  const back = game ? pauseWindow : () => closeModal();
  setModal(popup({ title: '플레이 방법', body: `<div class="help-list">${row('finger', '아무 데나 꾹 누르고 움직이기', '손가락이 움직인 만큼 따라와요. 공격은 알아서 나가요.')}${row('core', '가운데 작은 빛만 지켜요', '머리와 옷은 맞아도 괜찮아요. 탄을 아슬아슬하게 스치면 점수가 올라요.')}${row('bloom', `봄 · ${bomb.bomb}`, bomb.bombInfo)}${row('star', `특성 · ${h.trait.name}`, h.trait.text)}${row('power', '화력 올리기', `P를 ${powerNeeded(hero, profile.equipped.includes('dew'))}개 모을 때마다 세져요. 화면 위쪽으로 가면 보물이 날아와요.`)}${row('trophy', '보스 퍼펙트', '한 페이즈를 시간 안에, 한 번도 안 맞고 넘기면 보너스 점수를 받아요. 봄은 써도 돼요.')}${row('heart', '지면 더 세져요', `같은 던전에 다시 도전할 때마다 공격력이 ${Math.round(RELEASE.cheer.attack * 100)}% 올라요. 챌린지에서는 안 올라요.`)}</div>
    <p class="tiny-note">키보드: 방향키나 WASD로 이동, Shift로 천천히, Space로 봄, Esc로 일시정지</p>`,
    actions: `<button class="secondary" id="help-note">후기 남기기</button><button class="primary" id="help-done" data-dismiss>알겠어요</button>` }));
  $('help-done').onclick = back; $('help-note').onclick = () => menus.note(back);
}

// ---------- taking off ----------
function resumeSaved() {
  const f = saved.flight; if (!f) return showHome();
  // The challenge is a score: coming back to one costs its free revival.
  const entry = f.challenge ? { ...f.entry, revives: Math.max(1, f.entry.revives) } : f.entry;
  launch({ dungeon: f.dungeon, level: f.level, challenge: f.challenge }, { entry: 'resume', from: { ...f, entry } });
}
async function launch(to, { entry = 'next', from = null } = {}) {
  if (loadingArt) return; loadingArt = true;
  const ticket = ++launching;
  noteNext({ checkpoint: 'checkpoint', again: 'again' }[entry] ?? (to.challenge ? 'challenge' : DUNGEONS[to.dungeon].event ? 'event' : 'next'));
  if (!to.challenge && DUNGEONS[to.dungeon].event && !from) to = { ...to, dungeon: currentEvent().id };
  const who = from?.hero ?? hero, arms = from?.weapon ?? weapon, stage = from ? from.entry.stage : to.challenge ? 0 : to.dungeon, costume = costumeIndex(who);
  const loading = $('loading'), slow = setTimeout(() => { loading.querySelector('p').textContent = '하늘로 날아가는 중'; loading.hidden = false; }, titleScreen.hidden ? 0 : 120);
  try { await art.ensureGameplay({ stage, hero: who, challenge: to.challenge && stage < 6, costumeIndex: costume }); }
  catch { counts.count('trouble', { code: 'art_failed' }); if (ticket === launching) { loadingArt = false; clearTimeout(slow); loading.hidden = true; toast('그림을 불러오지 못했어요. 인터넷을 확인하고 다시 눌러 주세요.'); } return; }
  clearTimeout(slow); loading.hidden = true; loadingArt = false;
  stopFlight(); closeModal(); audio.start(); where = 'flight';
  target = to; if (!from) { hero = who; weapon = arms; }
  titleScreen.hidden = true; screen.hidden = true; hud.hidden = false; world.style.display = 'block'; renderer.resize();
  last = 0; accumulator = 0; frameSamples = []; sampleIndex = 0; blindFrames = 0;
  const losses = to.challenge ? 0 : lossesAt(profile, to.level, to.dungeon), artifacts = from?.artifacts ?? profile.equipped.filter(id => profile.owned.includes(id));
  const setup = { hero: who, weapon: arms, stage: to.challenge ? 0 : to.dungeon, challenge: to.challenge, artifacts, height: renderer.height, difficulty: to.level, losses };
  flight = { target: to, hero: who, weapon: arms, artifacts, setup, started: from?.started ? new Date(from.started) : new Date(), rooms: 0, seconds: 0, revived: false, entry: null, first: profile.flights === 0 && !from && to.dungeon === 0 && !to.challenge };
  renderer.prewarm(onEvent => { const g = new PublicGame({ ...setup, stage, losses: 0, seed: 7, onEvent }); g.costumeIndex = costume; return g; }, JSON.stringify([who, arms, stage, costume, [...artifacts].sort()]));
  game = new PublicGame({ ...setup, seed: 1471 + ++runCount + profile.flights * 31, checkpoint: from?.entry ?? null, onEvent: handleEvent });
  game.costumeIndex = costume; flight.before = game.realTime;
  $('weapon-label').textContent = HEROES[who].weapons[arms].name; $('bomb-label').textContent = bombDetails(who).bomb;
  app.style.setProperty('--accent', HEROES[who].color);
  step(profile.flights ? 'second_flight' : 'first_flight'); if (to.challenge) step('challenge'); else if (DUNGEONS[to.dungeon].event) step('event'); if (to.level === 'hard') step('hard');
  counts.count('flight_start', { place: placeOf(to), level: to.level, hero: who, entry });
  keepFlight(); startCoach(); holdBack(); renderHud(); bindSounds(); raf = requestAnimationFrame(frame);
}
// At every stage door the flight is written down, so a phone call or a closed tab costs one stage at most.
function keepFlight() {
  if (!game?.entry || flight.entry === game.entry) return;
  flight.entry = game.entry;
  saved.flight = { dungeon: flight.target.dungeon, level: flight.target.level, challenge: flight.target.challenge, hero: flight.hero, weapon: flight.weapon, artifacts: flight.artifacts, started: flight.started.toISOString(), entry: game.entry };
  save();
}

// ---------- the first flight's guide: words over the sky, never a layer over the buttons ----------
function startCoach() { coach.className = ''; if (!flight.first) return; flight.coach = { stage: 'move', moved: 0, time: 0, x: game.player.x, y: game.player.y }; }
function coachSay(kind, html) { coach.innerHTML = html; coach.className = `visible ${kind}`; }
function updateCoach(delta) {
  const c = flight?.coach; if (!c || !game) return;
  c.time += delta; c.moved += Math.hypot(game.player.x - c.x, game.player.y - c.y); c.x = game.player.x; c.y = game.player.y;
  const on = coach.classList.contains('visible');
  if (c.stage === 'move') {
    if (!on && c.time > .5) coachSay('move', `<span class="coach-hand">${icon('finger')}</span><b>꾹 누르고 움직여 보세요</b>`);
    if (c.moved > 130) { step('first_move'); coach.className = ''; c.stage = 'core'; c.time = 0; }
  } else if (c.stage === 'core') {
    if (!on && c.time > 1.6 && game.bullets.length) { coachSay('core', '<b>가운데 작은 빛만 안 맞으면 돼요</b>'); c.shown = c.time; }
    if (c.shown && c.time - c.shown > 3.6) { coach.className = ''; c.stage = 'bomb'; c.time = 0; c.shown = 0; }
  } else if (c.stage === 'bomb') {
    const danger = game.bullets.length > 26 || game.player.lives < game.maxLife || game.phase === 'boss';
    if (!on && !c.shown && danger && game.bombs > 0 && c.time > 2.5) { coachSay('bomb', '<b>위험하면 이거 눌러요!</b>'); $('bomb').classList.add('calling'); c.shown = c.time; }
    if (c.shown && (game.bombTime > 0 || c.time - c.shown > 7)) { coach.className = ''; $('bomb').classList.remove('calling'); flight.coach = null; }
  }
}

// ---------- in flight ----------
function handleEvent(event) {
  audio.event(event); renderer?.feedback(event.type, event);
  if (event.type === 'stage') {
    audio.stage = event.stage; audio.boss = false;
    $('stage-label').textContent = `${DUNGEONS[event.stage].name} · ${event.room + 1}/3`;
    $('ambient').style.backgroundImage = `url("${art.urls.worlds[event.stage]}")`;
    announce(`스테이지 ${event.room + 1}/3`, DUNGEONS[event.stage].rooms[event.room], '', 1700);
  }
  if (event.type === 'warning') { audio.boss = true; step('first_boss'); announce('보스 등장', DUNGEONS[game.stageIndex].boss, game.stage.intro, 2700, 'warning'); }
  if (event.type === 'spellDeclare') declareSpell(event);
  if (event.type === 'bomb') announce('', event.holyflame ? '홀리플레임' : event.corona ? '코로나' : HEROES[event.hero].bomb, '', 1150, 'bomb-announcement');
  buzz(event);
  if (event.type === 'powerup') toast(`화력 ${event.power}`);
  if (event.type === 'heal') toast('생명 회복');
  if (event.type === 'bossDefeated') { audio.boss = false; announce('보스 격파', '하늘을 되찾았어요', game.stage.outro, 3000); }
  if (event.type === 'sentinel') announce('중간 보스', event.name, '관문을 지키는 수호자예요.', 2000, 'warning');
  if (event.type === 'roomClear') { flight.rooms++; step('first_stage'); if (game.room < 2) announce(`스테이지 ${game.room + 1}/3`, '스테이지 클리어', '', 1700); }
  // Windows open after the engine has finished this moment, never in the middle of it.
  const now = game, later = run => setTimeout(() => { if (game === now) run(); }, 0);
  if (event.type === 'quiz') later(betweenStages);
  if (event.type === 'defeat') later(offerRevive);
  if (event.type === 'victory') later(() => finish(true));
}
function declareSpell(event) {
  const el = $('spell-banner'); clearTimeout(spellBannerTimer); hideAnnouncement();
  el.innerHTML = `<small>${event.phase + 1 === event.total && event.total > 1 ? '마지막 페이즈' : `페이즈 ${event.phase + 1}`}</small><strong>${event.name}</strong>${event.declare ? `<em>${event.declare}</em>` : ''}`;
  el.style.setProperty('--spell', event.color || '#ffffff'); el.className = ''; void el.offsetWidth; el.className = 'visible';
  spellBannerTimer = setTimeout(() => { el.className = ''; }, 1900);
}
const BUZZ = { hurt: [70, 40, 110], bomb: [35], spellBreak: [20, 30, 20], bossDefeated: [60, 50, 60, 50, 140], sentinelDefeated: [40, 30, 60] };
function buzz(event) {
  const pattern = event.type === 'kill' && (event.elite || event.miniboss) ? [18] : BUZZ[event.type];
  if (pattern && audio.enabled && typeof navigator.vibrate === 'function') try { navigator.vibrate(pattern); } catch { /* not every browser allows it */ }
}
const scoreFormat = new Intl.NumberFormat();
const setText = (id, value) => { const el = $(id); if (el.textContent !== value) el.textContent = value; return el; };
const setProp = (id, key, value) => { const el = $(id); if (el[key] !== value) el[key] = value; };
const setStyle = (id, key, value) => { const style = $(id).style; if (style[key] !== value) style[key] = value; };
const setClass = (el, name, on) => { if (el.classList.contains(name) !== on) el.classList.toggle(name, on); };
const pips = (id, value, length, draw) => { const el = $(id); if (el.dataset.value !== value) { el.dataset.value = value; el.innerHTML = Array.from({ length }, (_, i) => draw(i)).join(''); } return el; };
function renderHud() {
  if (!game) return;
  setText('bomb-label', bombDetails(game.heroIndex, true).bomb); setText('score', String(Math.round(game.score)).padStart(6, '0'));
  const lives = `${game.player.lives}/${game.maxLife}`; pips('lives', lives, game.maxLife, i => `<span class="${i < game.player.lives ? '' : 'empty'}"></span>`).setAttribute('aria-label', `생명 ${lives}`);
  pips('power', String(game.power), 5, i => `<i class="${i < game.power ? 'on' : ''}"></i>`);
  setProp('barrier-status', 'hidden', !game.player.barrier); setText('barrier-status', game.player.barrier ? '보호막' : '');
  const holding = game.phase === 'wave' && game.room === 0 && game.time >= game.stage.duration && game.enemies.some(e => e.hp > 0 && !e.boss && (e.elite || e.miniboss));
  setProp('hold-note', 'hidden', !holding);
  setText('bomb-count', String(game.bombs)); setProp('bomb', 'disabled', game.bombTime > 0 || (game.bombs <= 0 && !(game.artifacts.has('mask') && game.player.lives > 1 && game.maskUses < 3)) || !['wave', 'boss', 'warning'].includes(game.phase));
  setStyle('combo-hud', 'opacity', game.combo > 1 ? '1' : '0'); setText('combo', `${game.combo}콤보`); setText('multiplier', `점수 ×${game.multiplier}`);
  setStyle('combo-meter', 'transform', `scaleX(${Math.max(0, game.comboTime / game.comboDuration)})`);
  const bossVisible = ['warning', 'boss'].includes(game.phase) && game.boss, card = bossVisible ? game.stageSpells[Math.max(0, game.bossPattern)] : null;
  setText('pattern-name', card?.name || ''); setText('spell-sign', card ? `페이즈 ${Math.max(0, game.bossPattern) + 1}/${game.stageSpells.length}` : '');
  setProp('boss-hud', 'hidden', !bossVisible); setClass(hud, 'boss', !!bossVisible);
  if (!bossVisible) return;
  const b = game.boss, left = game.stageSpells.length - Math.max(0, game.bossPattern), limit = card.time ?? SPELL_TIME, remaining = b.card >= 0 ? Math.max(0, limit - (b.started ? b.cardTime : 0)) : limit;
  setText('boss-name', game.stage.boss); pips('boss-stars', `${left}/${game.stageSpells.length}`, game.stageSpells.length, i => `<i class="${i < left ? 'on' : ''}"></i>`);
  setClass(setText('boss-phase', remaining.toFixed(remaining < 10 ? 1 : 0).padStart(2, '0')), 'urgent', b.card >= 0 && remaining < 10);
  const width = `${Math.max(0, b.hp / b.maxHp) * 100}%`; setStyle('boss-health', 'width', width); setStyle('boss-trail', 'width', width);
  const bonus = $('spell-bonus');
  if (b.card < 0) setText('spell-bonus', '');
  else if (b.spellFailed) { setText('spell-bonus', '퍼펙트 실패'); setClass(bonus, 'failed', true); }
  else { setText('spell-bonus', `퍼펙트 +${scoreFormat.format(spellBonus(game.stageIndex, remaining))}`); setClass(bonus, 'failed', false); }
}
const BLIND_LIMIT = 3;
function frame(now) {
  if (!game || paused) return;
  const delta = last ? Math.min((now - last) / 1000, .1) : 1 / 60; last = now;
  if (delta > 0) { frameSamples[sampleIndex] = delta; sampleIndex = (sampleIndex + 1) % 120; }
  if (keys.size && !game.finished && game.phase !== 'quiz') {
    const x = Number(keys.has('ArrowRight') || keys.has('d')) - Number(keys.has('ArrowLeft') || keys.has('a')), y = Number(keys.has('ArrowDown') || keys.has('s')) - Number(keys.has('ArrowUp') || keys.has('w'));
    const speedScale = Math.max(200, (game.hero.speed || 1250) + game.loadout.speed) / (game.hero.speed || 1250), rate = (keys.has('Shift') ? 160 : 390) * speedScale, norm = x && y ? Math.SQRT1_2 : 1;
    game.move(game.player.x + x * rate * delta * norm, game.player.y + y * rate * delta * norm);
  }
  // Nobody should be hit by something they cannot see: when a threat stays undrawn the flight stops and says so.
  try {
    accumulator += delta; let ticks = 0;
    while (accumulator >= 1 / 60 && ticks++ < 5) { game.update(1 / 60); accumulator -= 1 / 60; }
    if (ticks >= 5) accumulator = 0;
    audio.setFrozen?.(game.timeStop > 0);
    blindFrames = renderer.render(game, delta) ? 0 : blindFrames + 1;
    hudTimer += delta; if (hudTimer >= .085) { renderHud(); hudTimer = 0; }
    if (flight?.coach) updateCoach(delta);
  } catch (error) {
    if (frameError !== error.message) { frameError = error.message; console.error(error); }
    blindFrames = BLIND_LIMIT;
  }
  if (blindFrames >= BLIND_LIMIT) { blindFrames = 0; counts.count('trouble', { code: 'draw_failed' }); pauseGame('blind'); }
  renderer.observeFrame(delta);
  if (!paused && !game.finished && game.phase !== 'quiz') raf = requestAnimationFrame(frame);
}
function pauseGame(reason) {
  if (!game || game.finished || game.phase === 'quiz' || paused) return;
  paused = true; cancelAnimationFrame(raf); audio.pause(); keys.clear(); pointer = null; bombPointerId = null; hideAnnouncement(); $('bomb').classList.remove('calling'); pauseWindow(reason);
}
function pauseWindow(reason) {
  setModal(popup({ chip: `${game.stage.name} · 스테이지 ${game.room + 1}/3`, title: reason === 'blind' ? '잠깐 멈췄어요' : '일시정지', body: `<p class="intro-copy">${reason === 'blind' ? '화면을 제대로 그리지 못했어요. 계속해도 또 멈추면 나갔다가 다시 들어와 주세요.' : '나가도 이번 스테이지부터 이어서 할 수 있어요.'}</p>`,
    actions: '<button class="primary wide" id="resume">계속하기</button><button class="secondary" id="pause-artifacts">내 유물</button><button class="secondary" id="pause-help">플레이 방법</button><button class="secondary" id="restart">처음부터</button><button class="secondary" id="return">나가기</button>' }));
  $('resume').onclick = resumeGame; $('pause-artifacts').onclick = () => menus.runArtifacts(game, pauseWindow); $('pause-help').onclick = showHelp;
  $('restart').onclick = () => { endCount('quit'); void launch(flight.target, { entry: 'again' }); };
  $('return').onclick = () => { endCount('quit'); if (firstTimer()) showTitle(); else showHome(); };
}
const firstTimer = () => !profile.flights && !journeyCount(profile);
function resumeGame() {
  if (!game || !paused) return; paused = false; closeModal(); audio.start(); last = 0; accumulator = 0; holdBack();
  // A thumb needs a moment to land again.
  if (!game.challenge) game.player.invincible = Math.max(game.player.invincible, .9);
  raf = requestAnimationFrame(frame);
}
function continueFlight() { closeModal(); audio.start(); keepFlight(); renderHud(); where = 'flight'; last = 0; accumulator = 0; keys.clear(); pointer = null; bombPointerId = null; holdBack(); raf = requestAnimationFrame(frame); }

// ---------- between two stages ----------
function whatIsNext() {
  const stage = game.room === 2 ? game.stageIndex + 1 : game.stageIndex, room = game.room === 2 ? 0 : game.room + 1, d = DUNGEONS[stage];
  return room === 2 ? `<div class="ahead boss-ahead"><img src="${art.urls.bosses[stage]}" alt=""><span><small>마지막 스테이지</small><b>보스 ${d.boss}</b></span></div>` : `<div class="ahead"><span><small>다음은 ${game.room === 2 ? d.name : `스테이지 ${room + 1}/3`}</small><b>${d.rooms[room]}</b></span></div>`;
}
function betweenStages() {
  hideAnnouncement(); keys.clear(); pointer = null; bombPointerId = null; coach.className = ''; cancelAnimationFrame(raf);
  const last = game.room === 2, ending = last && (!game.challenge || game.stageIndex >= CHALLENGE);
  if (ending) { game.proceed(); return; } // 'victory' follows
  const relics = game.challenge ? last ? game.relicChoices(3) : [] : game.relicChoices(), recover = relics.length ? game.challenge ? 'none' : 'both' : 'one';
  where = 'pick';
  menus.pick(game, { chip: `스테이지 ${game.room + 1}/3 클리어`, relics, recover, ahead: whatIsNext(), done: choice => {
    if (relics.includes(choice)) game.gainRelic(choice); else if (choice === 'recover') game.recover(); else if (choice === 'life') game.player.lives = Math.min(game.maxLife, game.player.lives + 1); else if (choice === 'bomb') game.bombs = Math.min(game.maxBombs, game.bombs + 1);
    counts.count('pick', { kind: relics.includes(choice) ? 'relic' : ['recover', 'life', 'bomb'].includes(choice) ? choice : 'recover' });
    const go = () => { game.proceed(); if (!game.finished) continueFlight(); };
    if (game.challenge && last) void enterSky(game.stageIndex + 1, go); else go();
  } });
}
async function enterSky(stage, go) {
  const now = game;
  try { await art.ensureStage(stage); } catch {
    if (game !== now) return;
    setModal(popup({ title: '그림을 불러오지 못했어요', body: '<p class="intro-copy">인터넷을 확인하고 다시 눌러 주세요. 여기까지는 저장돼 있어요.</p>', actions: '<button class="secondary" id="load-leave">나가기</button><button class="primary" id="load-retry">다시 해 보기</button>' }));
    $('load-retry').onclick = () => { closeModal(); void enterSky(stage, go); }; $('load-leave').onclick = showHome; return;
  }
  if (game === now) go();
}
function offerRevive() {
  hideAnnouncement(); coach.className = ''; $('bomb').classList.remove('calling'); where = 'revive';
  if (game.reviveRemaining <= 0) return finish(false);
  const all = !game.challenge && game.artifacts.has('resurgence'), bombs = !game.challenge && game.artifacts.has('miracle');
  setModal(popup({ title: '아직 안 끝났어요!', body: `<div class="revive"><img src="${heroArt(flight.hero)}" alt=""><p class="intro-copy">${game.loadout.revives > 1 ? `이번 판에 ${game.reviveRemaining}번 더` : '한 판에 한 번은'} 그 자리에서 다시 일어날 수 있어요.<br>생명 ${all ? game.maxLife : Math.min(2, game.maxLife)}개${bombs ? '와 봄 5개' : ''}를 채워 드려요.${all || bombs ? ' 화력도 최대예요.' : ''}</p></div>`, actions: '<button class="secondary" id="revive-decline">그만하기</button><button class="primary" id="revive">다시 일어나기</button>' }), { guard: true });
  $('revive').onclick = () => { if (game.revive(true)) { flight.revived = true; continueFlight(); } };
  $('revive-decline').onclick = () => { game.revive(false); finish(false); };
}

// ---------- the end of a flight, and the reason for the next one ----------
const rankWords = { S: 'S', A: 'A', B: 'B' };
function progressBar() {
  // How far this flight came, drawn as one road with the boss at its end.
  const boss = game.boss && ['boss', 'warning', 'defeat'].includes(game.phase) || game.boss?.hp > 0, spells = game.stageSpells?.length || 1;
  const bossLeft = boss && game.boss ? clamp(((spells - 1 - Math.max(0, game.bossPattern)) + game.boss.hp / game.boss.maxHp) / spells, 0, 1) : null;
  const inRoom = bossLeft === null ? clamp(game.time / Math.max(1, game.stage.duration), 0, 1) * (game.room === 2 ? .4 : 1) : .4 + .6 * (1 - bossLeft);
  return { bossLeft, part: clamp((game.room + inRoom) / 3, 0, 1) };
}
function endCount(result) {
  if (!flight || flight.counted) return; flight.counted = true;
  counts.count('flight_end', { place: placeOf(flight.target), level: flight.target.level, result, stage: game.room + 1, boss: game.boss && result !== 'win' ? clamp(Math.max(0, game.bossPattern) + 1, 0, 3) : 0, minutes: minutesBand(game.realTime - flight.before), cheer: game.cheer.step, revived: flight.revived });
}
// What the player does after a result, and how long it took them: the place where people leave.
function noteNext(next) { if (!after) return; const a = after; after = null; counts.count('after_flight', { place: a.place, result: a.result, gift: a.gift, next, wait: waitBand((Date.now() - a.at) / 1000) }); }
function finish(won) {
  hideAnnouncement(); cancelAnimationFrame(raf); coach.className = ''; where = 'result';
  const g = game, f = flight, t = f.target, sky = g.stageIndex * 3 + g.room + 1, road = won ? null : progressBar(), entry = f.entry;
  if (!f.result) {
    f.result = settle(profile, { won, level: t.level, dungeon: t.challenge ? g.stageIndex : t.dungeon, challenge: t.challenge, rooms: f.rooms, rank: g.rank, score: g.score, sky, hero: f.hero, weapon: f.weapon, seconds: g.realTime - f.before, fell: g.boss ? 'b' : String(g.room + 1), started: f.started });
    saved.flight = null; save(); endCount(won ? 'win' : 'loss');
    if (won && !t.challenge) { step('first_clear'); const n = journeyCount(profile); for (let i = 2; i <= n; i++) step(`sky_${i}`); } if (won && t.challenge) step('challenge_done');
    after = { place: placeOf(t), result: won ? 'win' : 'loss', gift: f.result.ended ? 'ending' : f.result.guardian !== null ? 'guardian' : f.result.tickets ? 'relics' : f.result.record ? 'record' : 'none', at: Date.now() };
    counts.flush();
    if (t.challenge && f.result.record) void menus.sendRecord(t.level).then(rank => { if (rank) toast(`지금 ${rank}위예요!`); });
  }
  const r = f.result, next = nextFlight(profile); app.style.setProperty('--accent', HEROES[f.hero].color);
  if (won) void art.ensureStage(next.challenge ? 0 : next.dungeon).catch(() => {});
  const portrait = `<div class="meet">${r.record ? '<em class="sticker">최고 기록!</em>' : ''}<img class="result-hero" src="${heroArt(f.hero)}" alt="${esc(HEROES[f.hero].name)}">${won ? `<div class="rank-badge">랭크<b>${rankWords[g.rank]}</b></div>` : ''}</div>`;
  const stats = items => `<div class="result-grid">${items.map(([name, value]) => `<div><small>${name}</small><b>${value}</b></div>`).join('')}</div>`;
  const kept = r.shards ? `<span class="gift"><img src="${art.urls.shopItems[0]}" alt="">꿈의결정 +${r.shards}</span>` : '';
  const chip = `${t.challenge ? '챌린지' : DUNGEONS[t.dungeon].name} · ${levelName(t.level)}`, noSave = storageAvailable ? '' : '<p class="save-note">이 환경에서는 기록이 저장되지 않아요. 창을 닫기 전까지는 계속할 수 있어요.</p>';
  if (won) {
    const gifts = `<div class="gifts">${r.guardian !== null ? `<span class="gift guardian"><img src="${art.urls.heroes[r.guardian]}" alt="">${iga(HEROES[r.guardian].name)} 왔어요!</span>` : ''}${r.tickets ? `<span class="gift"><img src="${art.urls.shopItems[1]}" alt="">유물 ${r.tickets}개</span>` : ''}${r.slot ? `<span class="gift">${icon('relic')}유물 칸 +1</span>` : ''}${kept}${r.event ? `<span class="gift event">${icon('star')}한 시간 이벤트가 열렸어요</span>` : ''}</div>`;
    const label = r.guardian !== null ? '새 수호자 만나기' : profile.tickets ? `유물 ${profile.tickets}개 한 번에 뽑기` : r.ended ? '계속' : `다음 · ${nameOf(next)}`;
    setModal(popup({ chip, title: t.challenge ? '일곱 하늘을 끝까지 날았어요!' : '던전 클리어!', tone: 'good', body: `<div class="result">${portrait}<div class="result-score">${Math.round(g.score).toLocaleString()}</div>${stats(t.challenge ? [['최고 콤보', g.bestCombo], ['유물', `${g.artifacts.size}개`], ['퍼펙트', g.stats.spellsCaptured]] : [['최고 콤보', g.bestCombo], ['스침', g.graze], ['퍼펙트', g.stats.spellsCaptured]])}${gifts}${noSave}</div>`,
      actions: `<button class="primary wide" id="onward">${label}</button><button class="secondary" id="again">한 번 더</button><button class="secondary" id="to-home">출격 준비로</button>` }), { guard: true });
    $('onward').onclick = onward; $('again').onclick = () => launch(t, { entry: 'again' }); $('to-home').onclick = leaveResult; return;
  }
  const near = road.bossLeft !== null && road.bossLeft < .34, title = near ? '진짜 조금 남았어요!' : road.bossLeft !== null ? '보스까지 갔어요' : g.room ? '여기까지 왔어요' : '다시 해 볼까요?';
  const bar = `<div class="road"><i style="width:${(road.part * 100).toFixed(1)}%"></i>${[1, 2].map(n => `<b style="left:${n * 33.33}%"></b>`).join('')}<img src="${art.urls.bosses[g.stageIndex]}" alt=""><span>${road.bossLeft !== null ? `보스 체력 ${Math.max(1, Math.round(road.bossLeft * 100))}% 남음` : `스테이지 ${g.room + 1}/3`}</span></div>`;
  if (t.challenge) {
    setModal(popup({ chip, title: r.record ? '새 기록이에요!' : '여기까지 날았어요', tone: r.record ? 'good' : 'bad', body: `<div class="result">${portrait}<div class="result-score">${Math.round(g.score).toLocaleString()}</div>${stats([['도착', `${sky}/21`], ['유물', `${g.artifacts.size}개`], ['퍼펙트', g.stats.spellsCaptured]])}<div class="gifts">${kept}</div>${r.record ? '' : `<p class="intro-copy">최고 기록까지 ${Math.max(0, (profile.challenge[t.level]?.score || 0) - Math.round(g.score)).toLocaleString()}점 남았어요.</p>`}${noSave}</div>`,
      actions: '<button class="primary wide" id="again">다시 도전</button><button class="secondary" id="to-records">기록 보기</button><button class="secondary" id="to-home">출격 준비로</button>' }), { guard: true });
    $('again').onclick = () => launch(t, { entry: 'again' }); $('to-records').onclick = () => menus.records(leaveResult, t.level); $('to-home').onclick = leaveResult; return;
  }
  const cheer = r.cheer ? `<p class="cheer"><b>별의 응원 ${icon('star').repeat(r.cheer)}</b>다음 판은 공격력이 ${Math.round(r.cheer * RELEASE.cheer.attack * 100)}% 세져요${r.cheer >= RELEASE.cheer.lifeEvery ? `. 생명도 ${Math.min(RELEASE.cheer.maxLives, Math.floor(r.cheer / RELEASE.cheer.lifeEvery))} 늘어요` : ''}.</p>` : '';
  // The door of the stage where the hero fell stays open, also after the page is closed.
  const fallen = RELEASE.run.checkpoint && entry && entry.room > 0;
  const standUp = (who, arms) => ({ dungeon: t.dungeon, level: t.level, challenge: false, hero: who, weapon: arms, artifacts: f.artifacts, started: f.started.toISOString(), entry: rested(entry, { ...f.setup, hero: who, weapon: arms, losses: lossesAt(profile, t.level, t.dungeon) }) });
  if (fallen) { saved.flight = standUp(f.hero, f.weapon); save(); }
  const again = (who, arms) => { hero = who; weapon = arms; save(); void launch(t, fallen ? { entry: 'checkpoint', from: standUp(who, arms) } : { entry: 'again' }); };
  const retry = fallen ? `스테이지 ${entry.room + 1}부터 다시` : '다시 도전';
  setModal(popup({ chip, title, tone: 'bad', body: `<div class="result lost">${portrait}${bar}${cheer}<div class="gifts">${kept}</div>${noSave}</div>`,
    actions: `<button class="primary wide" id="retry">${retry}</button><button class="secondary" id="swap">${guardians(profile).length > 1 ? '수호자 바꾸기' : '공격 바꾸기'}</button><button class="secondary" id="to-home">나가기</button>` }), { guard: true });
  // Whoever stops after falling twice in one place knows best what is wrong. Asked once, and only when it can be sent.
  const goodbye = () => { if (!menus.notes.enabled || profile.asked || r.cheer < 2) return leaveResult(); profile.asked = true; save(); menus.note(leaveResult); };
  $('retry').onclick = () => again(f.hero, f.weapon); $('to-home').onclick = goodbye;
  $('swap').onclick = () => menus.swap({ hero: f.hero, weapon: f.weapon, retry, back: () => finish(false), done: again });
}
function leaveResult() { if (flight?.result?.firstClear) target = nextFlight(profile); showHome(); }
// One tap at a time: the new guardian, the relics, then straight into the next sky.
function onward() {
  const r = flight?.result, next = nextFlight(profile);
  if (r && r.guardian !== null && !r.met) {
    r.met = true; where = 'draw'; if (!profile.met.includes(r.guardian)) profile.met.push(r.guardian); save();
    return menus.meet(r.guardian, { now: hero, fly: arms => { hero = r.guardian; weapon = arms; save(); onward(); }, stay: onward });
  }
  if (profile.tickets) { where = 'draw'; return menus.draw({ next: onward, home: leaveResult, target: r?.ended ? null : next, slot: r?.slot }); }
  if (r && !r.dressed && canDress(profile)) {
    r.dressed = true; where = 'draw'; const costume = buyCostume(profile, Math.random, hero); save();
    return menus.newCostume(costume, { title: `꿈의결정 ${RELEASE.costumeCost}개로 새 의상!`, label: costume.hero === hero ? '입고 날기' : '좋아요', done: onward, close: leaveResult });
  }
  if (r?.ended) { r.ended = false; return showEnding(); }
  void launch(next, { entry: 'next' });
}
function showEnding() {
  where = 'result'; noteNext('home'); const here = guardians(profile), next = nextFlight(profile), hidden = HEROES.map((h, i) => i).filter(i => HEROES[i].hidden && !here.includes(i));
  menus.menu({ kind: 'ending', title: '여섯 하늘을 모두 되찾았어요', closeId: 'ending-close', onClose: leaveResult,
    body: `<div class="ending-body"><div class="ending-sky" style="--sky-art:url('${art.urls.worlds[CHALLENGE]}')"></div><div class="ending-heroes">${here.map((h, i) => `<img src="${heroArt(h)}" alt="${esc(HEROES[h].name)}" style="--i:${i}">`).join('')}</div>
      <div class="result-grid"><div><small>플레이</small><b>${clock(profile.seconds)}</b></div><div><small>도전</small><b>${profile.flights}판</b></div><div><small>유물</small><b>${profile.owned.length}/${COLLECTIBLE_ARTIFACTS.length}</b></div></div>
      <div class="ending-next"><button id="ending-hard" class="ending-hidden"><span><b>어려움</b>숨겨진 수호자 ${hidden.length}명이 기다려요.</span>${hidden.map(h => `<img src="${art.urls.heroes[h]}" alt="">`).join('')}</button>${eventOpen(profile) ? `<button id="ending-event"><b>${esc(currentEvent().name)}</b>한 시간마다 바뀌는 이벤트예요. 이기면 유물 ${RELEASE.difficulties.normal.tickets}개를 더 받아요.</button>` : ''}<button id="ending-seven"><b>일곱 하늘</b>던전 일곱 개를 쉬지 않고 이어서 하는 점수 도전이에요.</button></div></div>`,
    footer: `<button class="secondary" id="ending-note">후기 남기기</button><button class="primary" id="ending-go">${next.challenge ? '일곱 하늘 도전' : '계속 날기'}</button>` });
  $('ending-note').onclick = () => menus.note(() => showEnding()); $('ending-go').onclick = $('ending-seven').onclick = () => launch(next, { entry: 'next' }); $('ending-hard').onclick = () => launch({ dungeon: 0, level: 'hard', challenge: false }, { entry: 'next' });
  if ($('ending-event')) $('ending-event').onclick = () => launch({ dungeon: currentEvent().id, level: 'normal', challenge: false }, { entry: 'next' });
}

// ---------- input ----------
$('pause').innerHTML = icon('pause'); $('run-artifacts').innerHTML = icon('relic'); $('bomb').insertAdjacentHTML('afterbegin', icon('bloom'));
$('pause').onclick = () => pauseGame();
$('run-artifacts').onclick = () => { if (game && !game.finished && game.phase !== 'quiz') { pauseGame(); menus.runArtifacts(game, resumeGame); } };
let bombPointerId = null, suppressBombClick = false, suppressBombTimer = 0;
const bombAllowed = () => !!(game && !paused && modal.hidden && !game.finished && ['wave', 'boss', 'warning'].includes(game.phase));
const activateBomb = () => bombAllowed() && game.bomb();
$('bomb').addEventListener('pointerdown', event => {
  if (event.button !== 0 || (pointer && event.pointerId === pointer.id)) return;
  event.preventDefault(); bombPointerId = event.pointerId; suppressBombClick = true;
  clearTimeout(suppressBombTimer); suppressBombTimer = setTimeout(() => { suppressBombClick = false; }, 800); activateBomb();
});
$('bomb').addEventListener('click', event => { if (event.detail > 0 || suppressBombClick) { suppressBombClick = false; return; } activateBomb(); });
for (const name of ['pointerup', 'pointercancel', 'lostpointercapture']) $('bomb').addEventListener(name, event => { if (bombPointerId === event.pointerId) bombPointerId = null; });
world.addEventListener('pointerdown', event => {
  if (!game || paused || game.finished || game.phase === 'quiz' || pointer) return;
  event.preventDefault(); try { world.setPointerCapture(event.pointerId); } catch { /* the pointer is already gone */ }
  pointer = { id: event.pointerId, x: event.clientX, y: event.clientY }; audio.start();
});
world.addEventListener('pointermove', event => {
  if (!pointer || event.pointerId !== pointer.id || !game || paused) return; event.preventDefault();
  const rect = world.getBoundingClientRect();
  game.move(game.player.targetX + (event.clientX - pointer.x) * 450 / rect.width, game.player.targetY + (event.clientY - pointer.y) * game.height / rect.height);
  pointer.x = event.clientX; pointer.y = event.clientY;
});
for (const name of ['pointerup', 'pointercancel', 'lostpointercapture']) world.addEventListener(name, e => { if (pointer?.id === e.pointerId) pointer = null; });
document.addEventListener('keydown', event => {
  if (!game || event.target.closest?.('textarea,input')) return;
  if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', ' ', 'Shift'].includes(event.key) && modal.hidden) event.preventDefault();
  if (event.key === 'Escape') { if (!paused) pauseGame(); else if (!loadingArt) ($('resume') || $('run-artifacts-back'))?.click(); return; }
  if (paused || !modal.hidden) return;
  if (event.key === ' ' && !event.repeat) activateBomb(); keys.add(event.key.length === 1 ? event.key.toLowerCase() : event.key);
});
document.addEventListener('keyup', event => keys.delete(event.key.length === 1 ? event.key.toLowerCase() : event.key));
app.addEventListener('click', event => {
  const button = event.target.closest('button'); if (!button || button.disabled || (game && !paused && modal.hidden)) return;
  if (button.matches('.launch, #onward, #retry, #reveal-next, #meet-fly')) audio.ui('go'); else audio.ui(button.matches('.menu-close, [data-dismiss], .secondary') ? 'back' : 'tap');
}, true);
document.addEventListener('visibilitychange', () => {
  if (document.hidden) { const from = where; pauseGame(); audio.pause(); counts.count('away', { where: from, ...spot(), minutes: minutesBand((Date.now() - opened) / 1000), flights: flightsBand(profile.flights) }); void counts.flush(); }
  else { counts.count('back', { where, ...spot() }); if (where === 'home') showHome(); }
});
window.addEventListener('blur', () => { keys.clear(); pointer = null; bombPointerId = null; });
window.addEventListener('error', () => counts.count('trouble', { code: 'uncaught' }));
window.addEventListener('resize', () => {
  if (!renderer || world.style.display === 'none') return;
  const previous = renderer.height; renderer.resize();
  if (game) { const ratio = renderer.height / previous; game.height = renderer.height; game.player.y *= ratio; game.player.targetY = game.player.y; game.move(game.player.x, game.player.y); }
});
// The event turns over while the home screen is open: keep its minutes honest.
setInterval(() => {
  if (where !== 'home' || !modal.hidden || document.hidden || !eventOpen(profile)) return;
  if (!target.challenge && DUNGEONS[target.dungeon].event && target.dungeon !== currentEvent().id) return showHome();
  write('route-event', `${eventLeft()}분 남음`); $('event-badge').hidden = eventWon(profile, 'normal');
}, 20000);

// Read-only state for the browser checks (tests/flow.mjs).
Object.defineProperty(globalThis, 'astralDiagnostics', { configurable: true, get() { return {
  ready: !!art && !!menus, where, phase: game?.phase ?? 'none', hero: flight?.hero ?? hero, weapon, target: { ...target }, stage: game?.stageIndex, room: game?.room, challenge: !!game?.challenge, level: target.level, paused, score: game?.score ?? 0,
  lives: game?.player.lives, bombs: game?.bombs, power: game?.power, artifacts: game ? [...game.artifacts] : [], cheer: game?.cheer?.step ?? 0, player: game ? { x: game.player.x, y: game.player.y } : null, bullets: game?.bullets.length ?? 0,
  fps: frameSamples.length ? Math.round(frameSamples.length / frameSamples.reduce((a, b) => a + b, 0)) : 0, renderFaults: renderer ? [...renderer.faults.keys()] : [], storageAvailable, profile: structuredClone(profile), flight: saved.flight ? structuredClone(saved.flight) : null
}; } });
// The browser checks hand in this hook before the page loads; without it nothing is reachable.
globalThis.__ASTRAL_TEST__?.({ get game() { return game; }, get flight() { return flight; }, get renderer() { return renderer; }, get art() { return art; }, get menus() { return menus; }, profile, finish, showHome, showTitle, stop: () => cancelAnimationFrame(raf) });

async function boot() {
  try {
    [art] = await Promise.all([loadArt(), document.fonts?.load('900 20px "Astral Sans"', '별').catch(() => {})]);
    renderer = new Renderer(world, art);
    menus = new Menus({ profile, save, setModal, closeModal, toast, art, sound: (name, tone) => { void audio.ui(name, tone); }, at: place => { where = place; }, ranking: createRanking(), notes: createNotes() });
    step('open'); $('loading').hidden = true; if (!storageAvailable) counts.count('trouble', { code: 'save_unavailable' });
    if (firstTimer()) { showTitle(); void art.ensureGameplay({ stage: saved.flight?.entry.stage ?? 0, hero: saved.flight?.hero ?? 0, challenge: false, costumeIndex: -1 }).catch(() => {}); }
    else { showHome(); if (saved.flight) offerResume(); }
  } catch (error) {
    $('loading').innerHTML = '<h1>별빛을 불러오지 못했어요</h1><p>새로고침하거나 파일을 다시 열어 주세요.</p><span id="load-error"></span>'; $('load-error').textContent = error.message;
  }
}
function offerResume() {
  const f = saved.flight;
  setModal(popup({ chip: `${esc(nameOf(f))} · ${levelName(f.level)}`, title: '하던 판이 있어요', body: `<div class="revive"><img src="${heroArt(f.hero)}" alt=""><p class="intro-copy">스테이지 ${flightStage(f)}부터 이어서 할 수 있어요.</p></div>`, actions: '<button class="secondary" id="resume-later" data-dismiss>나중에</button><button class="primary" id="resume-now">이어서 하기</button>' }));
  $('resume-later').onclick = closeModal; $('resume-now').onclick = () => { audio.start(); resumeSaved(); };
}
boot();
