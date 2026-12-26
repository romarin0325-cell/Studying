// Every screen between two flights. Built from the original's pieces (same classes, same style.css),
// without quizzes, lessons, days or weeks.
import { HEROES, DUNGEONS } from '../base/content.js';
import { ARTIFACTS, COLLECTIBLE_ARTIFACTS, COSTUMES, equipCostume, artifactText } from '../base/meta.js';
import { icon } from '../base/icons.js';
import { RELEASE } from './release.js';
import { JOURNEY, CHALLENGE, LEVELS, cleared, journeyCount, dungeonOpen, challengeOpen, eventOpen, eventWon, currentEvent, eventLeft, guardians, rewardsOf, drawAll, wearBest, recommended, buyCostume, canDress, slotsOf, hardestPlace } from './campaign.js';
import { STOPS, NOTE_LENGTH, cleanName, flightsBand } from './online-schema.js';
import { newKey } from './online.js';
import { esc, iga, ro, clock } from './words.js';

const $ = id => document.getElementById(id);
const all = (selector, run) => document.querySelectorAll(selector).forEach(run);
const RARITY = { normal: { name: '일반', stars: 1 }, rare: { name: '레어', stars: 2 }, epic: { name: '에픽', stars: 3 } };
const relic = id => ARTIFACTS.find(a => a.id === id);
export const levelName = level => RELEASE.difficulties[level].name;
export const popup = ({ chip = '', title, body = '', actions = '', tone = '' }) => `<header class="pop-head ${tone}">${chip ? `<span class="small-caps">${chip}</span>` : ''}<h2>${title}</h2></header><div class="pop-body">${body}</div>${actions ? `<footer class="pop-actions">${actions}</footer>` : ''}`;

const RANK_ERRORS = { taken: '이미 쓰고 있는 이름이에요. 다른 이름을 적어 주세요.', invalid: '이름은 한글, 영문, 숫자, _ 로 2~12자예요.', gone: '이 이름의 등록이 풀렸어요. 다시 등록해 주세요.', version: '게임이 새로워졌어요. 새로고침한 뒤 다시 해 주세요.', busy: '지금은 요청이 많아요. 잠시 뒤 다시 해 주세요.', unavailable: '랭킹을 잠시 쉬고 있어요.', network: '랭킹에 연결하지 못했어요.', forbidden: '이 기기에서 등록한 이름이 아니에요.' };

export class Menus {
  // options: profile, save, setModal, closeModal, toast, art, sound, ranking, notes, at (names the open screen)
  constructor(options) { Object.assign(this, options); }
  relicImage(id) { return `<img src="${this.art.urls.relics[ARTIFACTS.findIndex(a => a.id === id)]}" alt="">`; }
  costumeArt(costume) { return this.art.urls.costumes[COSTUMES.findIndex(item => item.id === costume.id)]; }
  heroArt(hero) { const id = this.profile.costumesEquipped[hero], costume = COSTUMES.find(c => c.id === id && c.hero === hero && this.profile.costumesOwned.includes(id)); return costume ? this.costumeArt(costume) : this.art.urls.heroes[hero]; }
  shards() { return `<div class="shop-balance pill"><span class="sr-only">꿈의결정 </span><img src="${this.art.urls.shopItems[0]}" alt=""><strong>${this.profile.shards.toLocaleString()}</strong></div>`; }

  menu({ kind, title, subtitle = '', closeId, onClose, tools = '', body = '', footer = '', compact = false }) {
    this.at?.('menu');
    this.setModal(`<header class="menu-header"><button class="menu-close" id="${closeId}" data-dismiss aria-label="닫기">${icon('back')}</button><div class="menu-heading"><h2 id="menu-title">${title}</h2>${subtitle ? `<p>${subtitle}</p>` : ''}</div><div class="menu-header-actions">${tools}</div></header>${body}${footer ? `<footer class="menu-footer">${footer}</footer>` : ''}`, { menuKind: kind, compact });
    document.querySelector('.panel').setAttribute('aria-labelledby', 'menu-title'); $(closeId).onclick = onClose;
  }

