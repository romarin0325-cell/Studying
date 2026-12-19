import { readSave } from './save.js';
import { HEROES, DUNGEONS, clamp } from './content.js';
import { COSTUMES, costumeForHero, heroAvailable, dailyHeroes, claimDungeon, DIFFICULTIES, normalizeDifficulty, RANDOM_DAILY_LIMIT, consumeRandom, randomRemaining, recordDungeonClear, weeklyEvent } from './meta.js';
import { CampaignUI, popup } from './menus.js';
import { icon } from './icons.js';
import { SPELL_TIME } from './spells.js';
import { Game, powerNeeded, spellBonus } from './engine.js';
import { Renderer, loadArt } from './render.js';
import { AudioDirector } from './audio.js';

const $ = id => document.getElementById(id);
const app = $('app'), screen = $('screen'), modal = $('modal'), hud = $('hud'), world = $('world');
const audio = new AudioDirector();
const storeKey = 'astral-bloom-v1';
let saved, storageAvailable = true;
try { saved = readSave(JSON.parse(localStorage.getItem(storeKey) || '{}')); }
catch { saved = readSave({}); storageAvailable = false; }
const preferences = saved.settings ?? {};
const profile = saved.campaign;
let chosenHero = clamp(Number(preferences.hero) || 0, 0, HEROES.length-1), chosenWeapon = 0, chosenStage = 0;
if(!heroAvailable(profile,chosenHero)) chosenHero=dailyHeroes()[0];
let difficulty = normalizeDifficulty(preferences.mode);
audio.enabled = preferences.sound !== false;
let art, renderer, game = null, paused = false, raf = 0, last = 0, accumulator = 0, hudTimer = 0, assetLoadPending = false;
let announcementTimer = 0, toastTimer = 0, pointer = null, keys = new Set(), frameSamples = [], sampleIndex = 0, startingStage = 0;
let runCount = 0;
let menus;
let chosenChallenge = false;
let chosenRandom = preferences.random === true;
let runRewardDate;
let blindFrames = 0, frameError = null;
function costumeIndex(hero) { const costume=costumeForHero(profile,hero);return costume?COSTUMES.findIndex(item=>item.id===costume.id):-1; }
function heroArtUrl(hero) { const index=costumeIndex(hero);return index<0?art.urls.heroes[hero]:art.urls.costumes[index]; }
function bombDetails(index,active=false) {
  const has=id=>active&&game?game.artifacts.has(id):profile.equipped.includes(id)&&profile.owned.includes(id);
  if(has('holyflame'))return {bomb:'홀리플레임',bombInfo:'모든 적에게 기본 피해 20000 · 무적 2초. 남은 봄을 모두 소모하고 파워와 누적 P를 초기화해요.'};
  return has('sun') ? {bomb:'코로나',bombInfo:'황금의 태양이 모든 적에게 피해를 줘요. 지속시간과 무적시간은 1초예요.'} : HEROES[index];
}
function save() {
  saved.settings = { hero: chosenHero, random: chosenRandom, mode: difficulty, sound: audio.enabled };
  if (!storageAvailable) return false;
  try { localStorage.setItem(storeKey, JSON.stringify(saved)); return true; } catch { storageAvailable = false; return false; }
}
function toast(text) { clearTimeout(toastTimer); $('toast').textContent = text; $('toast').classList.add('visible'); toastTimer = setTimeout(() => $('toast').classList.remove('visible'), 1800); }
function announce(eyebrow, title, copy = '', duration = 2400, kind = '') {
  clearTimeout(announcementTimer); const el = $('announcement');
  el.innerHTML = `${eyebrow ? `<small>${eyebrow}</small>` : ''}<h2>${title}</h2>${copy ? `<p>${copy}</p>` : ''}`;
  el.className = `visible ${kind}`;
  announcementTimer = setTimeout(() => el.classList.remove('visible'), duration);
}
function hideAnnouncement() { clearTimeout(announcementTimer); $('announcement').className = ''; }
let modalOpener;
function setModal(html, { menuKind = '', compact = false } = {}) {
  const entering = menuKind && (modal.hidden || modal.dataset.menuKind !== menuKind);
  if(modal.hidden)modalOpener=document.activeElement;
  modal.classList.toggle('menu-modal', Boolean(menuKind));
  modal.dataset.menuKind = menuKind;
  const classes = menuKind ? ` menu-panel ${menuKind}-panel${compact ? ' compact-panel' : ''}${entering ? ' menu-enter' : ''}` : '';
  modal.innerHTML = `<section class="panel${classes}" role="dialog" aria-modal="true" tabindex="-1">${html}</section>`;
  modal.hidden = false; modal.querySelector('.panel').focus({preventScroll:true});
}
function closeModal() {
  if(modal.hidden)return;
  modal.hidden = true; modal.innerHTML = ''; modal.classList.remove('menu-modal'); delete modal.dataset.menuKind;
  if(modalOpener?.isConnected)modalOpener.focus({preventScroll:true});
  modalOpener=null;
}
modal.addEventListener('keydown',event=>{
  if(event.key==='Escape'){const dismiss=modal.querySelector('[data-dismiss]');if(dismiss){event.preventDefault();dismiss.click();}return;}
  if(event.key!=='Tab')return;
  const controls=[...modal.querySelectorAll('button:not(:disabled),input:not(:disabled),[tabindex="0"]')].filter(el=>el.getClientRects().length);
  const first=controls[0],last=controls.at(-1);if(!first)return;
  if(event.shiftKey&&(document.activeElement===first||document.activeElement===modal.querySelector('.panel'))){event.preventDefault();last.focus();}
  else if(!event.shiftKey&&document.activeElement===last){event.preventDefault();first.focus();}
});
function syncSound() { document.querySelectorAll('.sound-toggle').forEach(b => { b.innerHTML = icon(audio.enabled ? 'soundOn' : 'soundOff'); b.setAttribute('aria-label', audio.enabled ? '소리 끄기' : '소리 켜기'); b.setAttribute('aria-pressed', String(audio.enabled)); }); }
function soundClick() { audio.setEnabled(!audio.enabled); if (audio.enabled && !paused) audio.start(); save(); syncSound(); }
function bindSounds() { document.querySelectorAll('.sound-toggle').forEach(b => { b.onclick = soundClick; }); syncSound(); }
function syncFullscreen() {
  const button=$('fullscreen');if(!button)return;
  const active=!!document.fullscreenElement;
  button.innerHTML=icon(active?'shrink':'expand');button.setAttribute('aria-label',active?'전체화면 나가기':'전체화면');button.setAttribute('aria-pressed',String(active));
}
async function toggleFullscreen() {
  try {
    if(document.fullscreenElement) await document.exitFullscreen();
    else if(document.documentElement.requestFullscreen) {
      try { await document.documentElement.requestFullscreen({navigationUI:'hide'}); }
      catch { await document.documentElement.requestFullscreen(); }
    } else toast('이 브라우저는 전체화면을 지원하지 않아요. 홈 화면에 추가하면 더 넓게 볼 수 있어요.');
  } catch { toast('전체화면을 열지 못했어요. 브라우저에서 다시 시도해주세요.'); }
  syncFullscreen();
}
document.addEventListener('fullscreenchange',syncFullscreen);
function bestKey() { return `${difficulty}-${chosenStage}`; }
const SHOWN = HEROES.flatMap((hero, i) => hero.hidden ? [] : [i]);
const RANDOM = { title: '새로운 만남', name: '랜덤', quote: '오늘은 누구를 만나게 될까요?', trait: ['누구든지', '숨겨진 이야기 속 세 사람까지, 모든 수호자 9명이 같은 확률로 나와요.'], weapon: '수호자를 만난 다음 공격 스타일을 골라요. 만나는 순간 오늘의 횟수를 1회 써요.' };
// Hidden copies of every text that can appear here hold the slot open at the height of the longest one,
// at any font size the phone uses. Picking another hero therefore never pushes the boxes below it.
const stack = (id, texts) => `<span class="live" id="${id}"></span>${texts.map(text => `<span class="sizer" aria-hidden="true">${text}</span>`).join('')}`;
function buildSortie() {
  const shown = SHOWN.map(i => HEROES[i]);
  screen.innerHTML = `<section class="sortie">
    <div class="sortie-top"><img class="stage-ghost" id="stage-ghost" alt="">
      <header class="masthead"><div class="wallets"><span class="pill"><span class="sr-only">꿈의결정 </span><img src="${art.urls.shopItems[0]}" alt=""><b id="wallet-shards"></b></span><span class="pill"><span class="sr-only">뽑기권 </span><img src="${art.urls.shopItems[1]}" alt=""><b id="wallet-tickets"></b></span></div><div class="masthead-actions"><button class="round-button" id="achievements" aria-label="업적">${icon('trophy')}</button><button class="round-button" id="fullscreen" aria-label="전체화면">${icon('expand')}</button><button class="round-button" id="help" aria-label="플레이 방법">${icon('question')}</button><button class="round-button sound-toggle" aria-label="소리 끄기"></button></div></header>
      <button class="hero-portrait" id="wardrobe-hotspot"><span class="hero-float"><img class="hero-large" id="hero-large"></span><span class="random-mark" id="random-mark" aria-hidden="true">?</span></button>
      <div class="hero-heading"><span class="hero-title" id="hero-title"></span><h1 id="hero-name"></h1><p class="hero-quote stack">${stack('hero-quote', [...shown.map(h => h.quote), RANDOM.quote])}</p></div>
      <button class="stage-button" id="wardrobe-open">${icon('hanger')}의상</button>
      <div class="hero-trait"><b><small>특성</small><span id="trait-name"></span></b><span class="stack">${stack('trait-text', [...shown.map(h => h.trait.text), RANDOM.trait[1]])}</span></div>
    </div>
    <div class="sortie-controls"><p class="rotation-note">${menus.rotationLabel()}</p>
      <nav class="roster" aria-label="캐릭터 선택">${SHOWN.map(i => `<button data-hero="${i}" style="--tone:${HEROES[i].color}"><img alt=""><i class="lock" hidden>${icon('lock')}</i><span>${HEROES[i].name}</span></button>`).join('')}<button id="random-hero"><span class="random-sigil">${icon('dice')}</span><span>랜덤</span></button></nav>
      <div class="stack"><div class="weapons" role="group" aria-label="공격 스타일">${[0, 1].map(i => `<button class="weapon-card" data-weapon="${i}"><strong></strong><small></small></button>`).join('')}</div><div class="random-info" id="random-info"><b><span id="random-left"></span><small>/${RANDOM_DAILY_LIMIT}회</small></b><span>오늘 남은 랜덤 출격이에요. 상점의 리셋권으로 되돌릴 수 있어요.</span></div></div>
      <p class="weapon-description stack">${stack('weapon-text', [...shown.flatMap(h => h.weapons.map(w => w.description)), RANDOM.weapon])}</p>
      <nav class="route campaign-route" aria-label="출격 준비"><button id="equipment">${icon('relic')}<b>유물함</b><small id="route-relics"></small><i class="badge" id="ticket-badge" aria-label="쓸 수 있는 뽑기권"></i></button><button id="shop">${icon('shop')}<b>상점</b><small>의상·뽑기</small></button><button id="library">${icon('book')}<b>도서관</b><small>단어·문법</small></button></nav>
      <div class="depart"><button class="destination" id="dungeons"><small id="route-mode"></small><b id="route-name"></b><em id="route-best"></em>${icon('swap')}</button><button class="launch" id="launch"><span>출격</span>${icon('next')}</button></div>
    </div></section>`;
  screen.querySelectorAll('[data-hero]').forEach(b => b.onclick = () => menus.chooseHero(Number(b.dataset.hero), () => { chosenRandom = false; chosenHero = Number(b.dataset.hero); chosenWeapon = 0; save(); showSortie(); }));
  screen.querySelectorAll('[data-weapon]').forEach(b => b.onclick = () => { chosenWeapon = Number(b.dataset.weapon); showSortie(); });
  $('random-hero').onclick = () => { chosenRandom = true; save(); showSortie(); };
  $('dungeons').onclick = () => menus.dungeons(chosenChallenge ? 6 : chosenStage, difficulty, (stage, mode, challenge = false) => { chosenStage = stage; chosenChallenge = challenge; difficulty = mode; save(); showSortie(); });
  $('equipment').onclick = () => menus.equipment(showSortie); $('shop').onclick = () => menus.shop(showSortie); $('library').onclick = () => menus.library();
  $('wardrobe-hotspot').onclick = $('wardrobe-open').onclick = () => menus.wardrobe(showSortie, chosenHero);
  $('help').onclick = () => showHelp(false); $('achievements').onclick = () => menus.achievements();
  $('fullscreen').onclick = toggleFullscreen;
  $('launch').onclick = () => { audio.start(); if (!saved.tutorial) showHelp(true); else startGame(); };
  bindSounds(); syncFullscreen();
}
const write = (id, text) => { const el = $(id); if (el.textContent !== text) el.textContent = text; };
const press = (button, on) => { button.classList.toggle(button.dataset.weapon ? 'selected' : 'active', on); button.setAttribute('aria-pressed', String(on)); };
const setSource = (img, src) => { if (img.getAttribute('src') !== src) img.src = src; };
function showSortie() {
  if(DUNGEONS[chosenStage]?.event)chosenStage=weeklyEvent().id;
  cancelAnimationFrame(raf); game = null; paused = false; keys.clear(); pointer = null; bombPointerId = null; audio.boss = false;
  hideAnnouncement(); closeModal(); hud.hidden = true; world.style.display = 'none'; screen.hidden = false;
  if (!chosenRandom && HEROES[chosenHero].hidden) chosenHero=dailyHeroes()[0];
  if (!screen.firstElementChild) buildSortie();
  // The screen is built once. From here on only the words and pictures that differ are replaced.
  const hero = HEROES[chosenHero], stage = DUNGEONS[chosenStage], world6 = art.urls.worlds[chosenChallenge ? 6 : chosenStage];
  app.style.setProperty('--accent', chosenRandom ? '#a9bcff' : hero.color);
  $('ambient').style.backgroundImage = `url("${world6}")`;
  const large = $('hero-large'), source = heroArtUrl(chosenHero), face = `${chosenRandom ? 'random' : chosenHero}:${source}`, arriving = large.dataset.face && large.dataset.face !== face;
  large.dataset.face = face; setSource(large, source); setSource($('stage-ghost'), source);
  large.alt = `${hero.name}의 SD 일러스트`; large.classList.toggle('random-portrait', chosenRandom); $('random-mark').hidden = !chosenRandom;
  if (arriving && !matchMedia('(prefers-reduced-motion: reduce)').matches) {
    large.getAnimations().forEach(a => a.cancel());
    large.animate([{ opacity: 0, transform: 'translateX(34px)' }, { opacity: 1, transform: 'none' }], { duration: 190, easing: 'cubic-bezier(.16,.9,.3,1)' });
  }
  $('wardrobe-hotspot').setAttribute('aria-label', `${hero.name} 초상화로 의상실 열기`);
  write('hero-title', chosenRandom ? RANDOM.title : hero.title); write('hero-name', chosenRandom ? RANDOM.name : hero.name); write('hero-quote', chosenRandom ? RANDOM.quote : hero.quote);
  write('trait-name', chosenRandom ? RANDOM.trait[0] : hero.trait.name); write('trait-text', chosenRandom ? RANDOM.trait[1] : hero.trait.text);
  screen.querySelectorAll('[data-hero]').forEach(b => {
    const i = Number(b.dataset.hero), open = heroAvailable(profile, i);
    press(b, !chosenRandom && i === chosenHero); b.classList.toggle('locked', !open); b.querySelector('.lock').hidden = open;
    b.setAttribute('aria-label', `${HEROES[i].name} 선택${open ? '' : ' · 문법 해금'}`); setSource(b.querySelector('img'), heroArtUrl(i));
  });
  press($('random-hero'), chosenRandom);
  const weapons = screen.querySelector('.weapons'); weapons.classList.toggle('random-weapons-placeholder', chosenRandom); weapons.inert = chosenRandom; $('random-info').hidden = !chosenRandom;
  screen.querySelectorAll('[data-weapon]').forEach((b, i) => { press(b, i === chosenWeapon); b.firstChild.textContent = hero.weapons[i].name; b.lastChild.textContent = hero.weapons[i].tag; });
  write('random-left', String(randomRemaining(profile)));
  write('weapon-text', chosenRandom ? RANDOM.weapon : hero.weapons[chosenWeapon].description);
  write('wallet-shards', profile.dreamShards.toLocaleString()); write('wallet-tickets', String(profile.tickets.length));
  write('route-relics', `장착 ${profile.equipped.length}/3`); write('ticket-badge', String(profile.tickets.length)); $('ticket-badge').hidden = !profile.tickets.length;
  const destination = $('dungeons'); destination.classList.toggle('challenge-route', chosenChallenge); destination.style.setProperty('--route-art', `url("${world6}")`);
  write('route-mode', `${chosenChallenge ? '챌린지' : '던전'} · ${DIFFICULTIES.find(d => d.id === difficulty).name}`); write('route-name', chosenChallenge ? '일곱 하늘' : stage.name);
  write('route-best', chosenChallenge ? '21스테이지' : `최고 ${Number(saved.best?.[bestKey()] || 0).toLocaleString()}`);
  syncSound(); syncFullscreen();
}
function showHelp(launchAfter) {
  const hero = bombDetails(chosenHero);
  const bombTitle = chosenRandom ? '랜덤으로 만나는 수호자' : hero.bomb;
  const bombInfo = chosenRandom ? '누구를 만나는지에 따라 필살기가 달라요. 출격하기 전에 효과를 보여 드려요.' : hero.bombInfo;
  const row = (name, title, text) => `<div><em>${icon(name)}</em><span><b>${title}</b>${text}</span></div>`;
  setModal(popup({ title: '플레이 방법', body: `<div class="help-list">${row('finger', '아무 데나 누르고 드래그', '움직인 만큼 따라와요. 공격은 자동이에요.')}${row('core', '가운데 작은 빛만 지켜요', '머리와 옷은 맞아도 괜찮아요. 탄을 아슬아슬하게 스치면 점수가 올라요.')}${row('bloom', bombTitle, bombInfo)}${chosenRandom ? '' : row('star', `특성 · ${HEROES[chosenHero].trait.name}`, HEROES[chosenHero].trait.text)}${row('power', '화력과 보물 모으기', `P ${['','한','두','세','네'][powerNeeded(chosenHero, profile.equipped.includes('dew'))]} 개마다 화력이 올라요. 화면 위쪽으로 가면 보물이 모여들어요.`)}${row('trophy', '보스는 퍼펙트로', '페이즈를 시간 안에, 한 번도 맞지 않고 넘기면 퍼펙트 보너스를 받아요. 봄은 써도 괜찮아요.')}</div>
    <p class="tiny-note">던전은 3스테이지예요. 스테이지가 끝날 때 나오는 퀴즈는 건너뛰어도 되고, 맞히면 생명이나 봄을 회복해요. 마지막 퀴즈는 점수를 10% 올려요.<br>키보드: 방향키·WASD 이동, Shift 천천히, Space 봄, Esc 일시정지</p>`,
    actions: `<button class="primary" id="help-done">${launchAfter ? (chosenRandom ? '수호자 만나기' : '준비됐어요 · 출격') : '알겠어요'}</button>` }));
  $('help-done').onclick = () => { saved.tutorial = true; save(); closeModal(); if (launchAfter) startGame(); };
}
async function startGame(stage = chosenStage, randomResolved = false) {
  if(chosenRandom && !randomResolved){
    const draw=consumeRandom(profile);
    if(draw===null){setModal(popup({title:'오늘의 만남을 모두 썼어요',body:`<p class="intro-copy">랜덤 출격은 하루 ${RANDOM_DAILY_LIMIT}회예요. 자정이 지나거나 상점의 리셋권을 쓰면 다시 만날 수 있어요. 다른 수호자로는 계속 출격할 수 있어요.</p>`,actions:'<button class="primary" id="random-limit-return">출격 준비로</button>'}));$('random-limit-return').onclick=showSortie;return;}
    chosenHero=draw;chosenWeapon=0;save();
    const hero=HEROES[chosenHero];
    app.style.setProperty('--accent', hero.color);
    setModal(popup({chip:hero.hidden?'숨겨진 수호자를 만났어요!':'오늘의 동료',title:hero.name,body:`<div class="meet"><img class="result-hero" src="${heroArtUrl(chosenHero)}" alt="${hero.name}"></div><p class="intro-copy">${hero.description}</p><div class="random-weapons">${hero.weapons.map((w,i)=>`<button class="${i===0?'selected':''}" data-random-weapon="${i}" aria-pressed="${i===0}"><b>${w.name}</b><small>${w.description}</small></button>`).join('')}</div><p class="tiny-note"><b>필살기 · ${bombDetails(chosenHero).bomb}</b><br>${bombDetails(chosenHero).bombInfo}<br><b>특성 · ${hero.trait.name}</b><br>${hero.trait.text}</p>`,
      actions:'<button class="secondary" id="random-cancel">돌아가기</button><button class="primary" id="random-launch">함께 출격</button>'}));
    document.querySelectorAll('[data-random-weapon]').forEach(b=>b.onclick=()=>{chosenWeapon=Number(b.dataset.randomWeapon);document.querySelectorAll('[data-random-weapon]').forEach(item=>{const selected=Number(item.dataset.randomWeapon)===chosenWeapon;item.classList.toggle('selected',selected);item.setAttribute('aria-pressed',String(selected));});});
    $('random-launch').onclick=()=>startGame(stage,true);$('random-cancel').onclick=showSortie;return;
  }
  if(!chosenRandom && !heroAvailable(profile,chosenHero)) {menus.chooseHero(chosenHero,()=>startGame(stage),showSortie);return;}
  runRewardDate=new Date();
  if(DUNGEONS[stage]?.event)chosenStage=stage=weeklyEvent(runRewardDate).id;
  if(assetLoadPending)return;
  assetLoadPending=true;
  const loading=$('loading');loading.hidden=false;loading.querySelector('p').textContent='출격에 필요한 별빛을 불러오는 중';
  try {
    await art.ensureGameplay({stage,hero:chosenHero,challenge:chosenChallenge,costumeIndex:costumeIndex(chosenHero)});
  } catch (error) {
    loading.hidden=true;assetLoadPending=false;toast(`그림을 불러오지 못했어요: ${error.message}`);return;
  }
  loading.hidden=true;assetLoadPending=false;
  cancelAnimationFrame(raf); closeModal(); hideAnnouncement(); audio.start();
  screen.hidden = true; hud.hidden = false; world.style.display = 'block'; renderer.resize();
  paused = false; keys.clear(); pointer = null; accumulator = 0; last = 0; frameSamples = []; sampleIndex = 0; startingStage = stage;
  const setup = { hero: chosenHero, weapon: chosenWeapon, stage, challenge:chosenChallenge, artifacts:profile.equipped.filter(id=>profile.owned.includes(id)), height: renderer.height, mode: difficulty };
  const costume = costumeIndex(chosenHero); // the same setup again (a retry) is already warm
  renderer.prewarm(onEvent => { const g = new Game({ ...setup, seed: 7, onEvent }); g.costumeIndex = costume; return g; }, JSON.stringify([setup, costume]));
  game = new Game({ ...setup, seed: 1471 + ++runCount, onEvent: handleEvent });
  game.costumeIndex = costume;
  $('run-artifacts').hidden=!game.challenge;$('hud').classList.toggle('three',game.challenge);
  $('weapon-label').textContent = HEROES[chosenHero].weapons[chosenWeapon].name;
  $('bomb-label').textContent = bombDetails(chosenHero).bomb;
  app.style.setProperty('--accent', HEROES[chosenHero].color);
  renderHud(); bindSounds(); raf = requestAnimationFrame(frame);
}
function handleEvent(event) {
  audio.event(event); renderer?.feedback(event.type, event);
  if (event.type === 'stage') {
    audio.stage = event.stage; audio.boss = false;
    $('stage-label').textContent = `${DUNGEONS[event.stage].name} · ${event.room+1}/3`;
    $('ambient').style.backgroundImage = `url("${art.urls.worlds[event.stage]}")`;
    announce(`스테이지 ${event.room+1}/3`, DUNGEONS[event.stage].rooms[event.room], '', 2000);
  }
  if (event.type === 'warning') { audio.boss = true; announce('보스 등장', DUNGEONS[game.stageIndex].boss, game.stage.intro, 2900, 'warning'); }
  if (event.type === 'spellDeclare') declareSpell(event);
  if (event.type === 'bomb') announce('', event.holyflame?'홀리플레임':event.corona?'코로나':HEROES[event.hero].bomb, '', 1150, 'bomb-announcement');
  buzz(event);
  if (event.type === 'powerup') toast(`화력 ${event.power}`);
  if (event.type === 'heal') toast('생명 회복');
  if (event.type === 'bossDefeated') { audio.boss = false; announce('보스 격파', '하늘을 되찾았어요', game.stage.outro, 3000); }
  if (event.type === 'sentinel') announce('중간 보스',event.name,'관문을 지키는 수호자예요.',2000,'warning');
  if (event.type === 'roomClear') announce(`스테이지 ${game.room+1}/3`,'스테이지 클리어','',2200);
  if (event.type === 'quiz') showStageQuiz(event.kind);
  if (event.type === 'defeat') offerRevive();
  if (event.type === 'victory') finish(true);
}
// A new boss phase: its number and the name of the attack cut across the boss picture.
let spellBannerTimer;
function declareSpell(event) {
  const el = $('spell-banner'); clearTimeout(spellBannerTimer); hideAnnouncement();
  el.innerHTML = `<small>${event.phase + 1 === event.total && event.total > 1 ? '마지막 페이즈' : `페이즈 ${event.phase + 1}`}</small><strong>${event.name}</strong>${event.declare ? `<em>${event.declare}</em>` : ''}`;
  el.style.setProperty('--spell', event.color || '#ffffff'); el.className = ''; void el.offsetWidth; el.className = 'visible';
  spellBannerTimer = setTimeout(() => { el.className = ''; }, 1900);
}
// Short haptic pulses on phones (ignored where unsupported).
const BUZZ = { hurt: [70, 40, 110], bomb: [35], spellBreak: [20, 30, 20], bossDefeated: [60, 50, 60, 50, 140], sentinelDefeated: [40, 30, 60] };
function buzz(event) {
  const pattern = event.type === 'kill' && (event.elite || event.miniboss) ? [18] : BUZZ[event.type];
  if (pattern && audio.enabled && typeof navigator.vibrate === 'function') try { navigator.vibrate(pattern); } catch {}
}
// The HUD is refreshed about 12 times a second. Writing a value that has not changed still makes
// the browser redo style and layout, so each write first checks the value on the page.
const scoreFormat = new Intl.NumberFormat();
const setText = (id, value) => { const el = $(id); if (el.textContent !== value) el.textContent = value; return el; };
const setProp = (id, key, value) => { const el = $(id); if (el[key] !== value) el[key] = value; return el; };
const setStyle = (id, key, value) => { const style = $(id).style; if (style[key] !== value) style[key] = value; };
const setClass = (el, name, on) => { if (el.classList.contains(name) !== on) el.classList.toggle(name, on); };
function renderHud() {
  if (!game) return;
  setText('bomb-label', bombDetails(game.heroIndex,true).bomb);
  setText('score', String(Math.round(game.score)).padStart(6, '0'));
  const lives = `${game.player.lives}/${game.maxLife}`; if ($('lives').dataset.value !== lives) { $('lives').dataset.value = lives; $('lives').innerHTML = Array.from({ length: game.maxLife }, (_, i) => `<span class="${i < game.player.lives ? '' : 'empty'}"></span>`).join(''); $('lives').setAttribute('aria-label', `생명 ${lives}`); }
  const power = String(game.power); if ($('power').dataset.value !== power) { $('power').dataset.value = power; $('power').innerHTML = Array.from({ length: 5 }, (_, i) => `<i class="${i < game.power ? 'on' : ''}"></i>`).join(''); }
  setProp('barrier-status', 'hidden', !game.player.barrier);
  setText('barrier-status', game.player.barrier ? '보호막' : '');
  const holding = game.phase === 'wave' && game.room === 0 && game.time >= game.stage.duration && game.enemies.some(e => e.hp > 0 && !e.boss && (e.elite || e.miniboss));
  setProp('hold-note', 'hidden', !holding);
  setText('bomb-count', String(game.bombs)); setProp('bomb', 'disabled', game.bombTime > 0 || (game.bombs <= 0 && !(game.artifacts.has('mask')&&game.player.lives>1&&game.maskUses<3)) || !['wave', 'boss', 'warning'].includes(game.phase));
  setStyle('combo-hud', 'opacity', game.combo > 1 ? '1' : '0'); setText('combo', `${game.combo}콤보`); setText('multiplier', `점수 ×${game.multiplier}`);
  setStyle('combo-meter', 'transform', `scaleX(${Math.max(0, game.comboTime / game.comboDuration)})`);
  const bossVisible = ['warning', 'boss'].includes(game.phase) && game.boss;
  const card = bossVisible ? game.stageSpells[Math.max(0, game.bossPattern)] : null;
  setText('pattern-name', card?.name || '');
  setText('spell-sign', card ? `페이즈 ${Math.max(0, game.bossPattern) + 1}/${game.stageSpells.length}` : '');
  setProp('boss-hud', 'hidden', !bossVisible); setClass($('hud'), 'boss', !!bossVisible);
  if (bossVisible) {
    const b = game.boss, left = game.stageSpells.length - Math.max(0, game.bossPattern);
    const limit = card.time ?? SPELL_TIME, remaining = b.card >= 0 ? Math.max(0, limit - (b.started ? b.cardTime : 0)) : limit;
    setText('boss-name', game.stage.boss);
    const pips = `${left}/${game.stageSpells.length}`; if ($('boss-stars').dataset.value !== pips) { $('boss-stars').dataset.value = pips; $('boss-stars').innerHTML = game.stageSpells.map((_, i) => `<i class="${i < left ? 'on' : ''}"></i>`).join(''); }
    const timer = setText('boss-phase', remaining.toFixed(remaining < 10 ? 1 : 0).padStart(2, '0')); setClass(timer, 'urgent', b.card >= 0 && remaining < 10);
    const width = `${Math.max(0, b.hp / b.maxHp) * 100}%`; setStyle('boss-health', 'width', width); setStyle('boss-trail', 'width', width);
    const bonus = $('spell-bonus');
    if (b.card < 0) setText('spell-bonus', '');
    else if (b.spellFailed) { setText('spell-bonus', '퍼펙트 실패'); setClass(bonus, 'failed', true); }
    else { setText('spell-bonus', `퍼펙트 +${scoreFormat.format(spellBonus(game.stageIndex, remaining))}`); setClass(bonus, 'failed', false); }
  }
}
const BLIND_LIMIT = 3;
function frame(now) {
  if (!game || paused) return;
  const delta = last ? Math.min((now - last) / 1000, .1) : 1 / 60; last = now;
  if (delta > 0) { frameSamples[sampleIndex] = delta; sampleIndex = (sampleIndex + 1) % 120; }
  if (keys.size && !game.finished && game.phase !== 'quiz') {
    const x = Number(keys.has('ArrowRight') || keys.has('d')) - Number(keys.has('ArrowLeft') || keys.has('a'));
    const y = Number(keys.has('ArrowDown') || keys.has('s')) - Number(keys.has('ArrowUp') || keys.has('w'));
    const speedScale=Math.max(200,(game.hero.speed||1250)+game.loadout.speed)/(game.hero.speed||1250);
    const rate = (keys.has('Shift') ? 160 : 390)*speedScale, norm = x && y ? Math.SQRT1_2 : 1;
    game.move(game.player.x + x * rate * delta * norm, game.player.y + y * rate * delta * norm);
  }
  // The renderer skips a broken decoration by itself. But nobody should be hit by something they
  // cannot see, so when a threat stays undrawn (or the frame itself fails) the run stops and says so.
  try {
    accumulator += delta; let ticks = 0;
    while (accumulator >= 1 / 60 && ticks++ < 5) { game.update(1 / 60); accumulator -= 1 / 60; }
    if (ticks >= 5) accumulator = 0;
    audio.setFrozen?.(game.timeStop > 0);
    blindFrames = renderer.render(game, delta) ? 0 : blindFrames + 1;
    hudTimer += delta;
    if (hudTimer >= .085) { renderHud(); hudTimer = 0; }
  } catch (error) {
    if (frameError !== error.message) { frameError = error.message; console.error(error); }
    blindFrames = BLIND_LIMIT;
  }
  if (blindFrames >= BLIND_LIMIT) { blindFrames = 0; pauseGame('blind'); }
  renderer.observeFrame(delta);
  if (!paused && !game.finished && game.phase !== 'quiz') raf = requestAnimationFrame(frame);
}
function pauseGame(reason) {
  if (!game || game.finished || game.phase === 'quiz' || paused) return;
  paused = true; cancelAnimationFrame(raf); audio.pause(); keys.clear(); pointer = null; bombPointerId = null; hideAnnouncement();
  setModal(popup({ chip: `${game.stage.name} · 스테이지 ${game.room + 1}/3`, title: reason==='blind' ? '게임을 멈췄어요' : '일시정지', body: `<p class="intro-copy">${reason==='blind' ? '화면을 제대로 그리지 못했어요. 계속해도 다시 멈추면 출격 화면으로 나가 주세요.' : game.challenge ? '다시 시작하면 마도제국부터 시작하고, 이번에 얻은 유물은 사라져요.' : '다시 시작하면 이 던전의 1스테이지부터 새로 시작해요.'}</p>`,
    actions: `<button class="primary wide" id="resume">계속하기</button>${game.challenge?'<button class="secondary wide" id="pause-artifacts">함께하는 유물</button>':''}<button class="secondary" id="restart">처음부터</button><button class="secondary" id="return">나가기</button>` }));
  if($('pause-artifacts'))$('pause-artifacts').onclick=()=>menus.runArtifacts(game,()=>{paused=false;pauseGame();});
  $('resume').onclick = resumeGame; $('restart').onclick = () => startGame(game.stageIndex); $('return').onclick = showSortie;
}
function resumeGame() { if (!game || !paused) return; paused = false; closeModal(); audio.start(); last = 0; accumulator = 0; raf = requestAnimationFrame(frame); }
function continueFlight() {closeModal();audio.start();renderHud();last=0;accumulator=0;keys.clear();pointer=null;bombPointerId=null;raf=requestAnimationFrame(frame);}
// The next dungeon's pictures. If they cannot be loaded the run waits and can be picked up again.
async function enterDungeon(stage,go){
  try{await art.ensureStage(stage);}catch{
    setModal(popup({title:'그림을 불러오지 못했어요',body:'<p class="intro-copy">다시 시도하면 이어서 날 수 있어요.</p>',actions:'<button class="secondary" id="load-leave">출격 준비로</button><button class="primary" id="load-retry">다시 시도</button>'}));
    $('load-retry').onclick=()=>{closeModal();void enterDungeon(stage,go);};$('load-leave').onclick=showSortie;return;
  }
  go();
}
function resolveStageQuiz(reward=null){
  const go=()=>{game.completeQuiz(reward);if(!game.finished)continueFlight();};
  if(game.challenge&&game.room===2&&game.stageIndex<6)void enterDungeon(game.stageIndex+1,go);else go();
}
function showStageQuiz(kind) {
  hideAnnouncement();keys.clear();pointer=null;bombPointerId=null;
  const relicReward=game.challenge && game.room===2 && game.stageIndex<6;
  menus.offerQuiz('퀴즈에 도전할까요?', relicReward?'맞히면 유물 세 개 중 하나를 골라 이번 챌린지에 더해요.':game.room===2?'맞히면 최종 점수가 10% 올라가요.':'맞히면 생명 1이나 봄 1을 회복해요. 건너뛰면 바로 다음 스테이지로 가요.', ()=>menus.quiz(kind,'퀴즈',correct=>{
    if(!correct){resolveStageQuiz();return;}
    if(relicReward){menus.challengeReward(game,()=>enterDungeon(game.stageIndex,continueFlight));return;}
    if(game.room===2){resolveStageQuiz('score');return;}
    setModal(popup({tone:'good',title:'무엇을 회복할까요?',body:`<p class="intro-copy">생명 ${game.player.lives}/${game.maxLife} · 봄 ${game.bombs}/${game.maxBombs}</p>`,actions:'<button class="secondary" id="reward-bomb">봄 1 회복</button><button class="primary" id="reward-life">생명 1 회복</button>'}));
    $('reward-life').onclick=()=>resolveStageQuiz('life');$('reward-bomb').onclick=()=>resolveStageQuiz('bomb');
  }),()=>resolveStageQuiz());
}
function offerRevive() {
  hideAnnouncement();if(game.reviveRemaining<=0)return finish(false);
  const revivePower = !game.challenge && (game.artifacts.has('resurgence') || game.artifacts.has('miracle'));
  setModal(popup({title:'다시 일어설까요?',body:`<p class="intro-copy">문법 문제를 맞히면 생명 ${!game.challenge&&game.artifacts.has('resurgence')?game.maxLife:Math.min(2,game.maxLife)}으로 부활해요.${!game.challenge&&game.artifacts.has('miracle')?' 봄도 5개 얻어요.':''}${revivePower?' 파워는 최대가 돼요.':''}<br>${game.challenge?'챌린지 전체에서':'이번 던전에서'} 남은 기회 <b>${game.reviveRemaining}회</b></p>`,actions:'<button class="secondary" id="revive-decline">그만하기</button><button class="primary" id="revive-quiz">문법 풀고 부활</button>'}));
  $('revive-decline').onclick=()=>{game.revive(false);finish(false);};
  $('revive-quiz').onclick=()=>menus.quiz('grammar','다시 피어나는 별',correct=>{if(game.revive(correct))continueFlight();else if(game.reviveRemaining>0)offerRevive();else finish(false);});
}
function finish(won) {
  hideAnnouncement();
  if(won && !game.rewardSettled) {
    const shardsBefore=profile.dreamShards;
    recordDungeonClear(profile,chosenHero,chosenWeapon,game.challenge?6:startingStage,difficulty);
    game.achievementReward=profile.dreamShards-shardsBefore;
    game.weeklyReward=claimDungeon(profile,game.challenge?6:startingStage,game.mode,runRewardDate);
    game.rewardSettled=true;save();
  }
  const achievementMessage=game.achievementReward?` 심연 업적도 달성해서 꿈의결정 ${game.achievementReward}개를 받았어요.`:'';
  const weeklyMessage=won?(game.weeklyReward?`이번 주 첫 클리어! 아티팩트 뽑기권 ${game.weeklyReward.count}장을 받았어요.`:'이번 주 보상은 이미 받았어요.')+achievementMessage:'';
  const mode=DIFFICULTIES.find(d=>d.id===difficulty).name;
  app.style.setProperty('--accent', HEROES[chosenHero].color);
  const portrait=(rank,best)=>`<div class="meet">${best?'<em class="sticker">최고 기록!</em>':''}<img class="result-hero" src="${heroArtUrl(chosenHero)}" alt="${HEROES[chosenHero].name}">${rank?`<div class="rank-badge">랭크<b>${rank}</b></div>`:''}</div>`;
  const quizBonus=game.scoreBonus?`<p class="score-bonus">마지막 퀴즈 10% · +${game.scoreBonus.toLocaleString()}점</p>`:'';
  const stats=items=>`<div class="result-grid">${items.map(([name,value])=>`<div><small>${name}</small><b>${value}</b></div>`).join('')}</div>`;
  if(game.challenge) {
    setModal(popup({chip:`챌린지 · ${mode}`,title:won?'일곱 하늘 완주!':'여기까지 날았어요',tone:won?'good':'bad',body:`<div class="result">${portrait(won?game.rank:'')}<div class="result-score">${Math.round(game.score).toLocaleString()}</div>${quizBonus}<p class="score-bonus">보스 타임어택 총합 +${game.timeBonus.toLocaleString()}점${won?` · 랭크 ${game.rank} +${game.rankBonus.toLocaleString()}점`:''}</p>${stats([['도달',`${game.stageIndex*3+game.room+1}/21`],['유물',`${game.artifacts.size}/9`],['퍼펙트',game.stats.spellsCaptured]])}${weeklyMessage?`<p class="weekly-result">${weeklyMessage}</p>`:''}</div>`,
      actions:'<button class="secondary wide" id="result-artifacts">함께한 유물</button><button class="secondary" id="sortie-return">출격 준비로</button><button class="primary" id="again">다시 도전</button>'}));
    $('result-artifacts').onclick=()=>menus.runArtifacts(game,()=>finish(won));
    $('again').onclick=()=>startGame(0);$('sortie-return').onclick=showSortie;return;
  }
  const key=bestKey(),old=Number(saved.best?.[key])||0;
  if(!saved.best||typeof saved.best!=='object')saved.best={};
  saved.best[key]=Math.max(old,Math.round(game.score));save();
  setModal(popup({chip:`${DUNGEONS[startingStage].name} · ${mode}`,title:won?'던전 클리어!':'다음엔 닿을 거예요',tone:won?'good':'bad',body:`<div class="result">${portrait(won?game.rank:'',game.score>old)}<div class="result-score">${Math.round(game.score).toLocaleString()}</div>${quizBonus}${won?`<p class="score-bonus">보스 ${game.bossClearTime.toFixed(1)}초 +${game.timeBonus.toLocaleString()}점 · 랭크 ${game.rank} +${game.rankBonus.toLocaleString()}점</p>`:''}${stats([['최고 콤보',game.bestCombo],['스침',game.graze],won?['퍼펙트',game.stats.spellsCaptured]:['도달',`${game.room+1}/3`]])}<p class="${won?'weekly-result':'intro-copy'}">${won?weeklyMessage:'도서관에서 오답을 복습하거나 유물 조합을 바꿔 보세요.'}</p>${storageAvailable?'':'<p class="save-note">이 환경에서는 기록을 저장할 수 없어요. 켜 둔 동안에는 계속 플레이할 수 있어요.</p>'}</div>`,
    actions:'<button class="secondary" id="sortie-return">출격 준비로</button><button class="primary" id="again">다시 도전</button>'}));
  $('again').onclick=()=>startGame(startingStage);$('sortie-return').onclick=showSortie;
}
$('pause').innerHTML = icon('pause'); $('run-artifacts').innerHTML = icon('relic'); $('bomb').insertAdjacentHTML('afterbegin', icon('bloom'));
$('pause').onclick = pauseGame;
$('run-artifacts').onclick=()=>{if(game&&!game.finished&&game.phase!=='quiz'){pauseGame();menus.runArtifacts(game,resumeGame);}};
let bombPointerId = null, suppressBombClick = false, suppressBombTimer = 0;
function bombAllowed() { return !!(game && !paused && modal.hidden && !game.finished && ['wave', 'boss', 'warning'].includes(game.phase)); }
function activateBomb() { return bombAllowed() && game.bomb(); }
$('bomb').addEventListener('pointerdown', event => {
  if (event.button !== 0 || (pointer && event.pointerId === pointer.id)) return;
  event.preventDefault();
  bombPointerId = event.pointerId; suppressBombClick = true;
  clearTimeout(suppressBombTimer); suppressBombTimer = setTimeout(() => { suppressBombClick = false; }, 800);
  activateBomb();
});
$('bomb').addEventListener('click', event => {
  if (event.detail > 0 || suppressBombClick) { suppressBombClick = false; return; }
  activateBomb();
});
for (const name of ['pointerup', 'pointercancel', 'lostpointercapture']) $('bomb').addEventListener(name, event => { if (bombPointerId === event.pointerId) bombPointerId = null; });
world.addEventListener('pointerdown', event => {
  if (!game || paused || game.finished || game.phase === 'quiz' || pointer) return;
  event.preventDefault(); world.setPointerCapture(event.pointerId);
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
  if (!game) return;
  if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', ' ', 'Shift'].includes(event.key)) event.preventDefault();
  if (event.key === 'Escape') { // only the pause menu itself resumes: another dialog may already have changed the next run
    if (!paused) pauseGame(); else if (!assetLoadPending) ($('resume') || $('run-artifacts-back'))?.click();
    return;
  }
  if (paused || !modal.hidden) return;
  if (event.key === ' ' && !event.repeat) activateBomb(); keys.add(event.key.length === 1 ? event.key.toLowerCase() : event.key);
});
document.addEventListener('keyup', event => keys.delete(event.key.length === 1 ? event.key.toLowerCase() : event.key));
// Every button in the menus answers with a small sound; the flight has its own.
$('app').addEventListener('click', event => {
  const button = event.target.closest('button'); if (!button || button.disabled || (game && !paused && $('modal').hidden)) return;
  if (button.matches('#launch, #help-done, #random-launch')) audio.ui('go');
  else audio.ui(button.matches('.menu-close, [data-dismiss], .back, .secondary') ? 'back' : 'tap');
}, true);
document.addEventListener('visibilitychange', () => { if (document.hidden) { pauseGame(); audio.pause(); } });
window.addEventListener('blur', () => { keys.clear(); pointer = null; bombPointerId = null; });
window.addEventListener('resize', () => {
  if (!renderer || world.style.display === 'none') return;
  const previousHeight = renderer.height; renderer.resize();
  if (game) { const ratio = renderer.height / previousHeight; game.height = renderer.height; game.player.y *= ratio; game.player.targetY = game.player.y; game.move(game.player.x, game.player.y); }
});
// Read-only telemetry for diagnostics, including offline/browser regression checks.
Object.defineProperty(globalThis, 'astralDiagnostics', { get() { return {
  challenge:game?.challenge??chosenChallenge, artifacts:game?[...game.artifacts]:[], ready: !!art, phase: game?.phase || 'sortie', hero: chosenHero, random: chosenRandom, weapon: chosenWeapon, stage: game?.stageIndex ?? chosenStage,
  paused, score: game?.score || 0, power: game?.power || 0, bombs: game?.bombs ?? 0, lives: game?.player.lives ?? 0, maxLife:game?.maxLife, room:game?.room, difficulty, reviveUsed:game?.reviveUsed, maskUses:game?.maskUses,
  player: game ? { x: game.player.x, y: game.player.y } : null, bullets: game?.bullets.length || 0,
  frames: frameSamples.length, fps: frameSamples.length ? Math.round(frameSamples.length / frameSamples.reduce((a, b) => a + b, 0)) : 0,
  quality: renderer?.quality, renderFaults: renderer ? [...renderer.faults.keys()] : [], stats: game ? { ...game.stats } : null, storageAvailable, audioState: audio.context?.state || 'idle'
}; } });
async function boot() { try {
  [art] = await Promise.all([loadArt(), document.fonts?.load('900 20px "Astral Sans"', '별').catch(() => {})]); renderer = new Renderer(world, art);menus=new CampaignUI({profile,save,setModal,closeModal,toast,art,sound:(name,tone)=>{void audio.ui(name,tone);},onLibraryClose:()=>{closeModal();showSortie();}}); $('loading').hidden = true; showSortie();
} catch (error) {
  $('loading').innerHTML = `<h1>별빛을 불러오지 못했어요</h1><p>파일을 다시 열어주세요.</p><span id="load-error"></span>`;
  $('load-error').textContent = error.message;
} }
boot();
