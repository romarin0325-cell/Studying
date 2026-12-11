import { HEROES, STAGES, DUNGEONS, clamp } from './content.js';
import { COSTUMES, costumeForHero, createProfile, heroAvailable, dailyHeroes, claimDungeon, DIFFICULTIES, normalizeDifficulty, RANDOM_DAILY_LIMIT, randomHero, consumeRandom, randomRemaining, recordDungeonClear, weeklyEvent } from './meta.js';
import { CampaignUI } from './menus.js';
import { Game } from './engine.js';
import { Renderer, loadArt } from './render.js';
import { AudioDirector } from './audio.js';

const $ = id => document.getElementById(id);
const app = $('app'), screen = $('screen'), modal = $('modal'), hud = $('hud'), world = $('world');
const audio = new AudioDirector();
const storeKey = 'astral-bloom-v1';
let saved = {}, storageAvailable = true;
try { saved = JSON.parse(localStorage.getItem(storeKey) || '{}') || {}; } catch { storageAvailable = false; }
const preferences = saved.settings && typeof saved.settings === 'object' ? saved.settings : {};
const profile = createProfile(saved.campaign);
if((Number(saved.campaign?.version)||0)<3 && saved.best) {
  for(const mode of ['easy','normal','hard'])if(saved.best[`${mode}-3`]!==undefined){saved.best[`${mode}-5`]=saved.best[`${mode}-3`];delete saved.best[`${mode}-3`];}
}
let chosenHero = clamp(Number(preferences.hero) || 0, 0, HEROES.length-1), chosenWeapon = 0, chosenStage = 0;
if(!heroAvailable(profile,chosenHero)) chosenHero=dailyHeroes()[0];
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
let blindFrames = 0, frameError = null;
function costumeIndex(hero) { const costume=costumeForHero(profile,hero);return costume?COSTUMES.findIndex(item=>item.id===costume.id):-1; }
function heroArtUrl(hero) { const index=costumeIndex(hero);return index<0?art.urls.heroes[hero]:art.urls.costumes[index]; }
function bombDetails(index,active=false) {
  const has=id=>active&&game?game.artifacts.has(id):profile.equipped.includes(id)&&profile.owned.includes(id);
  if(has('holyflame'))return {bomb:'홀리플레임',bombInfo:'모든 적에게 기본 피해 20000 · 무적 2초. 남은 봄을 모두 소모하고 파워와 누적 P를 초기화해요.'};
  return has('sun') ? {bomb:'코로나',bombInfo:'황금의 태양이 모든 적에게 피해를 줘요. 지속시간과 무적시간은 1초예요.'} : HEROES[index];
}
function powerRequirement(index=chosenHero) { return ([0,7].includes(index)?4:3)-(profile.equipped.includes('dew')?1:0); }
function save() {
  saved.campaign = profile;
  saved.settings = { hero: chosenHero, random: chosenRandom, mode: difficulty, sound: audio.enabled };
  if (!storageAvailable) return false;
  try { localStorage.setItem(storeKey, JSON.stringify(saved)); return true; } catch { storageAvailable = false; return false; }
}
function toast(text) { clearTimeout(toastTimer); $('toast').textContent = text; $('toast').classList.add('visible'); toastTimer = setTimeout(() => $('toast').classList.remove('visible'), 1800); }
function announce(eyebrow, title, copy = '', duration = 2400, bomb = false) {
  clearTimeout(announcementTimer); const el = $('announcement');
  el.innerHTML = `<small>${eyebrow}</small><h2>${title}</h2>${copy ? `<p>${copy}</p>` : ''}`;
  el.className = `visible ${bomb ? 'bomb-announcement' : ''}`;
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
function closeModal() { modal.hidden = true; modal.innerHTML = ''; modal.classList.remove('menu-modal'); delete modal.dataset.menuKind; if(modalOpener?.isConnected)modalOpener.focus({preventScroll:true}); }
modal.addEventListener('keydown',event=>{
  if(event.key==='Escape'){const dismiss=modal.querySelector('[data-dismiss]');if(dismiss){event.preventDefault();dismiss.click();}return;}
  if(event.key!=='Tab')return;
  const controls=[...modal.querySelectorAll('button:not(:disabled),input:not(:disabled),[tabindex="0"]')].filter(el=>el.getClientRects().length);
  const first=controls[0],last=controls.at(-1);if(!first)return;
  if(event.shiftKey&&(document.activeElement===first||document.activeElement===modal.querySelector('.panel'))){event.preventDefault();last.focus();}
  else if(!event.shiftKey&&document.activeElement===last){event.preventDefault();first.focus();}
});
function syncSound() { document.querySelectorAll('.sound-toggle').forEach(b => { b.textContent = audio.enabled ? '♪' : '♩'; b.setAttribute('aria-label', audio.enabled ? '소리 끄기' : '소리 켜기'); b.setAttribute('aria-pressed', String(audio.enabled)); }); }
function soundClick() { audio.setEnabled(!audio.enabled); if (audio.enabled && !paused) audio.start(); save(); syncSound(); }
function bindSounds() { document.querySelectorAll('.sound-toggle').forEach(b => { b.onclick = soundClick; }); syncSound(); }
function syncFullscreen() {
  const button=$('fullscreen');if(!button)return;
  const active=!!document.fullscreenElement;
  button.textContent=active?'⤢':'⛶';button.setAttribute('aria-label',active?'전체화면 나가기':'전체화면');button.setAttribute('aria-pressed',String(active));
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
function showSortie() {
  if(DUNGEONS[chosenStage]?.event)chosenStage=weeklyEvent().id;
  const oldSortie=screen.querySelector('.sortie');
  if(oldSortie&&!screen.hidden){sortieScroll.top=oldSortie.scrollTop;sortieScroll.roster=screen.querySelector('.roster')?.scrollLeft||0;}
  cancelAnimationFrame(raf); game = null; paused = false; keys.clear(); pointer = null; bombPointerId = null; audio.boss = false;
  hideAnnouncement(); closeModal(); hud.hidden = true; world.style.display = 'none'; screen.hidden = false;
  if (!chosenRandom && HEROES[chosenHero].hidden) chosenHero=dailyHeroes()[0];
  const hero = HEROES[chosenHero], stage = STAGES[chosenStage];
  app.style.setProperty('--accent', hero.color); app.style.setProperty('--scene', `url("${art.urls.worlds[chosenStage]}")`);
  $('ambient').style.backgroundImage = `url("${art.urls.worlds[chosenStage]}")`;
  // Picking another hero or weapon redraws this screen. Pictures that were already shown are kept as the
  // same elements, so the phone does not decode them again and the row of portraits does not blink.
  const shownImages=new Map();
  for(const img of screen.querySelectorAll('.sortie img'))if(img.complete&&img.naturalWidth){const src=img.getAttribute('src');shownImages.set(src,[...(shownImages.get(src)||[]),img]);}
  screen.innerHTML = `<section class="sortie">
    <header class="masthead"><div class="brand"><i>✧</i> ASTRAL BLOOM</div><div class="masthead-actions"><button class="round-button" id="achievements" aria-label="업적">♕</button><button class="round-button" id="fullscreen" aria-label="전체화면">⛶</button><button class="round-button" id="help" aria-label="플레이 방법">?</button><button class="round-button sound-toggle" aria-label="소리 끄기">♪</button></div></header>
    <div class="sortie-top"><div class="hero-heading"><span class="small-caps">${chosenRandom?'새로운 만남을 향해':hero.title}</span><h1>${chosenRandom?'랜덤':hero.name}</h1><span class="english-name">${chosenRandom?'A CHANCE ENCOUNTER':hero.en}</span></div>${chosenRandom?'':`<p class="hero-trait"><b>${hero.trait.name}</b><span>${hero.trait.text}</span></p>`}<span class="hero-index">0${chosenHero + 1}</span><div class="hero-aura" style="--orbit-delay:-${(performance.now()/1000%90).toFixed(2)}s"></div><button class="hero-portrait" id="wardrobe-hotspot" aria-label="${hero.name} 초상화로 의상실 열기"><img class="hero-large ${chosenRandom?'random-portrait':''}" src="${heroArtUrl(chosenHero)}" alt="${hero.name}의 SD 일러스트"></button><p class="hero-quote">“${chosenRandom?'오늘의 수호자, 혹은 숨겨진 이야기와 만나요.':hero.quote}”</p></div>
    <div class="sortie-controls"><p class="rotation-note">${menus.rotationLabel()}</p><nav class="roster" aria-label="캐릭터 선택">${HEROES.flatMap((h, i) => h.hidden ? [] : `<button class="${!chosenRandom && i === chosenHero ? 'active' : ''}" data-hero="${i}" aria-label="${h.name} 선택${heroAvailable(profile,i)?'':' · 문법 해금'}" aria-pressed="${!chosenRandom && i === chosenHero}"><img src="${heroArtUrl(i)}" alt=""><span>${heroAvailable(profile,i)?'':'◇ '}${h.name}</span></button>`).join('')}<button id="random-hero" class="${chosenRandom?'active':''}" aria-pressed="${chosenRandom}"><span class="random-sigil">✧</span><span>랜덤</span></button></nav>
    <div class="section-heading"><h2>공격 스타일</h2><small>${chosenRandom?'출격 전 만남과 스타일 선택':'두 가지 빛, 서로 다른 궤적'}</small></div>
    <div class="weapons ${chosenRandom?'random-weapons-placeholder':''}" ${chosenRandom?'inert aria-hidden="true"':''}>${hero.weapons.map((w, i) => `<button class="weapon-card ${i === chosenWeapon ? 'selected' : ''}" data-weapon="${i}" aria-pressed="${i === chosenWeapon}"><strong>${w.name}</strong><small>${w.tag}</small></button>`).join('')}</div>
    <p class="weapon-description">${chosenRandom?`모든 수호자 9명이 같은 확률로 등장해요. 오늘 ${randomRemaining(profile)}/${RANDOM_DAILY_LIMIT}회 남음 · 하루 기본 ${RANDOM_DAILY_LIMIT}회, 리셋권 사용 시 추가 가능. 추첨 결과를 보면 1회 소모해요.`:hero.weapons[chosenWeapon].description}</p>

         <nav class="route campaign-route" aria-label="출격 준비"><button id="dungeons" class="${chosenChallenge?'challenge-route':''}" ${chosenChallenge?`style="--route-art:url('${art.urls.worlds[6]}')"`:''}><small>${chosenChallenge?'챌린지':'던전'} · ${DIFFICULTIES.find(d=>d.id===difficulty).name}</small><b>${chosenChallenge?'챌린지':stage.name} ⌄</b></button><button id="equipment"><small>유물 ${profile.equipped.length}/3 · 뽑기권 ${profile.tickets.length}</small><b>유물함</b></button><button id="shop"><small>꿈의결정 ${profile.dreamShards}</small><b>상점</b></button><button id="library"><small>LEARNING</small><b>도서관</b></button></nav>
    <button class="launch" id="launch">${chosenChallenge?'챌린지':stage.name} 출격<span>${chosenChallenge?'SEVEN SKIES · 21 STAGES':'THREE STAGES'}</span><b>→</b></button>
    <div class="footer-note"><span>◇ 다른 요일 수호자 · 문법으로 오늘 해금</span><span>${chosenChallenge?'SEVEN SKIES · 21 STAGES':'BEST '+Number(saved.best?.[bestKey()] || 0).toLocaleString()}</span></div></div>
  </section>`;
  for(const img of screen.querySelectorAll('.sortie img')){const kept=shownImages.get(img.getAttribute('src'))?.shift();if(!kept)continue;kept.className=img.className;kept.alt=img.alt;img.replaceWith(kept);}
  screen.querySelectorAll('[data-hero]').forEach(b => b.onclick = () => menus.chooseHero(Number(b.dataset.hero),()=>{ chosenRandom = false; chosenHero = Number(b.dataset.hero); chosenWeapon = 0; save(); showSortie(); }));
  screen.querySelectorAll('[data-weapon]').forEach(b => b.onclick = () => { chosenWeapon = Number(b.dataset.weapon); showSortie(); });
  screen.querySelectorAll('[data-stage]').forEach(b => b.onclick = () => { chosenStage = Number(b.dataset.stage); showSortie(); });
  $('dungeons').onclick=()=>menus.dungeons(chosenChallenge?6:chosenStage,difficulty,(stage,mode,challenge=false)=>{chosenStage=stage;chosenChallenge=challenge;difficulty=mode;save();showSortie();});
  $('equipment').onclick=()=>menus.equipment(showSortie);$('shop').onclick=()=>menus.shop(showSortie);$('library').onclick=()=>menus.library();
  $('wardrobe-hotspot').onclick=()=>menus.wardrobe(showSortie,chosenHero);
  $('help').onclick = () => showHelp(false);$('achievements').onclick=()=>menus.achievements();
  $('random-hero').onclick=()=>{chosenRandom=true;save();showSortie();};
  syncFullscreen();$('fullscreen').onclick=toggleFullscreen;
  $('launch').onclick = () => { audio.start(); if (!saved.tutorial) showHelp(true); else startGame(); };
  bindSounds();
  screen.querySelector('.sortie').scrollTop=sortieScroll.top;screen.querySelector('.roster').scrollLeft=sortieScroll.roster;
}
function showHelp(launchAfter) {
  const hero = bombDetails(chosenHero);
  const bombTitle = chosenRandom ? '랜덤으로 만나는 수호자' : hero.bomb;
  const bombInfo = chosenRandom ? `수호자를 만난 뒤 두 공격 형태 중 하나를 선택해요. 하루 기본 ${RANDOM_DAILY_LIMIT}회, 리셋권 사용 시 추가 가능. 모든 수호자는 같은 확률이에요. 필살기는 캐릭터와 유물에 따라 달라지며, 출격 전에 효과를 확인할 수 있어요.` : hero.bombInfo;
  setModal(`<span class="small-caps">YOUR FIRST FLIGHT</span><h2>별의 잔향</h2><p class="intro-copy">익숙한 하늘과 매주 새로운 만남.<br>손끝으로 작은 빛을 지켜주세요.</p>
    <div class="help-list"><div><em>↔</em><span><b>손가락을 편하게 드래그</b>누른 위치에서 움직인 만큼 이동해요. 공격은 자동이에요.</span></div><div><em><i class="core-dot"></i></em><span><b>중앙의 작은 코어만 조심</b>머리와 망토에는 맞아도 괜찮아요. 가까이 피하면 점수 보너스!</span></div><div><em>❖</em><span><b>${bombTitle}</b>${bombInfo}</span></div>${chosenRandom?'':`<div><em>✧</em><span><b>고유 특성 · ${HEROES[chosenHero].trait.name}</b>${HEROES[chosenHero].trait.text}</span></div>`}<div><em>✦</em><span><b>파워업과 보물 수집</b>P ${['','한','두','세','네'][powerRequirement()]} 개마다 화력이 올라요. 화면 위쪽으로 가면 보물이 모여요.</span></div></div>
    <p class="tiny-note">키보드: 방향키 / WASD 이동 · Shift 정밀 이동 · Space 봄 · Esc 일시정지<br>던전당 3스테이지. 1·2스테이지 뒤 퀴즈는 생명이나 봄 회복, 마지막 퀴즈는 최종 점수 +10%. 퀴즈 도전은 선택이에요. 주간 첫 클리어로 유물 뽑기권을 모아보세요.</p>
    <button class="primary" id="help-done">${launchAfter ? (chosenRandom ? '수호자 만나기' : '준비됐어요 · 출격') : '알겠어요'}</button>`);
  $('help-done').onclick = () => { saved.tutorial = true; save(); closeModal(); if (launchAfter) startGame(); };
}
async function startGame(stage = chosenStage, randomResolved = false) {
  if(chosenRandom && !randomResolved){
    const draw=consumeRandom(profile);
    if(draw===null){setModal(`<h2>오늘의 만남을 모두 사용했어요</h2><p class="intro-copy">랜덤 출격은 하루 기본 ${RANDOM_DAILY_LIMIT}회예요. 리셋권이 있으면 상점에서 횟수를 되돌릴 수 있어요. 자정 이후 다시 ${RANDOM_DAILY_LIMIT}회를 만나요. 일반 캐릭터로는 계속 출격할 수 있어요.</p><button class="primary" id="random-limit-return">출격 준비로</button>`);$('random-limit-return').onclick=showSortie;return;}
    chosenHero=draw;chosenWeapon=0;save();
    const hero=HEROES[chosenHero];
    setModal(`<span class="small-caps">${hero.hidden?'HIDDEN ENCOUNTER':'YOUR COMPANION'}</span><h2>${hero.name}</h2><img class="result-hero" src="${heroArtUrl(chosenHero)}" alt="${hero.name}"><p class="intro-copy">${hero.description}</p><div class="random-weapons">${hero.weapons.map((w,i)=>`<button class="secondary ${i===0?'selected':''}" data-random-weapon="${i}" aria-pressed="${i===0}"><b>${w.name}</b><small>${w.description}</small></button>`).join('')}</div><p class="tiny-note">필살기 · ${bombDetails(chosenHero).bomb}<br>${bombDetails(chosenHero).bombInfo}<br>고유 특성 · ${hero.trait.name}<br>${hero.trait.text}</p><button class="primary" id="random-launch">이 모습으로 출격</button><button class="secondary" id="random-cancel">출격 준비로</button>`);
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
  paused = false; keys.clear(); pointer = null; accumulator = 0; last = 0; frameSamples = []; startingStage = stage;
  const setup = { hero: chosenHero, weapon: chosenWeapon, stage, challenge:chosenChallenge, artifacts:profile.equipped.filter(id=>profile.owned.includes(id)), height: renderer.height, mode: difficulty };
  const costume = costumeIndex(chosenHero); // the same setup again (a retry) is already warm
  renderer.prewarm(onEvent => { const g = new Game({ ...setup, seed: 7, onEvent }); g.costumeIndex = costume; return g; }, JSON.stringify([setup, costume]));
  game = new Game({ ...setup, seed: 1471 + ++runCount, onEvent: handleEvent });
  game.costumeIndex=costumeIndex(chosenHero);
  $('run-artifacts').hidden=!game.challenge;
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
    announce(`STAGE ${event.room+1} / 3`, DUNGEONS[event.stage].rooms[event.room], '');
  }
  if (event.type === 'warning') { audio.boss = true; announce('GUARDIAN APPROACHING', STAGES[game.stageIndex].boss, `“${game.stage.intro}”`, 2900); }
  if (event.type === 'spellDeclare') declareSpell(event);
  if (event.type === 'bomb') announce('ASTRAL BLOOM', event.holyflame?'홀리플레임':event.corona?'코로나':HEROES[event.hero].bomb, '', 1150, true);
  buzz(event);
  if (event.type === 'powerup') toast(`✦ SHOT POWER ${game.power}`);
  if (event.type === 'heal') toast('♡ 생명 회복');
  if (event.type === 'bossDefeated') { audio.boss = false; announce('SKY LIBERATED', '하늘을 되찾았어요', `“${game.stage.outro}”`, 3000); }
  if (event.type === 'sentinel') announce('SENTINEL APPROACHING',event.name,'관문을 지키는 수호자가 나타났어요.',2200);
  if (event.type === 'roomClear') announce('STAGE CLEAR','다음 하늘을 위한 한 페이지','잠시 쉬며 별의 말을 기억해요.',2600);
  if (event.type === 'quiz') showStageQuiz(event.kind);
  if (event.type === 'defeat') offerRevive();
  if (event.type === 'victory') finish(true);
}
// Spell declaration: the card's chapter title ("…의 장") and name sweep in across the boss cut.
let spellBannerTimer;
function declareSpell(event) {
  const el = $('spell-banner'); clearTimeout(spellBannerTimer); hideAnnouncement();
  el.innerHTML = `<small>${event.sign || 'SPELL CARD'}</small><strong>「${event.name}」</strong>${event.declare ? `<em>${event.declare}</em>` : ''}`;
  el.style.setProperty('--spell', event.color || '#ffffff'); el.className = ''; void el.offsetWidth; el.className = 'visible';
  spellBannerTimer = setTimeout(() => { el.className = ''; }, 2100);
}
// Short haptic pulses on phones (ignored where unsupported).
const BUZZ = { hurt: [70, 40, 110], bomb: [35], spellBreak: [20, 30, 20], bossDefeated: [60, 50, 60, 50, 140], sentinelDefeated: [40, 30, 60] };
function buzz(event) {
  const pattern = event.type === 'kill' && (event.elite || event.miniboss) ? [18] : BUZZ[event.type];
  if (pattern && audio.enabled && typeof navigator.vibrate === 'function') try { navigator.vibrate(pattern); } catch {}
}
// The HUD is refreshed about 12 times a second. Writing a value that has not changed still makes
// the browser redo style and layout, so each write first checks the value on the page.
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
  setText('barrier-status', game.player.barrier ? '◇ 보호막' : '');
  const holding = game.phase === 'wave' && game.room === 0 && game.time >= game.stage.duration && game.enemies.some(e => e.hp > 0 && !e.boss && (e.elite || e.miniboss));
  setProp('hold-note', 'hidden', !holding);
  setText('bomb-count', String(game.bombs)); setProp('bomb', 'disabled', game.bombTime > 0 || (game.bombs <= 0 && !(game.artifacts.has('mask')&&game.player.lives>1&&game.maskUses<3)) || !['wave', 'boss', 'warning'].includes(game.phase));
  setStyle('combo-hud', 'opacity', game.combo > 1 ? '1' : '0'); setText('combo', `${game.combo} COMBO`); setText('multiplier', `SCORE ×${game.multiplier}`);
  setStyle('combo-meter', 'transform', `scaleX(${Math.max(0, game.comboTime / game.comboDuration)})`);
  const bossVisible = ['warning', 'boss'].includes(game.phase) && game.boss;
  const card = bossVisible ? game.stageSpells?.[Math.max(0, game.bossPattern)] : null;
  setText('pattern-name', bossVisible ? (card?.name || game.stage.pattern[Math.max(0, game.bossPattern)]) : '');
  setText('spell-sign', card?.sign || '');
  setProp('boss-hud', 'hidden', !bossVisible);
  if (bossVisible) {
    const b = game.boss, total = game.stageSpells?.length || 3, left = Math.max(0, total - Math.max(0, game.bossPattern) - 1);
    const limit = card?.time ?? 40, remaining = b.card >= 0 ? Math.max(0, limit - (b.started ? b.cardTime : 0)) : limit;
    setText('boss-name', game.stage.boss); setText('boss-stars', '★'.repeat(left));
    const timer = setText('boss-phase', remaining.toFixed(remaining < 10 ? 1 : 0).padStart(2, '0')); setClass(timer, 'urgent', b.card >= 0 && remaining < 10);
    setStyle('boss-health', 'width', `${Math.max(0, b.hp / b.maxHp) * 100}%`);
    const bonus = $('spell-bonus');
    if (b.card < 0) setText('spell-bonus', '');
    else if (b.spellFailed) { setText('spell-bonus', 'BONUS FAILED'); setClass(bonus, 'failed', true); }
    else { setText('spell-bonus', `BONUS ${(Math.round((4000 + game.stageIndex * 700 + remaining * 160) / 10) * 10).toLocaleString()}`); setClass(bonus, 'failed', false); }
  }
}
const BLIND_LIMIT = 3;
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
  setModal(`<span class="small-caps">A MOMENT BETWEEN STARS</span>${reason==='blind'?'<h2>게임을 멈췄어요</h2><p class="intro-copy">화면을 제대로 그리지 못했어요.<br>계속해도 다시 멈추면 출격 화면으로 나가 주세요.</p>':`<h2>잠시, 숨 고르기</h2><p class="intro-copy">${game.stage.name}<br>별들은 여기서 기다리고 있어요.</p>`}<button class="primary" id="resume">계속 날아가기</button>${game.challenge?'<button class="secondary" id="pause-artifacts">현재 적용 유물</button>':''}<button class="secondary" id="restart">${game.challenge?'챌린지':'던전'} 처음부터 다시 시작</button><button class="secondary" id="return">출격 화면으로</button><p class="tiny-note">${game.challenge?'다시 시작하면 마도제국부터 시작하며 이번에 얻은 유물은 사라져요.':'다시 시작하면 현재 던전의 1스테이지를 생명·화력·점수 초기 상태로 플레이해요.'}</p>`);
  if($('pause-artifacts'))$('pause-artifacts').onclick=()=>menus.runArtifacts(game,()=>{paused=false;pauseGame();});
  $('resume').onclick = resumeGame; $('restart').onclick = () => startGame(game.stageIndex); $('return').onclick = showSortie;
}
function resumeGame() { if (!game || !paused) return; paused = false; closeModal(); audio.start(); last = 0; accumulator = 0; raf = requestAnimationFrame(frame); }
function continueFlight() {closeModal();audio.start();renderHud();last=0;accumulator=0;keys.clear();pointer=null;bombPointerId=null;raf=requestAnimationFrame(frame);}
async function resolveStageQuiz(reward=null){
  if(game.challenge&&game.room===2&&game.stageIndex<6)await art.ensureStage(game.stageIndex+1);
  game.completeQuiz(reward);if(!game.finished)continueFlight();
}
function showStageQuiz(kind) {
  hideAnnouncement();keys.clear();pointer=null;bombPointerId=null;
  const relicReward=game.challenge && game.room===2 && game.stageIndex<6;
  menus.offerQuiz('퀴즈에 도전하고 보상을 받을까요?', relicReward?'정답을 맞히면 세 유물 중 하나를 골라 이번 챌린지에 추가해요.':game.room===2?'정답을 맞히면 최종 점수가 10% 증가해요.':'정답을 맞히면 생명 1 또는 봄 1을 회복해요. 건너뛰면 바로 다음 스테이지로 이동해요.', ()=>menus.quiz(kind,'퀴즈',correct=>{
    if(!correct){void resolveStageQuiz();return;}
    if(relicReward){menus.challengeReward(game,async()=>{await art.ensureStage(game.stageIndex);continueFlight();});return;}
    if(game.room===2){resolveStageQuiz('score');return;}
    setModal(`<span class="small-caps">A LITTLE RECOVERY</span><h2>기억이 힘이 되었어요</h2><p class="intro-copy">생명 ${game.player.lives}/${game.maxLife} · 봄 ${game.bombs}/${game.maxBombs}</p><button class="primary" id="reward-life">생명 1 회복</button><button class="secondary" id="reward-bomb">봄 1 회복</button>`);
    $('reward-life').onclick=()=>void resolveStageQuiz('life');$('reward-bomb').onclick=()=>void resolveStageQuiz('bomb');
  }),()=>void resolveStageQuiz());
}
function offerRevive() {
  hideAnnouncement();if(game.reviveRemaining<=0)return finish(false);
  const revivePower = !game.challenge && (game.artifacts.has('resurgence') || game.artifacts.has('miracle'));
  setModal(`<span class="small-caps">ONE MORE FLIGHT</span><h2>한 번 더 날아볼까요?</h2><p class="intro-copy">문법 문제를 맞히면 생명 ${!game.challenge&&game.artifacts.has('resurgence')?game.maxLife:Math.min(2,game.maxLife)}으로 부활해요.<br>${game.challenge?'챌린지 전체':'던전 도전'}에서 남은 부활 기회는 ${game.reviveRemaining}회예요.${!game.challenge&&game.artifacts.has('miracle')?' 부활하면 봄 5개도 얻어요.':''}${revivePower?' 파워는 최대가 돼요.':''}</p><button class="primary" id="revive-quiz">문법으로 다시 일어나기</button><button class="secondary" id="revive-decline">이번 비행 마치기</button>`);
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
  const achievementMessage=game.achievementReward?` 심연 업적 완료! 꿈의결정 ${game.achievementReward}개를 받았어요.`:'';
  const weeklyMessage=won?(game.weeklyReward?`이번 주 첫 클리어! 아티팩트 뽑기권 ${game.weeklyReward.count}장을 받았어요.`:'이번 주 보상은 이미 받았어요.')+achievementMessage:'이번 주 첫 클리어에 도전해보세요.';
  if(game.challenge) {
    setModal(`<span class="small-caps">SEVEN SKIES · ${DIFFICULTIES.find(d=>d.id===difficulty).name}</span><h2>${won?'모든 하늘의 끝에서':'다시 이어질 여행'}</h2><img class="result-hero" src="${heroArtUrl(chosenHero)}" alt="${HEROES[chosenHero].name}"><p class="intro-copy">${DUNGEONS[game.stageIndex].name} · ${game.room+1}/3<br>스테이지 ${game.stageIndex*3+game.room+1}/21 · 유물 ${game.artifacts.size}/9</p><div class="result-score">${Math.round(game.score).toLocaleString()}</div>${game.scoreBonus?`<p class="score-bonus">마지막 퀴즈 +10% · +${game.scoreBonus.toLocaleString()}점</p>`:''}<p class="score-bonus">보스 타임어택 총합 +${game.timeBonus.toLocaleString()}점${won?`<br>RANK ${game.rank} · +${game.rankBonus.toLocaleString()}점`:''}</p><button class="secondary" id="result-artifacts">함께한 유물</button><button class="primary" id="again">챌린지 처음부터 다시 도전</button><button class="secondary" id="sortie-return">출격 준비로</button>`);
    const reward=document.createElement('p');reward.className='intro-copy weekly-result';reward.textContent=weeklyMessage;
    $('result-artifacts').before(reward);
    $('result-artifacts').onclick=()=>menus.runArtifacts(game,()=>finish(won));
    $('again').onclick=()=>startGame(0);$('sortie-return').onclick=showSortie;return;
  }
  const ticket=game.weeklyReward;
  const key=bestKey(),old=Number(saved.best?.[key])||0;
  if(!saved.best||typeof saved.best!=='object')saved.best={};
  saved.best[key]=Math.max(old,Math.round(game.score));save();
  const rank=won?game.rank:'—';
  const message=won?(ticket?`이번 주 첫 클리어! 아티팩트 뽑기권 ${ticket.count}장을 받았어요.`:'이 던전의 주간 보상은 이미 받았어요. 다른 던전에도 도전해보세요.')+achievementMessage:'도서관에서 오답을 복습하고 유물 조합을 바꿔보세요.';
  setModal(`<span class="small-caps">${won?'DUNGEON LIBERATED':'THE STARS WILL WAIT'}</span><h2>${won?DUNGEONS[startingStage].name+' 클리어':'다음 비행을 기다릴게요'}</h2><img class="result-hero" src="${heroArtUrl(chosenHero)}" alt="${HEROES[chosenHero].name}"><p class="intro-copy">${message}</p><div class="result-score">${Math.round(game.score).toLocaleString()}</div>${game.scoreBonus?`<p class="score-bonus">마지막 퀴즈 +10% · +${game.scoreBonus.toLocaleString()}점</p>`:''}${won?`<p class="score-bonus">보스 시간 ${game.bossClearTime.toFixed(1)}초 · +${game.timeBonus.toLocaleString()}점<br>RANK ${rank} · +${game.rankBonus.toLocaleString()}점</p>`:''}<span class="small-caps">${game.score>old?'NEW PERSONAL BEST':'RANK '+rank} · ${DIFFICULTIES.find(d=>d.id===difficulty).name}</span><div class="result-grid"><div><small>최고 콤보</small><b>${game.bestCombo}</b></div><div><small>스침 보너스</small><b>${game.graze}</b></div><div><small>도달 스테이지</small><b>${game.room+1}/3</b></div></div><button class="primary" id="again">던전 처음부터 다시 도전</button><button class="secondary" id="sortie-return">출격 준비로</button><p class="save-note">${storageAvailable?'기록과 수집 현황을 이 기기에 저장했어요.':'이 환경에서는 기록을 저장할 수 없어요. 현재 실행 중에는 계속 플레이할 수 있어요.'}</p>`);
  $('again').onclick=()=>startGame(startingStage);$('sortie-return').onclick=showSortie;
}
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
  if (event.key === 'Escape') { if (paused) resumeGame(); else pauseGame(); return; }
  if (paused || !modal.hidden) return;
  if (event.key === ' ' && !event.repeat) activateBomb(); keys.add(event.key.length === 1 ? event.key.toLowerCase() : event.key);
});
document.addEventListener('keyup', event => keys.delete(event.key.length === 1 ? event.key.toLowerCase() : event.key));
document.addEventListener('visibilitychange', () => { if (document.hidden) { pauseGame(); audio.pause(); } });
window.addEventListener('blur', () => { keys.clear(); pointer = null; bombPointerId = null; });
window.addEventListener('resize', () => {
  if (!renderer || world.style.display === 'none') return;
  const previousHeight = renderer.height; renderer.resize();
  if (game) { const ratio = renderer.height / previousHeight; game.height = renderer.height; game.player.y *= ratio; game.player.targetY = game.player.y; game.move(game.player.x, game.player.y); game.dropEventSubpatterns(true); }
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
  art = await loadArt(); renderer = new Renderer(world, art);menus=new CampaignUI({profile,save,setModal,closeModal,toast,art,onLibraryClose:()=>{closeModal();showSortie();}}); $('loading').hidden = true; showSortie();
} catch (error) {
  $('loading').innerHTML = `<div class="loading-sigil">✧</div><h1>별빛을 불러오지 못했어요</h1><p>파일을 다시 열어주세요.</p><span id="load-error"></span>`;
  $('load-error').textContent = error.message;
} }
boot();