  // ---------- where to ----------
  // What waits at the end of a flight, in a few chips.
  gifts(target) {
    const reward = rewardsOf(this.profile, target), chips = [];
    if (reward.guardian !== null) chips.push(`<span class="gift guardian"><img src="${this.art.urls.heroes[reward.guardian]}" alt="">${iga(HEROES[reward.guardian].name)} 합류</span>`);
    if (reward.tickets) chips.push(`<span class="gift"><img src="${this.art.urls.shopItems[1]}" alt="">유물 ${reward.tickets}개</span>`);
    if (!chips.length) chips.push(`<span class="gift"><img src="${this.art.urls.shopItems[0]}" alt="">꿈의결정 · 최고 기록</span>`);
    return chips.join('');
  }
  // The next sky as a strip: the picture, the boss waiting there and what it gives.
  strip(target, lead = '다음 하늘') {
    const d = target.challenge ? DUNGEONS[CHALLENGE] : DUNGEONS[target.dungeon], name = target.challenge ? '일곱 하늘' : d.name;
    return `<div class="next-sky" style="--sky-art:url('${this.art.urls.worlds[d.id]}')"><img class="next-boss" src="${this.art.urls.bosses[d.id]}" alt=""><small>${lead} · ${levelName(target.level)}</small><b>${name}</b><span>${target.challenge ? '21스테이지 · 점수 랭킹' : d.boss}</span><p>${this.gifts(target)}</p></div>`;
  }
  dungeons(target, done) {
    const p = this.profile, event = currentEvent(), choices = [...DUNGEONS.slice(0, 7), ...(RELEASE.event.enabled ? [event] : [])];
    let selected = target.challenge ? CHALLENGE : DUNGEONS[target.dungeon].event ? event.id : target.dungeon, level = target.level;
    const isOpen = id => dungeonOpen(p, id, level);
    const label = d => {
      if (!isOpen(d.id)) return d.event ? `던전 ${RELEASE.event.unlockAfter}개를 깨면 열려요` : d.challengeOnly ? '던전 여섯 개를 깨면 열려요' : level === 'hard' ? '보통을 깨면 열려요' : '앞 던전을 깨면 열려요';
      if (d.challengeOnly) return p.challenge[level] ? `최고 ${p.challenge[level].score.toLocaleString()}` : `유물 ${RELEASE.difficulties[level].tickets}개 · 점수 랭킹`;
      if (d.event) return eventWon(p, level) ? `${eventLeft()}분 뒤 새 이벤트` : `유물 ${RELEASE.difficulties[level].tickets}개 · ${eventLeft()}분 남음`;
      const best = p.clears[level][d.id], reward = rewardsOf(p, { dungeon: d.id, level, challenge: false });
      return best ? `${best.rank}랭크 · ${best.score.toLocaleString()}` : `유물 ${reward.tickets}개${reward.guardian !== null ? ` · ${HEROES[reward.guardian].name}` : ''}`;
    };
    this.menu({ kind: 'dungeon', title: '어디로 갈까요?', subtitle: `되찾은 하늘 ${journeyCount(p)}/${JOURNEY.length}`, closeId: 'dungeon-close', onClose: () => this.closeModal(),
      body: `<div class="menu-scroll dungeon-list">${choices.map(d => `<button class="dungeon-card ${d.event ? 'event-card' : d.challengeOnly ? 'challenge-card' : ''}" data-choice="${d.id}" style="--dungeon-art:url('${this.art.urls.worlds[d.id]}')"><small>${d.event ? '한 시간 이벤트' : d.challengeOnly ? '챌린지 · 21스테이지' : `던전 ${d.id + 1}`}</small><b>${d.challengeOnly ? '일곱 하늘' : d.name}</b><span>${d.challengeOnly ? '일곱 던전을 한 번에' : d.boss}</span><em></em><i class="card-lock">${icon('lock')}</i></button>`).join('')}</div><div class="dungeon-setup"><p class="dungeon-description"></p><div class="difficulty-list two" role="group" aria-label="난이도">${LEVELS.map(l => `<button data-level="${l}"><b>${levelName(l)}</b><small>유물 ${RELEASE.difficulties[l].tickets}개</small></button>`).join('')}</div></div>`,
      footer: '<button class="primary" id="dungeon-done"></button>' });
    const render = () => {
      all('[data-choice]', b => { const d = DUNGEONS[Number(b.dataset.choice)], on = d.id === selected, open = isOpen(d.id); b.classList.toggle('selected', on); b.classList.toggle('shut', !open); b.setAttribute('aria-pressed', String(on)); b.classList.toggle('claimed', open && rewardsOf(p, { dungeon: d.id, level, challenge: !!d.challengeOnly }).taken); b.querySelector('em').textContent = label(d); b.querySelector('.card-lock').hidden = open; });
      all('[data-level]', b => { const on = b.dataset.level === level; b.classList.toggle('selected', on); b.setAttribute('aria-pressed', String(on)); });
      document.querySelector('.dungeon-description').textContent = selected === CHALLENGE ? '마도제국부터 천계의 계단까지 쉬지 않고 이어서 날아요. 던전을 깰 때마다 유물을 하나씩 더 얻어요.' : DUNGEONS[selected].mechanic;
      $('dungeon-done').textContent = isOpen(selected) ? `${selected === CHALLENGE ? '일곱 하늘' : DUNGEONS[selected].name} 선택` : '아직 갈 수 없어요'; $('dungeon-done').disabled = !isOpen(selected);
    };
    render(); document.querySelector('.dungeon-card.selected')?.scrollIntoView({ block: 'nearest' });
    all('[data-choice]', b => b.onclick = () => { selected = Number(b.dataset.choice); render(); });
    all('[data-level]', b => b.onclick = () => { level = b.dataset.level; render(); });
    $('dungeon-done').onclick = () => { this.closeModal(); done(selected === CHALLENGE ? { dungeon: 0, level, challenge: true } : { dungeon: selected, level, challenge: false }); };
  }

