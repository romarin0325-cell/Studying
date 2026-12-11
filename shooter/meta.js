import { HEROES, DUNGEONS, EVENT_DUNGEONS } from './content.js';
export const ARTIFACTS = [
  { id: 'spellbook', name: '마도서', icon: '▤', rarity: 'normal', text: '봄 공격력 20% 증가', bomb: .20 },
  { id: 'nail', name: '어쌔신네일', icon: '†', rarity: 'normal', text: '공격력 25% 증가 · 최대 생명 2 감소', attack: .25, life: -2 },
  { id: 'frozen', name: '프로즌하트', icon: '♡', rarity: 'normal', text: '최대 생명 1 증가', life: 1 },
  { id: 'crystal', name: '마나수정', icon: '◇', rarity: 'normal', text: '공격력 5% 증가', attack: .05 },
  { id: 'holy', name: '홀리밤', icon: '❖', rarity: 'normal', text: '소지 봄과 최대 봄 1 증가', bombs: 1 },
  { id: 'cloak', name: '투명망토', icon: '☾', rarity: 'normal', text: '피격 후 4초 무적' },
  { id: 'crown', name: '로열크라운', icon: '♕', rarity: 'normal', text: '봄 공격력 30% 증가', bomb: .30 },
  { id: 'shield', name: '수호방패', icon: '◈', rarity: 'normal', text: '피격 시 생명 대신 봄을 먼저 소모' },
  { id: 'mask', name: '광기의가면', icon: '◐', rarity: 'normal', text: '봄이 없으면 생명 1로 발동 · 런당 3회' },
  { id: 'pendant', name: '검은펜던트', icon: '♦', rarity: 'rare', text: '파워가 최대일 때 공격력 20% 증가' },
  { id: 'chocolate', name: '드림초콜릿', icon: '▦', rarity: 'epic', text: '보스에게 주는 피해 50% 증가' },
  { id: 'dragon', name: '드래곤하트', icon: '♥', rarity: 'rare', text: '생명이 1일 때 공격력 50% 증가' },
  { id: 'core', name: '마나코어', icon: '✺', rarity: 'rare', text: '봄 공격력 50% 증가', bomb: .50 },
  { id: 'leaf', name: '세계수의잎', icon: '❧', rarity: 'rare', text: '곁에서 자동 공격하는 페어리 소환' },
  { id: 'dream', name: '꿈의조각', icon: '✧', rarity: 'rare', text: '최대 생명 2 증가', life: 2 },
  { id: 'magnet', name: '황금자석', icon: '⊂', rarity: 'normal', text: '아이템 흡인 범위 300 증가', attraction: 300 },
  { id: 'mirror', name: '악마의거울', icon: '◐', rarity: 'normal', text: '이동속도 300 감소 · 다크페어리 소환', speed: -300 },
  { id: 'will', name: '수호의의지', icon: '♡', rarity: 'normal', text: '스테이지 클리어마다 생명 1 추가 회복' },
  { id: 'origin', name: '시작의보석', icon: '◆', rarity: 'normal', text: '시작 파워 1 증가' },
  { id: 'boots', name: '바람의장화', icon: '➶', rarity: 'normal', text: '이동속도 200 증가', speed: 200 },
  { id: 'moonlight', name: '월광의목걸이', icon: '☽', rarity: 'rare', text: '스테이지 클리어마다 봄 1 추가 회복' },
  { id: 'sun', name: '황금의태양', icon: '☀', rarity: 'rare', text: '필살기를 피해 7000의 코로나로 교체 · 지속과 무적 1초' },
  { id: 'hourglass', name: '모래시계', rarity: 'normal', text: '콤보 유지 시간 2초 증가' },
  { id: 'clover', name: '네잎클로버', rarity: 'normal', text: '시작 시 피격 1회를 막는 보호막 생성' },
  { id: 'witch', name: '마녀의계약서', rarity: 'normal', text: '일반 몬스터에게 주는 피해 20% 증가' },
  { id: 'silver', name: '은탄', rarity: 'normal', text: '엘리트와 중간 보스에게 주는 피해 30% 증가' },
  { id: 'eye', name: '마안', rarity: 'normal', text: '봄이 없을 때 공격력 30% 증가' },
  { id: 'startboost', name: '스타트부스트', rarity: 'normal', text: '파워가 1일 때 공격력 50% 증가' },
  { id: 'slipper', name: '유리구두', rarity: 'rare', text: '그레이즈 20회마다 보호막 생성 · 중첩 불가' },
  { id: 'dew', name: '신록의이슬', rarity: 'rare', text: '파워업에 필요한 P 1 감소 · 공격력 5% 증가', attack: .05 },
  { id: 'bigbang', name: '빅뱅', rarity: 'rare', text: '일반 공격력 10% 감소 · 봄 공격력 60% 증가', normalAttack: -.10, bomb: .60 },
  { id: 'kaleidoscope', name: '만화경', rarity: 'rare', text: '봄 공격력 20% 감소 · 일반 공격력 30% 증가', normalAttack: .30, bomb: -.20 },
  { id: 'fairycloak', name: '요정의망토', rarity: 'epic', text: '피격 반경 2 감소 · 최대 생명 1 증가', radius: -2, life: 1 },
  { id: 'resurgence', name: '기사회생', rarity: 'rare', text: '부활 시 생명 전부 회복 · 파워 최대' },
  { id: 'miracle', name: '기적의증명', rarity: 'epic', text: '부활 시 봄 5 획득 · 파워 최대' },
  { id: 'blessing', name: '여신의가호', rarity: 'epic', text: '매 스테이지 시작 시 보호막 생성 · 중첩 불가' },
  { id: 'steelshield', name: '강철방패', rarity: 'normal', text: '피격 시 파워 감소 방지' },
  { id: 'cursedsword', name: '저주의검', rarity: 'rare', text: '공격력 15% 증가 · 회복 아이템 드랍 제거', attack: .15 },
  { id: 'burningcore', name: '버닝코어', rarity: 'rare', text: '일반 공격력 30% 증가 · 피격 시 파워 초기화', normalAttack: .30 },
  { id: 'rainbowring', name: '레인보우링', rarity: 'rare', text: '일반 공격력 20% 증가 · 최대 봄 3 감소', normalAttack: .20, bombCapacity: -3 },
  { id: 'starpowder', name: '스타파우더', rarity: 'normal', text: '보호막이 있을 때 공격력 20% 증가' },
  { id: 'chaoscarnival', name: '카오스카니발', rarity: 'rare', text: '아이템 흡인 범위 300 감소 · 소지 봄과 최대 봄 2 증가', attraction: -300, bombs: 2 },
  { id: 'goldcoin', name: '황금동전', rarity: 'normal', text: '점수 아이템 획득 점수 100% 증가' },
  { id: 'forgetmenot', name: '물망초', rarity: 'normal', text: '페어리와 다크페어리 공격력 100% 증가' },
  { id: 'phoenixfeather', name: '불사조의깃털', rarity: 'rare', text: '공격력 20% 감소 · 부활 기회 1회 증가', attack: -.20, revives: 1 },
  { id: 'supernova', name: '초신성', rarity: 'rare', text: '봄 공격력 60% 증가 · 피격 시 봄 1 추가 소모', bomb: .60 },
  { id: 'holysword', name: '성검', rarity: 'epic', text: '적과 가까울수록 공격력 증가 · 최대 50%' },
  { id: 'holyflame', name: '홀리플레임', rarity: 'epic', text: '필살기를 피해 20000의 홀리플레임으로 교체 · 무적 2초 · 남은 봄과 파워 전부 소모' },
  { id: 'divineiris', name: '신기 아이리스', appearance: '무지갯빛 왕관', rarity: 'legendary', hidden: true, text: '소지 봄과 최대 봄 3 증가', bombs: 3 },
  { id: 'demonicbelzebuth', name: '마신기 벨제뷔트', appearance: '어둠의 단검', rarity: 'legendary', hidden: true, text: '공격력 50% 증가 · 최대 생명 2 감소', attack: .50, life: -2 }
];
// Legendary placeholders are reserved data; every acquisition/display path uses this pool.
export const COLLECTIBLE_ARTIFACTS = ARTIFACTS.filter(artifact => !artifact.hidden);
export function artifactText(artifact, challenge = false) {
  return challenge ? ({resurgence:'생명 전부 회복 · 파워 최대',miracle:'봄 5 획득 · 파워 최대',clover:'피격 1회를 막는 보호막 생성 · 중첩 불가',origin:'파워 1 증가'}[artifact.id] || artifact.text) : artifact.text;
}
export const DIFFICULTIES = [
  { id: 'easy', name: '쉬움', hp: .836, speed: .78, interval: 1.2, lives: 4, maxLife:4, rare: .15, tickets: 1 },
  { id: 'normal', name: '보통', hp: 1.15, speed: 1, interval: 1, lives: 3, maxLife:4, rare: .15, tickets: 1 },
  { id: 'hard', name: '어려움', hp: 1.56, speed: 1.19, interval: .82, lives: 3, maxLife:3, rare: .15, tickets: 2 },
  { id: 'abyss', name: '심연', hp: 1.56, speed: 1.27, interval: .74, lives: 3, maxLife:3, rare: .15, tickets: 2 }
];
export const BASE_HEROES = Object.freeze([
  { hero:0, name:'루미' }, { hero:1, name:'루나' }, { hero:2, name:'지크' },
  { hero:3, name:'자스민' }, { hero:4, name:'눈토끼' }, { hero:6, name:'밤토끼' }
]);
export const COSTUMES = Object.freeze([
  { id:'night-pajama', hero:6, name:'파자마', tier:'daily' },
  { id:'night-longcoat', hero:6, name:'롱패딩', tier:'daily' },
  { id:'rumi-school', hero:0, name:'교복', tier:'daily' },
  { id:'rumi-sailor', hero:0, name:'세일러복', tier:'daily' },
  { id:'zeke-paladin', hero:2, name:'성기사', tier:'fantasy' },
  { id:'luna-gothic', hero:1, name:'고딕로리타', tier:'fantasy' },
  { id:'luna-shadowcat', hero:1, name:'섀도우캣', tier:'fantasy' },
  { id:'snow-snowmaid', hero:4, name:'눈꽃메이드', tier:'fantasy' },
  { id:'jasmine-idol', hero:3, name:'아이돌', tier:'special' },
  { id:'jasmine-wedding', hero:3, name:'웨딩', tier:'special' },
  { id:'zeke-yukata', hero:2, name:'유카타', tier:'special' },
  { id:'snow-sakurabunny', hero:4, name:'사쿠라바니', tier:'special' }
]);
export const COSTUME_TIERS = Object.freeze([
  { id:'daily', name:'일상', cost:10, lineup:COSTUMES.filter(c=>c.tier==='daily') },
  { id:'fantasy', name:'판타지', cost:10, lineup:COSTUMES.filter(c=>c.tier==='fantasy') },
  { id:'special', name:'스페셜', cost:10, lineup:COSTUMES.filter(c=>c.tier==='special') },
  { id:'miracle', name:'미라클', cost:30, lineup:COSTUMES }
]);
export const ACHIEVEMENTS = Object.freeze(DUNGEONS.map(dungeon=>({
  id:`abyss-${dungeon.id}`, dungeon:dungeon.id, name:`${dungeon.name} · 심연`, text:'심연 모드 클리어 · 꿈의결정 3개'
})));
export function normalizeDifficulty(mode) { return mode === 'relaxed' ? 'easy' : DIFFICULTIES.some(d => d.id === mode) ? mode : 'normal'; }
export const RANDOM_DAILY_LIMIT = 3;
const SHARD_AWARD = Object.freeze({ normal: 1, rare: 3, epic: 5 });
const SHOP_COST = Object.freeze({ artifact: 5, reset: 1, daily:10, fantasy:10, special:10, miracle:30 });
const MAX_COUNT = Number.MAX_SAFE_INTEGER;
function finiteCount(value) {
  const n = Number(value);
  if (!Number.isFinite(n) || n < 0) return 0;
  return Math.min(Math.floor(n), MAX_COUNT);
}
function isShopTicket(ticket) { return !!ticket && ticket.source === 'shop' && ticket.kind === 'artifact'; }
export function dayKey(date = new Date()) { return `${date.getFullYear()}-${String(date.getMonth()+1).padStart(2,'0')}-${String(date.getDate()).padStart(2,'0')}`; }
export function weekKey(date = new Date()) { const d = new Date(date); d.setHours(12,0,0,0); d.setDate(d.getDate() - (d.getDay()+6)%7); return dayKey(d); }
// The local Monday key is the seed: reloads and profile resets never reroll the event.
export function weeklyEvent(date = new Date()) {
  let hash=2166136261;
  for(const char of `astral-weekly-event:${weekKey(date)}`)hash=Math.imul(hash^char.charCodeAt(0),16777619)>>>0;
  return EVENT_DUNGEONS[hash%EVENT_DUNGEONS.length];
}
export function dailyHeroes(date = new Date()) { const day = date.getDay(); return day === 0 ? [0,1,2,3,4,6] : day <= 2 ? [0,1] : day <= 4 ? [2,3] : [4,6]; }
export function createProfile(raw = {}) {
  if(!raw || typeof raw !== 'object')raw={};
  const valid = id => COLLECTIBLE_ARTIFACTS.some(a => a.id === id);
  // Preserve old Chaos ownership when it moves from index 3 to index 5.
  const migrate = !Number.isFinite(Number(raw.version)) || Number(raw.version) < 3;
  const claims = Object.fromEntries(Object.entries(raw.claims && typeof raw.claims === 'object' ? raw.claims : {}).map(([key,value])=>[migrate ? key.replace(/:3$/,':5') : key,value]));
  const uses=raw.randomDraws;
  const clears=Object.fromEntries(Object.entries(raw.clears && typeof raw.clears==='object' ? raw.clears : {}).filter(([key,value])=>value===true&&/^[0-8]:[01]:(easy|normal|hard|abyss):(0|[1-9]|1[01])$/.test(key)));
  const costumeIds=new Set(COSTUMES.map(costume=>costume.id));
  const costumesOwned=[...new Set((Array.isArray(raw.costumesOwned)?raw.costumesOwned:[]).filter(id=>costumeIds.has(id)))];
  const costumesEquipped={};
  for(const [hero,id] of Object.entries(raw.costumesEquipped && typeof raw.costumesEquipped==='object'?raw.costumesEquipped:{}))
    if(costumesOwned.includes(id)&&COSTUMES.some(costume=>costume.id===id&&String(costume.hero)===hero))costumesEquipped[hero]=id;
  const costumeTickets=Object.fromEntries(COSTUME_TIERS.map(tier=>[tier.id,finiteCount(raw.costumeTickets?.[tier.id]) ]));
  const achievementClaims=[...new Set((Array.isArray(raw.achievementClaims)?raw.achievementClaims:[]).filter(id=>ACHIEVEMENTS.some(a=>a.id===id)))];
  let dreamShards=finiteCount(raw.dreamShards);
  if((Number(raw.version)||0)<8)for(const achievement of ACHIEVEMENTS) {
    if(achievementClaims.includes(achievement.id))continue;
    if(Object.keys(clears).some(key=>key.endsWith(`:abyss:${achievement.dungeon}`))) {
      achievementClaims.push(achievement.id);dreamShards=Math.min(MAX_COUNT,dreamShards+3);
    }
  }
  const tickets = [];
  if (Array.isArray(raw.tickets)) for (const ticket of raw.tickets) {
    if (isShopTicket(ticket)) { tickets.push({ source: 'shop', kind: 'artifact' }); continue; }
    if (!ticket || typeof ticket !== 'object' || ticket.source === 'shop') continue;
    if (!DIFFICULTIES.some(d => d.id === ticket.difficulty) || !Number.isInteger(ticket.dungeon) || ticket.dungeon < 0 || ticket.dungeon >= (migrate ? 4 : 8)) continue;
    tickets.push({ ...ticket, dungeon: migrate && ticket.dungeon === 3 ? 5 : ticket.dungeon });
  }
  return { version: 8, dreamShards, randomResetTickets: finiteCount(raw.randomResetTickets), randomDraws: uses && typeof uses.date==='string' ? {date:uses.date,count:Math.max(0,Math.min(RANDOM_DAILY_LIMIT,Math.floor(Number(uses.count)||0)))} : {date:'',count:0}, owned: [...new Set(['spellbook','frozen','crystal', ...(Array.isArray(raw.owned) ? raw.owned.filter(valid) : [])])],
    equipped: [...new Set((Array.isArray(raw.equipped) ? raw.equipped : ['spellbook','frozen','crystal']).filter(valid))].slice(0,3),
    claims,
    tickets,
    unlocks: raw.unlocks && typeof raw.unlocks === 'object' ? raw.unlocks : {},
    clears, achievementClaims, costumesOwned, costumesEquipped, costumeTickets,
    learning: raw.learning && typeof raw.learning === 'object' ? raw.learning : { correct: 0, total: 0, mistakes: [], read: [] } };
}
export function recordDungeonClear(profile,hero,weapon,dungeon,difficulty) {
  if(!HEROES[hero]||![0,1].includes(weapon)||!ACHIEVEMENTS.some(a=>a.dungeon===dungeon)||!DIFFICULTIES.some(mode=>mode.id===difficulty))return false;
  if(!profile.clears||typeof profile.clears!=='object')profile.clears={};
  profile.clears[`${hero}:${weapon}:${difficulty}:${dungeon}`]=true;
  const claim=`abyss-${dungeon}`;
  if(difficulty==='abyss'&&!profile.achievementClaims.includes(claim)) {
    profile.achievementClaims.push(claim);
    profile.dreamShards=Math.min(MAX_COUNT,finiteCount(profile.dreamShards)+3);
  }
  return true;
}
export function achievementProgress(profile) {
  const claimed=profile?.achievementClaims||[];
  return ACHIEVEMENTS.map(achievement=>({...achievement,progress:claimed.includes(achievement.id)?1:0,complete:claimed.includes(achievement.id)}));
}
export function costumeForHero(profile, hero) {
  const id=profile.costumesEquipped?.[hero];
  return profile.costumesOwned?.includes(id)?COSTUMES.find(costume=>costume.id===id&&costume.hero===hero)||null:null;
}
export function equipCostume(profile,hero,id=null) {
  if(!HEROES[hero]||HEROES[hero].hidden)return false;
  if(id===null){delete profile.costumesEquipped[hero];return true;}
  if(!profile.costumesOwned.includes(id)||!COSTUMES.some(costume=>costume.id===id&&costume.hero===hero))return false;
  profile.costumesEquipped[hero]=id;return true;
}
export function drawCostumeTicket(profile,tier,random=Math.random,choice=null) {
  const group=COSTUME_TIERS.find(entry=>entry.id===tier);
  if(!group)return {ok:false,reason:'unknown'};
  profile.costumeTickets[tier]=finiteCount(profile.costumeTickets[tier]);
  if(profile.costumeTickets[tier]<1)return {ok:false,reason:'no-ticket'};
  const costume=tier==='miracle'?group.lineup.find(item=>item.id===choice):group.lineup[Math.min(group.lineup.length-1,Math.floor(Math.max(0,random())*group.lineup.length))];
  if(!costume)return {ok:false,reason:'choice'};
  profile.costumeTickets[tier]--;
  const duplicate=profile.costumesOwned.includes(costume.id);
  let shardsAwarded=0;
  if(duplicate){shardsAwarded=Math.min(3,MAX_COUNT-finiteCount(profile.dreamShards));profile.dreamShards=finiteCount(profile.dreamShards)+shardsAwarded;}
  else profile.costumesOwned.push(costume.id);
  return {ok:true,costume,duplicate,shardsAwarded};
}
export function purchaseCostume(profile,tier,random=Math.random,choice=null) {
  const group=COSTUME_TIERS.find(entry=>entry.id===tier);
  if(!group)return {ok:false,reason:'unknown'};
  if(tier==='miracle'&&!group.lineup.some(costume=>costume.id===choice))return {ok:false,reason:'choice'};
  const useTicket=finiteCount(profile.costumeTickets[tier])>0;
  const cost=useTicket?0:group.cost;
  if(finiteCount(profile.dreamShards)<cost)return {ok:false,reason:'balance'};
  // Validate the draw before changing currency; legacy tickets are spent first.
  const value=Number(random());
  if(tier!=='miracle'&&!Number.isFinite(value))return {ok:false,reason:'draw'};
  profile.dreamShards=finiteCount(profile.dreamShards)-cost;
  if(!useTicket)profile.costumeTickets[tier]=1;
  const result=drawCostumeTicket(profile,tier,()=>value,choice);
  equipCostume(profile,result.costume.hero,result.costume.id);
  return {...result,cost,payment:useTicket?'ticket':'crystals'};
}
export function heroAvailable(profile, hero, date = new Date()) { return [0,1,2,3,4,6].includes(hero) && (dailyHeroes(date).includes(hero) || profile.unlocks[hero] === dayKey(date)); }
export function unlockHero(profile, hero, date = new Date()) { if ([0,1,2,3,4,6].includes(hero)) profile.unlocks[hero] = dayKey(date); }
// Random departures can discover hidden heroes; a retry rolls again.
export function randomHero(profile, random = Math.random, date = new Date()) {
  // Every playable hero has the same chance, including locked and hidden heroes.
  return Math.min(8, Math.floor(Math.max(0,random()) * 9));
}
export function randomRemaining(profile,date=new Date()) {
  return profile.randomDraws?.date===dayKey(date) ? Math.max(0,RANDOM_DAILY_LIMIT-profile.randomDraws.count) : RANDOM_DAILY_LIMIT;
}
export function consumeRandom(profile,random=Math.random,date=new Date()) {
  if(randomRemaining(profile,date)<=0)return null;
  const count=profile.randomDraws?.date===dayKey(date)?profile.randomDraws.count:0;
  profile.randomDraws={date:dayKey(date),count:count+1};
  return randomHero(profile,random,date);
}
export function claimDungeon(profile, dungeon, difficulty, date = new Date()) {
  if (!Number.isInteger(dungeon) || dungeon < 0 || dungeon > 11 || !DIFFICULTIES.some(d => d.id === difficulty)) return null;
  if (dungeon>=7 && dungeon!==weeklyEvent(date).id) return null;
  // Six ordinary rewards, one challenge reward, one shared weekly event reward.
  const eventDungeon=dungeon>=7?dungeon:undefined;
  if(eventDungeon!==undefined)dungeon=7;
  const week = weekKey(date), key = `${week}:${dungeon}`;
  if (profile.claims[key]) return null;
  const ticket = { dungeon, difficulty, week, ...(eventDungeon===undefined?{}:{eventDungeon}) }; profile.claims[key] = difficulty; const count=DIFFICULTIES.find(d=>d.id===difficulty).tickets; for(let i=0;i<count;i++)profile.tickets.push({...ticket}); return {...ticket,count};
}
export function drawArtifact(profile, random = Math.random, quizCorrect = false) {
  const ticket = profile.tickets.shift(); if (!ticket) return null;
  const chance = quizCorrect ? .30 : .15;
  const roll = random(), epic = quizCorrect ? .02 : .01;
  const rarity = roll < chance ? 'rare' : roll < chance + epic ? 'epic' : 'normal', pool = COLLECTIBLE_ARTIFACTS.filter(a => a.rarity === rarity);
  const artifact = pool[Math.min(pool.length-1, Math.floor(Math.max(0, random()) * pool.length))];
  const duplicate = profile.owned.includes(artifact.id);
  let shardsAwarded = 0;
  if (!duplicate) profile.owned.push(artifact.id);
  else {
    profile.dreamShards = finiteCount(profile.dreamShards);
    shardsAwarded = Math.min(SHARD_AWARD[artifact.rarity] || 0, MAX_COUNT - profile.dreamShards);
    profile.dreamShards += shardsAwarded;
  }
  return { artifact, duplicate, ticket, shardsAwarded };
}
export function purchaseShopItem(profile, item) {
  const cost = SHOP_COST[item];
  if (cost == null) return { ok: false, reason: 'unknown' };
  profile.dreamShards = finiteCount(profile.dreamShards);
  profile.randomResetTickets = finiteCount(profile.randomResetTickets);
  if (profile.dreamShards < cost) return { ok: false, reason: 'balance' };
  if (item === 'reset' && profile.randomResetTickets >= MAX_COUNT) return { ok: false, reason: 'overflow' };
  if (COSTUME_TIERS.some(tier=>tier.id===item) && finiteCount(profile.costumeTickets[item]) >= MAX_COUNT) return {ok:false,reason:'overflow'};
  profile.dreamShards -= cost;
  if (item === 'artifact') profile.tickets.push({ source: 'shop', kind: 'artifact' });
  else if(item==='reset')profile.randomResetTickets += 1;
  else profile.costumeTickets[item]=finiteCount(profile.costumeTickets[item])+1;
  return { ok: true, item, dreamShards: profile.dreamShards, randomResetTickets: profile.randomResetTickets, tickets: profile.tickets.length };
}
export function useRandomResetTicket(profile, date = new Date()) {
  profile.randomResetTickets = finiteCount(profile.randomResetTickets);
  if (profile.randomResetTickets < 1) return { ok: false, reason: 'no-ticket' };
  if (randomRemaining(profile, date) > 0) return { ok: false, reason: 'remaining' };
  profile.randomResetTickets -= 1;
  profile.randomDraws = { date: dayKey(date), count: 0 };
  return { ok: true, remaining: RANDOM_DAILY_LIMIT, randomResetTickets: profile.randomResetTickets };
}
export function loadoutStats(ids = [], difficulty = 'normal', slots = 3) {
  const equipment = [...new Set(ids)].map(id => COLLECTIBLE_ARTIFACTS.find(a => a.id === id)).filter(Boolean).slice(0,slots);
  const sum = field => equipment.reduce((n,a) => n+(a[field] || 0), 0);
  const mode=DIFFICULTIES.find(d=>d.id===difficulty) || DIFFICULTIES[1];
  return { ids: equipment.map(a=>a.id), maxLife: Math.max(1, mode.maxLife + sum('life')), lives:Math.max(1,mode.lives+sum('life')),
    radius: sum('radius'), speed: sum('speed'), attraction: sum('attraction'), attack: 1+sum('attack'), normalAttack: sum('normalAttack'), bomb: 1+sum('bomb'), bombs: 3+sum('bombs'), maxBombs: Math.max(0,5+sum('bombs')+sum('bombCapacity')), revives: 1+sum('revives') };
}