  // ---------- a new guardian ----------
  meet(hero, { fly, stay, now }) {
    const h = HEROES[hero];
    this.menu({ kind: 'reveal', title: h.hidden ? '숨겨진 수호자를 만났어요!' : '새로운 수호자', closeId: 'meet-close', onClose: stay,
      body: `<div class="reveal-body guardian-reveal" style="--tone:${h.color}"><div class="reveal-rays" aria-hidden="true"></div><div class="reveal-stage costume-reveal"><img src="${this.heroArt(hero)}" alt="${esc(h.name)}"></div><div class="reveal-caption"><em class="sticker">NEW!</em><div class="guardian-title">${h.title}</div><h3>${esc(h.name)}</h3><p>${h.quote}</p><div class="guardian-weapons">${h.weapons.map((w, i) => `<button data-arms="${i}" class="${i ? '' : 'selected'}" aria-pressed="${!i}"><b>${w.name}</b><small>${w.tag}</small></button>`).join('')}</div></div><div class="reveal-fall" aria-hidden="true"><i></i></div></div>`,
      footer: `<button class="secondary" id="meet-stay">${esc(HEROES[now].name)} 그대로</button><button class="primary" id="meet-fly">${esc(ro(h.name))} 날기</button>` });
    this.sound?.('reveal', h.hidden ? 'epic' : 'rare');
    let arms = 0;
    all('[data-arms]', b => b.onclick = () => { arms = Number(b.dataset.arms); all('[data-arms]', o => { const on = o === b; o.classList.toggle('selected', on); o.setAttribute('aria-pressed', String(on)); }); });
    $('meet-fly').onclick = () => fly(arms); $('meet-stay').onclick = stay;
  }

  // ---------- all relics at once ----------
  draw({ next, home, target = null, slot = false }) {
    const p = this.profile, result = drawAll(p);
    if (!result) return next();
    const worn = p.autoEquip ? wearBest(p) : [];
    this.save(); this.at?.('draw'); // a phone that cannot save still plays on; the result screen says so
    const { results, shards } = result, best = results.at(-1)?.rarity ?? 'normal', step = Math.min(.16, 1.1 / Math.max(1, results.length));
    this.menu({ kind: 'reveal', title: results.length ? `새로운 유물 ${results.length}개` : '유물을 모두 모았어요', subtitle: `수집 ${p.owned.length}/${COLLECTIBLE_ARTIFACTS.length}`, closeId: 'reveal-close', onClose: home,
      body: `<div class="reveal-body draw-body ${best}"><div class="reveal-rays" aria-hidden="true"></div><div class="draw-grid ${results.length > 6 ? 'many' : results.length > 3 ? 'some' : 'few'}">${results.map((r, i) => { const a = relic(r.id); return `<div class="draw-card ${a.rarity}" style="--wait:${(.1 + i * step).toFixed(2)}s"><span class="draw-stars" aria-label="${RARITY[a.rarity].name}">${icon('star').repeat(RARITY[a.rarity].stars)}</span>${this.relicImage(a.id)}<span class="draw-text"><b>${a.name}${worn.includes(a.id) ? '<em>장착했어요</em>' : ''}</b><small>${a.text}</small></span></div>`; }).join('')}</div>${shards ? `<div class="reward-note">남은 뽑기권은 꿈의결정 <b>+${shards}</b></div>` : ''}${slot ? `<div class="reward-note">유물 칸이 늘었어요! 이제 <b>${slotsOf(p)}개</b>를 함께 써요</div>` : ''}<div class="reveal-fall" aria-hidden="true"><i></i></div></div>${target ? `<div class="draw-next">${this.strip(target)}</div>` : ''}`,
      footer: `<button class="secondary" id="reveal-box">유물함</button><button class="primary" id="reveal-next">${target ? this.goLabel(target) : '좋아요'}</button>` });
    this.sound?.('reveal', best);
    $('reveal-next').onclick = next; $('reveal-box').onclick = () => this.equipment(home);
  }
  goLabel(target) { return target.challenge ? '일곱 하늘로' : ro(DUNGEONS[target.dungeon].name); }

  // ---------- the relic box ----------
  equipment(refresh) {
    const p = this.profile, exit = () => { this.closeModal(); refresh(); };
    const room = slotsOf(p), summary = () => `장착 ${p.equipped.length}/${room} · 수집 ${p.owned.length}/${COLLECTIBLE_ARTIFACTS.length}`;
    const state = a => p.equipped.includes(a.id) ? '착용 중' : p.owned.includes(a.id) ? '보유' : '미보유';
    const slots = () => Array.from({ length: room }, (_, i) => i).map(i => { const a = relic(p.equipped[i]); return a ? `<button class="relic-slot ${a.rarity}" data-slot="${a.id}" aria-label="${a.name} 장착 해제">${this.relicImage(a.id)}<b>${a.name}</b></button>` : '<div class="relic-slot empty"><i></i><b>빈 칸</b></div>'; }).join('');
    const listed = rarity => COLLECTIBLE_ARTIFACTS.filter(a => a.rarity === rarity).sort((a, b) => p.owned.includes(b.id) - p.owned.includes(a.id));
    const card = a => `<button class="artifact ${p.equipped.includes(a.id) ? 'selected ' : ''}${a.rarity}" data-artifact="${a.id}" ${p.owned.includes(a.id) ? '' : 'disabled'} aria-pressed="${p.equipped.includes(a.id)}"><span class="artifact-art">${this.relicImage(a.id)}${p.owned.includes(a.id) ? '' : icon('lock')}</span><span class="artifact-name"><b>${a.name}</b><em>${state(a)}</em></span><small>${a.text}</small></button>`;
    this.menu({ kind: 'equipment', title: '유물함', subtitle: summary(), closeId: 'equipment-close', onClose: exit,
      body: `<div class="relic-slots n${room}">${slots()}</div><div class="menu-scroll equipment-list">${Object.keys(RARITY).reverse().map(rarity => `<section class="relic-section ${rarity}" aria-label="${RARITY[rarity].name} 유물"><h3><span>${RARITY[rarity].name}</span><small>${listed(rarity).filter(a => p.owned.includes(a.id)).length} / ${listed(rarity).length}</small></h3><div class="artifact-grid">${listed(rarity).map(card).join('')}</div></section>`).join('')}</div>`,
      footer: `${p.tickets ? `<button class="secondary" id="draw-ticket"><img src="${this.art.urls.shopItems[1]}" alt="">한 번에 뽑기 <span>${p.tickets}</span></button>` : '<button class="secondary" id="wear-best">추천 장착</button>'}<button class="primary" id="equipment-done">장착 완료</button>` });
    const repaint = () => {
      this.save();
      all('[data-artifact]', b => { const id = b.dataset.artifact, on = p.equipped.includes(id); if (b.disabled) return; b.classList.toggle('selected', on); b.setAttribute('aria-pressed', String(on)); b.querySelector('em').textContent = on ? '착용 중' : '보유'; });
      document.querySelector('.equipment-panel .menu-heading p').textContent = summary();
      document.querySelector('.relic-slots').innerHTML = slots(); bindSlots();
    };
    const toggle = id => {
      if (p.equipped.includes(id)) p.equipped = p.equipped.filter(a => a !== id);
      else if (p.equipped.length < room) p.equipped.push(id);
      else return this.toast(`유물은 ${room}개까지 장착할 수 있어요`);
      p.autoEquip = false; repaint(); // from now on the player's own choice stays
    };
    const bindSlots = () => all('[data-slot]', b => b.onclick = () => toggle(b.dataset.slot));
    bindSlots(); all('[data-artifact]', b => b.onclick = () => toggle(b.dataset.artifact));
    $('equipment-done').onclick = exit;
    if ($('wear-best')) $('wear-best').onclick = () => { p.autoEquip = true; const same = recommended(p.owned, room).every(id => p.equipped.includes(id)); wearBest(p); repaint(); this.toast(same ? '이미 제일 좋은 유물이에요' : '새 유물을 뽑을 때도 알아서 바꿔 드려요'); };
    if ($('draw-ticket')) $('draw-ticket').onclick = () => this.draw({ next: () => this.equipment(refresh), home: () => this.equipment(refresh) });
  }

  // ---------- costumes: try on, wear, and draw a new one in the same place ----------
  wardrobe(refresh, hero = 0) {
    const p = this.profile, here = guardians(p).filter(h => COSTUMES.some(c => c.hero === h)), exit = () => { this.closeModal(); refresh(); };
    if (!here.includes(hero)) hero = here[0];
    let preview = p.costumesEquipped[hero] || null;
    const variants = h => [{ id: null, name: '기본 의상', hero: h }, ...COSTUMES.filter(c => c.hero === h)], artOf = c => c.id ? this.costumeArt(c) : this.art.urls.heroes[c.hero];
    const has = c => !c.id || p.costumesOwned.includes(c.id), left = () => COSTUMES.length - p.costumesOwned.length;
    this.menu({ kind: 'wardrobe', title: '의상실', closeId: 'wardrobe-close', onClose: exit, subtitle: ' ', tools: '<span id="wardrobe-shards"></span>',
      body: `<div class="wardrobe-scene"><div class="wardrobe-preview"><img class="anchored-art" alt=""></div><div class="wardrobe-caption" aria-live="polite" aria-atomic="true"><small></small><h3></h3><span></span></div></div><nav class="wardrobe-heroes" aria-label="의상 변경 캐릭터">${here.map(h => `<button data-wardrobe-hero="${h}"><img src="${this.art.urls.heroes[h]}" alt=""><b>${HEROES[h].name}</b></button>`).join('')}</nav><div class="wardrobe-variants" aria-label="의상 선택">${[0, 1, 2].map(i => `<button data-preview="${i}"><img alt=""><b></b><span></span></button>`).join('')}</div>`,
      footer: '<button class="secondary" id="costume-draw"></button><button class="primary" id="wardrobe-equip"></button>' });
    const image = document.querySelector('.anchored-art');
    const render = (dressed = false) => {
      const list = variants(hero), c = list.find(v => v.id === preview) ?? list[0], worn = (p.costumesEquipped[hero] || null) === c.id;
      document.querySelector('.wardrobe-scene').style.setProperty('--accent', HEROES[hero].color);
      image.src = artOf(c); image.alt = `${HEROES[hero].name} ${c.name}`;
      if (dressed && !matchMedia('(prefers-reduced-motion: reduce)').matches) image.animate([{ opacity: .25, transform: 'translateY(16px) scale(.95)', filter: 'brightness(1.7)' }, { opacity: 1, transform: 'none', filter: 'brightness(1)' }], { duration: 320, easing: 'cubic-bezier(.16,.9,.3,1)' });
      const caption = document.querySelector('.wardrobe-caption'); caption.children[0].textContent = HEROES[hero].name; caption.children[1].textContent = c.name; caption.children[2].textContent = worn ? '착용 중' : has(c) ? '보유' : '미보유';
      all('[data-wardrobe-hero]', b => { const on = Number(b.dataset.wardrobeHero) === hero; b.classList.toggle('active', on); b.setAttribute('aria-pressed', String(on)); });
      all('[data-preview]', b => { const v = list[Number(b.dataset.preview)]; b.hidden = !v; if (!v) return; b.classList.toggle('active', v.id === c.id); b.classList.toggle('locked', !has(v)); b.setAttribute('aria-pressed', String(v.id === c.id)); b.querySelector('img').src = artOf(v); b.querySelector('b').textContent = v.name; b.querySelector('span').textContent = (p.costumesEquipped[hero] || null) === v.id ? '착용 중' : has(v) ? '보유' : '미보유'; });
      document.querySelector('.menu-heading p').textContent = `모은 의상 ${p.costumesOwned.length}/${COSTUMES.length}`; $('wardrobe-shards').innerHTML = this.shards();
      const draw = $('costume-draw'); draw.disabled = !canDress(p); draw.innerHTML = left() ? `<img src="${this.art.urls.shopItems[0]}" alt=""><b>${RELEASE.costumeCost}</b> 새 의상 뽑기` : '의상을 모두 모았어요';
      const wear = $('wardrobe-equip'); wear.disabled = worn || !has(c); wear.textContent = worn ? '착용 중' : has(c) ? '이 의상 착용' : '아직 없는 의상';
    };
    all('[data-wardrobe-hero]', b => b.onclick = () => { hero = Number(b.dataset.wardrobeHero); preview = p.costumesEquipped[hero] || null; render(); });
    all('[data-preview]', b => b.onclick = () => { preview = variants(hero)[Number(b.dataset.preview)].id; render(true); this.sound?.('dress'); });
    $('wardrobe-equip').onclick = () => { if (equipCostume(p, hero, preview)) { this.save(); render(); } };
    $('costume-draw').onclick = () => {
      const costume = buyCostume(p, Math.random, hero); if (!costume) return; this.save();
      const back = () => this.wardrobe(refresh, here.includes(costume.hero) ? costume.hero : hero);
      this.newCostume(costume, { title: '새로운 의상', label: '확인', done: back, close: back });
    };
    render();
  }
  newCostume(costume, { title, label, done, close }) {
    const here = guardians(this.profile);
    this.menu({ kind: 'reveal', title, closeId: 'costume-close', onClose: close,
      body: `<div class="reveal-body ${costume.tier}"><div class="reveal-rays" aria-hidden="true"></div><div class="reveal-stage costume-reveal"><img src="${this.costumeArt(costume)}" alt="${esc(costume.name)}"></div><div class="reveal-caption"><em class="sticker">NEW!</em><h3>${esc(costume.name)}</h3><p>${here.includes(costume.hero) ? `${HEROES[costume.hero].name}에게 입혔어요. 전투에서도 이 모습이에요.` : `${iga(HEROES[costume.hero].name)} 합류하면 이 모습으로 만나요.`}</p></div><div class="reveal-fall" aria-hidden="true"><i></i></div></div>`,
      footer: `<button class="primary" id="costume-done">${label}</button>` });
    this.sound?.('reveal', costume.tier); $('costume-done').onclick = done;
  }

  // ---------- inside a flight ----------
  relicCard(id) { const a = relic(id); return `<button class="run-artifact ${a.rarity}" data-pick="${id}">${this.relicImage(id)}<span><b>${a.name}</b><small>${artifactText(a, true)}</small></span></button>`; }
  // Between two stages: one relic for this flight, or a breath.
  pick(game, { chip, relics, recover, ahead = '', done }) {
    this.at?.('pick');
    const full = game.player.lives >= game.maxLife && game.bombs >= game.maxBombs;
    this.setModal(popup({ tone: 'good', chip, title: relics.length ? '하나만 골라요' : '뭘 채울까요?', body: `${relics.length ? '<p class="intro-copy">이번 판이 끝날 때까지 쓸 수 있어요.</p>' : `<p class="intro-copy">생명 ${game.player.lives}/${game.maxLife} · 봄 ${game.bombs}/${game.maxBombs}</p>`}<div class="challenge-choices">${relics.map(id => this.relicCard(id)).join('')}${recover === 'both' ? `<button class="run-artifact recover" data-pick="recover" ${full ? 'disabled' : ''}><span class="recover-art">${icon('heart')}</span><span><b>회복</b><small>${full ? '생명과 봄이 가득 차 있어요' : `생명 1 · 봄 1 (지금 생명 ${game.player.lives}/${game.maxLife}, 봄 ${game.bombs}/${game.maxBombs})`}</small></span></button>` : ''}</div>${ahead}`,
      actions: recover === 'one' ? `<button class="secondary" data-pick="bomb" ${game.bombs >= game.maxBombs ? 'disabled' : ''}>봄 1</button><button class="primary" data-pick="life" ${game.player.lives >= game.maxLife ? 'disabled' : ''}>생명 1</button>${full ? '<button class="primary wide" data-pick="none">이어서 날기</button>' : ''}` : '' }), { guard: true });
    let taken = false;
    all('[data-pick]', b => b.onclick = () => { if (taken) return; taken = true; done(b.dataset.pick); });
  }
  // After a defeat: the same stage with another guardian or the other weapon.
  swap({ hero, weapon, retry, back, done }) {
    const here = guardians(this.profile);
    this.setModal(popup({ title: here.length > 1 ? '누구로 다시 날까요?' : '공격을 바꿔 볼까요?', body: `${here.length > 1 ? `<nav class="roster swap" aria-label="캐릭터 선택">${here.map(i => `<button data-swap="${i}" style="--tone:${HEROES[i].color}"><img src="${this.heroArt(i)}" alt=""><span>${esc(HEROES[i].name)}</span></button>`).join('')}</nav>` : ''}<div class="weapons">${[0, 1].map(i => `<button class="weapon-card" data-arms="${i}"><strong></strong><small></small></button>`).join('')}</div><p class="weapon-description" id="swap-text"></p>`,
      actions: `<button class="secondary" id="swap-back" data-dismiss>돌아가기</button><button class="primary" id="swap-go">${retry}</button>` }));
    const render = () => {
      all('[data-swap]', b => { const on = Number(b.dataset.swap) === hero; b.classList.toggle('active', on); b.setAttribute('aria-pressed', String(on)); });
      all('.panel [data-arms]', b => { const i = Number(b.dataset.arms), w = HEROES[hero].weapons[i]; b.classList.toggle('selected', i === weapon); b.setAttribute('aria-pressed', String(i === weapon)); b.children[0].textContent = w.name; b.children[1].textContent = w.tag; });
      $('swap-text').textContent = HEROES[hero].weapons[weapon].description;
    };
    render();
    all('[data-swap]', b => b.onclick = () => { hero = Number(b.dataset.swap); weapon = 0; render(); });
    all('.panel [data-arms]', b => b.onclick = () => { weapon = Number(b.dataset.arms); render(); });
    $('swap-back').onclick = back; $('swap-go').onclick = () => done(hero, weapon);
  }
  runArtifacts(game, back) {
    this.setModal(popup({ title: '함께하는 유물', body: `<p class="intro-copy">생명 ${game.player.lives}/${game.maxLife} · 봄 ${game.bombs}/${game.maxBombs}${game.cheer.step ? ` · 별의 응원 공격력 +${Math.round(game.cheer.attack * 100)}%` : ''}</p><div class="run-artifact-list">${[...game.artifacts].map(id => { const a = relic(id); return `<div class="run-artifact ${a.rarity}">${this.relicImage(id)}<span><b>${a.name}${game.runRelics.includes(id) ? '<i>이번 판</i>' : ''}</b><small>${artifactText(a, true)}</small></span></div>`; }).join('') || '<p class="intro-copy">아직 함께하는 유물이 없어요.</p>'}</div>`, actions: '<button class="primary" id="run-artifacts-back">돌아가기</button>' }));
    $('run-artifacts-back').onclick = back;
  }

  // ---------- records and the ranking ----------
  records(refresh, level = 'normal') {
    const p = this.profile, r = this.ranking; let data = null, error = '', busy = false, draft = p.rankName, joining = false;
    const exit = () => { this.closeModal(); refresh(); };
    const mineRecords = () => Object.fromEntries(LEVELS.map(l => [l, p.challenge[l]?.score ? { score: p.challenge[l].score, sky: Math.max(1, p.challenge[l].sky), hero: p.challenge[l].hero, weapon: p.challenge[l].weapon } : null]));
    const skyText = sky => sky >= 21 ? '완주' : `${Math.ceil(sky / 3)}번째 하늘`;
    const line = (row, mine) => `<li class="rank-row${mine ? ' mine' : ''}" data-top="${row.rank <= 3 ? row.rank : ''}"><b>${row.rank}</b><img src="${this.art.urls.heroes[row.hero]}" alt="${esc(HEROES[row.hero].name)}"><span>${esc(row.name)}<small>${skyText(row.sky)}</small></span><em>${row.score.toLocaleString()}</em></li>`;
    const board = () => {
      if (!r.enabled) return '';
      if (!data) return `<p class="rank-note">${busy ? '순위를 불러오는 중이에요.' : esc(error || RANK_ERRORS.network)}</p>`;
      const rows = data.boards[level], own = data.mine?.[level], listed = own && rows.some(row => row.name.toLowerCase() === data.mine.name.toLowerCase());
      return rows.length ? `<ol class="rank-list">${rows.map(row => line(row, own && row.name.toLowerCase() === data.mine.name.toLowerCase())).join('')}${own && !listed ? line({ ...own, name: data.mine.name }, true) : ''}</ol>` : '<p class="rank-note">아직 아무도 없어요. 첫 이름을 남겨 보세요.</p>';
    };
    const join = () => !r.enabled ? '' : p.rankKey ? `<p class="rank-note">내 이름 <b>${esc(p.rankName)}</b> · 더 높은 점수는 알아서 올라가요 <button class="text-button" id="rank-leave">등록 취소</button></p>${error ? `<p class="rank-error" role="status">${esc(error)}</p>` : ''}`
      : p.challenge.normal?.score || p.challenge.hard?.score ? `<form class="rank-join" id="rank-form"><label for="rank-name">랭킹에 올릴 이름</label><div><input id="rank-name" maxlength="12" autocomplete="off" spellcheck="false" placeholder="2~12자" value="${esc(draft)}"><button class="primary" type="submit" ${joining ? 'disabled' : ''}>등록</button></div><p class="${error ? 'rank-error' : ''}" role="status">${esc(error || '이름과 점수가 모두에게 보여요. 실명은 적지 마세요.')}</p></form>` : '<p class="rank-note">챌린지를 한 번 하면 이름을 올릴 수 있어요.</p>';
    const own = () => { const c = p.challenge[level]; return `<div class="own-record"><small>내 챌린지 최고 · ${levelName(level)}</small><b>${c?.score ? c.score.toLocaleString() : '기록 없음'}</b><span>${c?.score ? `${skyText(c.sky)} · ${esc(HEROES[c.hero].name)} ${HEROES[c.hero].weapons[c.weapon].name}` : challengeOpen(p) ? '한 번 해 보면 기록이 남아요' : '던전 여섯 개를 깨면 챌린지가 열려요'}</span></div>`; };
    const skies = () => `<div class="sky-records">${JOURNEY.map(id => { const best = p.clears[level][id]; return `<div style="--dungeon-art:url('${this.art.urls.worlds[id]}')"><b>${DUNGEONS[id].name}</b><span>${best ? best.score.toLocaleString() : '-'}</span><em>${best?.rank ?? ''}</em></div>`; }).join('')}</div>`;
    const render = () => {
      const typed = $('rank-name')?.value; if (typed !== undefined) draft = typed;
      this.menu({ kind: 'records', title: r.enabled ? '랭킹과 기록' : '기록', subtitle: `${p.flights}판 · ${clock(p.seconds)}`, closeId: 'records-close', onClose: exit,
        body: `<nav class="menu-tabs" aria-label="난이도">${LEVELS.map(l => `<button data-record-level="${l}" class="${l === level ? 'selected' : ''}" aria-pressed="${l === level}">${levelName(l)}</button>`).join('')}</nav><div class="menu-scroll records-list">${own()}${join()}${board()}<h3>하늘마다 최고 점수</h3>${skies()}</div>`,
        footer: '<button class="secondary" id="records-note">후기 남기기</button><button class="primary" id="records-done">확인</button>' });
      all('[data-record-level]', b => b.onclick = () => { level = b.dataset.recordLevel; render(); });
      $('records-done').onclick = exit; $('records-note').onclick = () => this.note(() => this.records(refresh, level));
      if ($('rank-form')) $('rank-form').onsubmit = event => { event.preventDefault(); void register($('rank-name').value); };
      if ($('rank-leave')) $('rank-leave').onclick = () => void leave();
    };
    const isOpen = () => !!document.querySelector('.records-panel');
    const settle = out => { busy = false; joining = false; if (out.ok && out.data) { data = out.data; error = ''; } else if (!out.ok) error = RANK_ERRORS[out.error] ?? RANK_ERRORS.network; if (isOpen()) render(); return out; };
    const forget = () => { p.rankName = ''; p.rankKey = ''; this.save(); };
    const register = async name => {
      const id = cleanName(name); if (joining) return; if (!id) { error = RANK_ERRORS.invalid; return render(); }
      // The key is kept before it is sent, so an answer lost on the way does not lock the player out of the name.
      if (this.pendingName?.name !== id) this.pendingName = { name: id, key: newKey() };
      joining = true; render();
      const out = await r.join({ ...this.pendingName, records: mineRecords() });
      if (out.ok) { p.rankName = id; p.rankKey = this.pendingName.key; this.pendingName = null; this.save(); }
      settle(out);
    };
    const leave = async () => { const out = await r.leave({ name: p.rankName, key: p.rankKey }); if (out.ok || ['gone', 'forbidden'].includes(out.error)) { forget(); this.toast('랭킹 등록을 취소했어요'); settle(await r.load()); } else settle(out); };
    render();
    if (r.enabled) { busy = true; render(); void (p.rankKey ? r.update({ name: p.rankName, key: p.rankKey, records: mineRecords() }) : r.load()).then(out => { if (['gone', 'taken'].includes(out.error)) forget(); settle(out); }); }
  }
  // After a challenge: a better score goes up by itself once a name is registered.
  async sendRecord(level) {
    const p = this.profile, c = p.challenge[level]; if (!this.ranking.enabled || !p.rankKey || !c?.score) return null;
    const out = await this.ranking.update({ name: p.rankName, key: p.rankKey, records: { normal: null, hard: null, [level]: { score: c.score, sky: Math.max(1, c.sky), hero: c.hero, weapon: c.weapon } } });
    return out.ok ? out.data.mine?.[level]?.rank ?? null : null;
  }

  // ---------- a note to the maker ----------
  note(back) {
    const p = this.profile; let stop = null, wish = '', busy = false;
    const body = () => ({ stop, wish: wish.trim(), skies: journeyCount(p) + journeyCount(p, 'hard'), flights: flightsBand(p.flights) });
    this.menu({ kind: 'note', title: '후기 남기기', subtitle: '두 가지만 물어볼게요', closeId: 'note-close', onClose: back,
      body: `<div class="menu-scroll note-form"><fieldset><legend>어디서 그만하고 싶었나요?</legend>${Object.entries(STOPS).map(([id, text]) => `<button type="button" data-stop="${id}" aria-pressed="false">${text}</button>`).join('')}</fieldset><label for="note-wish">하나만 바꾼다면 뭘 바꾸고 싶어요?</label><textarea id="note-wish" maxlength="${NOTE_LENGTH}" rows="4" placeholder="짧아도 좋아요"></textarea><p class="tiny-note">${this.notes.enabled ? '고른 답과 글, 깬 던전 수, 플레이한 판 수만 보내요. 이름이나 연락처는 적지 마세요.' : '복사한 글을 이 게임을 알려 준 사람에게 보내 주세요. 플레이한 시간과 많이 진 곳도 함께 적혀요.'}</p></div>`,
      footer: `<button class="primary" id="note-send" disabled>${this.notes.enabled ? '보내기' : '복사하기'}</button>` });
    all('[data-stop]', b => b.onclick = () => { stop = b.dataset.stop; all('[data-stop]', o => { o.classList.toggle('selected', o === b); o.setAttribute('aria-pressed', String(o === b)); }); $('note-send').disabled = false; });
    $('note-wish').oninput = event => { wish = event.target.value; };
    $('note-send').onclick = async () => {
      if (busy || !stop) return; busy = true; $('note-send').disabled = true;
      if (this.notes.enabled) {
        const out = await this.notes.leave(body()); busy = false;
        if (out.ok) { p.asked = true; this.save(); this.toast('고마워요. 잘 읽을게요!'); return back(); }
        if ($('note-send')) $('note-send').disabled = false;
        return this.toast(out.error === 'busy' ? '지금은 요청이 많아요. 잠시 뒤 다시 보내 주세요.' : '보내지 못했어요. 다시 눌러 주세요.');
      }
      const hard = hardestPlace(p), fell = hard ? `\n가장 많이 진 곳: ${hard.level === 'hard' ? '어려움 ' : ''}${DUNGEONS[hard.dungeon].name} ${hard.where === 'b' ? '보스' : `스테이지 ${hard.where}`} (${hard.times}번)` : '';
      const text = `[${RELEASE.title.name} 후기]\n그만하고 싶었던 곳: ${STOPS[stop]}\n바꾸고 싶은 것: ${wish.trim() || '-'}\n되찾은 하늘 ${journeyCount(p)}/6 · ${p.flights}판 · ${clock(p.seconds)}${fell}`;
      let copied = false;
      try { await navigator.clipboard.writeText(text); copied = true; } catch { const area = $('note-wish'), old = area.value; area.value = text; area.select(); try { copied = document.execCommand('copy'); } catch { /* the text stays selected for the player to copy */ } if (copied) area.value = old; }
      busy = false; if ($('note-send')) $('note-send').disabled = false;
      if (copied) { p.asked = true; this.save(); this.toast('복사했어요'); back(); } else this.toast('글을 길게 눌러 복사해 주세요');
    };
  }
}
export { eventOpen, currentEvent, eventLeft };
