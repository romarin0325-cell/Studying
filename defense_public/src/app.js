import {t as tx} from './i18n.js';
import {CHALLENGE_WAVES,TIERS,TIER_IDS,HERO,HEROES,HIDDEN,ARTIFACT,ARTIFACTS,RARITY,RARITIES,compareRarity,DEFAULT_DECK,CHAPTERS,PARTS,PART_STAGES,LATE_UNLOCK_STAGE,MAIN_STAGES,CHAPTER_STAGES,partOf,levelOf,stageForUnlocks,battleChapter,LATE_COMPANIONS,BOSSES,BOSS_ORDER,BLESSING,ROSTER,TUNING as T} from './content.js';
import {talkLines,greetLine,joinLine} from './lines.js';
import {relicLevel,relicCost,relicPhase,relicScale,relicPoints,collectionPoints,collectionBonus,COLLECTION_WEIGHT,COLLECTION_OWN_BONUS,COLLECTION_POINTS_PER_PERCENT} from './economy.js';
import {calendar,heroPool,lateOpen,duplicateCost,enhanceMultiplier,specialMultiplier,heroMultiplier,combatPower,draftHeroEntry,bedCost,bedOpen,GARDENS,critChance,critDamage,stardustRate,stardustBonus,dispatchDust,roseAttack,springGauge,seedGold,openDispatchSlots,DISPATCH_UNLOCK_STAGES,dispatchReward,relicTier,relicThreshold,relicTierRates,relicRatesAt,idleReward,stageReward,HOUR,PERFECT_REWARD} from './economy.js';
import {TEMPO,periodOf} from './tempo.js';
import {ProfileStore,createProfile,lateNoticeIds,available,away,teamPower,DAILY_MISSIONS,missionDone,weeklyStage,weeklyState,metBosses,basketState,PRESET_SLOTS} from './profile.js';
import {featureOpen,UNLOCKS,FINAL_BEGINNER_STAGE} from './beginner.js';
import {autoDeck,autoRelics,autoTwin,oathDeck} from './auto-team.js';
import {ATTACK_TYPES,heroTags,tagLine} from './roles.js';
import {GIFTS,GIFT_IDS,FAVORITE,FAVORITE_LINES,BOND_MAX,bondNeed,giftPoints} from './bond.js';
import {CONSTELLATIONS,LIBRARY_ART,LIBRARY_STARS} from './library.js';
import {createBattle,resumeBattle,autoPlay as helperAuto,clearedRounds} from './battle.js';
import {createCoach} from './coach.js';
import * as FW from './beginner.js';
import * as AT from './auto-team.js';
import * as E from './combat/engine.js';
import {portraitFrame} from './portrait-layout.js';
import {Art,Renderer} from './combat/render.js';
import {warmUltimates} from './combat/ur-warm.js';
import {Sound} from './combat/audio.js';
import {icon} from './icons.js';
import {currentRecord,monthlyReward,weeklyReward,WEEKLY_ENTRIES,monthlyPaid,monthlyDue} from './monthly.js';
import {RenderClock,RunSaveQueue} from './runtime.js';
import {TEAM_SIZE,SOLO,SAVE_KEY,UNLOCKED} from './team-config.js';
import {TEST_TOOLS} from './test-unlock.js';
import {createRanking} from './ranking.js';
import {rankingView} from './ranking-view.js';
import {observeProfileStorage,publicSession,tutorialStepForGuide} from './public-session.js';
import {season,eventWindow,activeEvent,nextEvent,eventOpen} from './preview/season.js';
import {OATHS,OATH,OATH_GROUPS,OATH_TIER_BASE,OATH_BANDS,OATH_WAVES,oathScore,oathConflict,oathDeckProblem,oathBosses,oathState} from './preview/oath.js';
import {TWIN_SIDE,TWIN_SIDES,TWIN_BANDS,TWIN_WAVES,twinBandReward,twinBosses,twinParty,twinPartyProblem,twinLocks,twinOverlap,twinCredit,twinState} from './preview/twin.js';
import {REQUEST,REQUEST_MAX,requestState,requestTracker,requestGoal} from './preview/requests.js';
import {REQUESTS,REQUEST_HEROES,REQUEST_REWARD,AFTERWORDS} from './preview/requests-data.js';
// Every build uses the same in-game auto.
const autoPlay=helperAuto;
import {MEMORIAL_STORIES} from './memorial.js';
import {burst,tapSpark,hearts,centerOf,floatText} from './fx.js';
import {josa} from './josa.js';

const $=id=>document.getElementById(id),storage={getItem:k=>window.localStorage.getItem(k),setItem:(k,v)=>window.localStorage.setItem(k,v)};
// The snapshot is read on later lifecycle events, after the profile is ready.
const telemetry=__GARDEN_PUBLIC_WEB__?publicSession({snapshot:()=>({screen:modal==='settings'?'settings':screen,checkpoint:p().cleared})}):null;
// Only the hosted web build has a ranking server; the single-file builds never send anything.
const ranks=__GARDEN_PUBLIC_WEB__?rankingView({ranking:createRanking({enabled:window.__GARDEN_RELEASE__?.ranking?.enabled}),profile:()=>p(),act:(...args)=>act(...args),storage,sentKey:SAVE_KEY+'.rank-sent',show:(...args)=>show(...args),isOpen:()=>modal==='ranking',escapeText:t=>escapeText(t),icon,toast:t=>toast(t),blocked:()=>p().trial}):null;
// A registered ID survives a fresh start, so its sheet (and the way to cancel it) stays within reach.
const rankingOpen=()=>!!ranks?.enabled&&(p().cleared>=FINAL_BEGINNER_STAGE||!!p().rank);
const store=new ProfileStore(telemetry?observeProfileStorage(storage,()=>telemetry.error('save_unavailable')):storage),art=new Art(),sound=new Sound();
const modeTitle=(mode,side)=>mode==='weekly'?tx('ui.app.modeTitle.1', {}, '유성 드래프트'):mode==='monthly'?tx('ui.app.modeTitle.2', {}, '만월 토벌전'):mode==='oath'?tx('ui.app.modeTitle.3', {}, '별빛 서약'):mode==='twin'?tx('ui.app.modeTitle.4', {v1: TWIN_SIDE[side]?.short||''}, `쌍성 원정 · {v1}`):'';
const p=()=>store.value,now=()=>Math.max(Date.now(),p().clockAt),fmt=n=>Number.isFinite(n)?n>=100000?new Intl.NumberFormat('ko-KR',{notation:'compact',maximumFractionDigits:1}).format(n):Math.floor(n).toLocaleString('ko-KR'):'—';
const pct=n=>(n*100).toFixed(n<.001?3:2)+'%';
let challengeTier='easy',screen='home',collection='hero',rarity='all',ownedOnly=false,banner='normal',mode='main',cycle=chapterNow(),gardenTab='dream',arrival=null,
  modal=null,modalInfo=null,previousFocus=null,toastTimer,run=null,renderer=null,speed=2,paused=false,saveBlocked=false,selected=-1,pointer=null,
  lastFrame=0,accumulator=0,autoIn=0,uiIn=0,previousPhase='',lastResult=null,resultDetail=false,hud=null;
const renderClock=new RenderClock(),performanceStats={renders:0,steps:0};
const saves=new RunSaveQueue(()=>!run||store.saveRun(E.serialize(run)),{
  request:cb=>window.requestIdleCallback?window.requestIdleCallback(cb,{timeout:1200}):setTimeout(cb,80),
  cancel:id=>window.cancelIdleCallback?window.cancelIdleCallback(id):clearTimeout(id),failed:storagePause,
});
const media=window.__GARDEN_MEDIA__||{};
let memorialImage=null,memorialGeneration=0,memorialHero=null,memorialPage=0;
const escapeText=value=>String(value).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const fallback=id=>'data:image/svg+xml,'+encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128"><circle cx="64" cy="64" r="40" fill="${HERO[id]?.color||'#abc8b4'}"/><text x="64" y="80" text-anchor="middle" fill="#fff" font-size="38">✦</text></svg>`);
const picture=(id,full=false)=>media[(full?'figure:':'portrait:')+id]||media['relic:'+id]||fallback(id);
const image=(id,full=false,cls='')=>`<img class="${cls}" src="${picture(id,full)}" alt="${HERO[id]?.name||E.MIRACLE_FORMS[id]?.name||ARTIFACT[id]?.name||'별빛'}" draggable="false">`;
const badge=(r,cls='')=>`<span class="badge ${cls}" data-rarity="${r}">${r}</span>`;
const gem=(n,short=false)=>`<span class="cost ${short?'short':''}">${icon('gem')}<b>${fmt(n)}</b></span>`;
const dispatchGain=({dust=0,dreams})=>`<span class="dispatch-gain">${dust?`<span class="cost dust">${icon('dust')}<b>${fmt(dust)}</b></span>`:''}${gem(dreams)}</span>`;
const cpOf=id=>fmt(combatPower(id,p().heroes[id],p().beds,collectionBonus(p().relics)));
const draftCpOf=id=>fmt(combatPower(id,draftHeroEntry(p().heroes[id]),p().beds,collectionBonus(p().relics)));
const pctPts=points=>`+${(points/COLLECTION_POINTS_PER_PERCENT).toFixed(2)}%`;
const scaleToken=(token,level)=>{const t=typeof token==='string'?token:token.t,int=typeof token==='object'&&token.int,m=t.match(/^(\d+(?:\.\d+)?)(.*)$/);if(!m)return [t,t];const v=Number(m[1])*relicScale(level);return [t,`${int?Math.round(v):Number(v.toFixed(1))}${m[2]}`];};
const relicTokens=(id,level)=>(ARTIFACT[id].scale||[]).map(t=>scaleToken(t,level));
const relicText=(id,level)=>liveText(ARTIFACT[id].text,relicTokens(id,level));
const chips=list=>list.filter(Boolean).map(t=>`<span class="chip">${t}</span>`).join('');
const stageLabel=n=>String(n).padStart(2,'0');
const kstTime=at=>new Date(at+9*HOUR).toISOString().slice(11,16);
const remainingTime=ms=>{const m=Math.max(0,Math.ceil(ms/60000));return `${Math.floor(m/60)}:${String(m%60).padStart(2,'0')}`;};
const countdown=(end,suffix='',at=now())=>`<span class="period-chip"><span data-countdown="${end}">${remainingTime(end-at)}</span> ${suffix}</span>`;
const bossOf=stage=>BOSSES[CHAPTERS[stage-1].bosses[0]];
const giftArt=(gift,cls='')=>`<i class="gift-art ${cls}" data-gift="${gift}" aria-hidden="true"></i>`;
const heartsOf=bond=>Array.from({length:5},(_,i)=>`<i class="${bond>=(i+1)*2?'on':bond>=i*2+1?'half':''}"></i>`).join('');
const bondRatio=e=>e.bond>=BOND_MAX?1:(e.bondXp||0)/bondNeed(e.bond);
const giftTotal=()=>GIFT_IDS.reduce((n,g)=>n+p().gifts[g],0);
const lobbyMemorial=profile=>profile.lobby&&profile.lobby===profile.partner&&profile.heroes[profile.lobby]?.bond>=BOND_MAX&&window.__MEMORIAL_MEDIA__?.[profile.lobby]?profile.lobby:null;
const portrait=(id,extra='')=>`<span class="portrait ${extra}" data-rarity="${HERO[id].rarity}">${image(id)}</span>`;
const RANK_TEXT={first:tx('ui.app.RANK_TEXT.1', {}, '선두'),boss:tx('ui.app.RANK_TEXT.2', {}, '보스'),strong:tx('ui.app.RANK_TEXT.3', {}, '강적'),last:tx('ui.app.RANK_TEXT.4', {}, '후미')};
// Each companion has its own lobby lines (src/lines.js); the close line joins from six hearts.
const partnerLines=hero=>talkLines(hero.id,p().heroes[hero.id].bond);
let talkIndex=0,skillHold=null,skillHeld=false,tipFor=null,revealTimers=[];
const todayDaily=()=>{const d=p().daily;return d.day===calendar(now()).day?d:{combat:false,merges:0,idle:false,free:false,relicFree:false,claimed:[]};};
// Today's free single summon: one on the companion banner, one on the relic banner (once relics are open).
const freeToday=b=>b==='normal'?!todayDaily().free:b==='relic'?FW.featureOpen(p(),'relic')&&!todayDaily().relicFree:false;
const dailyClaimable=d=>DAILY_MISSIONS.some(m=>missionDone(d,m.id)&&!d.claimed.includes(m.id));
const roseBonus=level=>Math.round(roseAttack(level)*100);
// Dream greenhouse: each bed is a plant whose art grows through four stages.
const pct1=x=>`${+(x*100).toFixed(1)}%`;
const BED_UI={
  rose:{name:tx('ui.app.BED_UI.1', {}, '용기의 장미'),effect:tx('ui.app.BED_UI.2', {}, '모든 동료 공격력'),row:0,order:2,color:'#ff9aae',value:l=>`+${roseBonus(l)}%`,line:tx('ui.app.BED_UI.3', {}, '보유한 모든 동료의 공격력이 오릅니다.')},
  spring:{name:tx('ui.app.BED_UI.4', {}, '별이슬 샘'),effect:tx('ui.app.BED_UI.5', {}, '최대 별빛'),row:1,order:1,color:'#8fdcff',value:l=>String(springGauge(l)),line:tx('ui.app.BED_UI.6', {}, '전투에서 모을 수 있는 별빛이 늘어납니다.')},
  seed:{name:tx('ui.app.BED_UI.7', {}, '황금 씨앗'),effect:tx('ui.app.BED_UI.8', {}, '시작 골드'),row:2,order:3,color:'#ffd36a',value:l=>`+${seedGold(l)}`,line:tx('ui.app.BED_UI.9', {}, '모든 원정을 더 많은 골드로 시작합니다.')},
  // Dawn greenhouse (second garden): same art language, rows of the dawn sheet.
  crit:{name:tx('ui.app.BED_UI.10', {}, '여명의 엉겅퀴'),effect:tx('ui.app.BED_UI.11', {}, '치명타 확률'),row:0,order:2,color:'#d68cff',value:l=>pct1(critChance(l)),line:''},
  critDamage:{name:tx('ui.app.BED_UI.12', {}, '노을빛 불꽃나리'),effect:tx('ui.app.BED_UI.13', {}, '치명타 피해'),row:1,order:1,color:'#ff9a5c',value:l=>`${Math.round(critDamage(l)*100)}%`,line:''},
  stardust:{name:tx('ui.app.BED_UI.14', {}, '유성우 은방울'),effect:tx('ui.app.BED_UI.15', {}, '별똥별 가속'),row:2,order:3,color:'#bfe6ff',value:l=>`+${Math.round(stardustRate(l)*100)}%`,line:''},
};
// Art stage only (sprout → bud → bloom → starlit); it follows the cost knees without saying so.
const bedStage=(id,level)=>{const b=T.beds[id],k=b.knee;return level>=b.knee2?3:level>=k?2:level>=Math.ceil(k*.35)?1:0;};
const bedReady=(profile,id)=>bedOpen(id,stageForUnlocks(profile))&&profile.dust>=bedCost(id,profile.beds[id]);
let bedFocus='rose';
// Shooting stars pile up on the lobby floor with the idle reward (max 9 shards).
const SHARD_SPOTS=[[62,74],[80,68],[44,58],[88,56],[70,60],[26,54],[56,66],[14,47],[86,44]];
function shardsMarkup(){
  const profile=p(),elapsed=Math.min(T.idleHours*HOUR,Math.max(0,now()-profile.idleAt)),count=idleReward(profile,now())<1?0:Math.max(1,Math.min(9,Math.ceil(elapsed/(T.idleHours*HOUR)*9)));
  return SHARD_SPOTS.slice(0,count).map(([x,y],i)=>`<button class="shard" data-action="idle-shard" style="left:${x}%;top:${y}%;--i:${i}" aria-label="별똥별 수집"></button>`).join('');
}
function toast(text){if(!text)return;clearTimeout(toastTimer);$('toast').textContent=text;$('toast').hidden=false;toastTimer=setTimeout(()=>$('toast').hidden=true,2800);}
function settings(){sound.enabled=p().settings.sound;sound.music=p().settings.sound;sound.setVolume(.2);$('app').dataset.reduced=String(p().settings.reduced||window.matchMedia?.('(prefers-reduced-motion: reduce)').matches);if(renderer){renderer.reduced=$('app').dataset.reduced==='true';renderer.setQuality(p().settings.quality);}}
function bindTestGrant(){
  if(__GARDEN_PUBLIC_WEB__)return;
  if(!UNLOCKED||bindTestGrant.done)return;bindTestGrant.done=true;
  for(const id of ['dreams','dust']){
    const chip=$(id).closest('.pill');if(!chip)continue;
    chip.tabIndex=0;chip.setAttribute('role','button');chip.setAttribute('aria-label',tx('ui.app.bindTestGrant.1', {}, '테스트 지급'));chip.classList.add('wallet-grant');
    const fire=()=>act('testGrant');chip.addEventListener('click',fire);chip.addEventListener('keydown',e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();fire();}});
  }
}
function wallet(){const profile=p();$('dreams').textContent=fmt(profile.dreams);$('dust').textContent=fmt(profile.dust);$('save-warning').hidden=!store.broken&&!store.conflict;$('save-warning').textContent=store.warning||tx('ui.app.wallet.1', {}, '다른 창에서 저장 내용이 바뀌었습니다. 이 창을 새로고침하세요.');settings();bindTestGrant();}
function act(action,args={},showToast=true){const result=store.transact(action,args,now());wallet();if(!result.ok||showToast)toast(result.message);if(result.ok)sound.action(action,result);return result;}
// Growth changes numbers on the screen under a sheet; redraw it without losing the scroll position.
function refreshBehind(){const c=$('content'),y=c.scrollTop;render();c.scrollTop=y;}
const heading=(title,right='',sub='')=>`<div class="page-heading"><div><h1>${title}</h1>${sub?`<p>${sub}</p>`:''}</div>${right}</div>`;
function five(ids,edit=false){
  return `<div class="five-line" style="--team-size:${TEAM_SIZE}">${Array.from({length:TEAM_SIZE},(_,i)=>ids[i]
    ?`<button class="team-slot" ${edit?'data-team-pick':'data-hero'}="${ids[i]}" aria-label="${HERO[ids[i]].name} ${edit?'편성 해제':'정보'}"><span class="portrait" data-rarity="${HERO[ids[i]].rarity}">${image(ids[i])}${badge(HERO[ids[i]].rarity)}</span><small>${HERO[ids[i]].name}</small></button>`
    :`<button class="team-slot" data-action="${edit?'focus-team':'team'}" aria-label="${i+1}번째 동료 선택"><span class="portrait empty-slot">${icon('plus')}</span><small>비어 있음</small></button>`).join('')}</div>`;
}
function card(id,kind='hero',receipt=null,full=false){
  const h=kind==='hero'?HERO[id]:ARTIFACT[id],e=kind==='hero'?p().heroes[id]:p().relics[id],need=kind==='hero'?duplicateCost(e.enhance):relicCost(h.rarity,e.enhance),ready=e.owned&&e.copies>=need,gone=kind==='hero'&&away(p(),id);
  const worn=kind==='relic'&&!receipt&&p().equipped.includes(id),tag=receipt?(receipt.fresh?'NEW':tx('ui.app.card.1', {}, '중복 +1')):kind==='relic'&&e.owned?`Lv.${relicLevel(e)}`:e.owned&&e.enhance>0?`+${e.enhance}`:'';
  const sub=receipt?(receipt.fresh?tx('ui.app.card.2', {}, '신규 획득'):tx('ui.app.card.3', {}, '강화 재료')):!e.owned?(h.hidden?tx('ui.app.card.4', {}, '수호자 한정'):tx('ui.app.card.5', {}, '미획득')):gone?tx('ui.app.card.6', {}, '파견 중'):kind==='hero'?tx('ui.app.card.7', {v1: cpOf(id)}, `전투력 {v1}`):tx('ui.app.card.8', {v1: pctPts(relicPoints(id,e))}, `수집 {v1}`);
  return `<button class="hero-card ${!e.owned?'locked':''} ${ready?'can-enhance':''} ${gone?'is-away':''} ${worn?'equipped':''}" data-${kind==='hero'?'hero':'relic'}="${id}" data-rarity="${h.rarity}" aria-label="${h.name}, ${h.rarity}, ${e.owned?'보유':'미보유'}${ready?', 강화 가능':''}">${badge(h.rarity)}${tag?`<span class="tag ${receipt?.fresh?'new':''}">${tag}</span>`:''}${worn?`<span class="worn-mark">${icon('check')}장착</span>`:''}<span class="art">${image(id,full)}${!e.owned?icon('lock','lock'):''}</span><strong>${h.name}</strong><small>${sub}</small>${e.owned&&!receipt?`<span class="dup" aria-hidden="true"><i style="width:${Math.min(100,e.copies/need*100)}%"></i>${ready?icon('up'):''}</span>`:''}</button>`;
}
// The three relic slots: what is equipped now, tap to open it.
function relicSlots(compact=false){
  const worn=p().equipped;
  return `<div class="relic-slots ${compact?'compact':''}">${compact?'':`<div class="relic-slots-head"><b>장착 중인 유물 ${worn.length}/3</b><small>장착한 유물의 효과가 원정에 적용됩니다</small></div>`}<div class="relic-slot-row">${[0,1,2].map(i=>{const id=worn[i];return id?`<button class="relic-slot filled" data-relic="${id}" data-rarity="${ARTIFACT[id].rarity}">${image(id)}<span><b>${ARTIFACT[id].name}</b>${compact?'':`<small>Lv.${relicLevel(p().relics[id])}</small>`}</span></button>`:`<button class="relic-slot empty" data-action="relic-team" aria-label="${i+1}번째 유물 선택">${icon('plus')}<small>${compact?'유물':'빈 칸'}</small></button>`;}).join('')}</div></div>`;
}
// Puts the current value of each enhancement-scaled number into the (escaped) description, coloured.
const liveText=(text,tokens)=>{let out=escapeText(text),pos=0;for(const [from,to] of tokens){const f=escapeText(from),at=out.indexOf(f,pos);if(at<0)continue;const mark=`<em class="scaled">${escapeText(to)}</em>`;out=out.slice(0,at)+mark+out.slice(at+f.length);pos=at+mark.length;}return out;};
let bedHold=null;
function stopBedHold(){if(bedHold){clearTimeout(bedHold.timer);clearInterval(bedHold.repeat);bedHold.done=true;}}
document.addEventListener('pointerdown',e=>{
  const button=e.target.closest('[data-bed-grow]');if(!button||button.disabled)return;stopBedHold();
  const id=button.dataset.bedGrow,hold={held:false,done:false};bedHold=hold;
  hold.timer=setTimeout(()=>{hold.held=true;if(!growBed(id))return stopBedHold();hold.repeat=setInterval(()=>{if(hold.done||!growBed(id))stopBedHold();},150);},420);
});
for(const type of ['pointerup','pointercancel'])document.addEventListener(type,()=>{if(bedHold&&!bedHold.held)clearTimeout(bedHold.timer);if(bedHold?.held)stopBedHold();});

const weeklyChapter=()=>weeklyStage(p(),now())-1;
function weeklyBosses(){return Array.from({length:CHALLENGE_WAVES/3},(_,i)=>E.weeklyBoss(weeklyChapter(),(i+1)*3,metBosses(p())));}
const tierName=r=>(TIERS[r?.tier||'easy']||TIERS.easy).name;
const monthlyGot=(at=now())=>{const paid=monthlyPaid(p(),at);return Number.isFinite(paid)?paid:null;};
function monthlyRecordPanel(payout=true,at=now()){
  const end=periodOf('rush',at).end,record=currentRecord(p(),at),due=monthlyDue(p(),at),got=monthlyGot(at),all=p().monthlyLifetime;
  return `<div class="monthly-record"${payout?` data-period-end="${end}"`:''}><span class="eyebrow">이번 만월 최고 기록${record?` · ${tierName(record)}`:''}</span>${payout?countdown(end,'후 초기화',at):''}<div class="record-score"><b>${record?record.round:'—'}</b><span>/ ${CHALLENGE_WAVES} 보스 격파</span>${record?'<span class="record-stamp">BEST</span>':''}</div><p>${record?`${record.token.startsWith('legacy-')?'피해 기록 없음':`총 피해 ${fmt(record.damage)}`} · ${calendar(record.at).day}`:'도전을 마치면 최고 기록이 이곳에 남습니다.'}</p>
    ${record?`<div class="record-team"><small>기록 당시 편성</small>${record.deck.map(id=>portrait(id)).join('')}</div>`:''}
    ${payout?`<div class="record-payout"><span>이번 만월 받은 보상</span>${got===null?'<b>수령 완료</b>':record||got?gem(got):'<b>기록 대기</b>'}</div>`:''}
    ${due>0?`<button class="secondary wide" data-action="monthly-claim">남은 보상 받기 ${gem(due)}</button>`:''}
    ${all?`<div class="lifetime-record">역대 최고 <strong>${tierName(all)} ${all.round}보스</strong><small>${calendar(all.at).day} · 총 피해 ${fmt(all.damage)}</small></div>`:''}</div>`;
}
// A save from the claim-once rule can still be owed part of this period's record; one tap hands it over.
function claimMonthlyDue(){const record=currentRecord(p(),now());if(!record||!act('claimMonthly',{token:record.token}).ok)return;if(modal==='info')modeInfo('monthly');else{close();render();}}
// Summon reveal. A falling star opens it. Each new result, and every SR/UR, then
// gets a full-screen spotlight in pull order. A NEW companion builds for about 2.7s
// (gate, silhouette, flash, title). Duplicate SR/UR stay near 1s with no silhouette;
// a new relic is the shorter gate between them. The first tap settles that spotlight;
// the next tap advances. 건너뛰기 drops the remaining spotlights into the deal;
// 모두 보기 (and a tap during the meteor) opens every card at once.
// A lucky paid ten-pull has a separate bonus reveal.
let bonusItems=null,spotItems=[],spotAt=0,spotToken=0;
// CSS variables on .reveal-spot use the same millisecond marks.
const SPOT_BEAT={
  acquire:{sil:600,silDur:700,pop:1300,title:1480,stamp:1980,line:2160,settle:2720,gate:480},
  relic:{sil:320,silDur:420,pop:800,title:920,stamp:1180,line:1320,settle:1720,gate:420},
  dupe:{sil:0,silDur:400,pop:400,title:480,stamp:480,line:680,settle:1040,gate:0},
};
const SPOT_STARS={C:1,R:2,SR:3,UR:4};
const SPOT_BURST={C:'#d5e2ee',R:'#8ec8ff',SR:'#d7b6ff',UR:'#ffe08a'};
const spotKind=(item,relic)=>relic?item.fresh?'relic':'dupe':item.fresh?'acquire':'dupe';
const motionOff=()=>$('app').dataset.reduced==='true'||!!window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
const rarityOfId=id=>(HERO[id]||ARTIFACT[id]).rarity;
function clearRevealTimers(){for(const t of revealTimers)clearTimeout(t);revealTimers=[];}
// Portrait box in the 512 figure: same face size and eye line on every card.
function faceVars(id){
  const box=portraitFrame(HERO[id]);
  if(!box?.size)return '--px:.5;--py:.4;--ps:.49';
  return `--px:${(box.x/512).toFixed(4)};--py:${(box.y/512).toFixed(4)};--ps:${(box.size/512).toFixed(4)}`;
}
// Head-centring for full figures (pass 18): the 512 frame is centred, but some casts stand off the frame centre
// (galaxy whale +21px, lightning sage -22px...). Shift the figure so the reviewed face centre sits on the axis.
function headShift(id){const box=HERO[id]&&portraitFrame(HERO[id]);return box?.size?`--fx:${((256-box.x)/512*100).toFixed(2)}%`:'--fx:0%';}
function pullCard(item,kind,single){
  const relic=kind==='relic',h=relic?ARTIFACT[item.id]:HERO[item.id];
  const art=relic?`<span class="art relic-art">${image(item.id)}</span>`
    :single?`<span class="art figure-art"><span class="fig-shift" style="${headShift(item.id)}">${image(item.id,true)}</span></span>`
    :`<span class="art face-art" style="${faceVars(item.id)}">${image(item.id,true)}</span>`;
  return `<button class="hero-card pull-card" data-${relic?'relic':'hero'}="${item.id}" data-rarity="${h.rarity}" aria-label="${h.name}, ${h.rarity}, ${item.fresh?'신규 획득':'중복'}"><span class="pull-shade" aria-hidden="true"></span>${badge(h.rarity)}<span class="tag ${item.fresh?'new':'plus'}">${item.fresh?'NEW':'+1'}</span>${art}<span class="plate"><strong>${escapeText(h.name)}</strong></span></button>`;
}
const spotlightItem=item=>{const r=rarityOfId(item.id);return !!(item.fresh||r==='SR'||r==='UR');};
function draw(count,free=false){
  const tierFrom=banner==='relic'?relicTier(p().relicDraws):0;
  const result=act('draw',{banner,count,free},false);if(!result.ok)return false;if(banner!=='relic')lateFresh=false;render();
  const tierTo=banner==='relic'?relicTier(p().relicDraws):0;
  bonusItems=result.bonus?.length?result.bonus:null;
  reveal(result.items,{count,cost:result.cost,tierUp:tierTo>tierFrom?[tierFrom,tierTo]:null});return true;
}
function showBonus(){
  const items=bonusItems;bonusItems=null;if(!items)return;reveal(items,{count:items.length,lucky:true});
  // Luck confetti: pink and gold bursts around the stage before the cards deal.
  if(!motionOff())[[.2,.3],[.8,.26],[.5,.18],[.3,.62],[.72,.6]].forEach(([x,y],i)=>revealTimers.push(setTimeout(()=>{if(modal==='draw')burst(innerWidth*x,innerHeight*y,{count:14,spread:90,size:12,duration:1000,color:i%2?'#ffe08a':'#ffb3e0'});},250+i*140)));
}
function reveal(items,{count,cost=0,lucky=false,tierUp=null,label=null}){
  clearRevealTimers();spotItems=[];spotAt=0;spotToken++;
  const rank=item=>RARITIES.indexOf(rarityOfId(item.id));
  const best=items.reduce((a,b)=>rank(b)>rank(a)?b:a),top=rarityOfId(best.id),kind=banner==='relic'?'relic':'hero',price=banner==='relic'?T.relicDrawCost:T.heroDrawCost;
  const still=motionOff(),spots=items.filter(spotlightItem);
  const cards=items.map((item,i)=>`<div class="reveal-card" data-rarity="${rarityOfId(item.id)}" style="--i:${i}">${pullCard(item,kind,count===1)}${item.pity?'<span class="pity-tag">천장 확정</span>':''}<span class="card-back" aria-hidden="true"><i></i></span></div>`).join('');
  const fresh=items.filter(i=>i.fresh).length;
  show(lucky?tx('ui.app.reveal.2', {}, '행운의 소환'):tx('ui.app.reveal.3', {}, '소환 결과'),tx('ui.app.reveal.4', {top}, `최고 등급 {top}`),`<div class="reveal-stage${lucky?' lucky':''}${still&&!spots.length?' skip':' hold'}" data-top="${top}" data-count="${count}"><div class="reveal-spot" hidden></div>${lucky?'<span class="lucky-banner" aria-hidden="true">행운의 보너스!</span>':''}<span class="reveal-meteor" aria-hidden="true"></span><span class="reveal-flash" aria-hidden="true"></span><span class="reveal-ring" aria-hidden="true"></span><div class="reveal-grid ${count===1?'single':''}">${cards}</div><p class="reveal-caption">${label?escapeText(label):lucky?`행운의 보너스 ${items.length}회 · 신규 ${fresh}종`:`신규 ${fresh}종 · 꿈의결정 ${fmt(cost)} 사용`}${tierUp?`<span class="tier-up">${icon('star')}유물 단계 ${tierUp[0]} → <b>${tierUp[1]}</b></span>`:''}</p><button class="reveal-skip" data-action="reveal-skip">모두 보기</button></div>`,
    label?`<button class="primary wide" data-action="close">확인</button>`:bonusItems&&!lucky?`<button class="primary wide shine lucky-next" data-action="bonus-reveal">${icon('summon')}<b>행운이 찾아왔어요!</b></button>`
      :`<div class="dialog-buttons"><button class="secondary" data-draw-again="${count}"><b>${count}회 더</b>${gem(price*count,p().dreams<price*count)}</button><button class="primary" data-action="close">확인</button></div>`,'draw');
  sound.reveal?.(top);
  spotItems=spots;
  if(still){if(spots.length)beginSpotlights();return;}
  // Meteor 0–0.62s, flash from 0.55s. Spotlights (or the deal, if nothing qualifies) start as the flash peaks.
  revealTimers.push(setTimeout(()=>{if(modal==='draw')beginSpotlights();},900));
}
function revealStage(){return document.querySelector('#sheet .reveal-stage');}
function setSpotting(on){const stage=revealStage();$('sheet').classList.toggle('spotting',on);stage?.classList.toggle('spotting',on);}
function releaseGrid(){
  if(modal!=='draw')return;
  const stage=revealStage();if(!stage||stage.classList.contains('show-grid')||stage.classList.contains('skip'))return;
  setSpotting(false);stage.classList.remove('hold');stage.classList.add('show-grid');
  const spot=stage.querySelector('.reveal-spot');if(spot){spot.hidden=true;spot.replaceChildren();}
  stage.querySelectorAll('.reveal-card').forEach((node,i)=>{
    const r=node.dataset.rarity;if(r!=='SR'&&r!=='UR')return;
    const at=Math.round((.5+i*.1+.22)*1000);
    revealTimers.push(setTimeout(()=>{if(modal!=='draw'||!node.isConnected||node.closest('.skip'))return;const c=centerOf(node);burst(c.x,c.y,{count:r==='UR'?18:11,spread:r==='UR'?110:70,size:r==='UR'?14:11,duration:900,color:r==='UR'?'#ffe08a':'#d4b4ff'});},at));
  });
}
function beginSpotlights(){
  const stage=revealStage();if(!stage||stage.classList.contains('skip')||modal!=='draw')return;
  if(!spotItems.length){releaseGrid();return;}
  spotAt=0;renderSpotlight();
}
function applySpotBeat(spot,beat){
  spot.style.setProperty('--sil',beat.sil+'ms');
  spot.style.setProperty('--sil-dur',beat.silDur+'ms');
  spot.style.setProperty('--pop',beat.pop+'ms');
  spot.style.setProperty('--title',beat.title+'ms');
  spot.style.setProperty('--stamp',beat.stamp+'ms');
  spot.style.setProperty('--line',beat.line+'ms');
}
function playSpotSound(spot,r){if(!spot||spot.dataset.cued==='1')return;spot.dataset.cued='1';sound.reveal?.(r);}
function finishReveal(spot,r){
  if(!spot||spot.classList.contains('is-revealed'))return;
  spot.classList.add('is-revealed');
  playSpotSound(spot,r);
  if(motionOff())return;
  const fig=spot.querySelector('.spot-figure'),c=fig?centerOf(fig):{x:innerWidth*.5,y:innerHeight*.4},ur=r==='UR';
  burst(c.x,c.y,{count:ur?30:r==='SR'?18:12,spread:ur?160:110,size:ur?15:12,duration:ur?1100:900,color:SPOT_BURST[r]||'#ffe08a'});
  if(ur){
    burst(c.x-64,c.y-36,{count:12,spread:80,size:11,duration:900,color:'#fff6cf'});
    burst(c.x+72,c.y-28,{count:12,spread:80,size:11,duration:900,color:'#ffd36a'});
  }
}
function typeSpotLine(node,token,beat){
  const full=node?.dataset.full||'';if(!full)return;
  const step=Math.max(8,Math.min(24,Math.floor((beat.settle-beat.line-30)/full.length)));
  let i=0;
  const tick=()=>{
    if(modal!=='draw'||token!==spotToken||!node.isConnected)return;
    node.textContent=full.slice(0,++i);
    if(i<full.length)revealTimers.push(setTimeout(tick,step));
  };
  revealTimers.push(setTimeout(tick,beat.line));
}
function spotlightMarkup(item,relic,h,r,kind,line){
  const ur=r==='UR',fresh=!!item.fresh,rush=kind!=='dupe';
  const stars=Array.from({length:SPOT_STARS[r]||1},(_,i)=>`<i style="--i:${i}"></i>`).join('');
  const shards=ur&&rush?`<div class="spot-shards" aria-hidden="true">${Array.from({length:8},(_,i)=>`<i style="--i:${i}"></i>`).join('')}</div>`:'';
  const motes=rush?`<div class="spot-inrush" aria-hidden="true">${Array.from({length:10},(_,i)=>`<i style="--i:${i}"></i>`).join('')}</div>`:'';
  const quote=line?`<p class="spot-line" data-full="${escapeText(line)}">${motionOff()?escapeText(line):''}</p>`:'';
  return `<div class="spot-veil" aria-hidden="true"></div><div class="spot-streak" aria-hidden="true"></div><div class="spot-portal" aria-hidden="true"><i class="spot-ring"></i>${ur?'<i class="spot-ring spot-ring-2"></i>':''}<div class="spot-circle" aria-hidden="true"><i></i></div><i class="spot-rays"></i>${ur?'<i class="spot-rays spot-rays-back"></i>':''}</div>${shards}${motes}<div class="spot-flash" aria-hidden="true"></div><div class="spot-shock" aria-hidden="true"></div><div class="spot-canvas"><div class="spot-figure${relic?' relic':''}">${relic?image(item.id,false):`<span class="fig-shift" style="${headShift(item.id)}">${image(item.id,true)}</span>`}${fresh?'<span class="spot-new">NEW</span>':''}</div></div><div class="spot-copy"><p class="spot-stars" aria-hidden="true">${stars}</p><div class="spot-plate"><p class="spot-rar">${r} · ${escapeText(RARITY[r].name)}</p><h3>${escapeText(h.name)}</h3><p class="spot-role">${escapeText(relic?'유물':tagLine(h.id))}</p></div>${quote}</div><button class="spot-skip" data-action="spot-skip">건너뛰기</button>`;
}
function renderSpotlight(){
  const stage=revealStage(),item=spotItems[spotAt];if(!stage||!item||modal!=='draw')return;
  clearRevealTimers();
  const token=++spotToken,relic=banner==='relic',h=relic?ARTIFACT[item.id]:HERO[item.id],r=h.rarity,kind=spotKind(item,relic),beat=SPOT_BEAT[kind];
  const spot=stage.querySelector('.reveal-spot');if(!spot)return;
  setSpotting(true);spot.hidden=false;delete spot.dataset.cued;
  spot.className='reveal-spot'+(r==='UR'?' is-ur':'');
  spot.dataset.rarity=r;spot.dataset.kind=kind;spot.dataset.fresh=item.fresh?'1':'0';
  applySpotBeat(spot,beat);
  const line=relic?'':joinLine(item.id);
  spot.innerHTML=spotlightMarkup(item,relic,h,r,kind,line);
  const lineEl=spot.querySelector('.spot-line');
  if(motionOff()){
    if(lineEl?.dataset.full)lineEl.textContent=lineEl.dataset.full;
    finishReveal(spot,r);spot.classList.add('is-settled');return;
  }
  if(beat.gate&&r==='UR')revealTimers.push(setTimeout(()=>{
    if(modal!=='draw'||token!==spotToken)return;
    burst(innerWidth*.5,innerHeight*.36,{count:16,spread:130,size:12,duration:800,color:'#ffe9a8'});
  },beat.gate));
  // The reveal sting's impact sits ~0.58s into sound.reveal, so the sweep plays under the silhouette.
  revealTimers.push(setTimeout(()=>{if(modal!=='draw'||token!==spotToken)return;playSpotSound(spot,r);},Math.max(0,beat.pop-580)));
  revealTimers.push(setTimeout(()=>{if(modal!=='draw'||token!==spotToken)return;finishReveal(spot,r);},beat.pop));
  if(lineEl)typeSpotLine(lineEl,token,beat);
  revealTimers.push(setTimeout(()=>{
    if(modal!=='draw'||token!==spotToken)return;
    if(lineEl?.dataset.full)lineEl.textContent=lineEl.dataset.full;
    spot.classList.add('is-settled');
  },beat.settle));
}
function settleSpotlight(){
  const stage=revealStage(),spot=stage?.querySelector('.reveal-spot'),item=spotItems[spotAt];
  if(!spot||!item||spot.classList.contains('is-settled'))return;
  spotToken++;clearRevealTimers();
  const lineEl=spot.querySelector('.spot-line');
  if(lineEl?.dataset.full)lineEl.textContent=lineEl.dataset.full;
  finishReveal(spot,rarityOfId(item.id));
  spot.classList.add('is-settled');
}
function advanceSpotlight(){
  if(modal!=='draw')return;
  const stage=revealStage();if(!stage||stage.classList.contains('skip')||stage.classList.contains('show-grid'))return;
  if(!stage.classList.contains('spotting')){skipReveal();return;}
  const spot=stage.querySelector('.reveal-spot');
  if(spot&&!spot.classList.contains('is-settled')){settleSpotlight();return;}
  if(spotAt+1>=spotItems.length){spotItems=[];releaseGrid();return;}
  spotAt++;renderSpotlight();
}
function skipSpots(){if(modal!=='draw')return;spotItems=[];spotToken++;clearRevealTimers();releaseGrid();}
function skipReveal(){
  const stage=revealStage();spotItems=[];spotToken++;clearRevealTimers();
  if(!stage)return;setSpotting(false);stage.classList.remove('hold');stage.classList.add('skip','show-grid');
  const spot=stage.querySelector('.reveal-spot');if(spot){spot.hidden=true;spot.replaceChildren();}
}
function duration(ms){const seconds=Math.max(0,Math.ceil(ms/1000));return `${String(Math.floor(seconds/3600)).padStart(2,'0')}:${String(Math.floor(seconds/60)%60).padStart(2,'0')}:${String(seconds%60).padStart(2,'0')}`;}
function timerText(end){return end<=now()?tx('ui.app.timerText.1', {}, '귀환 완료'):remainingTime(end-now());}
// One formation sheet. Companions and relics are two tabs under the loadout they fill, and 편성 확정 saves both.
// The loadout stays in place while the list under the tabs scrolls. The meteor draft picks its own team, so its sheet
// opens with relics only; before relics unlock the sheet is companions only.
let editingDeck=[],editingRelics=[],formTab='hero',formReturn=null,formHeroes=true,presetSlot=0;
// Presets sit under the loadout: tapping a saved slot loads it into the sheet, 저장 stores the sheet into the selected slot.
// Nothing is applied until 편성 확정, like every other change in the sheet.
const presetOf=i=>p().presets?.[i]||null;
const sameSet=(a,b)=>a.length===b.length&&[...a].sort().join()===[...b].sort().join();
// A slot is the current formation only when the relics match too (relics are compared only while they are unlocked).
const samePreset=e=>sameSet(e.deck,editingDeck)&&(!featureOpen(p(),'relic')||sameSet(e.relics||[],editingRelics));
function presetRow(){
  const tabs=Array.from({length:PRESET_SLOTS},(_,i)=>{const e=presetOf(i);return `<button data-preset="${i}" aria-pressed="${presetSlot===i}"><b>프리셋 ${i+1}</b><small>${e?(samePreset(e)?'지금 편성':'저장됨'):'비어 있음'}</small></button>`;}).join('');
  return `<div class="preset-row"><div class="tabbar preset-tabs">${tabs}</div><button class="secondary preset-save" data-action="preset-save" ${editingDeck.length!==TEAM_SIZE?'disabled':''}>저장</button></div>`;
}
function loadPreset(i){
  presetSlot=i;const e=presetOf(i);if(!e){toast(tx('ui.app.loadPreset.1', {v1: i+1}, `프리셋 {v1}은 비어 있어요. 저장을 누르면 지금 편성이 들어가요.`));formation(formTab,true);return;}
  const profile=p(),deck=e.deck.filter(id=>profile.heroes[id]?.owned);
  editingDeck=deck;if(featureOpen(profile,'relic'))editingRelics=e.relics.filter(id=>profile.relics[id]?.owned);
  formation(formTab,true);toast(tx('ui.app.loadPreset.2', {v1: i+1}, `프리셋 {v1}을 불러왔어요. 편성 확정을 눌러야 적용돼요.`));
}
function formation(tab='hero',edit=false){
  if(!edit){formReturn=modal==='prepare'?modalInfo:null;formHeroes=formReturn?.kind!=='weekly';editingDeck=[...p().deck];editingRelics=[...p().equipped];const match=Array.from({length:PRESET_SLOTS},(_,i)=>i).find(i=>presetOf(i)&&samePreset(presetOf(i)));if(match!==undefined)presetSlot=match;}
  const profile=p(),relicsOpen=featureOpen(profile,'relic'),next=!formHeroes?'relic':!relicsOpen?'hero':tab;formTab=next;
  const bonus=collectionBonus(profile.relics),power=id=>combatPower(id,profile.heroes[id],profile.beds,bonus);
  const relicSlot=i=>{const id=editingRelics[i];return id?`<button class="relic-slot filled" data-relic-pick="${id}" data-rarity="${ARTIFACT[id].rarity}" aria-label="${ARTIFACT[id].name} 장착 해제">${image(id)}<span><b>${ARTIFACT[id].name}</b></span></button>`:`<button class="relic-slot empty" data-form-tab="relic" aria-label="${i+1}번째 유물 선택">${icon('plus')}<small>유물</small></button>`;};
  const load=`<div class="form-load">${formHeroes?five(editingDeck,true):''}${relicsOpen?`<div class="relic-slots compact"><div class="relic-slot-row">${[0,1,2].map(relicSlot).join('')}</div></div>`:''}</div>`;
  const tabs=formHeroes&&relicsOpen?`<div class="tabbar form-tabs"><button data-form-tab="hero" aria-pressed="${formTab==='hero'}"><b>동료</b><small>${editingDeck.length}/${TEAM_SIZE}</small></button><button data-form-tab="relic" aria-pressed="${formTab==='relic'}"><b>유물</b><small>${editingRelics.length}/3</small></button></div>`:'';
  const bar=`<div class="form-bar">${tabs}<button class="secondary auto-btn" data-action="${formTab==='hero'?'auto-team-pick':'auto-relic-pick'}">${icon('auto')}<b>${formTab==='hero'?'자동 편성':'자동 장착'}</b></button></div>`;
  const heroes=()=>HEROES.filter(h=>profile.heroes[h.id].owned).sort((a,b)=>power(b.id)-power(a.id)||compareRarity(b,a)).map(h=>`<button class="choose-row" data-team-pick="${h.id}" aria-pressed="${editingDeck.includes(h.id)}">${portrait(h.id)}<div><strong>${h.name}${badge(h.rarity)}</strong><small>${tagLine(h.id)} · 전투력 ${cpOf(h.id)}${away(profile,h.id)?' · 파견 중':''}</small></div><span class="mark">${editingDeck.includes(h.id)?icon('check'):icon('plus')}</span></button>`).join('');
  const relics=()=>ARTIFACTS.filter(a=>profile.relics[a.id].owned).sort((a,b)=>RARITIES.indexOf(b.rarity)-RARITIES.indexOf(a.rarity)).map(a=>`<button class="choose-row relic-row" data-relic-pick="${a.id}" aria-pressed="${editingRelics.includes(a.id)}"><span class="portrait" data-rarity="${a.rarity}">${image(a.id)}</span><div><strong>${a.name}${badge(a.rarity)}<span class="relic-lv">Lv.${relicLevel(profile.relics[a.id])}</span></strong><small class="relic-effect">${relicText(a.id,relicLevel(profile.relics[a.id]))}</small></div><span class="mark">${editingRelics.includes(a.id)?icon('check'):icon('plus')}</span></button>`).join('');
  const list=formTab==='hero'?heroes():relics()||`<p class="empty">아직 유물이 없어요.</p>`;
  show(formHeroes?tx('ui.app.formation.7', {}, '편성'):tx('ui.app.formation.8', {}, '유물'),formHeroes?tx('ui.app.formation.9', {v1: fmt(deckPower(editingDeck))}, `전투력 {v1}`):tx('ui.app.formation.10', {v1: editingRelics.length}, `장착 {v1}/3`),`<div class="form-side">${load}${formHeroes?presetRow():''}</div><div class="form-main">${bar}<div class="choose-list form-list" data-list="${formTab}">${list}</div></div>`,
    `<button class="primary wide" data-action="save-team" ${(formHeroes&&editingDeck.length!==TEAM_SIZE)?'disabled':''}>${formHeroes?'편성':'장착'} 확정${profile.active?' · 다음 출격부터':''}</button>`,'team');
}
function team(){formation('hero');}
function relicTeam(){formation('relic');}
function saveFormation(){
  const profile=p(),same=(a,b)=>a.join()===b.join();
  if(formHeroes&&!same(editingDeck,profile.deck)&&!act('deck',{ids:editingDeck},false).ok)return;
  if(featureOpen(profile,'relic')&&!same(editingRelics,profile.equipped)&&!act('relics',{ids:editingRelics},false).ok)return;
  const back=formReturn;formReturn=null;close();render();if(back)prepare(back.stage,back.kind);toast(formHeroes?tx('ui.app.saveFormation.1', {}, '편성을 저장했습니다.'):tx('ui.app.saveFormation.2', {}, '유물 장착을 저장했습니다.'));
}
function begin(kind,stage,side){if((kind==='oath'||kind==='twin')&&!eventOpen(kind,now(),eventFlip())){toast(tx('ui.app.begin.1', {}, '지금 열린 이벤트가 아니에요.'));return;}const result=act('begin',{mode:kind,stage:kind==='weekly'?weeklyChapter()+1:stage,...(kind==='main'?{}:{tier:challengeTier}),...(kind==='oath'?{oaths:[...oathPick]}:{}),...(kind==='twin'?{side}:{})},false);if(!result.ok)return;close();if(kind==='weekly'){screen='draft';render();}else startBattle();}
function renderDraft(){
  const a=p().active;if(a?.mode!=='weekly'){screen='home';render();return;}if(a.draft.length===TEAM_SIZE){startBattle();return;}
  $('content').innerHTML=`<section class="page">${heading('유성 드래프트',`<span class="count"><b>${a.draft.length+1}</b> / ${TEAM_SIZE}</span>`,'둘 중 한 명을 선택하세요.')}
    <div class="draft-selected">${Array.from({length:TEAM_SIZE},(_,i)=>a.draft[i]?image(a.draft[i]):`<span class="draft-dot">${i+1}</span>`).join('')}</div>
    <div class="draft-options">${a.offers.map((o,i)=>`<div class="draft-slot"><button class="draft-card" data-draft="${i}" data-rarity="${HERO[o.id].rarity}">${badge(HERO[o.id].rarity)}<span class="art">${image(o.id,true)}</span><h3>${HERO[o.id].name}</h3><small>${tagLine(o.id)}</small><span class="cpline">전투력 ${draftCpOf(o.id)}</span><span class="boon">${o.boon==='focus'?'집중 전술 · 공격력 +5%':'별빛 전술 · 시작 별빛 +4'}</span></button><button class="draft-info" data-action="draft-info" data-id="${o.id}" aria-label="${HERO[o.id].name} 특성·필살기 보기">${icon('info')}</button></div>`).join('')}</div>
    <p class="draft-help">고른 동료는 바로 저장돼요. <button class="link" data-nav="home">나중에 고르기</button></p></section>`;
  coachTick();
}
// The first draft ever: one line on the two cards and the ⓘ that opens a candidate's trait and ultimate.
let draftTipDone=false;
function draftCoach(){
  if(draftTipDone||p().ftue?.skipped||screen!=='draft'||modal||p().beginner?.did.includes('draft')||p().results.some(r=>r.mode==='weekly'))return false;
  guide('draft-pick',()=>qs('.draft-options'),tx('ui.app.draftCoach.1', {}, '둘 중 한 명을 골라 줘! 카드 귀퉁이의 i를 누르면 특성이랑 필살기를 자세히 볼 수 있어.'),{hand:false,next:{label:tx('ui.app.draftCoach.2', {}, '알겠어'),onNext:()=>{draftTipDone=true;coach.hide();}}});return true;
}
function resume(){close();const a=p().active;if(!a)return;if(a.mode==='weekly'&&a.draft.length<TEAM_SIZE){screen='draft';render();}else startBattle(true);}
function startBattle(resume=false){clearTimeout(toastTimer);$('toast').hidden=true;const saved=resume?resumeBattle(p()):null;if(resume&&p().active.run&&!saved){toast(tx('ui.app.startBattle.1', {}, '원정 저장을 복원할 수 없습니다. 백업을 확인하세요.'));return;}run=saved||createBattle(p());if(!run)return;requestTrack=requestTracker();screen='battle';paused=false;saveBlocked=false;selected=-1;pointer=null;accumulator=0;autoIn=0;uiIn=0;lastFrame=0;renderClock.reset();saves.reset();previousPhase='';close();render();saves.mark();saves.flush();sound.unlock();tutorialStart();sortieWipe();telemetry?.battleStart(run.mode,run.chapter+1,run.mode==='main'?null:run.tier,resume,p().settings.auto);}
function renderBattle(){
  if(!run)return;
  const name=run.mode==='main'?battleChapter(run).name:`${modeTitle(run.mode,run.side)} · ${(TIERS[run.tier]||TIERS.easy).name}`,tag=run.mode==='main'?`<small>STAGE</small><b>${stageLabel(run.chapter+1)}</b>`:`<b>${{weekly:'유성',monthly:'만월',oath:'서약',twin:TWIN_SIDE[run.side]?.short||'쌍성'}[run.mode]}</b>`;
  $('content').innerHTML=`<section class="battle" id="battle">
    <div class="battle-top"><div class="battle-title"><span class="stage-tag" data-mode="${run.mode}">${tag}</span><div class="battle-name"><strong>${name}</strong><small id="wave-label"></small></div></div><button class="chip-btn" data-action="speed" aria-label="전투 속도">${icon('speed')}<b>${speed}×</b></button><button class="icon-btn" id="pause-button" data-action="pause" aria-label="전투 일시정지">${icon('pause')}</button><button class="icon-btn" data-action="leave" aria-label="저장하고 나가기">${icon('exit')}</button></div>
    <div class="hud"><span class="hud-item hp">${icon('heart')}<b id="health"></b></span><span class="hud-item">${icon('coin')}<b id="gold"></b></span><span class="hud-gauge">${icon('star')}<span class="gauge-bar"><i id="gauge-fill"></i></span><b id="gauge"></b><small>/${E.gaugeCap(run)}</small></span><span id="battle-time" class="hud-time"></span></div>
    <div class="battle-stage"><div class="arena-wrap"><div class="aura-chips" id="aura-chips" aria-label="지속 중인 필살기"></div><canvas id="arena" tabindex="0" aria-label="5행 5열 전장. 드래그로만 이동·합성합니다. 탭 또는 방향키와 Enter는 동료 정보 확인입니다."></canvas><p id="battle-notice" class="battle-notice" hidden></p></div></div>
    <div class="battle-dock">
    <div class="battle-slot" id="battle-slot"><div class="wave-strip"><div class="wave-row"><span class="wave-pips" id="wave-pips"></span><span class="wave-left" id="wave-left"></span></div><div class="boss-line" id="boss-line" hidden><span class="boss-mark">${icon('crown')}</span><div class="boss-main"><div class="boss-head"><b id="boss-name"></b><em id="boss-state"></em></div><span class="boss-bar"><i id="boss-fill"></i></span><small id="boss-trait"></small></div></div>${p().cleared<3?'<p class="battle-hint">드래그: 이동·합성 · 탭: 동료 정보 · 필살기 길게: 설명</p>':''}</div><p class="slot-empty">동료를 누르면 정보가 보여요</p><div id="unit-panel" class="unit-panel" hidden></div></div>
    <div class="skills" style="--team-size:${TEAM_SIZE}">${run.deck.map(id=>`<button class="skill-button" data-skill="${id}" aria-label="${HERO[id].name}의 ${E.skillName(run,id)}">${image(id)}<span class="skill-name"><b>${E.skillName(run,id)}</b><em>${HERO[id].name}</em></span><small>${icon('star')}${E.skillCost(run,id)}${HERO[id].skill.goldCost?` · ${HERO[id].skill.goldCost}G`:''}</small><span class="skill-duration" hidden></span><span class="skill-rank" hidden></span></button>`).join('')}</div>
    <div class="battle-controls"><button class="primary" data-action="summon-battle">${icon('plus')}<span>동료 소환</span><b id="summon-cost"></b></button><button class="secondary" data-action="training">${icon('up')}훈련</button><button class="secondary toggle-auto" data-action="auto" aria-pressed="${p().settings.auto}"><span>자동</span><b>${p().settings.auto?'ON':'OFF'}</b></button></div>
    </div></section>`;
  hud=Object.fromEntries(['health','gold','gauge','gauge-fill','battle-time','wave-label','summon-cost','pause-button','battle-notice','battle','battle-slot','wave-pips','wave-left','boss-line','boss-name','boss-state','boss-fill','boss-trait'].map(id=>[id,$(id)]));
  hud.skills=[...document.querySelectorAll('[data-skill]')].map(node=>({node,id:node.dataset.skill,timer:node.querySelector('.skill-duration'),rank:node.querySelector('.skill-rank')}));
  for(const {node,id} of hud.skills){
    node.addEventListener('pointerdown',()=>{clearTimeout(skillHold);skillHeld=false;node.classList.add('holding');skillHold=setTimeout(()=>{if(!node.isConnected)return;skillHeld=true;node.classList.remove('holding');window.getSelection?.()?.removeAllRanges();navigator.vibrate?.(12);skillTip(node,id);},380);});
    for(const type of ['pointerup','pointerleave','pointercancel'])node.addEventListener(type,()=>{clearTimeout(skillHold);node.classList.remove('holding');hideSkillTip();});
    node.addEventListener('contextmenu',e=>e.preventDefault());node.addEventListener('selectstart',e=>e.preventDefault());
  }
  renderer=new Renderer($('arena'),art);renderer.landed=e=>sound.event(e);renderer.watchGold(run.gold);const battleRenderer=renderer,deck=[...run.deck];art.ready.then(()=>{if(renderer===battleRenderer)warmUltimates(battleRenderer,deck,()=>renderer===battleRenderer);});settings();bindArena();fitBattle();updateBattle();
}
// Three arrangements, chosen by the space the window gives (not by the device), with one DOM:
//  rail  – a wide window (desktop, tablet landscape): the arena fills the left, and the wave/unit slot, ultimates and
//          controls stand in a column on the right. The slot keeps one height whether a card is open or not, so the
//          ultimates never move: roomy windows hold the strip and the card together, lower ones swap them in place.
//  stack – a tall window (phone portrait): the slot under the arena keeps the card off the board and off the dock.
//  short – a short, narrow window: the slot and the card shrink and the arena gives up the height. Nothing is laid
//          over the ultimates in any arrangement.
function fitBattle(){
  const el=hud?.battle;if(!el||!el.isConnected)return;const app=$('app'),rail=innerWidth>=760&&innerWidth>=innerHeight*1.05;
  if(rail)app.dataset.layout='rail';else delete app.dataset.layout;el.classList.remove('short');el.classList.toggle('roomy',rail&&innerHeight>=740);el.classList.toggle('tight',rail&&innerHeight<560);if(rail)return;
  const stage=el.querySelector('.battle-stage'),w=stage.clientWidth,h=stage.clientHeight;el.classList.toggle('short',h*720/780<w*.9);
}
let fitFrame=0;window.addEventListener('resize',()=>{if(screen!=='battle')return;cancelAnimationFrame(fitFrame);fitFrame=requestAnimationFrame(()=>{fitBattle();updateBattle();});});
const changedText=(node,value)=>{value=String(value);if(node.textContent!==value)node.textContent=value;};
function updateBattle(){
  if(screen!=='battle'||!run)return;
  // Gold a sequenced ultimate is still carrying to the HUD (the Queen's coins) joins the total when it arrives, with one pulse.
  const prices=[E.summonCost(run),...run.deck.map(id=>E.skillGoldCost(id)),...(modal==='training'?run.deck.filter(id=>run.upgrades[id]<E.trainCap(run)).map(id=>E.upgradeCost(run,id)):[])];
  changedText(hud.health,run.health);changedText(hud.gold,fmt(renderer?renderer.displayGold(run.gold,prices):Math.max(0,run.gold)));changedText(hud.gauge,Math.floor(run.gauge));changedText(hud['battle-time'],duration(run.time*1000));
  if(renderer?.takeGoldPulse?.()){const item=hud.gold.parentElement;item.classList.remove('gain');void item.offsetWidth;item.classList.add('gain');}
  const fill=`scaleX(${Math.min(1,run.gauge/E.gaugeCap(run)).toFixed(3)})`;if(hud['gauge-fill'].style.transform!==fill)hud['gauge-fill'].style.transform=fill;
  changedText(hud['wave-label'],run.mode==='main'?tx('ui.app.updateBattle.1', {v1: run.wave, v2: run.wave===3||run.wave===6?tx('ui.app.updateBattle.12', {}, ' · 보스 웨이브'):''}, `웨이브 {v1}/6{v2}`):run.mode==='monthly'?tx('ui.app.updateBattle.2', {v1: Math.min(run.wave,CHALLENGE_WAVES), CHALLENGE_WAVES}, `보스 {v1}/{CHALLENGE_WAVES} · 코어에 닿으면 종료`):tx('ui.app.updateBattle.3', {v1: Math.min(run.wave,E.lastWave(run)), v2: E.lastWave(run), v3: run.wave%3===0?tx('ui.app.updateBattle.13', {}, ' · 보스 웨이브'):''}, `웨이브 {v1}/{v2}{v3}`));
  changedText(hud['summon-cost'],E.summonCost(run)?E.summonCost(run)+' G':tx('ui.app.updateBattle.4', {}, '무료'));
  const pauseButton=$('pause-button'),pauseState=paused?'play':'pause';if(pauseButton.dataset.state!==pauseState){pauseButton.dataset.state=pauseState;pauseButton.innerHTML=icon(pauseState);pauseButton.setAttribute('aria-label',paused?tx('ui.app.updateBattle.5', {}, '전투 재개'):tx('ui.app.updateBattle.6', {}, '전투 일시정지'));}
  updateAuraChips();
  for(const {node:b,id,timer,rank} of hud.skills){const top=topRank(id);if(rank.dataset.rank!==String(top)){rank.dataset.rank=String(top);rank.hidden=!top;rank.textContent=top?tx('ui.app.updateBattle.7', {top}, `{top}성`):'';}const cost=E.skillCost(run,id),{goldCost=0}=HERO[id].skill,lock=E.castLock(run,id),spent=lock?.kind==='spent',active=(lock?.kind==='evolution'||spent?null:lock)||E.activeSkill(run,id),ready=run.gauge>=cost&&run.gold>=goldCost&&!!E.bestUnit(run,id)&&!lock;const costNode=b.querySelector('small');if(costNode.dataset.cost!==String(cost)){costNode.dataset.cost=String(cost);costNode.innerHTML=icon('star')+cost+(goldCost?` · ${goldCost}G`:'');}const off=!ready||paused||run.phase!=='combat';if(b.classList.contains('unavailable')!==off){b.classList.toggle('unavailable',off);b.setAttribute('aria-disabled',String(off));}b.classList.toggle('ready',ready);b.classList.toggle('active-skill',!!active);b.classList.toggle('spent',spent);timer.classList.toggle('spent',spent);timer.hidden=!active&&!spent;if(active)changedText(timer,tx('ui.app.updateBattle.8', {v1: active.remaining.toFixed(1)}, `{v1}초`));else if(spent)changedText(timer,tx('ui.app.updateBattle.9', {}, '사용'));const fill=Math.min(1,run.gauge/cost).toFixed(2);if(b.style.getPropertyValue('--fill')!==fill)b.style.setProperty('--fill',fill);b.setAttribute('aria-label',`${HERO[id].name}의 ${E.skillName(run,id)}${goldCost?` · ${goldCost}골드 소모${run.gold<goldCost?' · 골드 부족':''}`:''}${lock?.kind==='evolution'?' · 우화할 개체 없음':spent?' · 이번 웨이브에 사용함':active?` · 발동 중 ${active.remaining.toFixed(1)}초`:''}`);}
  const notice=hud['battle-notice'],boss=run.enemies.find(e=>e.boss&&e.hp>0),compact=false;notice.hidden=!run.telegraph;notice.classList.toggle('warn',!!run.telegraph);changedText(notice,run.telegraph?.text||(boss?tx('ui.app.updateBattle.11', {v1: BOSSES[boss.boss].name, v2: Math.ceil(boss.hp/boss.maxHp*100)}, `{v1} · 체력 {v2}%`):''));
  if(!compact)updateStrip(boss);updateUnit();
}
function updateStrip(boss){
  const done=w=>w<run.wave||w===run.wave&&['reward','intermission','victory'].includes(run.phase),key=run.mode==='main'?`${run.wave}:${done(run.wave)}`:`r${run.wave}`;
  if(hud['wave-pips'].dataset.key!==key){hud['wave-pips'].dataset.key=key;hud['wave-pips'].innerHTML=E.lastWave(run)<=9?`<small>WAVE</small>${Array.from({length:E.lastWave(run)},(_,i)=>{const w=i+1;return `<i class="${w%3===0?'boss':''} ${done(w)?'done':w===run.wave?'current':''}">${w%3===0?icon('crown'):''}</i>`;}).join('')}`:`<small>${run.mode==='monthly'?'BOSS':'WAVE'}</small><b>${Math.min(run.wave,CHALLENGE_WAVES)}</b><span class="round-of">/ ${CHALLENGE_WAVES}</span><span class="round-bar"><i style="width:${Math.min(1,(run.wave-1)/CHALLENGE_WAVES)*100}%"></i></span>`;}
  const left=run.enemies.filter(e=>e.hp>0).length+run.queue.length;
  changedText(hud['wave-left'],run.phase==='intermission'?tx('ui.app.updateStrip.1', {v1: Math.max(0,run.breakTime).toFixed(1)}, `다음 웨이브 {v1}초`):run.phase==='reward'?tx('ui.app.updateStrip.2', {}, '축복 선택'):tx('ui.app.updateStrip.3', {left}, `남은 적 {left}`));
  const queued=run.queue.some(q=>q.kind==='boss'),next=boss?run.wave:queued?run.wave:run.mode==='main'?(run.wave<3?3:run.wave<6?6:0):0,id=boss?.boss||(next&&(run.mode==='main'?battleChapter(run).bosses[0]:null));
  const line=hud['boss-line'];line.hidden=!id;if(!id)return;line.classList.toggle('live',!!boss);
  changedText(hud['boss-name'],BOSSES[id].name);changedText(hud['boss-state'],boss?`${Math.ceil(boss.hp/boss.maxHp*100)}%`:next===run.wave?tx('ui.app.updateStrip.4', {}, '곧 등장'):tx('ui.app.updateStrip.5', {next}, `{next}웨이브 등장`));changedText(hud['boss-trait'],BOSSES[id].trait||BOSSES[id].warning||'');
  const fill=`scaleX(${boss?Math.max(0,boss.hp/boss.maxHp).toFixed(3):1})`;if(hud['boss-fill'].style.transform!==fill)hud['boss-fill'].style.transform=fill;
}
// Tapping a unit opens its live sheet: current numbers, trait state, the
// ultimate (and which copy actually casts it) and every bonus applied now.
function updateUnit(){
  const panel=$('unit-panel');if(!panel)return;const u=run.board[selected];panel.hidden=!u;hud['battle-slot']?.classList.toggle('inspecting',!!u);renderer.selected=u?selected:-1;
  if(!u){delete panel.dataset.sig;return;}
  const detail=E.combatStats(run,u,selected,true),trait=E.personalTrait(run,u,selected),h=E.unitHero(run,u),flame=u.hero==='flame_sage',traitText=u.hero==='lightning_sage'?tx('ui.app.updateUnit.1', {v1: trait.size, v2: Math.round((trait.damageMultiplier-1)*100), v3: Math.round(trait.chainRatio*100), v4: trait.extraChain?tx('ui.app.updateUnit.4', {}, ' · 추가 대상 +1'):''}, `{v1}연결 · 공격력 +{v2}% · 체인 {v3}%{v4}`):flame?tx('ui.app.updateUnit.2', {v1: (detail.damage*trait.zoneDamageMultiplier*.22).toFixed(1), v2: detail.radius.toFixed(1), v3: (3*trait.zoneDurationMultiplier*(E.has(run,'roots')?1.5:1)).toFixed(2).replace(/0$/,'')}, `경로 화염장 · 0.5초당 {v1} · 반경 {v2} · {v3}초`):trait.label;
  const caster=E.bestUnit(run,u.hero),casts=caster?.uid===u.uid,cost=E.skillCost(run,u.hero),{goldCost=0}=h.skill,ready=run.gauge>=cost&&run.gold>=goldCost&&!E.castLock(run,u.hero),bonuses=detail.bonuses.filter(b=>b!==trait.label);
  const charge=E.charging(run,u);
  const sig=`${charge}:${u.uid}:${u.form||''}:${u.rank}:${u.priority}:${detail.damage.toFixed(1)}:${detail.interval.toFixed(2)}:${selected}:${traitText}:${casts}:${caster?.rank}:${ready}:${run.upgrades[u.hero]}:${bonuses.join('|')}`;
  if(panel.dataset.sig===sig)return;
  panel.dataset.sig=sig;panel.dataset.rarity=h.rarity;
  // A compact card in the slot beside or under the arena (fitBattle). Two blocks only:
  // who (name, stats and the live trait as three short lines beside the portrait) and what to do
  // (ultimate, target, sell). Everything else lives behind the ⓘ sheet.
  const line=traitText||h.role;
  panel.innerHTML=`<div class="unit-card-head"><span class="unit-face portrait" data-rarity="${h.rarity}">${image(E.miracleForm(u)||u.hero)}</span><div class="unit-id"><span class="unit-name"><strong>${h.name}</strong><span class="rank" aria-label="${u.rank}성">${icon('star')}${u.rank}</span></span><small class="unit-stats-line">${flame?'장판':'공격력'} <b>${flame?(detail.damage*trait.zoneDamageMultiplier).toFixed(1):fmt(detail.damage)}</b><i></i><b>${detail.interval.toFixed(2)}</b>초${run.upgrades[u.hero]?`<i></i>훈련 <b>${run.upgrades[u.hero]}</b>`:''}</small><small class="unit-trait-line ${trait.active?'active':''}" title="${escapeText(line)}">${escapeText(line)}</small></div><div class="unit-head-actions"><button class="unit-icon" data-action="unit-info" aria-label="${h.name} 자세히">i</button><button class="unit-icon" data-action="deselect" aria-label="선택 해제">${icon('close')}</button></div></div>
    <div class="unit-card-row"><button class="unit-skill ${casts?'casts':''} ${ready?'ready':''}" data-skill-info="${u.hero}"><span class="unit-skill-tag">${icon('star')}${cost}${goldCost?` · ${goldCost}G`:''}</span><b>${E.skillName(run,u.hero)}</b><small>${u.hero==='miracle_larva'?'전장 전체 우화':casts?'이 동료가 씁니다':`${icon('star')}${caster?.rank??u.rank} 동료가 씁니다`}</small></button>
    <div class="unit-actions">${E.targetingLocked(u.hero)?`<span class="fixed-target">목표: ${u.hero==='flame_sage'?'경로 위':'무작위 적'}</span>`:`<button data-action="target">목표: ${RANK_TEXT[u.priority]}</button>`}<button data-sell="${selected}" ${charge?'disabled':''}>${charge?'차지 중':`회수 +${Math.round(6*Math.pow(1.7,u.rank-1))} G`}</button></div></div>`;
}
// Holding an ultimate button peeks at it: a small card above the button with the live numbers.
// Releasing closes it and does not cast. The full sheet stays one tap away in the unit panel.
function skillTip(node,id){
  hideSkillTip();if(!run)return;tipFor=id;
  const h=HERO[id],caster=E.bestUnit(run,id),preview=caster&&E.castPreview(run,id),cost=E.skillCost(run,id),{goldCost=0}=h.skill,ur=h.hidden||h.rarity==='UR';
  const tip=document.createElement('div');tip.className='skill-tip';tip.id='skill-tip';tip.dataset.rarity=ur?'UR':h.rarity;tip.style.setProperty('--c',h.color);tip.setAttribute('role','tooltip');
  tip.innerHTML=`<div class="skill-tip-head"><b>${preview?.name||h.skill.name}</b>${boostChip(preview?.boost)}<span>${icon('star')}${h.skill.type==='starfall'?`${cost}+`:cost}${goldCost?` · ${goldCost}G`:''}</span></div>${(preview?preview.lines:[h.skill.text]).map(line=>`<p>${escapeText(line)}</p>`).join('')}${boostHint(preview?.boost)}<small>${id==='miracle_larva'?'전장 라바·코쿤 전체 · 놓으면 닫힘':caster?`${icon('star')}${caster.rank} ${josa(h.name,'이/가')} 발동 · 놓으면 닫힘`:'전장에 이 동료가 없어 쓸 수 없어요'}</small>`;
  document.body.appendChild(tip);
  const r=node.getBoundingClientRect(),w=tip.offsetWidth,hgt=tip.offsetHeight,left=Math.max(8,Math.min(window.innerWidth-w-8,r.left+r.width/2-w/2));
  tip.style.left=left+'px';tip.style.top=Math.max(8,r.top-hgt-12)+'px';tip.style.setProperty('--ax',(r.left+r.width/2-left)+'px');
}
// Live boost state of a conditional ultimate (castPreview().boost): a lit chip when boosted now.
const boostChip=b=>b?`<em class="skill-boost" data-on="${b.on}">${escapeText(b.label)}</em>`:'';
const boostHint=b=>b?.hint?`<p class="skill-hint">${escapeText(b.hint)}</p>`:'';
function hideSkillTip(){tipFor=null;document.getElementById('skill-tip')?.remove();}
// A button that turns disabled or is re-rendered mid-hold (the stage clears, the gauge drops) never
// sees its own pointerup, so a release anywhere closes the peek too.
for(const type of ['pointerup','pointercancel'])document.addEventListener(type,()=>{clearTimeout(skillHold);document.querySelector('.skill-button.holding')?.classList.remove('holding');hideSkillTip();},true);
// ⓘ on the unit card: every number and text for the selected companion.
// Companions whose given effect is only the live number already coloured in the trait text (no neighbour count or gold).
const TRAIT_TOKEN_ONLY=new Set(['luna','storm_sage','snow_rabbit','time_ruler','phantom','galaxy_whale','frost_witch','great_detective','guardian','behemoth']);
function unitInfo(){
  const u=run?.board[selected];if(!u)return;const given=E.givenEffects(run,u,selected),detail=E.combatStats(run,u,selected,true),trait=E.personalTrait(run,u,selected),h=E.unitHero(run,u),flame=u.hero==='flame_sage',bonuses=detail.bonuses.filter(b=>b!==trait.label);
  // The trait keeps its full text (every condition) with this unit's live numbers; what it does right now follows as chips.
  const preview=E.castPreview(run,u.hero),now=[...(trait.label?[u.hero==='lightning_sage'&&trait.active?tx('ui.app.unitInfo.1', {v1: trait.label, v2: Math.round(trait.chainRatio*100), v3: trait.extraChain?tx('ui.app.unitInfo.5', {}, ' · 추가 대상 +1'):''}, `{v1} · 체인 {v2}%{v3}`):trait.label]:[]),...(u.cursed||!TRAIT_TOKEN_ONLY.has(u.hero)?given.filter(g=>g!==trait.label):[])];
  show(h.name,tx('ui.app.unitInfo.2', {v1: u.rank}, `{v1}성 · 전투 정보`),`<div class="unit-stats"><span><small>${flame?'장판 공격력':'공격력'}</small><b>${flame?(detail.damage*trait.zoneDamageMultiplier).toFixed(1):fmt(detail.damage)}</b></span><span><small>공격 주기</small><b>${detail.interval.toFixed(2)}초</b></span><span><small>사거리</small><b>${h.range}</b></span><span><small>공격 타입</small><b>${ATTACK_TYPES[h.shape]}</b></span></div>
    <div class="ability"><span class="ability-tag">특성</span><p>${statusLinks(liveText(h.trait.text,E.liveTraitTokens(run,u)))}</p>${now.length?`<div class="unit-buffs given"><em>지금</em>${now.map(b=>`<span class="chip">${escapeText(b)}</span>`).join('')}</div>`:''}</div><div class="ability"><span class="ability-tag skill">필살기 · ${preview?.name||E.skillName(run,u.hero)}${preview?` · ${preview.rank}성 사용`:''}</span>${(preview?.lines||[h.skill.text]).map(line=>`<p>${statusLinks(escapeText(line))}</p>`).join('')}</div>
    <div class="unit-buffs"><em>지금 받는 효과</em>${bonuses.length?bonuses.map(b=>`<span class="chip">${b}</span>`).join(''):'<span class="unit-none">없음</span>'}</div><p class="fineprint">훈련 ${run.upgrades[u.hero]}/5 · ${h.role}</p>`,
    `<button class="primary wide" data-action="close">전투로 돌아가기</button>`,'unit-info',u.uid);
}
// The unit card's ultimate row opens the full detail sheet.
function skillInfo(id){
  const h=HERO[id],caster=run&&E.bestUnit(run,id),preview=caster&&E.castPreview(run,id),cost=run?E.skillCost(run,id):h.skill.cost,{goldCost=0}=h.skill,ready=!!run&&!!caster&&run.gauge>=cost&&run.gold>=goldCost&&run.phase==='combat'&&!E.castLock(run,id);
  show(preview?.name||(run?E.skillName(run,id):h.skill.name),tx('ui.app.skillInfo.1', {v1: h.name}, `{v1} · 필살기`),`<div class="skill-sheet" data-rarity="${h.rarity}"><span class="portrait" data-rarity="${h.rarity}">${image(id)}</span><div><span class="ability-tag skill">별빛 ${h.skill.type==='starfall'?`${cost} 이상`:cost}${goldCost?` · 골드 ${goldCost}`:''}</span>${preview?'':`<p>${statusLinks(h.skill.text)}</p>`}<small>${id==='miracle_larva'?'전장의 라바·코쿤 전부에 적용됩니다.':caster?`가장 높은 ${caster.rank}성 ${josa(h.name,'이/가')} 사용합니다.`:'전장에 이 동료가 없어 사용할 수 없습니다.'}</small></div></div>${preview?`<div class="skill-now"><div class="skill-now-head"><span class="ability-tag skill">지금 누르면 · ${icon('star')}${preview.rank}</span>${boostChip(preview.boost)}</div>${preview.lines.map(line=>`<p>${statusLinks(escapeText(line))}</p>`).join('')}${boostHint(preview.boost)}</div>`:''}`,
    `<div class="dialog-buttons"><button class="secondary" data-action="close">돌아가기</button><button class="primary" data-cast-now="${id}" ${ready?'':'disabled'}>바로 사용</button></div>`,'skill-info',id);
}
// Ultimate cut-in: a slanted band with the companion and the skill name, sweeping over the slot next to the board so
// the roads and the effect stay in view. UR casts get a gold frame, a longer hold, a lit board rim and a short slow-motion beat (real time only;
// the simulation itself is unchanged). Transform and opacity animations only.
let cutinTimer=0,slowmo=0;
function cutIn(e){
  const slot=hud?.['battle-slot'],h=HERO[e.hero];if(!p().settings.cutin){document.querySelector('.cutin')?.remove();clearTimeout(cutinTimer);return;}if(!slot||!h)return;
  const ur=h.hidden||h.rarity==='UR',reduced=p().settings.reduced;
  slot.querySelector('.cutin')?.remove();clearTimeout(cutinTimer);
  const el=document.createElement('div');el.className='cutin';el.dataset.rarity=ur?'UR':h.rarity;el.dataset.reduced=String(reduced);el.style.setProperty('--c',h.color);el.setAttribute('aria-hidden','true');
  el.innerHTML=`<div class="cutin-band"><span class="cutin-lines"></span><span class="cutin-art">${image(e.hero,true)}</span><span class="cutin-text"><small>${ur?'ULTIMATE':'필살기'} · ${h.name}</small><b>${e.name||h.skill.name}</b></span></div>`;
  slot.appendChild(el);cutinTimer=setTimeout(()=>el.remove(),reduced?700:ur?1600:1100);
  if(ur&&!reduced){
    slowmo=.5;const board=qs('.arena-wrap');
    if(board){board.style.setProperty('--c',h.color);board.classList.remove('flare');void board.offsetWidth;board.classList.add('flare');}
  }
}
// Buff chips: every running ultimate aura with its companion and a countdown ring.
function updateAuraChips(){
  const box=$('aura-chips');if(!box)return;
  const live=Object.entries(E.ACTIVE_SKILLS).flatMap(([id])=>{const a=run.deck.includes(id)&&E.activeSkill(run,id);return a?[[id,a]]:[];});
  const wait=E.moveWait(run);if(wait>0)live.push(['stiff',{remaining:wait,total:run.oathMods.moveCooldown}]);
  for(const node of [...box.children])if(!live.some(([id])=>id===node.dataset.aura))node.remove();
  for(const [id,a] of live){let node=box.querySelector(`[data-aura="${id}"]`);
    if(!node){node=document.createElement('span');node.className=`aura-chip${id==='stiff'?' move-wait':''}`;node.dataset.aura=id;node.style.setProperty('--c',id==='stiff'?'#b9c3e6':HERO[id].color);node.innerHTML=`${id==='stiff'?`<i>${icon('swap')}</i>`:image(id)}<b></b>`;if(id==='stiff')node.setAttribute('aria-label',tx('ui.app.updateAuraChips.1', {}, '굳은 발걸음 · 이동 대기'));box.appendChild(node);}
    node.style.setProperty('--p',(a.remaining/a.total).toFixed(3));node.classList.toggle('ending',a.remaining<2);changedText(node.querySelector('b'),Math.ceil(a.remaining));}
}
// Fullscreen for quick phone testing in Chrome. iOS Safari has no page fullscreen API.
function syncFullscreen(){
  const button=$('fullscreen-button');if(!button)return;const supported=!!document.documentElement.requestFullscreen,active=!!document.fullscreenElement;
  button.hidden=!supported;button.setAttribute('aria-label',active?tx('ui.app.syncFullscreen.1', {}, '전체화면 나가기'):tx('ui.app.syncFullscreen.2', {}, '전체화면'));button.setAttribute('aria-pressed',String(active));button.querySelector('use')?.setAttribute('href',active?'#i-shrink':'#i-expand');
}
async function toggleFullscreen(){
  try{if(document.fullscreenElement)await document.exitFullscreen();else{try{await document.documentElement.requestFullscreen({navigationUI:'hide'});}catch{await document.documentElement.requestFullscreen();}}}
  catch{toast(tx('ui.app.toggleFullscreen.1', {}, '전체화면을 열지 못했어요. 브라우저에서 다시 시도해 주세요.'));}
  syncFullscreen();
}
document.addEventListener('fullscreenchange',syncFullscreen);
function battleCommand(result){if(!result?.ok)toast(result?.reason);else saves.mark();updateBattle();}
function bindArena(){
  const canvas=$('arena'),point=e=>{const b=canvas.getBoundingClientRect();return {x:(e.clientX-b.left)*720/b.width,y:(e.clientY-b.top)*780/b.height};};
  const release=()=>{pointer=null;renderer.drag=null;renderer.hover=-1;renderer.press=-1;};
  canvas.addEventListener('pointerdown',e=>{if(paused||modal||pointer||e.button!==0)return;const at=point(e),index=E.cellAt(at.x,at.y);pointer={id:e.pointerId,at,index,uid:run.board[index]?.uid,drag:false};renderer.press=run.board[index]?index:-1;try{canvas.setPointerCapture(e.pointerId);}catch{}e.preventDefault();sound.unlock();});
  canvas.addEventListener('pointermove',e=>{if(pointer?.id!==e.pointerId)return;const at=point(e),u=run.board[pointer.index];if(u&&!E.charging(run,u)&&u.uid===pointer.uid&&(pointer.drag||Math.hypot(at.x-pointer.at.x,at.y-pointer.at.y)>9)){pointer.drag=true;renderer.drag={hero:u.hero,uid:u.uid,x:at.x,y:at.y,form:E.unitForm(run,u)};renderer.hover=E.cellAt(at.x,at.y);}});
  canvas.addEventListener('pointerup',e=>{if(pointer?.id!==e.pointerId)return;const at=point(e),index=E.cellAt(at.x,at.y);if(!paused&&!modal&&index>=0){if(pointer.drag&&run.board[pointer.index]?.uid===pointer.uid){const empty=!run.board[index],result=E.move(run,pointer.index,index);if(result.ok&&empty)movedOnce=true;battleCommand(result);if(result.ok)selected=index;}else if(!pointer.drag)activate(index);}release();updateUnit();});
  canvas.addEventListener('pointercancel',release);canvas.addEventListener('lostpointercapture',()=>{if(pointer)release();});
  let keyboard=12;canvas.addEventListener('keydown',e=>{if(paused||modal)return;const delta={ArrowLeft:-1,ArrowRight:1,ArrowUp:-5,ArrowDown:5}[e.key];if(delta){e.preventDefault();keyboard=Math.max(0,Math.min(24,keyboard+delta));renderer.selected=keyboard;toast(tx('ui.app.bindArena.1', {v1: Math.floor(keyboard/5)+1, v2: keyboard%5+1, v3: run.board[keyboard]?HERO[run.board[keyboard].hero].name:tx('ui.app.bindArena.2', {}, '빈칸')}, `{v1}행 {v2}열 · {v3}`));}if(e.key==='Enter'||e.key===' '){e.preventDefault();activate(keyboard);}});
}
function activate(index){selected=selected===index?-1:index;updateUnit();}
// Best star of a companion on the board (time ruler and cinderella included as they stand).
const topRank=id=>run?run.board.reduce((n,u)=>u?.hero===id?Math.max(n,u.rank):n,0):0;
// One training row: name with the field's top rank, five pips for the training count, and the trained values
// on their own line (wraps to two lines; never cut off).
function trainRow(id){
  const lv=run.upgrades[id],cap=E.trainCap(run),max=lv>=cap,cost=E.upgradeCost(run,id),top=topRank(id),caster=E.bestUnit(run,id),role=['snow_rabbit','frost_witch'].includes(id)&&caster?E.givenEffects(run,caster,run.board.indexOf(caster)).join(' · '):E.trainingBonus(id,lv);
  return `<button class="choose-row train-row" data-train="${id}" ${max||run.gold<cost?'disabled':''}>${portrait(id)}<div><strong>${HERO[id].name}${top?`<span class="rank" aria-label="최고 ${top}성">${icon('star')}${top}</span>`:'<span class="train-away">미배치</span>'}<span class="train-pips" aria-label="훈련 ${lv}/${cap}">${[0,1,2,3,4].slice(0,cap).map(i=>`<i class="${i<lv?'on':''}"></i>`).join('')}</span></strong><small class="train-effect">${[lv?`공격력 +${lv*25}%`:'',...(role?role.split(' · '):[])].filter(Boolean).map(part=>`<span>${part}</span>`).join(' · ')||'훈련 전'}</small></div><b>${max?'최대':cost+' G'}</b></button>`;
}
function training(){
  show(tx('ui.app.training.1', {}, '훈련'),tx('ui.app.training.2', {}, '이번 원정 한정'),`<p class="subtext">이번 원정에서만 적용됩니다. ${E.trainCap(run)?`1회당 공격력 +25%, 최대 ${E.trainCap(run)}회.`:'별빛 서약으로 이번 원정에서는 훈련할 수 없습니다.'} 일부 동료는 오라·감속 같은 역할 수치도 함께 오릅니다.</p><div class="choose-list" style="margin-top:14px">${run.deck.map(trainRow).join('')}</div>`,`<button class="primary wide" data-action="close">전투로 돌아가기</button>`,'training');
  updateBattle();
}
function reward(){
  show(tx('ui.app.reward.1', {}, '축복 선택'),tx('ui.app.reward.2', {v1: run.wave}, `웨이브 {v1} 클리어`),`<p class="subtext">다음 웨이브에 적용할 축복을 하나 고르세요.</p><div class="reward-options" style="margin-top:14px">${run.reward.map(id=>`<button class="reward-option" data-reward="${id}"><strong>${BLESSING[id].name}</strong><small>${BLESSING[id].text}</small></button>`).join('')}</div>`,'','reward');
}
function settle(abandon=false){if(!run||!p().active)return;const snapshot={won:!abandon&&run.phase==='victory',round:clearedRounds(run),stage:run.chapter+1,mode:run.mode,side:run.side||null,tier:run.mode==='main'?null:run.tier,damage:run.stats.damage,kills:run.stats.kills,seconds:run.time,byHero:{...run.stats.byHero}};const result=act('settle',{token:p().active.token,won:snapshot.won,round:snapshot.round,damage:snapshot.damage,seconds:snapshot.seconds,merges:Math.min(999,run.stats.merges),perfect:snapshot.won&&run.mode==='main'&&(run.stats.leaks||0)===0,...(requestTrack?{feats:requestTrack.feats(snapshot.won)}:{})},false);requestTrack=null;if(!result.ok){storagePause();return;}telemetry?.battleEnd(snapshot.mode,snapshot.stage,snapshot.tier,abandon?'leave':snapshot.won?'win':'loss',run.wave,snapshot.seconds,p().settings.auto);saves.reset();lastResult={...snapshot,reward:result.reward,newBest:result.newBest,perfect:result.perfect,firstPerfect:result.firstPerfect,clearReward:result.clearReward,score:result.score,bands:result.bands||[],total:result.total,requestsDone:result.requestsDone||[],dust:result.dust,bond:result.bond,star:result.star,at:now(),weekly:result.best?{earned:result.earned,paidBefore:result.paidBefore,best:result.best,left:result.left}:null,monthly:snapshot.mode==='monthly'?{earned:result.earned,paidBefore:result.paidBefore}:null};run=null;renderer=null;screen='adventure';mode=snapshot.mode;cycle=chapterNow();arrival=result.partOpened||result.unlocked?.length?{part:!!result.partOpened,unlocked:result.unlocked||[]}:null;close();render();showResult(lastResult);void ranks?.update();
  result.bond.filter(row=>row.opened).forEach(({id,hearts},i)=>{
    const before=p().heroes[id].bond-hearts;
    if(i===0)bondUp(id,before,true);else setTimeout(()=>bondUp(id,before,true),i*2900);
  });
}
// The tutorial's first win leads straight to the free first ten.
function resultCta(r){return FW.ftueNext(p())==='firstTen'&&r.won&&r.mode==='main'?`<button class="primary wide shine" data-action="ftue-summon">${icon('summon')}<b>새 동료 만나러 가기</b></button>`:null;}
function resultProgress(r){
  const opened=r.bond.find(row=>row.opened),s=r.star,c=s&&CONSTELLATIONS.find(k=>k.id===s.constellation);
  const faces=r.bond.map(({id,points,hearts,opened})=>{
    const gain=`<span class="twin-face" data-rarity="${HERO[id].rarity}">${image(id)}</span><span>+${fmt(points)}${hearts>0?icon('heart'):''}</span>`;
    const label=tx('ui.app.resultProgress.1', {v1: HERO[id].name, v2: fmt(points), v3: hearts>0?tx('ui.app.resultProgress.4', {hearts}, ` · 하트 +{hearts}`):''}, `{v1} · 호감 +{v2}{v3}`);
    return opened?`<button class="result-bond-face" data-result-memory="${id}" aria-label="${escapeText(label)} · 인연 이야기 보기">${gain}</button>`:`<span class="result-bond-face" title="${escapeText(label)}">${gain}</span>`;
  }).join('');
  return `${r.mode==='main'?`<p class="result-dust">${icon('dust')}별가루 +${fmt(r.dust)}</p>`:''}
    ${faces?`<div class="result-bond"><div class="result-bond-faces">${faces}</div>${opened?`<button class="primary result-detail" data-result-memory="${opened.id}">인연 이야기 열림 · 보기</button>`:''}</div>`:''}
    ${c?`<div class="result-star"><span>${icon('star')}별의 서재 · ${c.name} <b>${s.stars}/${s.of}</b></span>${s.completed?`<button class="primary result-detail" data-result-art="${s.completed}">루미의 그림 보기</button>`:''}</div>`:''}`;
}
// A lost main stage names the next move of its phase (docs/PUBLIC_TEMPO.md): growth and formation in the first part,
// hand play in the second, where the in-game auto (which never moves anyone) stops being enough.
function mainDefeatLine(stage){
  if(stage<=PART_STAGES)return tx('ui.app.mainDefeatLine.1', {}, '강화·유물·온실로 동료를 키우거나 편성을 바꿔 다시 도전하세요.');
  return p().settings.auto?tx('ui.app.mainDefeatLine.2', {}, '2부부터는 손이 필요해요. 빨간 칸에서 동료를 옮기고, 보스에 맞는 편성과 필살기 순서를 찾아보세요.'):tx('ui.app.mainDefeatLine.3', {}, '보스 패턴에 맞춰 배치와 편성을 바꾸거나, 동료를 더 키워 다시 도전하세요.');
}
function showResult(r,animate=true){
  const mvp=Object.entries(r.byHero).sort((a,b)=>b[1]-a[1])[0],label=r.mode==='main'?tx('ui.app.showResult.1', {v1: stageLabel(r.stage)}, `스테이지 {v1}`):`${modeTitle(r.mode,r.side)} · ${(TIERS[r.tier]||TIERS.easy).name}`;
  const crowned=r.mode==='main'&&r.won&&r.perfect,retry=r.mode==='main'&&r.won&&!r.perfect&&!(p().perfect||[]).includes(r.stage)?tx('ui.app.showResult.2', {}, '코어 피해 없이 다시 클리어하면 퍼펙트 보상 +100'):'';
  const wonLine=r.won?[tx('ui.app.showResult.3', {v1: levelOf(p().cleared)*5}, `파견 보상 +{v1}%`),r.clearReward&&featureOpen(p(),'dispatch')&&openDispatchSlots(p())>openDispatchSlots({...p(),cleared:p().cleared-1})?tx('ui.app.showResult.4', {}, '파견 슬롯이 해금되었습니다.'):'',retry].filter(Boolean).join(' · '):r.mode==='main'?mainDefeatLine(r.stage):tx('ui.app.showResult.5', {}, '동료와 유물을 키워 더 높은 웨이브에 도전하세요.');
  const w=r.weekly,split=crowned&&r.firstPerfect?`<small class="reward-split">${r.clearReward>0?`첫 클리어 +${r.clearReward} · 퍼펙트 +100`:'퍼펙트 +100'}</small>`:'';
  // The draft and the hunt read the same way: the period's best record, what this run added, and what the period has paid.
  const per=r.mode==='weekly'?w:r.mode==='monthly'?r.monthly:null,span=r.mode==='weekly'?tx('ui.app.showResult.7', {}, '이번 회차'):tx('ui.app.showResult.8', {}, '이번 만월'),best=r.mode==='monthly'?currentRecord(p(),r.at):null;
  const periodLine=!per?'':`<p class="record-result">${r.mode==='weekly'?`${r.newBest?`${span} 최고 기록${w.paidBefore>0?' 갱신':''}`:`${span} 최고 ${w.best.won?'완주':`${w.best.round}웨이브`} 유지`} · 입장 ${w.left}회 남음`:`${r.newBest?`${span} 최고 기록${per.paidBefore>0?' 갱신':''}`:`${span} 최고 ${best?`${tierName(best)} ${best.round}보스`:''} 유지`} · 이번 도전 ${r.round}보스`}</p>`;
  const periodBox=!per?'':r.reward>0?`<div class="reward-box"><span>획득 보상</span><span class="cost">${icon('gem')}<b class="count-up" data-to="${r.reward}">+${fmt(r.reward)}</b></span></div>${per.paidBefore>0?`<small class="reward-split">${span} 받은 보상 ${fmt(per.paidBefore)} → ${fmt(per.earned)}</small>`:''}`
    :`<div class="reward-box kept"><span>${span} 받은 보상</span><span class="cost">${icon('gem')}<b>${fmt(per.paidBefore)}</b></span></div><small class="reward-split">최고 기록을 넘으면 오른 만큼 더 받아요</small>`;
  show(r.won?(r.mode==='oath'?tx('ui.app.showResult.12', {}, '서약 완수'):r.mode==='twin'?tx('ui.app.showResult.13', {}, '별길 돌파'):tx('ui.app.showResult.14', {}, '스테이지 클리어')):r.mode==='main'?tx('ui.app.showResult.15', {}, '스테이지 실패'):tx('ui.app.showResult.16', {}, '도전 종료'),label,`<div class="battle-result ${r.won?'win':'lose'}"><span class="result-rays" aria-hidden="true"></span><span class="result-mark">${icon(r.won?'check':'close')}</span><b>${r.won?(r.mode==='main'?'승리':'완주'):r.mode==='main'?'패배':r.mode==='monthly'?`보스 ${r.round}체 격파`:`${r.round}웨이브`}</b>${crowned?`<span class="result-perfect">${icon('crown')}퍼펙트</span>`:''}${!r.won&&r.mode==='monthly'?'<small>보스가 코어에 닿아 도전이 끝났습니다</small>':''}</div>
    ${per?`${periodLine}${periodBox}${r.mode==='monthly'?monthlyRecordPanel(false,r.at):''}`:`<div class="reward-box"><span>획득 보상</span><span class="cost">${icon('gem')}<b class="count-up" data-to="${r.reward}">+${fmt(r.reward)}</b></span></div>${split}`}
    ${resultProgress(r)}${previewResult(r)}<div class="result-stat"><span>처치</span><b>${fmt(r.kills)}</b></div><div class="result-stat"><span>총 피해</span><b>${fmt(r.damage)}</b></div><div class="result-stat"><span>전투 시간</span><b>${duration(r.seconds*1000)}</b></div>
    ${mvp?`<div class="result-mvp">${image(mvp[0],true)}<div><p class="mvp-tag">MVP</p><strong>${HERO[mvp[0]].name}</strong><small>기여 피해 ${fmt(mvp[1])} (${Math.round(mvp[1]/Math.max(1,r.damage)*100)}%)</small></div></div>`:''}
    <p class="subtext">${wonLine}</p>`,
    resultCta(r)||(r.mode==='main'&&r.won&&r.stage<MAIN_STAGES?`<div class="dialog-buttons"><button class="secondary" data-action="go-collection">동료 강화</button><button class="primary" data-action="next-stage" data-stage="${r.stage+1}">다음 스테이지 ›</button></div>`:r.mode==='weekly'?`<div class="dialog-buttons"><button class="secondary" data-action="${w?.left>0?'weekly-retry':'go-collection'}">${w?.left>0?`다시 도전 · ${w.left}회 남음`:'동료 강화'}</button><button class="primary" data-action="close">확인</button></div>`:`<div class="dialog-buttons"><button class="secondary" data-action="${r.mode==='monthly'?'close':'go-collection'}">${r.mode==='monthly'?'기록 확인':'동료 강화'}</button><button class="primary" data-action="${r.mode==='monthly'?'monthly-retry':r.mode==='oath'?'oath-retry':'close'}">${r.mode==='monthly'||r.mode==='oath'?'다시 도전':'확인'}</button></div>`),'result');
  if(!animate)return;
  // Rewards count up; a win bursts gold stars over the result mark.
  const node=document.querySelector('#sheet .count-up'),to=Number(node?.dataset.to)||0,start=performance.now();
  if(node&&to>0&&$('app').dataset.reduced!=='true'&&!navigator.webdriver){const tick=t=>{const k=Math.min(1,(t-start)/900);node.textContent='+'+fmt(Math.round(to*(1-Math.pow(1-k,3))));if(k<1&&node.isConnected)requestAnimationFrame(tick);};node.textContent='+0';requestAnimationFrame(tick);}
  if(r.won){const mark=document.querySelector('#sheet .result-mark');if(mark)setTimeout(()=>{const c=centerOf(mark);burst(c.x,c.y,{count:16,spread:110,size:13,duration:1000,color:'#ffe08a'});},180);}
  if(r.perfect)sound.event({type:'perfect'});
}
function storagePause(){paused=true;saveBlocked=true;toast(tx('ui.app.storagePause.1', {}, '저장에 실패해 전투를 일시정지했습니다. 저장 공간을 확인한 뒤 재개하세요.'));wallet();if(run&&hud)updateBattle();}
function syncBattlePhase(){
  if(!run)return false;
  if(run.phase!==previousPhase){
    saves.mark();if(!saves.flush())return false;
    // A failed checkpoint leaves this transition pending for resume.
    previousPhase=run.phase;
    if(run.phase==='reward')autoIn=-.5;
  }
  if(!saveBlocked&&!modal&&run.phase==='reward'&&run.reward.length&&(!p().settings.auto||tutorialRun&&!rewardTipDone))reward();
  return true;
}
function releaseMemorial(){
  memorialGeneration++;if(memorialImage){memorialImage.removeAttribute('src');memorialImage.remove();memorialImage=null;}
  memorialHero=null;memorialPage=0;$('sheet')?.classList.remove('memory-art-only','mv-reading');
}
function resumeCombat(){if(saveBlocked){saves.mark();if(!saves.flush())return;saveBlocked=false;}paused=false;syncBattlePhase();updateBattle();}
function leave(){
  paused=true;show(tx('ui.app.leave.1', {}, '전투를 중단할까요?'),tx('ui.app.leave.2', {}, '일시정지'),`<p class="subtext">현재 배치와 웨이브를 저장하고 홈으로 나갑니다. 도전 콘텐츠는 같은 입장으로 이어할 수 있습니다.</p><button class="retire-row" data-action="retire"><i class="retire-ic">${icon('flag')}</i><span><b>이번 원정 포기</b><small>${run.mode==='monthly'?'격파한 보스까지 기록':'완료한 웨이브까지 정산'}</small></span>${icon('chevron')}</button>`,`<div class="dialog-buttons"><button class="secondary" data-action="return-battle">계속 전투</button><button class="primary" data-action="save-leave">저장 후 나가기</button></div>`,'leave');
}
function retireSheet(){
  show(tx('ui.app.retireSheet.1', {}, '도전을 종료할까요?'),tx('ui.app.retireSheet.2', {}, '확인'),`<p class="subtext">완료한 ${clearedRounds(run)}라운드까지 ${run.mode==='monthly'?'기록합니다. 이번 만월 최고를 갱신하면 오른 만큼 바로 받아요.':run.mode==='weekly'?'정산합니다. 사용한 입장은 돌아오지 않습니다.':'정산합니다. 첫 클리어 보상은 받을 수 없습니다.'}</p>`,`<div class="dialog-buttons"><button class="secondary" data-action="return-battle">계속 전투</button><button class="primary" data-action="confirm-retire">종료하고 ${run.mode==='monthly'?'기록':'정산'}</button></div>`,'retire');
}
const testToolsPanel=()=>`<div class="settings-row tools"><div><strong>테스트 도구</strong><small>로컬 테스트 빌드에서만 보입니다. 위쪽 꿈의결정·별가루 칩을 눌러도 10,000씩 들어옵니다.</small></div></div><div class="tool-grid">${p().trial?'<button class="secondary" data-action="trial-end">체험 끝내기</button>':'<button class="secondary" data-action="trial-start">신규 플레이 체험</button>'}${TEST_TOOLS.filter(t=>p().trial||!['trial-day','ftue-reset'].includes(t.kind)).map(t=>`<button class="secondary" data-test-tool="${t.kind}">${t.label}</button>`).join('')}<button class="secondary" data-test-tool="arrival">${PART_STAGES} 클리어 연출 보기</button><button class="secondary" data-test-tool="late-notice">신규 동료 안내 보기</button></div>`;
// Starting over: a fresh profile replaces this one after one confirmation that names what is lost. The painting badges
// kept beside the profile go with it. The page reloads so every screen starts from the new profile.
function resetAsk(){
  show(tx('ui.app.resetAsk.1', {}, '처음부터 다시 할까요?'),tx('ui.app.resetAsk.2', {}, '진행 초기화'),`<p class="subtext">동료·유물·재화·스테이지 기록과 인연이 모두 지워지고, 튜토리얼부터 다시 시작해요. 되돌릴 수 없으니 필요하면 먼저 백업을 저장하세요.${ranks?.enabled&&p().rank?' 랭킹에 등록한 ID와 최고 기록은 남아요.':''}</p>`,
    `<div class="dialog-buttons"><button class="secondary" data-action="export">백업 저장</button><button class="primary danger" data-action="reset-confirm">초기화</button></div>`,'reset');
}
function resetConfirm(){
  const fresh=createProfile(Date.now());if(p().rank)fresh.rank=p().rank;
  const r=store.import(JSON.stringify(fresh));if(!r.ok){toast(r.message||tx('ui.app.resetConfirm.1', {}, '초기화하지 못했어요.'));return;}
  try{localStorage.removeItem(paintingKey);}catch{}
  location.reload();
}
function showSettings(){
  telemetry?.view('settings');
  show(tx('ui.app.showSettings.1', {}, '설정'),'',`${[['sound','사운드','음악과 효과음'],['auto','자동 전투','소환·합성·훈련·필살기를 맡습니다. 자리 옮기기는 직접 합니다.'],['reduced','연출 줄이기','화면 흔들림과 배경 움직임을 줄입니다. 위험 예고는 유지됩니다.'],['cutin','필살기 컷인','필살기를 쓸 때 이름 띠를 띄웁니다.']].map(([id,title,text])=>`<div class="settings-row"><div><strong>${title}</strong><small>${text}</small></div><button class="switch" data-setting="${id}" aria-pressed="${p().settings[id]}" aria-label="${title}"></button></div>`).join('')}
    <div class="settings-row"><div><strong>전장 화질</strong><small>기본은 선명도와 전력 사용의 균형을 맞춥니다.</small></div><select id="quality-select" aria-label="전장 화질">${[['standard','기본'],['high','고화질'],['low','절전']].map(([id,text])=>`<option value="${id}" ${p().settings.quality===id?'selected':''}>${text}</option>`).join('')}</select></div>
    ${tutorialLeft()?'<div class="settings-row"><div><strong>튜토리얼 건너뛰기</strong><small>루미의 전투 연습과 기능 둘러보기를 모두 끕니다. 새 기능이 열렸다는 소식은 계속 받아요.</small></div><button class="secondary" data-action="tutorial-skip-ask">건너뛰기</button></div>':''}
    ${!__GARDEN_PUBLIC_WEB__&&UNLOCKED?testToolsPanel():''}
    <div class="settings-actions"><button class="secondary" data-action="export">백업 저장</button><button class="secondary" data-action="import">백업 불러오기</button></div>
    <div class="settings-row reset"><div><strong>진행 초기화</strong><small>처음부터 다시 시작해요.</small></div><button class="secondary danger" data-action="reset-ask">초기화</button></div>
    <p class="fineprint">진행 데이터는 이 기기의 브라우저에 저장됩니다. 기기를 옮길 때는 백업 파일을 사용하세요.</p>
    ${telemetry?.markup()||''}<details class="more"><summary>알아두기</summary><p>같은 저장 공간을 두 창에서 동시에 수정하면 변경을 감지한 창이 멈춥니다. 오프라인 테스트 버전의 시간은 기기 시계를 사용합니다.</p></details>`,`<button class="primary wide" data-action="close">확인</button>`,'settings');
}
function show(title,kicker,body,footer='',kind='generic',info=null){hideSkillTip();if(run&&kind!=='reward'){saves.mark();saves.flush();}const again=modal===kind&&modalInfo===info,scroll=again?$('sheet-body').scrollTop:0,list=again?qs('#sheet .form-list'):null,listAt=list?.scrollTop||0;if(!modal)previousFocus=document.activeElement;releaseMemorial();modal=kind;modalInfo=info;$('sheet').classList.remove('spotting');$('sheet').dataset.kind=kind;$('sheet-title').textContent=title;$('sheet-kicker').textContent=kicker;$('sheet-body').innerHTML=body;$('sheet-footer').innerHTML=footer;$('overlay').hidden=false;$('app').setAttribute('aria-hidden','true');if('inert' in $('app'))$('app').inert=true;$('sheet-body').scrollTop=scroll;if(listAt){const next=qs('#sheet .form-list');if(next?.dataset.list===list.dataset.list)next.scrollTop=listAt;}$('sheet').focus();coachTick();}
function close(){hideStatusPeek();if(!modal)return;if(modal==='news'&&unlockLater){const later=unlockLater;unlockLater=null;setTimeout(later,0);}if(modal==='late'&&afterLate){const next=afterLate;afterLate=null;setTimeout(next,0);}if(resultDetail){resultDetail=false;showResult(lastResult,false);return;}const wasLeave=modal==='leave',wasResult=modal==='result',wasArrival=modal==='arrival',wasLate=modal==='late',wasDraw=modal==='draw';releaseMemorial();modal=null;modalInfo=null;if(wasDraw){clearRevealTimers();spotItems=[];}if(wasLeave&&!saveBlocked)paused=false;$('sheet').classList.remove('spotting');$('overlay').hidden=true;$('app').removeAttribute('aria-hidden');if('inert' in $('app'))$('app').inert=false;if(previousFocus?.isConnected)previousFocus.focus();else $('content').focus();telemetry?.view(screen);if(arrival&&screen!=='battle'){const a=arrival;arrival=null;setTimeout(()=>{if(modal||screen==='battle'||screen==='draft')arrival=a;else showArrival(a);},300);}else if((wasResult||wasArrival)&&!wasLate)setTimeout(maybeLateNotice,420);coachTick();if(!run)setTimeout(()=>{if(!modal)maybeUnlockNews();},460);}
function history(){
  show(tx('ui.app.history.1', {}, '소환 기록'),tx('ui.app.history.2', {}, '최근 50회'),p().history.map(h=>`<div class="history-row">${image(h.id)}<div><strong>${(HERO[h.id]||ARTIFACT[h.id]).name}</strong><small>${h.fresh?'신규':'중복 · 강화 재료'} · ${h.banner==='normal'?'일반':h.banner==='season'?'수호자':'유물'} · ${calendar(h.at).day}</small></div>${badge((HERO[h.id]||ARTIFACT[h.id]).rarity)}</div>`).join('')||'<p class="empty">아직 소환 기록이 없습니다.</p>',`<button class="secondary wide" data-action="close">확인</button>`,'history');
}
function records(){
  show(tx('ui.app.records.1', {}, '모험 기록'),tx('ui.app.records.2', {}, '최근 결과'),monthlyRecordPanel()+(p().results.map(r=>`<div class="rate-row"><span style="display:block">${r.mode==='main'?`스테이지 ${stageLabel(r.stage)}`:`${modeTitle(r.mode,r.side)}${r.tier?` · ${TIERS[r.tier].name}`:''}`}<br><small>${calendar(r.at).day} · ${r.won?(r.mode==='main'?'클리어':'완주'):r.round+(r.mode==='main'?'라운드':'웨이브')}</small></span>${r.mode==='monthly'?'<span class="chip">기록 저장</span>':gem(r.reward)}</div>`).join('')||'<p class="empty">아직 모험 기록이 없습니다.</p>'),`<button class="secondary wide" data-action="close">확인</button>`,'records');
}
function exportBackup(){const blob=new Blob([JSON.stringify(p(),null,2)],{type:'application/json'}),url=URL.createObjectURL(blob),a=document.createElement('a');a.href=url;a.download=`StarGarden-${calendar(now()).day}.json`;a.click();setTimeout(()=>URL.revokeObjectURL(url),5000);telemetry?.backup('export','success');toast(tx('ui.app.exportBackup.1', {}, '백업 파일을 저장했습니다.'));}
// ───────── Shell ─────────
// Five tabs. The garden gathers the idle loops (greenhouse, dispatch, gift basket); the library opens from home.
const NAV=[['home',tx('ui.app.NAV.1', {}, '홈')],['collection',tx('ui.app.NAV.2', {}, '동료')],['adventure',tx('ui.app.NAV.3', {}, '모험')],['summon',tx('ui.app.NAV.4', {}, '소환')],['garden',tx('ui.app.NAV.5', {}, '정원')]];
const TITLES={home:tx('ui.app.TITLES.1', {}, '별빛 정원'),collection:tx('ui.app.TITLES.2', {}, '동료'),adventure:tx('ui.app.TITLES.3', {}, '모험'),summon:tx('ui.app.TITLES.4', {}, '소환'),garden:tx('ui.app.TITLES.5', {}, '정원'),library:tx('ui.app.TITLES.6', {}, '별의 서재'),draft:tx('ui.app.TITLES.7', {}, '드래프트')};
const greetOpen=()=>p().petDay!==calendar(now()).day;
const gardenDot=()=>p().dispatches.some(d=>d.end<=now())||basketState(p(),now()).ready>0;
// The normal and the guardian banner each open with one free ten-pull.
const firstFree=b=>b==='normal'?!p().firstTen:b==='season'&&!p().guardianTen;
const summonDot=()=>FW.featureOpen(p(),'season')&&firstFree('season')||freeToday('normal')||freeToday('relic')||['normal','season'].some(b=>p().pity[b]>=T.pity[b]);
function nav(){
  const dots={home:dailyClaimable(todayDaily())||greetOpen()||libraryDot(),summon:summonDot(),garden:gardenDot()};
  const current=screen==='library'?'home':screen;
  $('navigation').innerHTML=NAV.map(([id,name])=>`<button class="nav-item" data-nav="${id}" ${id==='garden'&&!featureOpen(p(),'garden')?'data-locked="true"':''} ${current===id?'aria-current="page"':''}>${icon(id)}<span>${name}</span>${id==='garden'&&!featureOpen(p(),'garden')?`<i class="nav-lock">${icon('lock')}</i>`:dots[id]?'<i class="dot"></i>':''}</button>`).join('');
  $('navigation').hidden=screen==='battle'||screen==='draft';
}
// Dots change without a re-render (a claim, a greeting, a timer).
function navDots(){
  const dots={home:dailyClaimable(todayDaily())||greetOpen()||libraryDot(),summon:summonDot(),garden:gardenDot()};
  for(const b of document.querySelectorAll('#navigation .nav-item')){const on=!!dots[b.dataset.nav],dot=b.querySelector('.dot');if(on&&!dot)b.insertAdjacentHTML('beforeend','<i class="dot"></i>');else if(!on&&dot)dot.remove();}
}
function render(){
  telemetry?.view(screen);
  const entering=$('app').dataset.screen!==screen;$('app').dataset.screen=screen;if(screen!=='battle')delete $('app').dataset.layout;document.body.dataset.battle=String(screen==='battle');wallet();nav();
  const title=$('screen-title');if(title)title.textContent=TITLES[screen]||'';
  if(screen==='battle')return renderBattle();if(screen==='draft')return renderDraft();
  const templates={home,collection:renderCollection,adventure,summon:renderSummon,garden:renderGarden,library:renderLibrary};
  // The enter class stays on #content after a screen change; an in-place refresh must drop it first, or the new children
  // replay the fade from blank (tier, tab and filter taps flashed the whole page).
  if(screen==='home')requestArrivals();
  const c=$('content');if(entering){c.scrollTop=0;lobbyView=false;giftTray=false;}else c.classList.remove('enter');
  c.innerHTML=(templates[screen]||home)();
  const lobbyArt=$('lobby-memorial');if(lobbyArt)lobbyArt.onerror=()=>{const id=p().lobby,fallback=window.__MEMORIAL_FALLBACK__?.[id];if(fallback&&lobbyArt.src!==fallback)lobbyArt.src=fallback;else lobbyArt.remove();};
  // Only a change of screen fades in; refreshes in place stay still.
  if(entering){c.classList.remove('enter');void c.offsetWidth;c.classList.add('enter');}
  afterRender();
}

// ───────── Home ─────────
// The partner fills the stage. Lines appear as a subtitle above the name plate and fade; nothing sits on the face.
// First touch of the day is the greeting (a heart floats over the partner until then). The eye hides every control.
let lobbyView=false,giftTray=false,subtitleTimer=0;
function home(){
  const profile=p(),hero=HERO[profile.partner],e=profile.heroes[hero.id],c=calendar(now()),stage=Math.min(MAIN_STAGES,profile.cleared+1),active=profile.active,memorial=lobbyMemorial(profile),idle=idleReward(profile,now());
  const depart=active?{title:tx('ui.app.home.1', {}, '이어하기'),sub:active.mode==='main'?tx('ui.app.home.2', {v1: stageLabel(active.stage)}, `스테이지 {v1}`):modeTitle(active.mode,active.side),num:icon('play')}
    :{title:profile.cleared>=MAIN_STAGES?tx('ui.app.home.3', {}, '다시 도전'):tx('ui.app.home.4', {}, '출격'),sub:tx('ui.app.home.5', {v1: bossOf(stage).name, v2: fmt(teamPower(profile))}, `{v1} · 전투력 {v2}`),num:stageLabel(stage)};
  return `<div class="home">
  <section class="lb ${memorial?'has-memorial':''} ${giftTray?'tray-open':''}" id="lobby"${featureOpen(profile,'event')?` data-period-end="${c.periods.event.end}"`:''} data-rarity="${hero.rarity}" style="--hero:${hero.color}" aria-label="${hero.name}와 함께하는 정원">
    ${memorial?`<img class="lb-memorial" id="lobby-memorial" data-fallback="1" src="${window.__MEMORIAL_MEDIA__[memorial]}" alt="" draggable="false">`:''}
    <div class="lb-sky" aria-hidden="true">${Array.from({length:7},(_,i)=>`<i class="twinkle" style="--i:${i}"></i>`).join('')}</div>
    <div class="shards" id="shards">${memorial?'':shardsMarkup()}</div>
    <div class="lb-partner">${memorial?'':`<span class="lb-spot" aria-hidden="true"></span>${image(hero.id,true,'scene-partner')}`}</div>
    <button class="lb-touch" data-action="talk" aria-label="${hero.name}에게 말 걸기"></button>
    ${greetOpen()?`<span class="greet-cue" id="greet-cue" aria-hidden="true">${icon('heart')}</span>`:''}
    <div class="lb-chrome">
      ${featureOpen(profile,'season')?`<button class="lb-season" data-action="season" data-period-end="${c.periods.guardian.end}"><span class="lb-season-face">${image(c.guardian)}</span><span class="lb-season-text"><small>수호자 소환</small>${countdown(c.periods.guardian.end,'후 교대')}<b>${HERO[c.guardian].name}</b></span></button>`:''}
      ${featureOpen(profile,'request')?visitMarkup():''}<div class="lb-side">
        <button class="lb-btn" data-action="daily">${icon('scroll')}<span>임무</span>${dailyClaimable(todayDaily())||requestAttention()?'<i class="dot"></i>':''}</button>
        ${featureOpen(profile,'library')?`<button class="lb-btn" data-action="library">${icon('library')}<span>서재</span>${libraryDot()?'<i class="dot"></i>':''}</button>`:''}
        ${rankingOpen()?`<button class="lb-btn" data-action="ranking">${icon('rank')}<span>랭킹</span></button>`:''}
      </div>
      <button class="lb-view" data-action="lobby-view" aria-label="감상 모드">${icon('eye')}</button>
      <p class="lb-sub" id="subtitle" role="status"><b>${hero.name}</b><span id="subtitle-text"></span></p>
      <div class="lb-tray" id="gift-tray" ${giftTray?'':'hidden'}>${trayMarkup(hero.id)}</div>
      <div class="lb-bar">
        <button class="lb-name" data-action="bond" aria-label="${hero.name} · 호감도 ${e.bond} · 인연">${badge(hero.rarity)}<span class="lb-name-main"><strong>${hero.name}</strong><span class="bond-hearts" id="np-hearts" aria-hidden="true">${heartsOf(e.bond)}</span></span><i class="bond-xp" aria-hidden="true"><b id="np-xp" style="width:${Math.round(bondRatio(e)*100)}%"></b></i></button>
        ${featureOpen(profile,'garden')?`<button class="lb-gift" data-action="gift-tray" aria-expanded="${giftTray}" aria-label="선물 주기">${giftArt('bouquet','side')}<b id="gift-count">${giftTotal()}</b></button>`:''}
      </div>
    </div>
  </section>
  <section class="lb-dock">
    <button class="primary shine lb-depart" data-action="${active?'resume':'prepare'}" data-stage="${stage}"><span class="lb-depart-num">${depart.num}</span><span class="lb-depart-text"><b>${depart.title}</b><small>${depart.sub}</small></span>${icon('chevron')}</button>
    <button class="lb-jar" data-action="idle" id="idle-claim" ${idle<1?'disabled':''} aria-label="별똥별 수집"><span class="lb-jar-ring" id="idle-ring" style="--fill:${idleFill()}">${icon('star')}</span><span class="lb-jar-text"><small>별똥별</small><b id="idle-total">${fmt(idle)}</b></span></button>
  </section></div>`;
}
const idleFill=()=>Math.min(1,(now()-p().idleAt)/(T.idleHours*HOUR)).toFixed(3);
function trayMarkup(id){
  const e=p().heroes[id],max=e.bond>=BOND_MAX;
  return GIFT_IDS.map(g=>{const n=p().gifts[g],fav=FAVORITE[id]===g;return `<button class="tray-gift ${fav?'fav':''}" data-give="${g}" data-to="${id}" ${n<1||max?'disabled':''} aria-label="${GIFTS[g].name} · ${n}개${fav?' · 좋아하는 선물':''}">${giftArt(g)}<b>${n}</b>${fav?`<i class="fav-heart">${icon('heart')}</i>`:''}</button>`;}).join('')
    +`<button class="tray-more" data-action="go-garden" aria-label="선물 바구니로">${icon('garden')}</button>`;
}
function say(text,name=HERO[p().partner].name){
  const box=$('subtitle'),line=$('subtitle-text');if(!box||!line)return;
  box.querySelector('b').textContent=name;line.textContent=text;box.classList.remove('show');void box.offsetWidth;box.classList.add('show');
  clearTimeout(subtitleTimer);subtitleTimer=setTimeout(()=>box.classList.remove('show'),5200);
}
function hopPartner(){const art=document.querySelector('.scene-partner');if(art){art.classList.remove('hop');void art.offsetWidth;art.classList.add('hop');}}
const partnerPoint=()=>{const n=document.querySelector('.scene-partner')||document.querySelector('.lb-touch');if(!n)return {x:innerWidth/2,y:innerHeight/2};const r=n.getBoundingClientRect();return {x:r.left+r.width/2,y:r.top+r.height*.32};};
// Updates the lobby in place after a greeting, a gift or a claim.
function refreshLobby(){
  if(screen!=='home')return;const id=p().partner,e=p().heroes[id];
  const h=$('np-hearts');if(h)h.innerHTML=heartsOf(e.bond);const xp=$('np-xp');if(xp)xp.style.width=`${Math.round(bondRatio(e)*100)}%`;
  const count=$('gift-count');if(count)count.textContent=giftTotal();const tray=$('gift-tray');if(tray&&!tray.hidden)tray.innerHTML=trayMarkup(id);
  if(!greetOpen())$('greet-cue')?.remove();
  for(const [action,on] of [['daily',dailyClaimable(todayDaily())||requestAttention()],['library',libraryDot()]]){const b=document.querySelector(`.lb-btn[data-action="${action}"]`);if(!b)continue;const dot=b.querySelector('.dot');if(on&&!dot)b.insertAdjacentHTML('beforeend','<i class="dot"></i>');else if(!on&&dot)dot.remove();}
  navDots();
}
function talk(){
  if(lobbyView){setLobbyView(false);return;}
  const hero=HERO[p().partner],c=partnerPoint();
  if(greetOpen()){const before=p().heroes[hero.id].bond,result=act('pet',{},false);if(result.ok){hearts(c.x,c.y);floatText(c.x,c.y-30,'+40',`#8fd8ff`);say(greetLine(hero.id,calendar(now()).day));hopPartner();refreshLobby();bondUp(hero.id,before);return;}}
  talkIndex++;const lines=partnerLines(hero);say(lines[(p().heroes[hero.id].bond+talkIndex)%lines.length]);hopPartner();hearts(c.x,c.y,4);
}
function setLobbyView(on){
  lobbyView=on;$('app').classList.toggle('lobby-viewing',on);
  if(on){$('subtitle')?.classList.remove('show');giftTray=false;const t=$('gift-tray');if(t)t.hidden=true;$('lobby')?.classList.remove('tray-open');}
}
function toggleTray(button){
  giftTray=!giftTray;const tray=$('gift-tray');if(!tray)return;tray.innerHTML=trayMarkup(p().partner);tray.hidden=!giftTray;button?.setAttribute('aria-expanded',String(giftTray));$('lobby')?.classList.toggle('tray-open',giftTray);
  if(giftTray&&giftTotal()===0)say(tx('ui.app.toggleTray.1', {v1: T.basketHours*60}, `선물은 정원 선물 바구니에 {v1}분마다 하나씩 생겨. 모아 뒀다가 주면 돼, 형아!`),tx('ui.app.toggleTray.2', {}, '루미'));
}
// Gifts: from the lobby tray (the partner) or a companion's bond sheet. A heart level shows a small celebration.
function giveGift(id,gift,button){
  const before=p().heroes[id].bond,result=act('gift',{id,gift},false);if(!result.ok){toast(result.message);return;}
  const reply=result.line||tx('ui.app.giveGift.1', {}, '고마워요.'),c=button?centerOf(button):partnerPoint();
  floatText(c.x,c.y-24,tx('ui.app.giveGift.2', {v1: result.points}, `호감 +{v1}`),result.favorite?'#ff9ec0':'#ffe39a');
  if(modal==='bond'&&modalInfo===id){bondSheet(id,reply);}
  else if(screen==='home'&&id===p().partner){const pc=partnerPoint();hearts(pc.x,pc.y,result.favorite?9:5);say(reply);hopPartner();refreshLobby();}
  bondUp(id,before);
}
function bondUp(id,before,fromBattle=false){
  const e=p().heroes[id];if(e.bond<=before)return;
  if(e.bond>=BOND_MAX){toast(tx('ui.app.bondUp.1', {v1: josa(HERO[id].name,tx('ui.app.bondUp.3', {}, '과/와'))}, `{v1}의 인연의 기억이 열렸어요!`));const c=partnerPoint();burst(c.x,c.y,{count:26,spread:150,size:14,duration:1200,color:'#ff9ec0'});if(!fromBattle&&screen==='home'&&modal!=='bond')setTimeout(()=>{if(!modal)openMemorial(id);},900);}
  else toast(tx('ui.app.bondUp.2', {v1: HERO[id].name, v2: e.bond}, `{v1} 호감도 {v2}`));
}
// Bond sheet: hearts, the favourite gift, giving gifts, and the memory this bond opens.
function bondSheet(id,reply=null){
  const h=HERO[id],e=p().heroes[id];if(!h||!e?.owned)return;const max=e.bond>=BOND_MAX,left=bondNeed(e.bond)-(e.bondXp||0),story=MEMORIAL_STORIES[id],open=e.bond>=story.unlockBond;
  show(h.name,tx('ui.app.bondSheet.1', {}, '인연'),`<div class="bond-head" data-rarity="${h.rarity}"><span class="bond-face">${image(id,true)}</span><div class="bond-meter"><small>${h.title}</small><span class="bond-hearts big" aria-hidden="true">${heartsOf(e.bond)}</span><b>호감도 ${e.bond}<em>/${BOND_MAX}</em></b><div class="progress"><span style="width:${Math.round(bondRatio(e)*100)}%"></span></div><small>${max?'가장 가까운 사이예요':`다음 하트까지 ${left}`}</small></div></div>
    <p class="bond-reply ${reply?'show':''}" role="status">${escapeText(reply||(max?'함께한 기억이 열려 있어요.':`${josa(GIFTS[FAVORITE[id]].name,'을/를')} 가장 좋아해요.`))}</p>
    <div class="bond-gifts">${GIFT_IDS.map(g=>{const n=p().gifts[g],fav=FAVORITE[id]===g;return `<button class="tray-gift ${fav?'fav':''}" data-give="${g}" data-to="${id}" ${n<1||max?'disabled':''}>${giftArt(g)}<b>${n}</b><small>+${giftPoints(id,g)}</small>${fav?`<i class="fav-heart">${icon('heart')}</i>`:''}</button>`;}).join('')}</div>
    <button class="bond-memory ${open?'open':''}" data-memorial="${id}"><span class="bond-memory-art">${open&&window.__MEMORIAL_THUMBS__?.[id]?`<img src="${window.__MEMORIAL_THUMBS__[id]}" alt="" draggable="false">`:icon('lock')}</span><span><small>인연의 기억</small><strong>${escapeText(story.title)}</strong><em>${open?'감상하기':`호감도 ${story.unlockBond}에서 열려요`}</em></span>${icon('chevron')}</button>${bondRequests(id)}`,
    `<div class="dialog-buttons">${id===p().partner?'<button class="secondary" data-action="partner">파트너 바꾸기</button>':`<button class="secondary" data-set-partner="${id}">파트너로</button>`}<button class="primary" data-action="close">닫기</button></div>`,'bond',id);
}
function partners(){
  show(tx('ui.app.partners.1', {}, '파트너'),tx('ui.app.partners.2', {}, '함께 정원에 설 동료'),`<div class="cards">${HEROES.filter(h=>p().heroes[h.id].owned).map(h=>`<button class="cc ${p().partner===h.id?'current':''}" data-set-partner="${h.id}" data-rarity="${h.rarity}"><span class="cc-art">${image(h.id)}</span>${badge(h.rarity)}<span class="cc-hearts bond-hearts" aria-hidden="true">${heartsOf(p().heroes[h.id].bond)}</span><strong>${h.name}</strong></button>`).join('')}</div>`,'','partners');
}
// Collecting shooting stars: shards fly to the dust counter and the jar empties.
function collectStars(){
  const shards=[...document.querySelectorAll('.shard')].map(n=>centerOf(n)),jar=$('idle-ring'),from=shards.length?shards:jar?[centerOf(jar)]:[],target=$('dust')?.closest('.pill');
  const result=act('idle',{},false);if(!result.ok){toast(result.message);return;}
  const end=target?centerOf(target):{x:innerWidth-80,y:24},reduced=$('app').dataset.reduced==='true';
  $('shards').innerHTML='';const total=$('idle-total');if(total)total.textContent='0';if(jar)jar.style.setProperty('--fill','0');const b=$('idle-claim');if(b)b.disabled=true;
  if(!reduced){const layer=document.querySelector('.fx-layer')||document.body;
    from.forEach((s,i)=>{const el=document.createElement('i');el.className='fx-spark star-fly';el.style.cssText=`left:${s.x}px;top:${s.y}px;width:18px;height:18px;--c:#ffe39a`;layer.appendChild(el);
      el.animate([{transform:'translate(-50%,-50%) scale(1)',opacity:1},{transform:`translate(calc(-50% + ${(end.x-s.x)*.4}px),calc(-50% + ${(end.y-s.y)*.4-60}px)) scale(1.3)`,opacity:1,offset:.45},{transform:`translate(calc(-50% + ${end.x-s.x}px),calc(-50% + ${end.y-s.y}px)) scale(.4)`,opacity:.2}],{duration:720+i*60,easing:'cubic-bezier(.4,0,.2,1)'}).onfinish=()=>el.remove();});
    setTimeout(()=>{if(target){target.classList.remove('gain');void target.offsetWidth;target.classList.add('gain');}burst(end.x,end.y,{count:10,spread:40,size:9,color:'#ffe39a'});},760);}
  floatText(end.x-30,end.y+28,result.message,'#ffe39a');refreshLobby();if(tipStep==='stars'){tipStep='full';coach.hide();setTimeout(tutorialTips,900);}
}

// ───────── Collection: companions, relics, memories ─────────
// Owned cards are in full colour; missing ones are silhouettes with their names, so the book shows what is left.
function bookCard(id){
  const h=HERO[id],e=p().heroes[id],ready=e.owned&&e.copies>=duplicateCost(e.enhance),gone=away(p(),id);
  return `<button class="cc ${e.owned?'':'unowned'} ${ready?'ready':''}" data-hero="${id}" data-rarity="${h.rarity}" aria-label="${h.name}, ${h.rarity}${e.owned?'':', 미보유'}${ready?', 강화 가능':''}"><span class="cc-art">${image(id)}</span>${badge(h.rarity)}${e.owned&&e.enhance?`<span class="cc-plus">+${e.enhance}</span>`:''}${ready?`<span class="cc-up">${icon('up')}</span>`:''}${gone?'<span class="cc-away">파견</span>':''}<strong>${h.name}</strong></button>`;
}
function relicCard(id){
  const a=ARTIFACT[id],e=p().relics[id],ready=e.owned&&e.copies>=relicCost(a.rarity,e.enhance),worn=p().equipped.includes(id);
  return `<button class="cc relic ${e.owned?'':'unowned'} ${ready?'ready':''} ${worn?'worn':''}" data-relic="${id}" data-rarity="${a.rarity}" aria-label="${a.name}${e.owned?` Lv.${relicLevel(e)}`:', 미보유'}${worn?', 장착 중':''}"><span class="cc-art">${image(id)}</span>${badge(a.rarity)}${e.owned?`<span class="cc-plus">Lv.${relicLevel(e)}</span>`:''}${ready?`<span class="cc-up">${icon('up')}</span>`:''}${worn?`<span class="cc-worn">${icon('check')}</span>`:''}<strong>${a.name}</strong></button>`;
}
// Companions added after part one stay out of the collection until LATE_UNLOCK_STAGE is cleared (or until owned).
const shown=()=>HEROES.filter(h=>!LATE_COMPANIONS.includes(h.id)||stageForUnlocks(p())>=LATE_UNLOCK_STAGE||p().heroes[h.id].owned);
const memoryOpen=id=>p().heroes[id].owned&&p().heroes[id].bond>=MEMORIAL_STORIES[id].unlockBond;
function renderCollection(){
  const owned=shown().filter(h=>p().heroes[h.id].owned).length,relics=ARTIFACTS.filter(a=>p().relics[a.id].owned).length,memories=shown().filter(h=>memoryOpen(h.id)).length+p().study.library.unlocked.length;
  if(!featureOpen(p(),'relic')&&collection==='relic')collection='hero';
  const tabs=[['hero',tx('ui.app.renderCollection.1', {}, '동료'),`${owned}/${shown().length}`],...(featureOpen(p(),'relic')?[['relic',tx('ui.app.renderCollection.2', {}, '유물'),`${relics}/${ARTIFACTS.length}`]]:[]),['album',tx('ui.app.renderCollection.3', {}, '기억'),`${memories}/${shown().length+CONSTELLATIONS.length}`]];
  return `<section class="book">
    <div class="tabbar">${tabs.map(([id,name,count])=>`<button data-collection="${id}" aria-pressed="${collection===id}"><b>${name}</b><small>${count}</small></button>`).join('')}</div>
    ${collection==='album'?albumView():collection==='relic'?relicView():heroView()}${collection==='hero'&&stageForUnlocks(p())<LATE_UNLOCK_STAGE?`<p class="late-collection-note">${icon('lock')} 스테이지 ${LATE_UNLOCK_STAGE} 클리어 후 신규 동료 ${lateNew().length}명이 도감에 추가돼요</p>`:''}</section>`;
}
function rarityFilter(list,table){
  return `<div class="rare-filter">${RARITIES.map(r=>{const all=list.filter(x=>x.rarity===r),have=all.filter(x=>table[x.id].owned).length;return `<button data-filter="${r}" data-rarity="${r}" aria-pressed="${rarity===r}">${badge(r)}<span>${have}/${all.length}</span>${have===all.length?`<i class="done">${icon('check')}</i>`:''}</button>`;}).join('')}</div>`;
}
function heroView(){
  const list=shown().filter(h=>rarity==='all'||h.rarity===rarity).sort((a,b)=>Number(p().heroes[b.id].owned)-Number(p().heroes[a.id].owned)||compareRarity(b,a));
  return `${rarityFilter(shown(),p().heroes)}<div class="cards">${list.map(h=>bookCard(h.id)).join('')}</div>`;
}
function relicView(){
  const worn=p().equipped,bonus=collectionBonus(p().relics),list=ARTIFACTS.filter(a=>rarity==='all'||a.rarity===rarity).sort((a,b)=>Number(p().relics[b.id].owned)-Number(p().relics[a.id].owned)||compareRarity(b,a));
  return `<div class="relic-top"><div class="equip-row">${[0,1,2].map(i=>{const id=worn[i];return id?`<button class="equip-slot filled" data-relic="${id}" data-rarity="${ARTIFACT[id].rarity}">${image(id)}<small>${ARTIFACT[id].name}</small></button>`:`<button class="equip-slot" data-action="relic-team" aria-label="${i+1}번째 유물 선택">${icon('plus')}<small>빈 칸</small></button>`;}).join('')}</div>
    <button class="relic-bonus" data-action="relic-info"><small>수집 보너스</small><b>+${(bonus*100).toFixed(1)}%</b><span>모든 동료 공격력 ${icon('info')}</span></button></div>
    ${rarityFilter(ARTIFACTS,p().relics)}<div class="cards relics">${list.map(a=>relicCard(a.id)).join('')}</div>`;
}
function relicInfo(){
  const relics=p().relics,points=collectionPoints(relics);
  show(tx('ui.app.relicInfo.1', {}, '유물 수집 보너스'),tx('ui.app.relicInfo.2', {}, '유물'),`<div class="info-hero"><b>+${(collectionBonus(relics)*100).toFixed(1)}%</b><span>모든 동료 공격력 · 장착하지 않아도 적용</span></div>
    <ul class="notes"><li>유물을 모으고 레벨을 올릴수록 보너스가 커져요.</li><li>높은 등급일수록 많이 올라요.</li><li>장착한 3개는 고유 효과도 원정에 더해요.</li></ul>
    <details class="more"><summary>계산 방식</summary><p>유물 1개의 점수 = 등급 가중(C ${COLLECTION_WEIGHT.C} · R ${COLLECTION_WEIGHT.R} · SR ${COLLECTION_WEIGHT.SR} · UR ${COLLECTION_WEIGHT.UR}) × (레벨 + ${COLLECTION_OWN_BONUS}). 전체 ${fmt(points)}점, ${COLLECTION_POINTS_PER_PERCENT}점마다 +1%.</p></details>`,`<button class="primary wide" data-action="close">확인</button>`,'info');
}
// Album: memories (bond ten) and the star-library paintings, every tile the same size.
function albumView(){
  const open=shown().filter(h=>memoryOpen(h.id)).length,arts=p().study.library.unlocked.length;
  const tiles=[...shown()].sort((a,b)=>Number(memoryOpen(b.id))-Number(memoryOpen(a.id))||p().heroes[b.id].bond-p().heroes[a.id].bond).map(h=>{const e=p().heroes[h.id],on=memoryOpen(h.id),thumb=window.__MEMORIAL_THUMBS__?.[h.id];
    return `<button class="mem-tile ${on?'open':''}" data-memorial="${h.id}" aria-label="${h.name} · ${on?escapeText(MEMORIAL_STORIES[h.id].title):`호감도 ${e.bond}/10`}">${on&&thumb?`<img src="${thumb}" alt="" draggable="false" loading="lazy">`:`<span class="mem-shade">${image(h.id)}</span>`}<span class="mem-cap">${on?`<b>${h.name}</b>`:`<span class="bond-hearts" aria-hidden="true">${heartsOf(e.owned?e.bond:0)}</span>`}</span></button>`;}).join('');
  return `<div class="album-sec"><div class="album-head"><h3>인연의 기억</h3><span>${open}/${shown().length}</span></div><p class="album-note">호감도 10이 되면 그 동료와의 그림과 이야기가 열려요.</p><div class="mem-grid">${tiles}</div></div>
    <div class="album-sec"><div class="album-head"><h3>별자리 그림</h3><span>${arts}/${CONSTELLATIONS.length}</span></div><p class="album-note">원정에서 별을 모아 별자리를 완성하면 걸려요.</p>${artGrid()}</div>`;
}

// ───────── Companion and relic sheets ─────────
// What a player checks: art, power, how to grow, what the companion does. Numbers in depth sit behind "능력치 자세히".
function miracleFormsMarkup(mult=1,k=1){
  return `<details class="more miracle-forms"><summary>네 가지 형태</summary><div class="miracle-form-grid">${Object.entries(E.MIRACLE_FORMS).map(([id,h])=>{
    const text=id==='miracle_wing'?h.trait.text.replace('20%p',`<em class="scaled">${Number((20*k).toFixed(1))}%p</em>`):id==='abyss_wing'?h.trait.text.replace('25%',`<em class="scaled">${Number((Math.min(.8,.25*k)*100).toFixed(1))}%</em>`):h.trait.text;
    return `<div class="miracle-form"><div class="form-art">${image(id,true)}</div><b>${h.name}</b><small>공격력 ${(h.damage*mult).toFixed(1)} · ${(h.interval+E.ATTACK_WINDUP).toFixed(2)}초<br>${ATTACK_TYPES[h.shape]} · 사거리 ${h.range}</small><p>${text}</p></div>`;
  }).join('')}</div></details>`;
}
function heroDetail(id,opts={}){
  const h=HERO[id],e=p().heroes[id];if(!h)return;
  const beds=p().beds,mult=heroMultiplier(e,beds),need=duplicateCost(e.enhance),ready=e.owned&&e.copies>=need,isAway=away(p(),id),scaled=E.scaledTokens(id,e.owned?specialMultiplier(e.enhance):1),story=MEMORIAL_STORIES[id];
  show(h.name,h.title,`<div class="hd-stage" data-rarity="${h.rarity}"><span class="hd-rays" aria-hidden="true"></span><div class="hd-art">${image(id,true)}</div>
      <div class="hd-meta">${badge(h.rarity)}<span class="hd-roles">${heroTags(id).map(r=>`<i>${r}</i>`).join('')}</span>${e.owned?`<div class="hd-power"><small>전투력</small><b>${cpOf(id)}</b></div>`:`<p class="hd-get">${h.hidden?'수호자 소환에서만 만날 수 있어요':'일반 소환에서 만날 수 있어요'}</p>`}</div></div>
    ${e.owned&&!opts.draft?`<div class="hd-grow ${ready?'ready':''}"><div class="hd-grow-top"><b>강화 +${e.enhance}</b>${icon('chevron')}<b class="next">+${e.enhance+1}</b><small>중복 ${fmt(e.copies)}/${fmt(need)}</small></div><div class="progress"><span style="width:${Math.min(100,e.copies/need*100)}%"></span></div><button class="${ready?'primary shine':'secondary'}" data-enhance="${id}" ${ready?'':'disabled'}>강화</button></div>`:''}
    <div class="hd-skill"><span class="hd-tag">필살기 · 별빛 ${h.skill.type==='starfall'?`${h.skill.cost}+`:h.skill.cost}</span><h3>${h.skill.name}</h3><p>${statusLinks(liveText(h.skill.text,scaled.skill))}</p></div>
    <div class="hd-skill trait"><span class="hd-tag">특성</span><p>${statusLinks(liveText(h.trait.text,scaled.trait))}</p></div>
    ${id==='miracle_larva'?miracleFormsMarkup(mult*(1+collectionBonus(p().relics)),e.owned?specialMultiplier(e.enhance):1):''}
    ${e.owned&&!opts.draft?`<button class="bond-row" data-action="bond" data-id="${id}"><span class="bond-hearts" aria-hidden="true">${heartsOf(e.bond)}</span><span><small>호감도 ${e.bond}</small><strong>${escapeText(story.title)}</strong></span>${icon('chevron')}</button>`:''}
    <details class="more"><summary>능력치 자세히</summary><div class="stat-line"><span><small>공격력</small><b>${e.owned?(h.damage*mult*(1+collectionBonus(p().relics))).toFixed(1):h.damage}</b></span><span><small>공격 주기</small><b>${(h.interval+E.ATTACK_WINDUP).toFixed(2)}초</b></span><span><small>사거리</small><b>${h.range}</b></span><span><small>공격 타입</small><b>${ATTACK_TYPES[h.shape]}</b></span></div>${e.owned?powerBreakdown(id):''}
      <p class="fineprint">${id==='storm_sage'?'강화마다 기본 공격력 +5%, 5단계마다 즉사율 +0.1%p.':scaled.trait.length+scaled.skill.length?'강화마다 기본 공격력 +5%, 5단계마다 <em class="scaled">색으로 표시된 수치</em> +10%.':'강화마다 기본 공격력 +5%.'} 전투 중에는 성급·훈련·오라·유물 효과가 더해져요.</p></details>`,
    opts.draft?'<button class="primary wide" data-action="close">드래프트로 돌아가기</button>':e.owned?`<div class="dialog-buttons"><button class="secondary" data-action="team">편성</button><button class="primary" data-set-partner="${id}" ${p().partner===id?'disabled':''}>${p().partner===id?'지금 파트너':'파트너로'}</button></div>`:`<button class="primary wide" data-action="go-summon">소환하러 가기</button>`,opts.draft?'draft-info':'hero',id);
}
function powerBreakdown(id){
  const h=HERO[id],e=p().heroes[id],beds=p().beds,bonus=collectionBonus(p().relics),enh=enhanceMultiplier(e.enhance),rose=1+roseAttack(beds.rose);
  const row=(label,value)=>`<div class="pb-row"><span>${label}</span><em>${value}</em></div>`;
  return `<div class="power-break">${row('기본 공격력',h.damage)}${row(`강화 +${e.enhance}`,`×${enh.toFixed(2)}`)}${row(`용기의 장미 Lv.${beds.rose}`,`×${rose.toFixed(2)}`)}${row('유물 수집 보너스',`×${(1+bonus).toFixed(3)}`)}<div class="pb-row total"><span>원정 시작 공격력</span><b>${(h.damage*enh*rose*(1+bonus)).toFixed(1)}</b></div></div>`;
}
function relicDetail(id){
  const a=ARTIFACT[id],e=p().relics[id],L=e.owned?relicLevel(e):1,equipped=p().equipped.includes(id);
  const now=relicTokens(id,L),next=relicTokens(id,L+1),cost=relicCost(a.rarity,e.enhance),ready=e.owned&&e.copies>=cost;
  show(a.name,tx('ui.app.relicDetail.1', {}, '유물'),`<div class="hd-stage relic" data-rarity="${a.rarity}"><span class="hd-rays" aria-hidden="true"></span><div class="hd-art">${image(id)}</div><div class="hd-meta">${badge(a.rarity)}${e.owned?`<div class="hd-power"><small>레벨</small><b>Lv.${L}</b></div>${equipped?'<span class="hd-worn">장착 중</span>':''}`:'<p class="hd-get">유물 소환에서 얻을 수 있어요</p>'}</div></div>
    <div class="hd-skill"><span class="hd-tag">장착 효과</span><p>${statusLinks(relicText(id,L))}</p>${e.owned&&now.length?`<small class="next-line">Lv.${L+1} · ${now.map(([,v],i)=>`${escapeText(v)} → <em class="scaled">${escapeText(next[i][1])}</em>`).join(' · ')}</small>`:''}</div>
    ${e.owned?`<div class="hd-grow ${ready?'ready':''}"><div class="hd-grow-top"><b>Lv.${L}</b>${icon('chevron')}<b class="next">Lv.${L+1}</b><small>중복 ${e.copies}/${cost}</small></div><div class="progress"><span style="width:${Math.min(100,e.copies/cost*100)}%"></span></div><button class="${ready?'primary shine':'secondary'}" data-enhance-relic="${id}" ${ready?'':'disabled'}>강화</button></div>`:''}`,
    e.owned?`<button class="primary wide" data-equip="${id}" ${!equipped&&p().equipped.length>=3?'disabled':''}>${equipped?'장착 해제':p().equipped.length>=3?'장착 칸이 가득 찼어요':'장착'}</button>`:`<button class="primary wide" data-action="go-relic-summon">유물 소환하러 가기</button>`,'relic',id);
}

// ───────── Status words ─────────
// Status names in trait, ultimate, relic and boss texts are tappable. A tap opens a small card on the spot; the card leads to
// the one page that lists every status. Each entry says what the status does and the one rule that changes a decision
// (what does not stack, what bosses resist). Numbers live in the companion texts, not here.
const STATUS=[
  {id:'expose',name:tx('ui.app.STATUS.1', {}, '노출'),side:tx('ui.app.STATUS.2', {}, '적'),text:tx('ui.app.STATUS.3', {}, '받는 피해가 늘어나요.'),rule:tx('ui.app.STATUS.4', {}, '노출이 여러 개 걸려도 가장 높은 하나만 적용돼요.')},
  {id:'slow',name:tx('ui.app.STATUS.5', {}, '감속'),side:tx('ui.app.STATUS.6', {}, '적'),text:tx('ui.app.STATUS.7', {}, '이동이 느려져요.'),rule:tx('ui.app.STATUS.8', {}, '가장 강한 감속 하나만 적용되고, 최대 80%까지 느려져요. 보스에게도 그대로 걸려요.')},
  {id:'stun',name:tx('ui.app.STATUS.9', {}, '기절'),side:tx('ui.app.STATUS.10', {}, '적과 동료'),text:tx('ui.app.STATUS.11', {}, '잠시 움직이지 못해요.'),rule:tx('ui.app.STATUS.12', {}, '보스는 절반 시간만 멈추고, 풀린 뒤 2초 동안은 일반 공격의 기절·빙결을 받지 않아요. 필살기는 이 2초도 뚫어요.')},
  {id:'freeze',name:tx('ui.app.STATUS.13', {}, '빙결'),side:tx('ui.app.STATUS.14', {}, '적'),text:tx('ui.app.STATUS.15', {}, '얼어붙어 멈춰요.'),rule:tx('ui.app.STATUS.16', {}, '기절과 같은 규칙이에요. 기절·빙결된 적을 더 세게 치는 동료가 있어요.')},
  {id:'divine',name:tx('ui.app.STATUS.17', {}, '성광'),side:tx('ui.app.STATUS.18', {}, '적'),text:tx('ui.app.STATUS.19', {}, '빛의 표식이 최대 3중첩까지 쌓여요.'),rule:tx('ui.app.STATUS.20', {}, '성광이 남은 채 쓰러진 적은 중첩마다 별빛을 더 줘요. 보스는 훨씬 많이 줘요.')},
  {id:'burn',name:tx('ui.app.STATUS.21', {}, '화상'),side:tx('ui.app.STATUS.22', {}, '적'),text:tx('ui.app.STATUS.23', {}, '매초 피해를 입어요.'),rule:tx('ui.app.STATUS.24', {}, '화상이 여럿 걸려도 가장 센 하나만 들어가요.')},
  {id:'poison',name:tx('ui.app.STATUS.25', {}, '중독'),side:tx('ui.app.STATUS.26', {}, '적'),text:tx('ui.app.STATUS.27', {}, '매초 피해를 입어요.'),rule:tx('ui.app.STATUS.28', {}, '중첩이 쌓일수록 세지고, 최대 40중첩까지 쌓여요.')},
  {id:'curse',name:tx('ui.app.STATUS.29', {}, '저주'),side:tx('ui.app.STATUS.30', {}, '동료'),text:tx('ui.app.STATUS.31', {}, '공격과 필살기를 쓰지 못하고 특성도 꺼져요.'),rule:tx('ui.app.STATUS.32', {}, '저절로 풀리지 않아요. 같은 동료와 합성하거나, 저주를 해제하는 필살기를 쓰면 풀려요.')},
  {id:'ward',name:tx('ui.app.STATUS.33', {}, '무적'),side:tx('ui.app.STATUS.34', {}, '동료'),text:tx('ui.app.STATUS.35', {}, '보스의 공격과 저주를 받지 않아요.'),rule:''},
];
const STATUS_OF=Object.fromEntries(STATUS.map(s=>[s.name,s])),STATUS_RE=new RegExp(STATUS.map(s=>s.name).join('|'),'g');
const statusIcon=id=>`<svg class="ic st-ic" aria-hidden="true"><use href="#i-st-${id}"/></svg>`;
// Wraps status words in text (not inside tags) with a tappable keyword.
const statusLinks=html=>String(html).split(/(<[^>]+>)/).map(part=>part.startsWith('<')?part:part.replace(STATUS_RE,w=>`<button type="button" class="kw" data-kw="${STATUS_OF[w].id}" data-st="${STATUS_OF[w].id}">${w}</button>`)).join('');
function hideStatusPeek(){document.getElementById('status-peek')?.remove();}
function statusPeek(node,id){
  const s=STATUS.find(x=>x.id===id);if(!s)return;
  if(document.getElementById('status-peek')?.dataset.st===id){hideStatusPeek();return;}
  hideStatusPeek();const card=document.createElement('div');card.id='status-peek';card.className='status-peek';card.dataset.st=id;card.setAttribute('role','dialog');card.setAttribute('aria-label',s.name);
  card.innerHTML=`<div class="pk-head"><span class="st-badge" data-st="${id}">${statusIcon(id)}</span><b>${s.name}</b><small>${s.side}에게 걸려요</small></div><p>${s.text}${s.rule?` ${s.rule}`:''}</p><button type="button" class="link" data-action="status-all" data-st="${id}">모든 상태 효과 ${icon('chevron')}</button>`;
  document.body.append(card);
  const r=node.getBoundingClientRect(),w=card.offsetWidth,h=card.offsetHeight,left=Math.max(8,Math.min(innerWidth-w-8,r.left+r.width/2-w/2)),below=r.bottom+8+h<innerHeight-8;
  card.style.left=left+'px';card.style.top=(below?r.bottom+8:Math.max(8,r.top-h-8))+'px';card.style.setProperty('--ax',(r.left+r.width/2-left)+'px');card.classList.toggle('above',!below);
}
document.addEventListener('pointerdown',e=>{if(!e.target.closest?.('#status-peek,.kw'))hideStatusPeek();},true);
document.addEventListener('scroll',hideStatusPeek,true);
// The full page. It opens over the sheet it was reached from and returns there.
let statusBack=null;
const STATUS_RETURN={hero:id=>heroDetail(id),relic:id=>relicDetail(id),'skill-info':id=>skillInfo(id),'unit-info':()=>unitInfo(),'draft-info':id=>heroDetail(id,{draft:true}),prepare:info=>prepare(info.stage,info.kind)};
function statusSheet(focus){
  hideStatusPeek();if(modal&&modal!=='status'&&STATUS_RETURN[modal])statusBack={kind:modal,info:modalInfo};else if(modal!=='status')statusBack=null;
  const row=s=>`<li data-st="${s.id}" class="st-row${s.id===focus?' focus':''}" id="st-${s.id}"><span class="st-badge" data-st="${s.id}">${statusIcon(s.id)}</span><div><b>${s.name}<small>${s.side}</small></b><p>${s.text}</p>${s.rule?`<p class="st-rule">${s.rule}</p>`:''}</div></li>`;
  show(tx('ui.app.statusSheet.1', {}, '상태 효과'),tx('ui.app.statusSheet.2', {}, '전투'),`<ul class="st-list">${STATUS.map(row).join('')}</ul>`,
    statusBack?'<button class="primary wide" data-action="status-back">돌아가기</button>':'<button class="primary wide" data-action="close">확인</button>','status',focus);
  if(focus)requestAnimationFrame(()=>document.getElementById('st-'+focus)?.scrollIntoView({block:'center'}));
}
function statusReturn(){const back=statusBack;statusBack=null;if(!back){close();return;}STATUS_RETURN[back.kind](back.info);}

// ───────── Memories ─────────
// The painting fills the screen first; the story opens over it on request and remembers where reading stopped.
function openMemorial(id){
  const story=MEMORIAL_STORIES[id],e=p().heroes[id],h=HERO[id];if(!story||!e||!h)return;
  if(!memoryOpen(id)){
    show(h.name,tx('ui.app.openMemorial.1', {}, '아직 열리지 않은 기억'),`<div class="mem-locked">${image(id,true)}<h3>${escapeText(story.title)}</h3><span class="bond-hearts big" aria-hidden="true">${heartsOf(e.owned?e.bond:0)}</span><p>${e.owned?`호감도 ${story.unlockBond}에서 함께한 순간이 열려요. 지금 ${e.bond}`:'먼저 이 동료를 만나 주세요.'}</p></div>`,
      e.owned?`<button class="primary wide" data-action="bond" data-id="${id}">선물하러 가기</button>`:'<button class="secondary wide" data-action="close">닫기</button>','memorial-locked',id);return;
  }
  show(h.name,story.title,`<div class="mv"><div class="mv-art" id="memory-art" aria-busy="true"><div class="memory-loading" id="memory-loading" role="status">기억을 펼치는 중…</div></div>
      <div class="mv-story" id="memory-narrative"><div class="memory-reading-progress"><span id="memory-progress">0%</span><i id="memory-progress-fill"></i></div><div class="memory-text" id="memory-text" tabindex="0">${story.paragraphs.map(storyParagraph).join('')}${afterwordMarkup(id)}</div></div></div>`,
    `<div class="mv-controls"><button class="secondary" data-action="memorial-story" aria-pressed="false">${icon('book')}<span>이야기</span></button><button class="secondary" data-lobby="${id}" aria-pressed="${p().lobby===id}">${icon('home')}<span>${p().lobby===id?'로비에서 내리기':'로비에 걸기'}</span></button><button class="primary" data-action="close">닫기</button></div>`,'memorial',id);
  memorialHero=id;memorialPage=p().memories[id]?.page||0;bindMemorialScroll();
  const generation=memorialGeneration,img=new Image();memorialImage=img;img.dataset.memorial='1';img.decoding='async';img.width=720;img.height=1080;img.alt=`${h.name} · ${story.title}`;
  const src=window.__MEMORIAL_MEDIA__?.[id];if(!src){$('memory-loading').textContent=tx('ui.app.openMemorial.7', {}, '그림을 불러올 수 없습니다.');$('memory-art').setAttribute('aria-busy','false');return;}
  img.src=src;
  (async()=>{
    try{try{await img.decode();}catch(error){if(generation!==memorialGeneration||modal!=='memorial')return;const fallback=window.__MEMORIAL_FALLBACK__?.[id];if(!fallback)throw error;img.src=fallback;await img.decode();}
      if(generation!==memorialGeneration||modal!=='memorial'||memorialHero!==id)return;$('memory-art').replaceChildren(img);$('memory-art').setAttribute('aria-busy','false');
    }catch{if(generation!==memorialGeneration||modal!=='memorial')return;$('memory-loading').textContent=tx('ui.app.openMemorial.8', {}, '그림을 불러오지 못했습니다.');$('memory-art').setAttribute('aria-busy','false');}
  })();
}
// Speech inside "..." is coloured as speech; narration around it keeps the narration colour. A paragraph that opens with
// speech also gets the speech rule on its left edge.
function storyParagraph(text){
  let html='',open=false,buf='';
  const flush=say=>{if(buf)html+=say?`<span class="say">${escapeText(buf)}</span>`:escapeText(buf);buf='';};
  for(const ch of text){
    if(!open&&(ch==='"'||ch==='“')){flush(false);open=true;buf=ch;}
    else if(open&&(ch==='"'||ch==='”')){buf+=ch;flush(true);open=false;}
    else buf+=ch;
  }
  flush(open);
  return `<p${/^["“]/.test(text)?' class="dialogue"':''}>${html}</p>`;
}
function bindMemorialScroll(){
  const story=MEMORIAL_STORIES[memorialHero],text=$('memory-text');if(!story||!text||modal!=='memorial')return;
  const last=story.paragraphs.length-1,update=()=>{
    const max=text.scrollHeight-text.clientHeight,ratio=max<=1?1:Math.min(1,text.scrollTop/max),page=Math.round(ratio*last);
    memorialPage=page;$('memory-progress').textContent=`${Math.round(ratio*100)}%`;$('memory-progress-fill').style.width=`${ratio*100}%tx('ui.app.bindMemorialScroll.1', {}, `;
    if(p().memories[memorialHero]?.page!==page)act('memory',{id:memorialHero,page},false);
  };
  text.addEventListener('scroll',update,{passive:true});
  // Restore the reading position the first time the story panel opens (it has no size while hidden).
  text.dataset.restore=String(memorialPage);
}
function toggleStory(button){
  const sheet=$('sheet'),on=!sheet.classList.contains('mv-reading');sheet.classList.toggle('mv-reading',on);button.setAttribute('aria-pressed',String(on));
  const text=$('memory-text'),story=MEMORIAL_STORIES[memorialHero];
  if(on&&text&&text.dataset.restore){const page=Number(text.dataset.restore),last=story.paragraphs.length-1;delete text.dataset.restore;requestAnimationFrame(()=>{if(page>0&&last>0)text.scrollTop=(text.scrollHeight-text.clientHeight)*page/last;text.dispatchEvent(new Event('scroll'));});}
}

// ───────── Adventure ─────────
function adventure(){
  const pr=p(),at=now(),active=activeEvent(at,eventFlip()),events=featureOpen(pr,'event');
  const tabs=[['main','메인'],...(featureOpen(pr,'draft')?[['weekly','드래프트']]:[]),...(featureOpen(pr,'monthly')?[['monthly','토벌']]:[]),...(events?[[active,active==='oath'?'서약':'쌍성']]:[])];
  if((mode==='oath'||mode==='twin')&&events)mode=active;
  if(!tabs.some(([id])=>id===mode))mode='main';
  if(tabs.length===1)return `)<section class="adv">${mainStages()}</section>`;
  return `<section class="adv"${events?` data-period-end="${periodOf('event',at).end}"`:''}><div class="tabbar">${tabs.map(([id,name])=>`<button data-mode="${id}" ${id==='oath'||id==='twin'?`data-event="1" aria-label="${name} · 이벤트"`:''} aria-pressed="${mode===id}"><b>${name}</b>${id==='oath'||id==='twin'?'<span class="ev-tag" aria-hidden="true">EVENT</span>':''}</button>`).join('')}</div>${mode==='main'?mainStages():modeCard(mode)}</section>`;
}
// The chapter (0-based, over all parts) the player is on now.
function chapterNow(){return Math.floor(Math.min(p().cleared,MAIN_STAGES-1)/CHAPTER_STAGES);}
function mainStages(){
  const profile=p(),next=Math.min(MAIN_STAGES,profile.cleared+1),N=CHAPTER_STAGES;cycle=Math.min(MAIN_STAGES/N-1,Math.max(0,cycle));
  const part=partOf(cycle*N+1),perfect=new Set(profile.perfect||[]);
  const tabs=PARTS.map(x=>{const open=x.first<=profile.cleared+1,size=x.last-x.first+1,done=Math.max(0,Math.min(size,profile.cleared-x.first+1));
    return `<button class="part" data-part="${x.id}" aria-pressed="${part.id===x.id}"${open?'':' data-locked="true"'}><small>제${x.id}부</small><b>${x.name}</b><span class="part-meter">${open?`<i style="--p:${(done/size).toFixed(3)}"></i><em>${done}/${size}</em>`:`${icon('lock')}<em>스테이지 ${x.first-1}</em>`}</span></button>`;}).join('');
  const groups=part.chapters.map((_,i)=>{const g=part.chapterAt+i,cleared=Math.max(0,Math.min(N,profile.cleared-g*N)),open=g*N<=profile.cleared,all=Array.from({length:N},(__,k)=>g*N+k+1).every(n=>perfect.has(n));return `<button class="chap ${cleared===N?'done':''}${all?' all-perfect':''}" data-cycle="${g}" aria-pressed="${cycle===g}" ${open?'':'disabled'}><b>${g+1}장</b><small>${open?`${cleared}/${N}`:icon('lock')}</small></button>`;}).join('');
  const rows=CHAPTERS.slice(cycle*N,cycle*N+N).map(c=>{const done=c.stage<=profile.cleared,cur=c.stage===next,lock=c.stage>profile.cleared+1,perf=done&&perfect.has(c.stage);
    return `<button class="stage ${cur?'current':''} ${done?'done':''}" data-prepare-stage="${c.stage}" ${lock?'disabled':''}><span class="stage-no">${stageLabel(c.stage)}</span><span class="stage-info"><strong>${BOSSES[c.bosses[0]].name}</strong><small>${c.name}</small></span><span class="stage-state${perf?' perfect':''}"${done?` aria-label="${perf?'퍼펙트 클리어':'클리어'}"`:''}>${perf?icon('crown'):done?icon('check'):cur?'<b>도전</b>':icon('lock')}</span></button>`;}).join('');
  return `<div class="part-tabs">${tabs}</div><div class="stage-zone" data-zone="${part.id}"><div class="chap-tabs" style="--chapters:${part.chapters.length}">${groups}</div><div class="chap-head"><b>${cycle+1}장 · ${part.chapters[cycle-part.chapterAt]}</b><button class="link" data-action="records">기록</button></div><div class="stage-list">${rows}</div></div>`;
}
// Part tabs: a later part shows its lock and a preview until the part before it is cleared.
function focusPart(n){
  const x=PARTS[n-1];if(!x)return;if(x.first>p().cleared+1){partTeaser(x);return;}
  cycle=Math.min(x.chapterAt+x.chapters.length-1,Math.max(x.chapterAt,chapterNow()));render();
}
function partTeaser(x=PARTS[1]){
  const left=x.first-1-p().cleared;
  show(x.name,tx('ui.app.partTeaser.1', {v1: x.id}, `제{v1}부`),`<div class="part-teaser"><span class="teaser-art" aria-hidden="true"></span><h2>${x.name}</h2><p>같은 별길을 새벽빛으로 다시 걷는 두 번째 이야기예요.</p><ul class="teaser-list"><li>${icon('crown')}<span>스테이지 ${x.first}–${x.last}</span></li><li>${icon('drop')}<span>새벽 온실 · 두 번째 정원</span></li><li>${icon('star')}<span>새로운 동료</span></li></ul><small>스테이지 ${x.first-1}까지 ${left}개 남았어요</small></div>`,`<button class="primary wide" data-action="close">확인</button>`,'info');
}
// Arrival after the first clear of the last stage of part one: the new companion flips in, and the dawn garden is one tap away.
// ───────── Late companions: the part one announcement ─────────
// Every companion on LATE_COMPANIONS joins the normal summon and the collection once LATE_UNLOCK_STAGE is cleared. Cleared saves that were never told
// see the announcement once, after the part one reveal or on the next home screen.
const lateNew=()=>LATE_COMPANIONS.filter(id=>!HIDDEN.includes(id)).sort((a,b)=>compareRarity(HERO[a],HERO[b]));
const lateRarityLine=()=>RARITIES.map(r=>({r,n:lateNew().filter(id=>HERO[id].rarity===r).length})).filter(x=>x.n).map(x=>`${RARITY[x.r].name} ${x.n}`).join(' · ');
function maybeLateNotice(){if(modal||screen==='battle'||screen==='draft'||!lateNoticeIds(p()).length)return;showLateNotice();}
// Going straight on to the next stage is still the moment to announce them: the notice comes first, then the next stage.
let afterLate=null;
function lateNoticeThen(next){if(!lateNoticeIds(p()).length){next();return;}afterLate=next;showLateNotice();}
// Highest rarity first; inside one rarity the announced order is kept.
const byRarity=ids=>[...ids].sort((a,b)=>compareRarity(HERO[b],HERO[a]));
function showLateNotice(){lateFresh=true;
  const ids=byRarity(lateNoticeIds(p()).length?lateNoticeIds(p()):lateNew());
  const counts=[...RARITIES].reverse().map(r=>({r,n:ids.filter(id=>HERO[id].rarity===r).length})).filter(x=>x.n);
  const tiles=ids.map((id,i)=>`<div class="late-card" data-rarity="${HERO[id].rarity}" style="--i:${i}"><span class="late-art">${image(id)}</span><span class="late-rar">${HERO[id].rarity}</span><b>${HERO[id].name}</b><small>${HERO[id].role}</small></div>`).join('');
  show(tx('ui.app.showLateNotice.1', {}, '새 동료가 합류했어요'),tx('ui.app.showLateNotice.2', {LATE_UNLOCK_STAGE}, `스테이지 {LATE_UNLOCK_STAGE} 클리어`),`<div class="late-notice"><span class="late-flash" aria-hidden="true"></span><span class="late-rays" aria-hidden="true"></span><div class="late-head"><p class="late-kicker">NEW COMPANIONS</p><p class="late-lede"><b>${ids.length}</b>명의 새 동료</p><p class="late-counts">${counts.map(({r,n})=>`<span data-rarity="${r}"><i>${r}</i>${n}</span>`).join('')}</p></div><div class="late-grid">${tiles}</div>
    <ul class="late-notes"><li>일반·수호자 소환에서 <b>같은 등급과 똑같은 확률</b>로 나오고, 도감에도 추가됐어요.</li></ul></div>`,
    `<button class="secondary" data-action="late-close">${afterLate?'계속 진행':'나중에'}</button><button class="primary shine" data-action="late-summon">소환하러 가기</button>`,'late');
  sound.reveal?.('SR');
  act('noticeLate',{},false);
}
// The summon screen names the new companions before part one is cleared (what is coming) and when they join: from the arrival
// notice until the first summon after it. After that the rates sheet lists them with everyone else.
let lateFresh=false;
function lateStrip(){
  const open=stageForUnlocks(p())>=LATE_UNLOCK_STAGE,n=lateNew().length;if(open&&!lateFresh)return '';
  return `<button class="sm-late ${open?'open':''}" data-action="late-info" aria-label="신규 동료 ${n}명">${icon(open?'star':'lock')}<span>${open?`신규 동료 ${n}명 소환 중`:`스테이지 ${LATE_UNLOCK_STAGE} 클리어 후 신규 동료 ${n}명이 합류해요`}</span><i>${icon('chevron')}</i></button>`;
}
// A hero's chance in the current banner (same rules as drawCharacter: pickup or guardian take half of the UR share).
function heroChance(id){
  const c=calendar(now()),r=RARITIES.indexOf(HERO[id].rarity),pool=heroPool(HERO[id].rarity,lateOpen(stageForUnlocks(p()))),base=T.heroRates[r];
  if(HERO[id].rarity!=='UR')return base/pool.length;
  return banner==='season'?base*.5/pool.length:base*((id===c.pickup?.5:0)+.5/pool.length);
}
function showArrival({part=false,unlocked=[]}={}){
  const ids=unlocked.filter(id=>HERO[id]),cards=ids.map((id,i)=>`<div class="reveal-card" data-rarity="${HERO[id].rarity}" style="--i:${i}">${card(id,'hero',{id,fresh:true},ids.length===1)}<span class="card-back" aria-hidden="true"><i></i></span></div>`).join('');
  if(part&&!ids.length){showPartOpen();return;}
  show(part?tx('ui.app.showArrival.1', {}, '새벽의 별길이 열렸어요'):tx('ui.app.showArrival.2', {}, '새 동료'),tx('ui.app.showArrival.3', {PART_STAGES}, `스테이지 {PART_STAGES} 클리어`),`<div class="reveal-stage arrival" data-top="UR" data-count="${ids.length||1}">${part?`<p class="arrival-line">스테이지 ${PARTS[1].first}–${PARTS[1].last}과 새벽 온실이 열렸어요</p>`:''}<span class="reveal-meteor" aria-hidden="true"></span><span class="reveal-flash" aria-hidden="true"></span><span class="reveal-ring" aria-hidden="true"></span>${ids.length?`<div class="reveal-grid ${ids.length===1?'single':''}">${cards}</div><p class="reveal-caption">${josa(ids.map(id=>HERO[id].name).join(', '),'이/가')} 정원을 찾아왔어요</p><button class="reveal-skip" data-action="reveal-skip">바로 보기</button>`:''}</div>`,
    `<div class="dialog-buttons">${part?'<button class="secondary" data-action="close">확인</button><button class="primary" data-action="go-dawn">새벽 온실 보기</button>':'<button class="primary wide" data-action="close">확인</button>'}</div>`,'arrival');
  sound.reveal?.('UR');
  document.querySelectorAll('#sheet .reveal-card').forEach((node,i)=>revealTimers.push(setTimeout(()=>{if(modal!=='arrival'||!node.isConnected||node.closest('.skip'))return;const c=centerOf(node);burst(c.x,c.y,{count:18,spread:110,size:14,duration:900,color:'#ffe08a'});},(ids.length===1?1250:1150+i*120)+180)));
}
// Part two opens when part one is cleared: the dawn sky rises over the dawn greenhouse and each newly opened thing is dealt in as a row.
// The hard tier opens with part two. Name only the challenge modes already open; '부터' says the rest follow when they open.
const HARD_MODES=[['draft',tx('ui.app.HARD_MODES.1', {}, '유성 드래프트')],['monthly',tx('ui.app.HARD_MODES.2', {}, '만월 토벌전')],['event',tx('ui.app.HARD_MODES.3', {}, '이벤트')]];
function hardModesLine(){
  const open=HARD_MODES.filter(([id])=>UNLOCKS[id]<=PART_STAGES).map(([,name])=>name);
  return `${open.join('·')}${open.length<HARD_MODES.length?'부터 고르는':'의'} 새 난이도`;
}
function showPartOpen(){
  const late=lateNew().length,sparks=Array.from({length:14},(_,i)=>`<i class="po-spark" style="--i:${i};--x:${(i*37+11)%100}%;--y:${(i*53+7)%62}%"></i>`).join('');
  const rows=[['adventure',tx('ui.app.showPartOpen.1', {}, '새벽의 별길'),tx('ui.app.showPartOpen.2', {v1: PARTS[1].first, v2: PARTS[1].last}, `스테이지 {v1}–{v2}`)],['garden',tx('ui.app.showPartOpen.3', {}, '새벽 온실'),tx('ui.app.showPartOpen.4', {}, '치명타 확률 · 치명타 피해 화단')],...(TIERS.hard.unlock===PART_STAGES?[['crown',tx('ui.app.showPartOpen.5', {v1: TIERS.hard.name}, `도전 {v1}`),hardModesLine()]]:[]),...(late&&LATE_UNLOCK_STAGE>=PART_STAGES?[['summon',tx('ui.app.showPartOpen.6', {late}, `신규 동료 {late}명`),tx('ui.app.showPartOpen.7', {}, '별빛 소환에 합류')]]:[])];
  show(tx('ui.app.showPartOpen.8', {}, '새벽의 별길이 열렸어요'),tx('ui.app.showPartOpen.9', {PART_STAGES}, `스테이지 {PART_STAGES} 클리어`),`<div class="part-open"><div class="po-sky" aria-hidden="true"><i class="po-rays"></i><i class="po-sun"></i>${sparks}</div><div class="po-head"><p class="po-kicker">PART 2</p><p class="po-title">새벽의 별길</p><p class="po-sub">STAGE ${PARTS[1].first} – ${PARTS[1].last}</p></div><ul class="po-list">${rows.map(([ic,b,s],i)=>`<li style="--i:${i}"><span class="po-ic">${icon(ic)}</span><span><b>${b}</b><small>${s}</small></span></li>`).join('')}</ul></div>`,
    '<div class="dialog-buttons"><button class="secondary" data-action="close">확인</button><button class="primary" data-action="go-dawn">새벽 온실 보기</button></div>','arrival');
  sound.reveal?.('UR');
}
// Tier picker shared by both challenges: locked tiers show their stage requirement.
function tierPicker(kind,withAction=true){
  const cleared=stageForUnlocks(p());if(!TIERS[challengeTier]||cleared<TIERS[challengeTier].unlock)challengeTier='easy';
  return `<div class="tier-picker" role="radiogroup" aria-label="난이도">${TIER_IDS.map(id=>{const t=TIERS[id],open=cleared>=t.unlock,on=challengeTier===id;return `<button class="tier ${id}" ${withAction?`data-tier="${id}"`:''} role="radio" aria-checked="${on}" ${open?'':'disabled'}><b>${t.name}</b><small>${open?kind==='oath'?`기본 ${OATH_TIER_BASE[id]}점`:`보상 ×${t.reward}`:`${icon('lock')}${t.unlock}`}</small></button>`;}).join('')}</div>`;
}
// Both challenge cards end in the same row: this period's record on the left, its gems on the right. The right side
// is a preview before a record (완주 시), the claim button for an unclaimed monthly record, and the paid amount after.
function recordRow(label,record,reward){
  return `<div class="mode-record"><div><small>${label}</small><b>${record?`${record.round}<em>/${CHALLENGE_WAVES}</em>`:'—'}</b>${record?`<span>${tierName(record)}</span>`:''}</div>${reward}</div>`;
}
const rewardNote=(label,n,state)=>`<span class="mode-reward ${state}"><small>${state==='paid'?icon('check'):''}${label}</small>${n===null?'':gem(n)}</span>`;
// What a period record has paid, with what the chosen tier still holds beyond it (받음 · 완주 시 +N).
const paidNote=(paid,full)=>rewardNote(full>paid?tx('ui.app.paidNote.1', {v1: fmt(full-paid)}, `받음 · 완주 시 +{v1}`):tx('ui.app.paidNote.2', {}, '받음'),paid,'paid');
function modeCard(kind){if(kind==='oath')return oathCard();if(kind==='twin')return twinCard();
  const at=now(),profile=p(),unlocked=stageForUnlocks(profile)>=TIERS.easy.unlock,t=TIERS[challengeTier]||TIERS.easy;
  if(kind==='monthly'){
    const end=periodOf('rush',at).end,record=currentRecord(profile,at),due=monthlyDue(profile,at),got=monthlyGot(at),full=monthlyReward({round:CHALLENGE_WAVES,tier:challengeTier});
    return `<div class="mode monthly" data-period-end="${end}"><div class="mode-top"><span class="mode-tag">${TEMPO.rushHours}시간마다</span><span class="mode-top-end">${countdown(end,'후 초기화',at)}<button class="info-btn" data-action="mode-info" data-kind="monthly" aria-label="규칙">${icon('info')}</button></span></div>
      <h2>만월 토벌전</h2><p>보스 ${CHALLENGE_WAVES}연전 · 입장 무제한</p>${tierPicker('monthly')}
      ${recordRow('이번 만월 최고',record,due>0?`<button class="secondary mode-claim" data-action="monthly-claim">${gem(due)}<span>받기</span></button>`:got===null?rewardNote('받음',null,'paid'):record||got?paidNote(got,full):rewardNote('완주 시',full,'preview'))}
      <button class="primary wide shine" data-action="prepare-mode" ${!unlocked||profile.active?'disabled':''}>${!unlocked?`스테이지 ${TIERS.easy.unlock} 클리어 후 열려요`:`${t.name} 도전`}</button></div>`;
  }
  const end=periodOf('draft',at).end,week=weeklyState(profile,at),running=profile.active?.mode==='weekly'?profile.active:null,paid=week.best?.reward||0;
  return `<div class="mode weekly" data-period-end="${end}"><div class="mode-top"><span class="mode-tag">${TEMPO.draftHours}시간마다</span><span class="mode-top-end">${countdown(end,'후 초기화',at)}${entryPass(week.left)}<button class="info-btn" data-action="mode-info" data-kind="weekly" aria-label="규칙">${icon('info')}</button></span></div>
    <h2>유성 드래프트</h2><p>둘 중 한 명을 ${TEAM_SIZE}번 골라 편성을 꾸리고 ${CHALLENGE_WAVES}웨이브를 넘어요.</p>${tierPicker('weekly')}
    <div class="boss-route">${weeklyBosses().map((id,i)=>`<span><em>${(i+1)*3}</em>${BOSSES[id].name}</span>`).join('')}</div>
    ${recordRow('이번 회차 최고',week.best,running?rewardNote('진행 중 · 완주 시',Math.max(0,weeklyReward(running.tier||'easy',CHALLENGE_WAVES,true)-paid),'preview'):week.best?paidNote(paid,week.left>0?weeklyReward(challengeTier,CHALLENGE_WAVES,true):0):rewardNote('완주 시',weeklyReward(challengeTier,CHALLENGE_WAVES,true),'preview'))}
    <button class="primary wide shine" data-action="prepare-mode" ${!unlocked||week.left<=0||profile.active?'disabled':''}>${!unlocked?`스테이지 ${TIERS.easy.unlock} 클리어 후 열려요`:week.left<=0?'다음 회차에 열려요':`${t.name} 드래프트 시작`}</button></div>`;
}
// Draft entries as three gems: lit ones are left in this period.
const entryPass=left=>`<span class="entry-pass" role="img" aria-label="남은 입장 ${left}/${WEEKLY_ENTRIES}">${Array.from({length:WEEKLY_ENTRIES},(_,i)=>`<i class="${i<left?'on':''}"></i>`).join('')}<b>${left}회 남음</b></span>`;
function modeInfo(kind){if(kind==='oath'||kind==='twin'){previewInfo(kind);return;}
  const end=periodOf('draft',now()).end;
  const weekly=`<p class="fineprint" data-period-end="${end}">${countdown(end,'후 초기화')}</p><ul class="notes"><li>${TEMPO.draftHours}시간마다 ${WEEKLY_ENTRIES}번 입장해요. 보상은 이번 회차 최고 기록으로 정해지고, 기록을 올리면 오른 만큼 바로 더 받아요.</li><li>생명력이 0이 되면 끝나고, 넘긴 웨이브가 기록이 돼요.</li><li>3웨이브마다 이번 회차의 보스가 나와요.${metBosses(p())<9?` 메인 스테이지에서 만난 보스 ${metBosses(p())}종만 나와요.`:''}</li><li>어려움은 스테이지 ${TIERS.hard.unlock}, 심연은 스테이지 ${TIERS.abyss.unlock} 클리어 후 열려요.</li><li>중단해도 같은 입장으로 이어할 수 있어요. 미보유 동료도 후보로 등장해요.</li><li>기간은 한국·일본 시간(UTC+9) 기준이에요.</li></ul>`;
  const monthly=`<ul class="notes"><li>제한 시간은 없고, 보스가 코어에 닿으면 끝나요.</li><li>난이도가 높을수록, 같은 난이도에서는 격파 수와 총 피해가 클수록 좋은 기록이에요.</li><li>${TIERS[challengeTier].name} 완주 보상 ${gem(monthlyReward({round:CHALLENGE_WAVES,tier:challengeTier}))}</li><li>보상은 이번 만월 최고 기록으로 정해지고, 기록을 올리면 오른 만큼 바로 더 받아요.</li><li>${TEMPO.rushHours}시간마다 초기화되고 역대 최고 기록은 남아요.</li></ul>${monthlyRecordPanel()}`;
  show(kind==='weekly'?tx('ui.app.modeInfo.3', {}, '유성 드래프트'):tx('ui.app.modeInfo.4', {}, '만월 토벌전'),tx('ui.app.modeInfo.5', {}, '규칙'),kind==='weekly'?weekly:monthly,`<button class="primary wide" data-action="close">확인</button>`,'info',kind);
}
// A saved run blocks only new sorties. Where one would start, the run itself is offered instead, with its name.
const runLabel=a=>a.mode==='main'?tx('ui.app.runLabel.1', {v1: stageLabel(a.stage)}, `스테이지 {v1}`):modeTitle(a.mode,a.side);
function activeRunSheet(){
  const a=p().active;if(!a)return;
  show(tx('ui.app.activeRunSheet.1', {}, '진행 중인 원정이 있어요'),runLabel(a),`<p class="subtext">${josa(runLabel(a),'을/를')} 저장해 두고 나왔어요. 새 원정은 이 원정을 마치거나 포기한 뒤에 시작할 수 있어요. 정원·강화·편성은 그대로 할 수 있고, 다음 출격부터 적용돼요.</p>`,
    '<div class="dialog-buttons"><button class="secondary" data-action="close">닫기</button><button class="primary shine" data-action="resume">이어하기</button></div>','run-lock');
}
function markRunLocks(){
  const a=p().active;if(screen!=='adventure'||!a)return;
  for(const b of document.querySelectorAll('.adv [data-action="prepare-mode"],.adv [data-action="twin-party"]'))b.outerHTML=`<button class="primary wide shine resume-run" data-action="resume">${icon('play')}<b>진행 중인 원정 이어하기</b><small>${runLabel(a)}</small></button>`;
  for(const b of document.querySelectorAll('.adv [data-twin-enter]')){b.disabled=true;b.title=tx('ui.app.markRunLocks.2', {}, '진행 중인 원정을 마치면 입장할 수 있어요');}
}
function prepare(stage=Math.min(MAIN_STAGES,p().cleared+1),kind='main'){if(kind==='oath'){oathPrepare();return;}if(kind==='twin'){twinFormation();return;}
  if(p().active){activeRunSheet();return;}
  const c=CHAPTERS[stage-1],boss=BOSSES[c.bosses[0]],t=TIERS[challengeTier]||TIERS.easy;
  const perf=kind==='main'&&(p().perfect||[]).includes(stage),relicsOpen=featureOpen(p(),'relic');
  const rewardChip=kind==='main'?`<div class="prep-rewards"><span class="prep-reward">${stage>p().cleared?`첫 클리어 ${gem(stageReward(stage))}`:'반복 클리어 · 별가루'}</span>${perf?`<span class="prep-reward perfect done">${icon('crown')}퍼펙트 달성</span>`:`<span class="prep-reward perfect">${icon('crown')}퍼펙트 ${gem(PERFECT_REWARD)}</span>`}</div>${perf?'':`<small class="perfect-rule">코어 생명력을 잃지 않고 클리어하면 퍼펙트</small>`}`:'';
  const head=kind==='main'?`<div class="prep-boss"><small>${c.name} · 6웨이브</small><h2>${boss.name}</h2>${boss.trait?`<p>${statusLinks(boss.trait)}</p>`:''}${rewardChip}</div>`
    :`<div class="prep-boss"><small>${t.name}</small><h2>${kind==='weekly'?'유성 드래프트':'만월 토벌전'}</h2><p>${kind==='weekly'?`미보유를 포함한 동료 중에서 ${TEAM_SIZE}명을 골라요.`:`${CHALLENGE_WAVES}연전`}</p></div>`;
  show(kind==='main'?tx('ui.app.prepare.4', {v1: stageLabel(stage)}, `스테이지 {v1}`):kind==='weekly'?tx('ui.app.prepare.5', {}, '유성 드래프트'):tx('ui.app.prepare.6', {}, '만월 토벌전'),tx('ui.app.prepare.7', {}, '출격 준비'),`${head}
    ${kind==='weekly'?relicsOpen?`<div class="panel-head"><h3>장착 유물</h3></div>`:'':`<div class="panel-head"><h3>출전 편성</h3><span class="power">전투력 <b>${fmt(teamPower(p()))}</b></span><button class="link" data-action="auto-prepare">자동 편성</button></div>`}
    <div class="prep-load">${kind==='weekly'?'':five(p().deck)}${relicsOpen?relicSlots(true):''}</div>${kind==='weekly'?'':requestChips(p().deck)}`,
    `<div class="dialog-buttons">${kind!=='weekly'?'<button class="secondary" data-action="team">편성</button>':relicsOpen?'<button class="secondary" data-action="relic-team">유물</button>':''}<button class="primary shine" data-begin="${kind}" data-stage="${stage}" ${p().deck.length!==TEAM_SIZE?'disabled':''}>${kind==='main'?'출격':'입장'}</button></div>`,'prepare',{stage,kind});
}

// ───────── Content preview (bright test build only) ─────────
// Starlight oath and the twin-star expedition sit beside the other challenges in 모험. Companion requests arrive in the
// lobby as a visit, are tracked in 임무 and on the sortie sheet, and are thanked in person. Rules: preview/*.js, profile.js.
let oathPick=[],twinDraft=null,twinDraftBase='',twinFocus='left',twinTab='hero',requestTrack=null;
const eventFlip=()=>UNLOCKED&&p().eventFlip;
const eventTag=()=>`<span class="mode-tag">이벤트 · ${TEMPO.eventHours}시간마다 교대</span>`;
const eventNextLine=()=>{const n=nextEvent(now(),eventFlip());return tx('ui.app.eventNextLine.1', {v1: n.kind==='oath'?tx('ui.app.eventNextLine.2', {}, '별빛 서약'):tx('ui.app.eventNextLine.3', {}, '쌍성 원정'), v2: kstTime(n.start)}, `다음 이벤트 · {v1} · {v2}부터`);};
const bossRoute=(ids,step=3)=>`<div class="boss-route">${ids.map((id,i)=>`<span><em>${(i+1)*step}</em>${BOSSES[id].name}</span>`).join('')}</div>`;
const deckPower=ids=>ids.reduce((n,id)=>n+combatPower(id,p().heroes[id],p().beds,collectionBonus(p().relics)),0);
const keepScroll=fn=>{const body=$('sheet-body'),y=body?.scrollTop||0;fn();const next=$('sheet-body');if(next)next.scrollTop=y;};
const relicRow=ids=>`<div class="relic-slot-row compact">${[0,1,2].map(i=>{const id=ids[i];return id?`<button class="relic-slot filled" data-relic="${id}" data-rarity="${ARTIFACT[id].rarity}">${image(id)}<span><b>${ARTIFACT[id].name}</b></span></button>`:`<span class="relic-slot empty">${icon('plus')}<small>빈 칸</small></span>`;}).join('')}</div>`;
// One ladder shape for both modes: ticks at each band, filled to the season best, a marker at the planned score.
function bandLadder(bands,best,paid,pick=0){
  const max=bands[bands.length-1].at;
  return `<div class="band-ladder" style="--best:${Math.min(1,best/max).toFixed(3)};--pick:${Math.min(1,pick/max).toFixed(3)}"><div class="band-track"><i class="band-fill"></i>${pick>best?'<i class="band-pick"></i>':''}</div>
    <div class="band-ticks">${bands.map((b,i)=>`<span class="${i<paid?'paid':''}" style="--at:${(b.at/max).toFixed(3)}"><b>${b.at}</b><small>${i<paid?icon('check'):icon('gem')}${b.reward}</small></span>`).join('')}</div></div>`;
}
const nextBand=(bands,best,paid)=>{const b=bands.find((x,i)=>i>=paid&&x.at>best)||bands[paid];return b?rewardNote(`${b.at}${bands.unit}`,b.reward,'preview'):rewardNote(tx('ui.app.nextBand.1', {}, '모두 받음'),null,'paid');};
const oathBands=()=>Object.assign(OATH_BANDS.map(b=>({at:b.score,reward:b.reward})),{unit:tx('ui.app.oathBands.1', {}, '점')});
const twinBands=tier=>Object.assign(TWIN_BANDS.map((b,i)=>({at:b.total,reward:twinBandReward(tier,i)})),{unit:tx('ui.app.twinBands.1', {}, '웨이브')});

// Starlight oath: a card in 모험, then one sortie sheet where the oaths, the score and the team are decided together.
function oathCard(){
  const profile=p(),unlocked=stageForUnlocks(profile)>=TIERS.easy.unlock,s=season(now()),st=oathState(profile,now()),pick=oathScore(challengeTier,oathPick),best=st.best?.score||0;
  return `<div class="mode oath"><div class="mode-top">${eventTag()}<span class="mode-top-end">${countdown(eventWindow(now()).end,'남음')}<button class="info-btn" data-action="mode-info" data-kind="oath" aria-label="규칙">${icon('info')}</button></span></div>
    <h2>별빛 서약</h2><p>서약을 걸고 ${OATH_WAVES}웨이브를 넘어요. 클리어하면 점수가 남아요.</p>${tierPicker('oath')}
    ${bossRoute(oathBosses(s.index,metBosses(profile)))}${bandLadder(oathBands(),best,st.paid,pick)}
    <div class="mode-record"><div><small>이번 시즌 최고</small><b>${st.best?best:'—'}</b>${st.best?`<span>${TIERS[st.best.tier].name} · 서약 ${st.best.oaths.length}</span>`:''}</div>${nextBand(oathBands(),best,st.paid)}</div>
    <button class="primary wide shine" data-action="prepare-mode" ${!unlocked||profile.active?'disabled':''}>${!unlocked?`스테이지 ${TIERS.easy.unlock} 클리어 후 열려요`:'서약 고르기'}</button><p class="event-next">${eventNextLine()}</p></div>`;
}
function oathPrepare(){
  if(!eventOpen('oath',now(),eventFlip())){toast(tx('ui.app.oathPrepare.1', {}, '지금 열린 이벤트가 아니에요.'));return;}
  if(p().active){activeRunSheet();return;}
  const profile=p(),tier=challengeTier,score=oathScore(tier,oathPick),base=OATH_TIER_BASE[tier],deck=profile.deck,problem=oathConflict(oathPick)||oathDeckProblem(oathPick,deck);
  const groups=Object.keys(OATH_GROUPS).map(g=>`<section class="oath-group"><h4>${OATH_GROUPS[g]}</h4>${OATHS.filter(o=>o.group===g).map(o=>`<button class="oath-chip" data-oath="${o.id}" aria-pressed="${oathPick.includes(o.id)}"><span class="oath-pt">+${o.points}</span><span class="oath-copy"><b>${o.name}</b><small>${o.text}</small></span></button>`).join('')}</section>`).join('');
  show(tx('ui.app.oathPrepare.2', {}, '별빛 서약'),tx('ui.app.oathPrepare.3', {}, '출격 준비'),`<div class="oath-head"><div class="oath-score"><small>${TIERS[tier].name} ${base} · 서약 ${score-base}</small><b>${score}</b><em>점</em></div>${bossRoute(oathBosses(season(now()).index,metBosses(profile)))}</div>
    <div class="oath-groups">${groups}</div>
    <div class="panel-head"><h3>출전 편성</h3><span class="power">전투력 <b>${fmt(teamPower(profile))}</b></span><button class="link" data-action="auto-oath">자동 편성</button></div><div class="prep-load">${five(deck)}${featureOpen(profile,'relic')?relicSlots(true):''}</div>${problem?`<p class="oath-problem">${icon('info')}<span>${escapeText(problem)}</span></p>`:''}${requestChips(deck)}`,
    `<div class="dialog-buttons"><button class="secondary" data-action="team">편성</button><button class="primary shine" data-begin="oath" data-stage="0" ${problem?'disabled':''}>${score}점 서약 입장</button></div>`,'prepare',{stage:0,kind:'oath'});
}
function toggleOath(id){
  const o=OATH[id];if(!o)return;
  oathPick=oathPick.includes(id)?oathPick.filter(x=>x!==id):[...oathPick.filter(x=>!o.exclusive||OATH[x].exclusive!==o.exclusive),id].sort((a,b)=>OATHS.indexOf(OATH[a])-OATHS.indexOf(OATH[b]));
  keepScroll(oathPrepare);
}

// Twin-star expedition: two doors on one card. Each door shows its bosses, its party and this pair's result.
function twinCard(){
  const profile=p(),unlocked=stageForUnlocks(profile)>=TIERS.easy.unlock,s=season(now()),st=twinState(profile,now()),party=st.party,tier=challengeTier,rec=st.records[tier],best=st.best[tier],ready=!twinPartyProblem(profile,party);
  const total=(rec.left?.round||0)+(rec.right?.round||0),credit=twinCredit(st.best,tier),from=TIER_IDS.slice(TIER_IDS.indexOf(tier)+1).find(id=>(st.best[id]?.total||0)===credit&&credit>(best?.total||0));
  const door=side=>{const r=rec[side],other=side==='left'?'right':'left',locks=twinLocks(profile,now(),tier,side),overlap=ready&&twinOverlap(profile,now(),tier,side);
    return `<div class="twin-door ${side}"><div class="twin-door-head"><span class="twin-sigil" aria-hidden="true"></span><b>${TWIN_SIDE[side].name}</b></div>${bossRoute(twinBosses(s.index,side,metBosses(profile)))}
      ${overlap?`<small class="twin-note">${icon('info')}입장 시 ${TWIN_SIDE[other].short} 기록 비움</small>`:''}<div class="twin-faces">${party[side].deck.length?party[side].deck.map(id=>`<span class="twin-face" data-rarity="${HERO[id].rarity}" ${overlap&&locks.heroes.includes(id)?'data-locked="true"':''}>${image(id)}</span>`).join(''):'<span class="twin-empty">편성 전</span>'}</div>
      <div class="twin-door-foot"><span class="twin-result"><b>${r?r.round:'—'}</b><em>/${TWIN_WAVES}</em></span><button class="primary" data-twin-enter="${side}" ${!unlocked||!ready||profile.active?'disabled':''}>입장</button></div></div>`;};
  return `<div class="mode twin"><div class="mode-top">${eventTag()}<span class="mode-top-end">${countdown(eventWindow(now()).end,'남음')}<button class="info-btn" data-action="mode-info" data-kind="twin" aria-label="규칙">${icon('info')}</button></span></div>
    <h2>쌍성 원정</h2><p>두 편성으로 좌우 별길을 하나씩 넘어요. 같은 동료·유물은 한쪽 기록에만 남아요.</p>${tierPicker('twin')}
    <div class="twin-doors">${door('left')}${door('right')}</div>${bandLadder(twinBands(tier),credit,st.paid[tier])}
    <div class="mode-record"><div><small>지금 합계</small><b>${rec.left||rec.right?total:'—'}<em>/${TWIN_WAVES*2}</em></b><span>시즌 최고 ${credit}${from?` · ${TIERS[from].name}`:''}</span></div>${nextBand(twinBands(tier),credit,st.paid[tier])}</div>
    <button class="${ready?'secondary':'primary shine'} wide" data-action="twin-party" ${!unlocked||profile.active?'disabled':''}>${ready?'편성 바꾸기':'두 편성 짜기'}</button><p class="event-next">${eventNextLine()}</p></div>`;
}
// The pair is edited on one sheet: two party panels (tap one to fill it) over one roster where each tile wears its side.
function twinFormation(edit=false){
  if(!eventOpen('twin',now(),eventFlip())){toast(tx('ui.app.twinFormation.1', {}, '지금 열린 이벤트가 아니에요.'));return;}
  if(p().active){activeRunSheet();return;}
  // An unsaved pair survives a trip to another sheet (the relic book, a companion card) and comes back as it was left.
  const saved=JSON.stringify(twinParty(p()));
  if(!edit&&(!twinDraft||twinDraftBase!==saved)){twinDraft=structuredClone(twinParty(p()));twinDraftBase=saved;twinFocus=twinDraft.left.deck.length<TEAM_SIZE||twinDraft.right.deck.length>=TEAM_SIZE?'left':'right';}
  const profile=p(),d=twinDraft,full=side=>d[side].deck.length===TEAM_SIZE,where=(kind,id)=>TWIN_SIDES.find(s=>d[s][kind].includes(id));
  const panel=side=>`<div class="twin-panel ${side}" aria-current="${twinFocus===side}">
      <button class="twin-panel-head" data-twin-focus="${side}" aria-pressed="${twinFocus===side}"><span class="twin-sigil" aria-hidden="true"></span><b>${TWIN_SIDE[side].name}</b><small>${d[side].deck.length}/${TEAM_SIZE}</small><span class="power">전투력 <b>${fmt(deckPower(d[side].deck))}</b></span></button>
      <div class="twin-slots">${Array.from({length:TEAM_SIZE},(_,i)=>{const id=d[side].deck[i];return id?`<button class="twin-slot" data-twin-drop="${side}:deck:${id}" data-rarity="${HERO[id].rarity}" aria-label="${HERO[id].name} 빼기">${image(id)}</button>`:`<button class="twin-slot empty" data-twin-focus="${side}" aria-label="빈 칸">${icon('plus')}</button>`;}).join('')}<i class="twin-split" aria-hidden="true"></i>${[0,1,2].map(i=>{const id=d[side].relics[i];return id?`<button class="twin-slot relic" data-twin-drop="${side}:relics:${id}" data-rarity="${ARTIFACT[id].rarity}" aria-label="${ARTIFACT[id].name} 빼기">${image(id)}</button>`:`<button class="twin-slot relic empty" data-twin-focus="${side}" data-twin-tab="relic" aria-label="유물 빈 칸">${icon('plus')}</button>`;}).join('')}</div></div>`;
  const tile=(kind,id,info)=>{const at=where(kind,id),gone=false;return `<button class="twin-tile" data-twin-pick="${kind}:${id}" data-rarity="${info.rarity}" ${at?`data-side="${at}"`:''} ${gone?'disabled':''} aria-label="${info.name}${at?` · ${TWIN_SIDE[at].short}`:''}"><span class="twin-tile-art">${image(id)}${at?`<i class="twin-mark">${TWIN_SIDE[at].short}</i>`:''}</span><small>${gone?'파견 중':info.name}</small></button>`;};
  const heroes=HEROES.filter(h=>profile.heroes[h.id].owned).sort((a,b)=>RARITIES.indexOf(b.rarity)-RARITIES.indexOf(a.rarity)||deckPower([b.id])-deckPower([a.id]));
  const relics=ARTIFACTS.filter(a=>profile.relics[a.id].owned).sort((a,b)=>RARITIES.indexOf(b.rarity)-RARITIES.indexOf(a.rarity));
  // Relics are rows with their effect (the same rows as the relic loadout), each wearing the side that holds it.
  const relicItem=a=>{const at=where('relics',a.id),lv=relicLevel(profile.relics[a.id]);return `<button class="choose-row relic-row twin-relic" data-twin-pick="relics:${a.id}" ${at?`data-side="${at}"`:''} aria-pressed="${at===twinFocus}"><span class="portrait" data-rarity="${a.rarity}">${image(a.id)}</span><div><strong>${a.name}${badge(a.rarity)}<span class="relic-lv">Lv.${lv}</span></strong><small class="relic-effect">${relicText(a.id,lv)}</small></div><span class="mark">${at?`<i class="twin-mark">${TWIN_SIDE[at].short}</i>`:icon('plus')}</span></button>`;};
  show(tx('ui.app.twinFormation.4', {}, '쌍성 편성'),`${TWIN_SIDE.left.short} ${d.left.deck.length} · ${TWIN_SIDE.right.short} ${d.right.deck.length}`,`<div class="form-side"><div class="auto-row"><button class="secondary auto-btn" data-action="auto-twin">자동</button></div><div class="twin-panels">${panel('left')}${panel('right')}</div></div>
    <div class="form-main"><div class="tabbar twin-tabs"><button data-twin-tab="hero" aria-pressed="${twinTab==='hero'}"><b>동료</b></button><button data-twin-tab="relic" aria-pressed="${twinTab==='relic'}"><b>유물</b></button></div>
    ${twinTab==='hero'?`<div class="twin-grid form-list" data-list="hero">${heroes.map(h=>tile('deck',h.id,h)).join('')}</div>`:`<div class="choose-list twin-relics form-list" data-list="relic">${relics.map(relicItem).join('')}</div>`}</div>`,
    `<button class="primary wide" data-action="save-twin" ${full('left')&&full('right')?'':'disabled'}>편성 확정</button>`,'twin-party');
}
function twinPick(kind,id){
  const d=twinDraft,cap=kind==='deck'?TEAM_SIZE:3,at=TWIN_SIDES.find(s=>d[s][kind].includes(id)),other=twinFocus==='left'?'right':'left';
  if(at===twinFocus)d[at][kind]=d[at][kind].filter(x=>x!==id);
  else if(d[twinFocus][kind].length>=cap){toast(tx('ui.app.twinPick.1', {v1: TWIN_SIDE[twinFocus].name}, `{v1}이 가득 찼어요. 다른 쪽을 눌러 채우세요.`));return;}
  else{if(at)d[at][kind]=d[at][kind].filter(x=>x!==id);d[twinFocus][kind].push(id);
    if(kind==='deck'&&d[twinFocus].deck.length===TEAM_SIZE&&d[other].deck.length<TEAM_SIZE)twinFocus=other;}
  keepScroll(()=>twinFormation(true));
}
function twinPrepare(side){
  if(!eventOpen('twin',now(),eventFlip())){toast(tx('ui.app.twinPrepare.1', {}, '지금 열린 이벤트가 아니에요.'));return;}
  if(p().active){activeRunSheet();return;}
  const party=twinParty(p())[side];
  show(TWIN_SIDE[side].name,tx('ui.app.twinPrepare.2', {}, '출격 준비'),`<div class="prep-boss twin-${side}"><small>${TIERS[challengeTier].name} · ${TWIN_WAVES}웨이브 · 스테이지 ${TIERS[challengeTier].from}–${TIERS[challengeTier].to} 수준</small><h2>${TWIN_SIDE[side].name}</h2>${bossRoute(twinBosses(season(now()).index,side,metBosses(p())))}</div>
    <div class="panel-head"><h3>${TWIN_SIDE[side].short} 편성</h3><span class="power">전투력 <b>${fmt(deckPower(party.deck))}</b></span></div>${five(party.deck)}
    <div class="panel-head"><h3>유물</h3></div>${relicRow(party.relics)}${twinOverlap(p(),now(),challengeTier,side)?`<p class="oath-problem">${icon('info')}<span>${TWIN_SIDE[side==='left'?'right':'left'].name} 기록과 겹치는 동료·유물이 있어요. 이번 결과가 남고 ${TWIN_SIDE[side==='left'?'right':'left'].short} 기록은 비워져요.</span></p>`:''}${requestChips(party.deck)}`,
    `<div class="dialog-buttons"><button class="secondary" data-action="twin-party">편성</button><button class="primary shine" data-twin-begin="${side}">입장</button></div>`,'prepare',{stage:0,kind:'twin',side});
}

// Companion requests. A visit in the lobby is the only arrival signal; 임무 lists what is open; the sortie sheet shows
// which open requests the chosen team can move.
const requestFace=id=>REQUEST[id].hero;
const goalHero=g=>g.with||g.hero||(g.flag==='moonlit'?'night_rabbit':g.flag==='spared'?'ash':null);
function requestVisit(){const st=requestState(p(),now());return st.active.find(e=>e.done)||st.active.find(e=>!e.seen)||null;}
function requestArrivals(){
  if(!featureOpen(p(),'request')||p().active)return;const st=requestState(p(),now());if(now()<st.next||st.active.length>=REQUEST_MAX)return;
  const r=act('requestArrive',{},false);if(r.ok&&r.arrived?.length)toast(tx('ui.app.requestArrivals.1', {v1: josa(HERO[REQUEST[r.arrived[0]].hero].name,tx('ui.app.requestArrivals.2', {}, '이/가'))}, `{v1} 정원에 찾아왔어요.`));
}
function visitMarkup(){
  const e=requestVisit();if(!e)return '';const r=REQUEST[e.id],h=HERO[r.hero];
  return `<button class="lb-visit ${e.done?'thanks':''}" data-request="${e.id}" data-rarity="${h.rarity}" aria-label="${h.name}의 ${e.done?'감사 인사':'부탁'}"><span class="lb-visit-face">${image(r.hero)}</span><span class="lb-visit-text"><small>${e.done?'감사 인사':'부탁이 있어요'}</small><b>${h.name}</b></span><i class="lb-visit-icon">${icon(e.done?'heart':'scroll')}</i></button>`;
}
function requestSheet(id){
  const st=requestState(p(),now()),e=st.active.find(x=>x.id===id);if(!e){close();return;}
  const r=REQUEST[id],h=HERO[r.hero],goal=requestGoal(id),fresh=!e.seen&&!e.done,fav=FAVORITE[r.hero];
  if(fresh&&act('requestSeen',{id},false).ok&&screen==='home')refreshBehind();
  show(h.name,e.done?tx('ui.app.requestSheet.1', {}, '감사 인사'):tx('ui.app.requestSheet.2', {}, '동료의 부탁'),`<div class="req-scene" data-rarity="${h.rarity}"><span class="req-figure">${image(r.hero,true)}</span><div class="req-lines">${(e.done?r.thanks:r.arrive).map((line,i)=>`<p class="req-line" style="--i:${i}">${escapeText(line)}</p>`).join('')}</div></div>
    <div class="req-card ${e.done?'done':''}"><div class="req-card-head"><small>부탁 ${r.order}/3</small><b>${escapeText(r.title)}</b></div><p>${escapeText(r.hint)}</p>
      <div class="req-progress"><i style="width:${Math.min(100,e.count/goal*100)}%"></i><em>${Math.min(e.count,goal)}/${goal}</em></div>
      <div class="req-reward">${giftArt(fav)}<b>${GIFTS[fav].name} ×${REQUEST_REWARD.gifts}</b><span>${icon('heart')}호감 +${REQUEST_REWARD.bond}</span></div></div>`,
    e.done?`<button class="primary wide shine" data-request-thank="${id}">받기</button>`:`<div class="dialog-buttons"><button class="secondary" data-request-decline="${id}">${fresh?'다음에':'그만두기'}</button><button class="primary" data-action="close">${fresh?'들어줄게':'닫기'}</button></div>`,'request',id);
}
function thankRequest(id,button){
  const hero=REQUEST[id]?.hero,before=p().heroes[hero]?.bond??0,r=act('requestThank',{id},false);if(!r.ok)return;
  const c=button?centerOf(button):{x:innerWidth/2,y:innerHeight/2};hearts(c.x,c.y-30,9);burst(c.x,c.y,{count:18,spread:120,size:12,duration:1000,color:'#ff9ec0'});
  close();toast(r.afterword?tx('ui.app.thankRequest.1', {v1: HERO[hero].name}, `{v1}의 후일담이 열렸어요.`):tx('ui.app.thankRequest.2', {v1: GIFTS[FAVORITE[hero]].name, v2: REQUEST_REWARD.gifts, v3: REQUEST_REWARD.bond}, `{v1} ×{v2} · 호감 +{v3}`));
  if(screen==='home'){render();}else refreshBehind();bondUp(hero,before);
}
function requestRows(){
  const st=requestState(p(),now());
  const at=now();
  const rows=st.active.map(e=>{const r=REQUEST[e.id],goal=requestGoal(e.id);return `<button class="req-row ${e.done?'ready':''}" data-request="${e.id}"><span class="req-face" data-rarity="${HERO[r.hero].rarity}">${image(r.hero)}</span><span class="req-row-copy"><strong>${escapeText(r.title)}</strong><small>${escapeText(r.hint)}</small></span><span class="req-state">${e.done?'감사 받기':!e.seen?'새 부탁':`${Math.min(e.count,goal)}/${goal}`}</span></button>`;}).join('');
  return `<section class="req-section"><div class="panel-head"><h3>동료의 부탁</h3><small>${st.active.length}/${REQUEST_MAX}</small></div>${rows}${st.active.length<REQUEST_MAX?`<p class="req-next">${icon('clock')}다음 부탁까지 ${st.next<=at?'곧':countdown(st.next,'',at)}</p>`:''}</section>`;
}
function requestChips(deck){
  const st=requestState(p(),now());
  const hits=st.active.filter(e=>{if(e.done)return false;const g=REQUEST[e.id].goal;return g.rarities?deck.every(id=>g.rarities.includes(HERO[id].rarity)):[].concat(goalHero(g)).every(id=>deck.includes(id));});
  return hits.length?`<div class="req-chips">${hits.map(e=>{const r=REQUEST[e.id];return `<span class="req-chip" data-rarity="${HERO[r.hero].rarity}"><span class="req-chip-face">${image(r.hero)}</span><b>${escapeText(r.title)}</b><em>${Math.min(e.count,requestGoal(e.id))}/${requestGoal(e.id)}</em></span>`;}).join('')}</div>`:'';
}
const requestAttention=()=>requestState(p(),now()).active.some(e=>e.done||!e.seen);
function bondRequests(id){
  if(!REQUEST_HEROES.includes(id))return '';const st=requestState(p(),now()),done=REQUESTS.filter(r=>r.hero===id&&st.claimed.includes(r.id)).length,open=st.active.find(e=>REQUEST[e.id].hero===id),after=st.after.includes(id);
  return `<div class="bond-requests">${open?`<button class="req-row ${open.done?'ready':''}" data-request="${open.id}"><span class="req-row-copy"><strong>${escapeText(REQUEST[open.id].title)}</strong><small>${escapeText(REQUEST[open.id].hint)}</small></span><span class="req-state">${open.done?'감사 받기':`${Math.min(open.count,requestGoal(open.id))}/${requestGoal(open.id)}`}</span></button>`:''}
    <div class="bond-request-meter"><small>부탁</small>${[0,1,2].map(i=>`<i class="${i<done?'on':''}"></i>`).join('')}<span>${after?(memoryOpen(id)?`후일담 「${escapeText(AFTERWORDS[id].title)}」`:'후일담은 인연의 기억 뒤에 열려요'):`${done}/3`}</span></div></div>`;
}
function afterwordMarkup(id){
  if(!requestState(p(),now()).after.includes(id)||!AFTERWORDS[id])return '';const a=AFTERWORDS[id];
  return `<section class="afterword" id="afterword"><h4><small>후일담</small>${escapeText(a.title)}</h4>${a.paragraphs.map(storyParagraph).join('')}</section>`;
}

function previewInfo(kind){
  const body=kind==='oath'?`<ul class="notes"><li>${OATH_WAVES}웨이브, 3웨이브마다 보스가 나와요. 클리어해야 점수가 남아요.</li><li>점수는 난이도(쉬움 ${OATH_TIER_BASE.easy} · 어려움 ${OATH_TIER_BASE.hard} · 심연 ${OATH_TIER_BASE.abyss})와 고른 서약 점수의 합이에요.</li><li>시즌 최고 점수가 구간에 닿을 때마다 보상을 바로 받아요. 시즌은 ${TEMPO.eventHours*2}시간마다 바뀌고 역대 최고 기록은 남아요.</li><li>파견 중인 동료는 참여할 수 없어요.</li></ul>`
    :`<ul class="notes"><li>좌우 별길은 각각 ${TWIN_WAVES}웨이브, 3웨이브마다 보스가 나와요. 웨이브가 진행될수록 해당 난이도의 메인 스테이지 구간을 따라 적이 강해져요.</li><li>두 편성은 동료와 유물을 나눠 가져요. 같은 동료나 유물을 양쪽에 둘 수 없어요.</li><li>별길마다 마지막 기록이 남고, 좌우 기록을 합산해요. 반대쪽 기록과 겹치는 동료·유물로 도전하면 이번 결과가 남고 반대쪽 기록은 비워져요.</li><li>시즌 최고 합계는 남고, 이미 받은 보상도 그대로예요.</li><li>난이도마다 합계 구간 보상을 한 번씩 받아요. 높은 난이도의 합계는 낮은 난이도에도 인정돼요. 시즌은 ${TEMPO.eventHours*2}시간마다 바뀌어요.</li></ul>`;
  const end=eventWindow(now()).end;
  show(kind==='oath'?tx('ui.app.previewInfo.3', {}, '별빛 서약'):tx('ui.app.previewInfo.4', {}, '쌍성 원정'),tx('ui.app.previewInfo.5', {}, '규칙'),`<p class="fineprint" data-period-end="${end}">${countdown(end,'남음')}</p>${body}`,`<button class="primary wide" data-action="close">확인</button>`,'info',kind);
}
// Bands a higher tier paid for the tiers below it in the same settle.
function twinLowerPaid(r){
  const tiers=[...new Set((r.bands||[]).map(b=>b.tier).filter(id=>id&&id!==r.tier))];
  return tiers.length?`<p class="record-result">${tiers.map(id=>TIERS[id].name).join('·')} 구간 보상도 함께 받았어요</p>`:'';
}
function previewResult(r){
  const done=(r.requestsDone||[]).filter(id=>REQUEST[id]).map(id=>`<span class="req-chip done" data-rarity="${HERO[REQUEST[id].hero].rarity}"><span class="req-chip-face">${image(REQUEST[id].hero)}</span><b>${escapeText(REQUEST[id].title)}</b><em>${icon('check')}</em></span>`).join('');
  const head=r.mode==='oath'?`<p class="record-result">${r.won?`${r.newBest?'시즌 최고 · ':''}서약 점수 ${r.score}점`:'클리어하지 못해 점수가 남지 않았어요'}</p>`
    :r.mode==='twin'?`<p class="record-result">${TWIN_SIDE[r.side]?.name||''} ${r.round}/${TWIN_WAVES} · 지금 합계 ${r.total??r.round}/${TWIN_WAVES*2}${r.newBest?' · 시즌 최고':''}</p>${twinLowerPaid(r)}`:'';
  return head+(done?`<div class="req-chips result">${done}<small>홈에서 감사 인사를 받아요</small></div>`:'');
}

// ───────── Summon ─────────
// Banner art first; two buttons at the thumb. The daily free summon is the 1-pull itself; pity is an exchange gauge.
// Changing the banner: nothing crosses in front of the companion. The old figure slips out, a ring and a hatched disc
// burst open behind the new one, and it pops in as a white silhouette that finds its colours, with the text following
// line by line. Two characters never stand on the same spot in the same frame, so a small difference in their drawn
// proportions is never put side by side. Transform and opacity only; reduced motion swaps at once.
const BANNER_ORDER=['normal','season','relic'];
function switchBanner(next){
  if(next===banner)return;
  const stage=qs('.sm-stage'),old=stage?.querySelector('.sm-figure:not(.sm-ghost)'),dir=BANNER_ORDER.indexOf(next)>BANNER_ORDER.indexOf(banner)?1:-1;
  banner=next;
  if(!old||motionOff()){refreshBehind();return;}
  const sr=stage.getBoundingClientRect();
  const still=(node,cls)=>{const r=node.getBoundingClientRect(),copy=node.cloneNode(true);copy.classList.add('sm-ghost',cls);Object.assign(copy.style,{left:(r.left-sr.left)+'px',top:(r.top-sr.top)+'px',width:r.width+'px',height:r.height+'px',margin:'0',right:'auto',bottom:'auto'});return copy;};
  const ghost=still(old,'out');refreshBehind();const s=qs('.sm-stage');if(!s)return;
  s.prepend(ghost);ghost.animate([{transform:'none',opacity:1},{transform:`translateX(${-dir*16}%)`,opacity:0}],{duration:130,easing:'ease-in',fill:'forwards'}).onfinish=()=>ghost.remove();
  const figure=s.querySelector('.sm-figure:not(.sm-ghost)'),burst=document.createElement('span');burst.className='sm-burst';burst.setAttribute('aria-hidden','true');
  burst.innerHTML='<i class="disc"></i><i class="ring"></i><i class="ring late"></i>';
  figure.before(burst);setTimeout(()=>burst.remove(),900);
  const pop={duration:360,delay:90,easing:'cubic-bezier(.16,1.1,.3,1)',fill:'backwards'},arrive=[{transform:`translateX(${dir*9}%) scale(.94)`,opacity:0},{opacity:1,offset:.25},{transform:'none',opacity:1}];
  const flash=still(figure,'flash');figure.after(flash);figure.animate(arrive,pop);
  flash.animate([{...arrive[0]},{opacity:1,offset:.25},{opacity:.9,offset:.4},{transform:'none',opacity:0}],{...pop,fill:'both'}).onfinish=()=>flash.remove();
  s.querySelectorAll('.sm-label,.sm-copy h2,.sm-copy p').forEach((n,i)=>n.animate([{transform:`translateX(${dir*26}px)`,opacity:0},{transform:'none',opacity:1}],{duration:280,delay:120+i*45,easing:'cubic-bezier(.16,1,.3,1)',fill:'backwards'}));
}
function renderSummon(){
  const tabs=[['normal',tx('ui.app.renderSummon.1', {}, '일반')],...(featureOpen(p(),'season')?[['season',tx('ui.app.renderSummon.2', {}, '수호자')]]:[]),...(featureOpen(p(),'relic')?[['relic',tx('ui.app.renderSummon.3', {}, '유물')]]:[])];if(!tabs.some(([id])=>id===banner))banner='normal';
  const at=now(),c=calendar(at),featured=banner==='season'?c.guardian:banner==='relic'?'broken_clock':c.pickup,cost=banner==='relic'?T.relicDrawCost:T.heroDrawCost,dreams=p().dreams,free=freeToday(banner);
  const copy={normal:{tag:tx('ui.app.renderSummon.4', {}, '지금 픽업'),title:HERO[c.pickup].name,desc:tx('ui.app.renderSummon.5', {v1: josa(HERO[c.pickup].name,tx('ui.app.renderSummon.12', {}, '이에요/예요'))}, `UR이 나오면 50% 확률로 {v1}`),end:c.periods.pickup.end},
    season:{tag:tx('ui.app.renderSummon.6', {}, '수호자 소환'),title:HERO[c.guardian].name,desc:tx('ui.app.renderSummon.7', {}, '지금 수호자는 이 소환에서만 만나요.'),end:c.periods.guardian.end},
    relic:{tag:tx('ui.app.renderSummon.8', {}, '유물'),title:tx('ui.app.renderSummon.9', {}, '유물 소환'),desc:tx('ui.app.renderSummon.10', {}, '많이 소환할수록 높은 등급이 잘 나와요.')}}[banner];
  return `<section class="sm" data-banner="${banner}"${copy.end?` data-period-end="${copy.end}"`:''}>
    ${tabs.length>1?`<div class="tabbar sm-tabs">${tabs.map(([id,name])=>`<button data-banner="${id}" aria-pressed="${banner===id}"><b>${name}</b>${freeToday(id)||id==='season'&&firstFree(id)?'<i class="dot"></i>':''}</button>`).join('')}</div>`:''}
    <div class="sm-stage"><span class="sm-halo" aria-hidden="true"></span>${image(featured,banner!=='relic','sm-figure')}
      <div class="sm-copy"><div class="sm-label"><span class="sm-tag">${copy.tag}</span>${copy.end?countdown(copy.end,'후 교대',at):''}</div><h2>${copy.title}</h2><p>${copy.desc}</p></div>
      <div class="sm-tools"><button class="sm-tool" data-action="rates">${icon('info')}<span>확률</span></button><button class="sm-tool" data-action="history">${icon('clock')}<span>기록</span></button></div>
      ${banner==='relic'?relicTierChip():pityChip()}</div>
    ${banner==='relic'?'':lateStrip()}
    <div class="sm-actions"><button class="secondary sm-one" data-draw="1">${free?`<b>무료 소환</b><small>오늘 1회</small>`:`<b>1회 소환</b>${gem(cost,dreams<cost)}`}</button>${firstFree(banner)?`<button class="primary shine sm-ten sm-first" data-action="first-ten"><b>첫 만남 10회</b><span class="cost first-free">무료</span><small class="sm-perk">SR 이상 1명 확정</small></button>`:`<button class="primary shine sm-ten" data-draw="10"><b>10회 소환</b>${gem(cost*10,dreams<cost*10)}<small class="sm-perk">행운 보너스 10%</small></button>`}</div></section>`;
}
function pityChip(){
  const n=p().pity[banner],max=T.pity[banner],full=n>=max;
  return `<button class="pity-chip ${full?'full':''}" data-action="pity" aria-label="교환 ${n}/${max}"><span class="pity-ring" style="--p:${Math.min(1,n/max).toFixed(3)}">${icon('star')}</span><span><small>${full?'교환할 수 있어요':'교환'}</small><b>${Math.min(n,max)}<em>/${max}</em></b></span></button>`;
}
function relicTierChip(){
  const draws=p().relicDraws,tier=relicTier(draws),from=relicThreshold(tier),to=relicThreshold(tier+1);
  return `<button class="pity-chip" data-action="rates" aria-label="유물 단계 ${tier}"><span class="pity-ring" style="--p:${((draws-from)/(to-from)).toFixed(3)}"><b class="pity-tier">${tier}</b></span><span><small>유물 단계</small><b>${fmt(to-draws)}<em>회 남음</em></b></span></button>`;
}
let pityPick=null;
function pitySheet(){
  const which=banner==='relic'?'normal':banner,n=p().pity[which],max=T.pity[which],c=calendar(now()),end=c.periods[which==='season'?'guardian':'pickup'].end,pool=which==='season'?[c.guardian]:[c.pickup,...heroPool('UR',lateOpen(stageForUnlocks(p()))).filter(id=>id!==c.pickup)];
  if(!pool.includes(pityPick))pityPick=pool[0];const locked=LATE_COMPANIONS.includes(pityPick)&&stageForUnlocks(p())<LATE_UNLOCK_STAGE,full=n>=max&&!locked;
  show(tx('ui.app.pitySheet.1', {}, '교환'),which==='season'?tx('ui.app.pitySheet.2', {}, '수호자 소환'):tx('ui.app.pitySheet.3', {}, '일반 소환'),`<div class="pity-meter" data-period-end="${end}"><span class="pity-ring big" style="--p:${Math.min(1,n/max).toFixed(3)}">${icon('star')}</span><div><b>${n}<em>/${max}</em></b><p>유료 소환 1회마다 1이 쌓여요. ${max}가 되면 원하는 동료 한 명을 데려올 수 있어요. UR이 나와도 줄지 않아요.</p>${countdown(end,'후 교대')}</div></div>
    <div class="pity-pool">${pool.map(id=>`<button class="pity-pick ${pityPick===id?'on':''}" data-pity-pick="${id}" data-rarity="UR">${image(id)}<b>${HERO[id].name}</b>${id===c.pickup&&which==='normal'?'<small>지금 픽업</small>':''}${p().heroes[id].owned?`<small class="have">보유 +${p().heroes[id].enhance}</small>`:''}</button>`).join('')}</div>`,
    `<button class="primary wide shine" data-action="pity-claim" ${full?'':'disabled'}>${locked?`스테이지 ${LATE_UNLOCK_STAGE} 클리어 후 교환할 수 있어요`:full?`${HERO[pityPick].name} 데려오기`:`${max-n}회 더 소환하면 교환할 수 있어요`}</button>`,'pity');
}
function claimPity(){
  const which=banner==='relic'?'normal':banner,result=act('pityClaim',{banner:which,id:pityPick},false);if(!result.ok){toast(result.message);return;}
  render();bonusItems=null;reveal([result.item],{count:1,cost:0});
}
// Relic rates as a step ladder from the current tier: each step lists its four rates, the line from the current node to
// the next fills with this tier's progress, and the last row is the limit the steps approach.
function relicLadder(){
  const draws=p().relicDraws,tier=relicTier(draws),to=relicThreshold(tier+1),fill=Math.min(1,Math.max(0,(draws-relicThreshold(tier))/(to-relicThreshold(tier))));
  const cells=list=>list.map((v,i)=>`<em${i===3?' class="ur"':''}>${pct(v)}</em>`).join('');
  const near=tier>=2*T.relicProbabilityHalf;
  const steps=[0,1,2,3].map(i=>{const t=tier+i;return `<div class="rl-row ${['now','next','later',near?'later last':'later end'][i]}"${i?'':` style="--fill:${fill.toFixed(3)}"`}><span class="rl-step"><i>${t}</i><span><b>${t}단계</b><small>${i===0?'지금':i===1?`${fmt(to-draws)}회 남음`:`누적 ${fmt(relicThreshold(t))}회`}</small></span></span>${cells(relicTierRates(t))}</div>`;}).join('');
  return `<div class="relic-ladder"><div class="rl-row rl-cols"><span></span>${RARITIES.map(r=>`<span>${badge(r)}</span>`).join('')}</div>${steps}${near?`<div class="rl-row max"><span class="rl-step"><i>∞</i><span><b>한계</b></span></span>${cells(relicRatesAt(1))}</div>`:''}</div>`;
}
function rates(){
  const c=calendar(now()),urCount=heroPool('UR',lateOpen(stageForUnlocks(p()))).length;
  const targets=[...(banner==='relic'?ARTIFACTS:HEROES.filter(h=>(!h.hidden||banner==='season'&&h.id===c.guardian)&&(!LATE_COMPANIONS.includes(h.id)||stageForUnlocks(p())>=LATE_UNLOCK_STAGE)))].sort(compareRarity);
  let rows=banner==='relic'?relicLadder():RARITIES.map((r,i)=>`<div class="rate-row"><span>${badge(r)} ${RARITY[r].name}</span><b>${pct1(T.heroRates[i])}</b></div>`).join('');
  if(banner==='season'){const half=pct1(T.heroRates[3]/2),closed=LATE_COMPANIONS.includes(c.guardian)&&stageForUnlocks(p())<LATE_UNLOCK_STAGE;rows+=closed?`<div class="rate-row"><span>UR · ${HERO[c.guardian].name}</span><b>스테이지 ${LATE_UNLOCK_STAGE} 클리어 후</b></div><div class="rate-row"><span>일반 UR ${urCount}종 합계</span><b>${pct(T.heroRates[3])}</b></div>`:`<div class="rate-row"><span>UR · ${HERO[c.guardian].name}</span><b>${half}</b></div><div class="rate-row"><span>일반 UR ${urCount}종 합계</span><b>${half}</b></div>`;}
  if(banner==='normal')rows+=`<div class="rate-row"><span>UR · 픽업 ${HERO[c.pickup].name}</span><b>${pct(T.heroRates[3]*.5+T.heroRates[3]*.5/urCount)}</b></div><div class="rate-row"><span>UR · 나머지 ${urCount-1}종 각각</span><b>${pct(T.heroRates[3]*.5/urCount)}</b></div>`;
  if(banner!=='relic'){
    const open=stageForUnlocks(p())>=LATE_UNLOCK_STAGE;
    rows+=`<div class="rate-head">신규 동료${open?'':` <small>스테이지 ${LATE_UNLOCK_STAGE} 클리어 후 합류</small>`}</div>`+(open?lateNew().map(id=>`<div class="rate-row"><span>${badge(HERO[id].rarity)} ${HERO[id].name}</span><b>${pct(heroChance(id))}</b></div>`).join(''):`<div class="rate-row late-closed"><span>${icon('lock')} ${lateRarityLine()}</span><b>${lateNew().length}명</b></div>`);
  }
  show(tx('ui.app.rates.6', {}, '소환 확률'),banner==='relic'?tx('ui.app.rates.7', {v1: relicTier(p().relicDraws)}, `유물 {v1}단계`):banner==='season'?tx('ui.app.rates.8', {}, '수호자'):tx('ui.app.rates.9', {}, '일반'),`${banner==='relic'?'':`<p class="fineprint" data-period-end="${c.periods[banner==='season'?'guardian':'pickup'].end}">${countdown(c.periods[banner==='season'?'guardian':'pickup'].end,'후 교대')}</p>`}${rows}
    <ul class="notes">${banner==='relic'?`<li>단계는 누적 소환 횟수로 올라요. 10회 중 단계가 오르면 다음 1회부터 적용돼요.</li>`
      :`<li>${banner==='season'?`UR이 나오면 50%는 지금 수호자예요. 수호자는 ${TEMPO.guardianHours}시간마다 바뀌어요.`:`UR이 나오면 50%는 픽업 동료, 나머지 50%는 일반 UR ${urCount}종(픽업 포함) 중 하나예요. 픽업은 ${TEMPO.pickupHours}시간마다 바뀌어요.`}</li><li>교환: 유료 소환 ${T.pity[banner]}회마다 ${josa(banner==='season'?'지금 수호자':`일반 UR ${urCount}종 중 원하는 한 명`,'을/를')} 데려올 수 있어요. 교대해도 이어져요.</li>`}<li>10회 소환마다 10% 확률로 행운의 보너스 10회가 더해져요.</li><li>중복은 강화 재료가 돼요.</li></ul>
    <details class="more"><summary>얻을 수 있는 대상</summary>${targets.map(h=>`<div class="rate-row"><span>${h.name}</span>${badge(h.rarity)}</div>`).join('')}</details>`,`<button class="primary wide" data-action="close">확인</button>`,'rates');
}

// ───────── Garden: greenhouse, dispatch, gift basket ─────────
function renderGarden(){
  return `<section class="gd"><div class="gd-house" data-garden="${gardenTab}">${gardenTabs()}${bedRow()}${bedPanel(bedFocus)}</div>
    <div class="gd-sec" id="dispatch-sec">${dispatchMarkup()}</div>
    <div class="gd-sec basket-sec" id="basket-sec">${basketMarkup()}</div></section>`;
}
// Two gardens: the dream greenhouse and the dawn greenhouse (opens with part two; viewable before, with locked beds).
function gardenTabs(){
  const open=bedOpen('crit',stageForUnlocks(p())),fresh=open&&!GARDENS[1].beds.some(id=>p().beds[id]>0);
  return `<div class="garden-tabs" role="tablist">${GARDENS.map((g,i)=>`<button role="tab" class="gtab" data-garden="${g.id}" aria-selected="${gardenTab===g.id}">${i&&!open?icon('lock'):''}<b>${i?'새벽 온실':'꿈의 온실'}</b>${i&&fresh?'<em class="new">NEW</em>':''}</button>`).join('')}</div>`;
}
function bedRow(){
  const profile=p();
  return `<div class="bed-row">${GARDENS.find(g=>g.id===gardenTab).beds.map(id=>{const u=BED_UI[id],unlocked=bedOpen(id,stageForUnlocks(profile)),lv=profile.beds[id];
    return `<button class="bed ${bedFocus===id?'focus':''} ${unlocked?'':'locked'}" data-bed="${id}" style="--bed-row:${u.row};--bed-stage:${bedStage(id,lv)};--bed-color:${u.color};order:${u.order}" aria-pressed="${bedFocus===id}"><span class="bed-art"></span>${unlocked?`<span class="bed-level">Lv.${lv}</span>`:`<span class="bed-lock">${icon('lock')}</span>`}${bedReady(profile,id)?'<i class="dot"></i>':''}<b class="bed-name">${u.name}</b><small class="bed-sub">${unlocked?`${u.effect} ${u.value(lv)}`:`스테이지 ${T.beds[id].unlock}`}</small></button>`;}).join('')}</div>`;
}
function bedPanel(id){
  const profile=p(),u=BED_UI[id],lv=profile.beds[id],unlocked=bedOpen(id,stageForUnlocks(profile)),cost=bedCost(id,lv),ready=bedReady(profile,id);
  return `<div class="bed-panel" style="--bed-color:${u.color}"><div class="bed-panel-info"><small>${u.effect}</small><b>${unlocked?`${u.value(lv)} ${icon('chevron')} <em>${u.value(lv+1)}</em>`:'잠김'}</b></div>
    <button class="primary bed-grow ${ready?'shine':''}" data-bed-grow="${id}" ${ready?'':'disabled'}>${!unlocked?`${icon('lock')}<b>스테이지 ${T.beds[id].unlock}</b>`:`${icon('drop')}<b>물 주기</b><span class="cost dust">${icon('dust')}<b>${fmt(cost)}</b></span>`}</button></div>`;
}
function refreshGarden(){
  if(screen!=='garden')return;const house=document.querySelector('.gd-house');if(house){house.dataset.garden=gardenTab;house.innerHTML=gardenTabs()+bedRow()+bedPanel(bedFocus);}
  const d=$('dispatch-sec');if(d)d.innerHTML=dispatchMarkup();const b=$('basket-sec');if(b)b.innerHTML=basketMarkup();navDots();
}
function growBed(id){
  const before=bedStage(id,p().beds[id]),result=act('bed',{id},false);if(!result.ok){toast(result.message);return false;}
  const house=document.querySelector('.gd-house');if(house){const tabs=house.querySelector('.garden-tabs');if(tabs)tabs.outerHTML=gardenTabs();const row=house.querySelector('.bed-row');for(const node of row.querySelectorAll('.bed[data-bed]')){const k=node.dataset.bed,u=BED_UI[k],lv=p().beds[k];node.style.setProperty('--bed-stage',bedStage(k,lv));const level=node.querySelector('.bed-level');if(level)level.textContent=`Lv.${lv}`;const sub=node.querySelector('.bed-sub');if(sub&&bedOpen(k,stageForUnlocks(p())))sub.textContent=`${u.effect} ${u.value(lv)}`;const ready=bedReady(p(),k),dot=node.querySelector('.dot');if(ready&&!dot)node.insertAdjacentHTML('beforeend','<i class="dot"></i>');else if(!ready&&dot)dot.remove();}
    const panel=house.querySelector('.bed-panel');if(panel)panel.outerHTML=bedPanel(bedFocus);}
  const art=document.querySelector(`.bed[data-bed="${id}"] .bed-art`);if(!art)return true;
  const c=centerOf(art),stage=bedStage(id,result.level),u=BED_UI[id];art.classList.remove('grow');void art.offsetWidth;art.classList.add('grow');
  floatText(c.x,c.y-30,`Lv.${result.level}`,u.color);
  if(stage>before){burst(c.x,c.y,{count:18,spread:100,size:12,color:u.color});sound.reveal?.(stage>=2);}else burst(c.x,c.y-10,{count:5,spread:40,size:8,color:u.color});
  return true;
}
function dispatchMarkup(){
  const profile=p(),count=openDispatchSlots(profile),ready=profile.dispatches.filter(x=>x.end<=now()).length;
  const tiles=Array.from({length:4},(_,slot)=>{const x=profile.dispatches.find(y=>y.slot===slot);
    if(slot>=count)return `<button class="slot locked" disabled>${icon('lock')}<small>스테이지 ${DISPATCH_UNLOCK_STAGES[slot]}</small></button>`;
    if(!x)return `<button class="slot empty" data-dispatch-slot="${slot}">${icon('plus')}<small>보내기</small></button>`;
    const done=x.end<=now(),ratio=Math.min(1,(now()-x.start)/(x.end-x.start));
    return `<button class="slot ${done?'ready':'running'}" data-dispatch-slot="${slot}" data-rarity="${HERO[x.hero].rarity}"><span class="slot-ring" style="--p:${ratio.toFixed(3)}">${image(x.hero)}</span><small ${done?'':`data-countdown="${x.end}"`}>${done?'받기!':timerText(x.end)}</small></button>`;}).join('');
  return `<div class="sec-head"><h3>파견</h3><span class="sec-sub">${count}/4</span><span class="grow"></span>${ready>1?'<button class="chip-btn gold" data-action="claim-all">모두 받기</button>':''}<button class="info-btn" data-action="dispatch-info" aria-label="파견 안내">${icon('info')}</button></div><div class="slot-row">${tiles}</div>`;
}
function dispatchInfo(){
  show(tx('ui.app.dispatchInfo.1', {}, '파견'),tx('ui.app.dispatchInfo.2', {}, '정원'),`<ul class="notes"><li>동료 한 명을 ${T.dispatchHours}시간 동안 보내 별가루와 꿈의결정을 모아요. 앱을 닫아도 시간은 흘러요.</li><li>보상은 출발할 때의 전투력과 클리어한 스테이지 수로 정해져요. 지금 보너스 +${Math.round(levelOf(p().cleared)*T.dispatchStageStep*100)}%.</li>${stardustBonus(p().beds,stageForUnlocks(p()))>0?`<li>별똥별 가속으로 받을 때 별가루가 +${Math.round(stardustBonus(p().beds,stageForUnlocks(p()))*100)}% 늘어요.</li>`:''}<li>파견 중인 동료도 편성과 전투에 그대로 쓸 수 있어요.</li><li>슬롯은 스테이지 ${DISPATCH_UNLOCK_STAGES.join('·')}을 클리어하면 하나씩 열려요.</li></ul>`,`<button class="primary wide" data-action="close">확인</button>`,'info');
}
function dispatchTap(slot){
  const x=p().dispatches.find(y=>y.slot===slot);if(!x){chooseDispatch(slot);return;}
  if(x.end>now()){toast(tx('ui.app.dispatchTap.1', {v1: HERO[x.hero].name, v2: timerText(x.end), v3: fmt(dispatchDust(x.dust||0,p().beds,stageForUnlocks(p()))), v4: fmt(x.reward)}, `{v1} · {v2} 후 귀환 · 별가루 {v3} · 꿈의결정 {v4}`));return;}
  claimDispatches([slot]);
}
function claimDispatches(slots){
  let dust=0,dreams=0;const heroes=[],points=slots.map(s=>{const n=document.querySelector(`[data-dispatch-slot="${s}"]`);return n?centerOf(n):null;});
  for(const slot of slots){const hero=p().dispatches.find(x=>x.slot===slot)?.hero,r=act('claimDispatch',{slot},false);if(!r.ok){toast(r.message);break;}dust+=r.dust||0;dreams+=r.reward;if(hero)heroes.push(hero);}
  points.forEach(c=>{if(c)burst(c.x,c.y,{count:10,spread:60,size:9,color:'#ffe39a'});});
  refreshGarden();
  if(heroes.length)dispatchReceipt(heroes,dust,dreams);
}
// What came back: the returning companions and the total haul, counted up once (static under reduced motion).
function dispatchReceipt(heroes,dust,dreams){
  const tile=(kind,name,n)=>`<div class="dr-gain ${kind}">${icon(kind==='dust'?'dust':'gem')}<b data-count="${n}">+${fmt(n)}</b><small>${name}</small></div>`;
  show(tx('ui.app.dispatchReceipt.1', {}, '파견 귀환'),tx('ui.app.dispatchReceipt.2', {}, '정원'),`<div class="dispatch-receipt"><div class="dr-heroes">${heroes.map(id=>`<span class="dr-hero">${portrait(id)}<small>${HERO[id].name}</small></span>`).join('')}</div><div class="dr-gains">${dust?tile('dust','별가루',dust):''}${tile('gem','꿈의결정',dreams)}</div></div>`,`<button class="primary wide" data-action="close">확인</button>`,'dispatch-receipt');
  if(motionOff())return;
  const nodes=[...document.querySelectorAll('#sheet .dr-gain b[data-count]')],start=performance.now(),length=700;
  const tick=at=>{const k=Math.min(1,(at-start)/length),e=1-(1-k)**3;for(const b of nodes)if(b.isConnected)b.textContent=`+${fmt(Math.round(Number(b.dataset.count)*e))}`;if(k<1&&nodes.some(b=>b.isConnected))requestAnimationFrame(tick);};
  requestAnimationFrame(tick);
}
function chooseDispatch(slot){
  const free=available(p()).filter(id=>!away(p(),id)),few=false;
  show(tx('ui.app.chooseDispatch.1', {}, '파견 보내기'),tx('ui.app.chooseDispatch.2', {v1: T.dispatchHours}, `{v1}시간`),`${few?`<p class="empty">전투에 남을 동료 ${TEAM_SIZE}명이 필요해요. 동료를 더 모으면 보낼 수 있어요.</p>`:''}<div class="choose-list">${free.sort((a,b)=>combatPower(b,p().heroes[b],p().beds)-combatPower(a,p().heroes[a],p().beds)).map(id=>`<button class="choose-row" data-send="${id}" data-slot="${slot}" ${few?'disabled':''}>${portrait(id)}<div><strong>${HERO[id].name}${badge(HERO[id].rarity)}</strong><small>전투력 ${cpOf(id)}${p().deck.includes(id)?' · 편성 중':''}</small></div>${dispatchGain(boosted(dispatchReward(combatPower(id,p().heroes[id],p().beds),p().cleared)))}</button>`).join('')}</div>`,'','dispatch',slot);
}
const boosted=r=>({...r,dust:dispatchDust(r.dust,p().beds,p().cleared)});
const hm=ms=>{const m=Math.max(0,Math.ceil(ms/60000));return m>=60?tx('ui.app.hm.1', {v1: Math.floor(m/60), v2: m%60}, `{v1}시간 {v2}분`):tx('ui.app.hm.2', {m}, `{m}분`);};
function basketMarkup(){
  const st=basketState(p(),now());
  return `<div class="basket"><span class="basket-art">${giftArt(GIFT_IDS[st.next])}</span><div class="basket-info"><b>선물 바구니</b><small>${st.full?'가득 찼어요. 받아야 다음 선물이 자라요':`다음 선물까지 ${hm(st.nextIn)}`}</small>
    <div class="basket-slots">${Array.from({length:T.basketMax},(_,i)=>`<span class="${i<st.ready?'on':''}">${i<st.ready?giftArt(GIFT_IDS[(st.next+i)%GIFT_IDS.length],'inline'):''}</span>`).join('')}</div></div>
    <button class="${st.ready?'primary shine':'secondary'}" data-action="basket" ${st.ready?'':'disabled'}>받기</button></div>
    <div class="gift-stock">${GIFT_IDS.map(g=>`<span>${giftArt(g,'inline')}<b>${p().gifts[g]}</b></span>`).join('')}<button class="link" data-action="go-home-gift">파트너에게 주기 ${icon('chevron')}</button></div>`;
}
function claimBasket(button){
  const c=button?centerOf(button):{x:innerWidth/2,y:innerHeight/2},result=act('basket',{},false);if(!result.ok){toast(result.message);return;}
  result.gifts.forEach((g,i)=>setTimeout(()=>{burst(c.x-40+i*40,c.y-10,{count:8,spread:50,size:9,color:GIFTS[g].color});floatText(c.x-40+i*40,c.y-30,`${GIFTS[g].name} +1`,GIFTS[g].color);},i*160));
  refreshGarden();
}

// ───────── Daily missions ─────────
function daily(){
  const d=todayDaily(),left=DAILY_MISSIONS.filter(m=>missionDone(d,m.id)&&!d.claimed.includes(m.id)).length;
  show(tx('ui.app.daily.1', {}, '일일 임무'),tx('ui.app.daily.2', {}, '매일 00:00 (UTC+9) 초기화'),`${DAILY_MISSIONS.map(m=>{const done=missionDone(d,m.id),claimed=d.claimed.includes(m.id),progress=m.goal?`${Math.min(m.goal,d.merges)}/${m.goal}`:done?'1/1':'0/1';
      return `<div class="mission ${claimed?'claimed':done?'ready':''}"><span class="mission-check">${claimed?icon('check'):''}</span><div><strong>${m.name}</strong><small>${progress}</small></div>${gem(m.reward)}<button class="${done&&!claimed?'primary':'secondary'}" data-daily="${m.id}" ${!done||claimed?'disabled':''}>${claimed?'완료':done?'받기':'진행'}</button></div>`;}).join('')}
    <div class="mission bonus ${d.claimed.length===DAILY_MISSIONS.length?'claimed':''}"><span class="mission-check">${d.claimed.length===DAILY_MISSIONS.length?icon('check'):icon('star')}</span><div><strong>모두 완료 보너스</strong><small>${d.claimed.length}/${DAILY_MISSIONS.length}</small></div>${gem(T.dailyBonus)}</div>${requestRows()}`,
    left>1?`<button class="primary wide" data-action="daily-all">모두 받기</button>`:`<button class="secondary wide" data-action="close">닫기</button>`,'daily');
}
function claimDaily(ids){let total=0;for(const id of ids){const r=act('daily',{id},false);if(r.ok)total+=r.reward;}if(total)toast(tx('ui.app.claimDaily.1', {total}, `꿈의결정 +{total}`));refreshLobby();daily();}

// ───────── Star library ─────────
const libraryArt=id=>window.__LIBRARY_MEDIA__?.[id]||LIBRARY_ART[id];
// Keep the viewer's badges independent of the profile and its backups.
const paintingKey=SAVE_KEY+'.paintings-seen'+(p().trial?'.trial':'');
const seenPaintings=new Set();
try{
  const seen=JSON.parse(localStorage.getItem(paintingKey));
  if(Array.isArray(seen))for(const k of CONSTELLATIONS)if(seen.includes(k.id))seenPaintings.add(k.id);
}catch{}
function markPaintingSeen(id){
  if(seenPaintings.has(id))return;
  seenPaintings.add(id);
  try{localStorage.setItem(paintingKey,JSON.stringify([...seenPaintings]));}catch{}
  if(screen==='home')refreshLobby();else navDots();
}
function litStars(){const l=p().study.library;return CONSTELLATIONS.slice(0,l.index).reduce((n,c)=>n+c.stars.length,0)+(l.index<CONSTELLATIONS.length?l.stars:0);}
const libraryDot=()=>p().study.library.unlocked.some(id=>!seenPaintings.has(id));

// A constellation: faint dust behind, guide lines that warm to gold as both ends light, and stars that are drawn as light
// (a soft halo, a four-point glint and a white core that twinkle at their own pace). The next star waits in a turning ring.
const SKY_DUST=Array.from({length:30},(_,i)=>`<circle cx="${((i*37.7+13)%100).toFixed(1)}" cy="${((i*61.3+7)%100).toFixed(1)}" r="${(.22+(i%3)*.13).toFixed(2)}" opacity="${(.14+(i%4)*.07).toFixed(2)}"/>`).join('');
function skyMarkup(c,lit,{fit='meet',cls='sky'}={}){
  const on=i=>i<lit,fresh=typeof justLit!=='undefined'&&justLit;
  const line=([a,b])=>{const at=`x1="${c.stars[a][0]}" y1="${c.stars[a][1]}" x2="${c.stars[b][0]}" y2="${c.stars[b][1]}"`;return on(a)&&on(b)?`<line class="ln-glow" ${at}/><line class="ln on" ${at}/>`:`<line class="ln" ${at}/>`;};
  const star=([x,y],i)=>`<g class="star-dot ${on(i)?'on':i===lit?'next':''} ${fresh&&i===lit-1?'just':''}" transform="translate(${x} ${y})" style="--d:${((i*.53)%2.4).toFixed(2)}s">${on(i)
    ?'<circle class="halo" r="9.5"/><path class="spike" d="M0-7L.55-.55 7 0 .55.55 0 7-.55.55-7 0-.55-.55z"/><circle class="core" r="1.6"/>'
    :i===lit?'<circle class="ring" r="3.1"/><circle class="core" r=".9"/>':'<circle class="core" r=".95"/>'}</g>`;
  return `<svg class="${cls}" viewBox="0 0 100 100" preserveAspectRatio="xMidYMid ${fit}" role="img" aria-label="${c.name} · 별 ${lit}/${c.stars.length}">
    <defs><radialGradient id="sky-halo"><stop offset="0" stop-color="#fffbe8" stop-opacity=".95"/><stop offset=".2" stop-color="#ffe08a" stop-opacity=".7"/><stop offset=".5" stop-color="#ffb04a" stop-opacity=".22"/><stop offset="1" stop-color="#ff9a3a" stop-opacity="0"/></radialGradient></defs>
    <g class="sky-dust">${SKY_DUST}</g>${c.lines.map(line).join('')}${c.stars.map(star).join('')}</svg>`;
}
// galleryAt: the card in view (null follows the constellation being earned, or a painting finished since the last visit).
// A finished painting hangs by itself. Walking into the gallery shows it once, in place: the stars dissolve into the
// painting and the seal stamps in. That visit is the viewing, so nothing is left to press and the dots go out.
let galleryAt=null;
const freshPainting=id=>p().study.library.unlocked.includes(id)&&!seenPaintings.has(id);
const galleryFocus=()=>{const i=CONSTELLATIONS.findLastIndex(k=>freshPainting(k.id));return i>=0?i:Math.min(p().study.library.index,CONSTELLATIONS.length-1);};
function cardState(k,i){const l=p().study.library;return l.unlocked.includes(k.id)?'open':i===l.index?'current':'veiled';}
function galleryCard(k,i,at){
  const l=p().study.library,state=cardState(k,i),total=k.stars.length,src=state==='open'?libraryArt(k.id):'',fresh=freshPainting(k.id);
  const stage=state==='open'?`<img class="gal-bg" src="${src}" alt="" aria-hidden="true" draggable="false"><span class="gal-art" style="--ratio:${k.ratio}"><img src="${src}" alt="" draggable="false"></span>${fresh?skyMarkup(k,total,{cls:'sky art-sky'}):''}<span class="gal-seal" aria-hidden="true">${icon('check')}<small>완성</small></span>`
    :state==='current'?`${skyMarkup(k,l.stars,{cls:'sky gal-sky'})}<span class="gal-count-big" aria-hidden="true"><b>${l.stars}</b><em>/${total}</em></span>`
    :`<span class="gal-veil" aria-hidden="true">${icon('lock')}</span>`;
  const foot=state==='open'?`<p class="gal-line">“${escapeText(k.line)}”</p>`
    :state==='current'?`<span class="gal-pips" aria-hidden="true">${k.stars.map((_,j)=>`<i class="${j<l.stars?'on':''}"></i>`).join('')}</span><p class="gal-hint">스테이지를 이기면 별이 하나 켜져요</p>`
    :`<p class="gal-hint">앞의 별자리를 완성하면 열려요</p>`;
  const label=state==='open'?tx('ui.app.galleryCard.4', {v1: k.title}, `{v1} · 크게 보기`):state==='current'?tx('ui.app.galleryCard.5', {v1: k.name, v2: l.stars, total}, `{v1} · 별 {v2}/{total}`):tx('ui.app.galleryCard.6', {v1: i+1}, `{v1}번째 그림 · 잠김`);
  return `<button class="gal-card ${state} ${fresh?'fresh':''} ${i===at?'on':''}" data-gallery-card="${i}" aria-label="${label}">
    <span class="gal-stage">${stage}</span>
    <span class="gal-plate"><small class="gal-no">No.${i+1}${state==='open'?` · ${k.name}`:''}</small><b class="gal-title">${state==='open'?k.title:state==='current'?k.name:'???'}</b>${foot}</span></button>`;
}
function galleryPager(at){
  const l=p().study.library;
  return `<div class="gal-pager" role="tablist" aria-label="별자리">${CONSTELLATIONS.map((k,i)=>{const state=cardState(k,i);
    return `<button class="gal-dot ${state}" data-gallery-go="${i}" role="tab" aria-selected="${i===at}" aria-label="${state==='veiled'?`${i+1}번째 그림`:k.name}" style="--p:${state==='open'?1:state==='current'?(l.stars/k.stars.length).toFixed(3):0}">${state==='open'?icon('star'):state==='current'?'<i></i>':''}</button>`;}).join('')}</div>`;
}
// The album keeps one tile size for every painting, the same as the memory tiles beside it.
function artGrid(){
  const l=p().study.library;
  return `<div class="mem-grid art-grid">${CONSTELLATIONS.map((k,i)=>{const open=l.unlocked.includes(k.id);
    return `<button class="mem-tile art-tile ${open?'open':''}" ${open?`data-library-art="${k.id}"`:'disabled'} aria-label="${open?k.title:`${i+1}번째 그림 · 잠김`}">${open?`<img class="gal-bg" src="${libraryArt(k.id)}" alt="" aria-hidden="true" draggable="false" loading="lazy"><img class="art-fit" src="${libraryArt(k.id)}" alt="" draggable="false" loading="lazy">`:`<span class="art-lock">${icon(i===l.index?'star':'lock')}</span>`}<span class="mem-cap">${open?`<b>${k.name}</b>`:`<b>No.${i+1}</b>`}</span></button>`;}).join('')}</div>`;
}
function renderLibrary(){
  const l=p().study.library,n=CONSTELLATIONS.length,at=galleryAt??galleryFocus();galleryAt=at;
  const cards=CONSTELLATIONS.map((k,i)=>galleryCard(k,i,at)).join('');
  return `<section class="lib gallery"><div class="lib-top"><button class="icon-button lib-back" data-nav="home" aria-label="홈으로">${icon('chevron')}</button><h2>별의 회랑</h2></div>
    <div class="gal-head"><span class="gal-tally"><b>${l.unlocked.length}</b><em>/${n}</em><small>그림</small></span><span class="gal-tally stars">${icon('star')}<b>${litStars()}</b><em>/${LIBRARY_STARS}</em></span></div>
    <div class="gal" data-at="${at}"><div class="gal-track">${cards}</div></div>${galleryPager(at)}</section>`;
}
// Cards snap in a horizontal scroller; the pager and the centred card follow the scroll. A tap on a side card brings it
// to the centre first; a tap on the centred card opens its finished painting.
function galleryCenter(g,i,smooth){const c=g.querySelectorAll('.gal-card')[i];if(!c)return;g.scrollTo({left:c.offsetLeft-(g.clientWidth-c.offsetWidth)/2,behavior:smooth&&!motionOff()?'smooth':'auto'});}
function gallerySync(i){
  galleryAt=i;document.querySelectorAll('.gal-card').forEach((c,j)=>c.classList.toggle('on',j===i));
  document.querySelectorAll('.gal-dot').forEach((d,j)=>d.setAttribute('aria-selected',String(j===i)));
}
function mountGallery(){
  const g=document.querySelector('.gal');if(!g)return;galleryCenter(g,Number(g.dataset.at),false);
  const seal=g.querySelector('.gal-card.on.fresh .gal-seal');
  if(seal&&!motionOff())setTimeout(()=>{if(!seal.isConnected)return;const c=centerOf(seal);burst(c.x,c.y,{count:16,spread:90,size:12,color:'#ffe08a'});},1750);
  for(const k of CONSTELLATIONS)if(freshPainting(k.id))markPaintingSeen(k.id);
  let frame=0;g.addEventListener('scroll',()=>{cancelAnimationFrame(frame);frame=requestAnimationFrame(()=>{
    const mid=g.scrollLeft+g.clientWidth/2,cards=[...g.querySelectorAll('.gal-card')];let best=0,gap=Infinity;
    cards.forEach((c,j)=>{const d=Math.abs(c.offsetLeft+c.offsetWidth/2-mid);if(d<gap){gap=d;best=j;}});if(best!==galleryAt)gallerySync(best);});},{passive:true});
}
function galleryTap(i){
  const g=document.querySelector('.gal');if(!g)return;
  if(i!==galleryAt){gallerySync(i);galleryCenter(g,i,true);return;}
  const k=CONSTELLATIONS[i],state=cardState(k,i);if(state==='open')artSheet(k.id);
}
// A finished constellation: its lit stars hold over the painting and dissolve into it, the seal stamps in and the
// gallery tally gains its piece.
function artSheet(id,fresh=!seenPaintings.has(id)){
  const i=CONSTELLATIONS.findIndex(k=>k.id===id),k=CONSTELLATIONS[i],next=CONSTELLATIONS[i+1];if(!k||!p().study.library.unlocked.includes(id))return;
  markPaintingSeen(id);
  const l=p().study.library,n=CONSTELLATIONS.length,count=l.unlocked.length;
  const tally=fresh?`<div class="art-tally" aria-label="그림 ${count}/${n}"><span class="art-seal" aria-hidden="true">${icon('check')}<small>완성</small></span><span class="art-bars">${CONSTELLATIONS.map(c=>`<i class="${c.id===id?'new':l.unlocked.includes(c.id)?'on':''}"></i>`).join('')}</span><b>${count}<em>/${n}</em></b></div>`:'';
  show(k.title,tx('ui.app.artSheet.2', {v1: i+1, v2: k.name, v3: fresh?tx('ui.app.artSheet.5', {}, ' 완성!'):''}, `No.{v1} · {v2}{v3}`),`<figure class="art-reveal ${fresh?'fresh':''}" style="--ratio:${k.ratio}"><span class="art-frame"><img src="${libraryArt(k.id)}" alt="${k.title}" draggable="false">${fresh?skyMarkup(k,k.stars.length,{cls:'sky art-sky'}):''}</span><figcaption>“${escapeText(k.line)}”<small>— 루미</small></figcaption></figure>${tally}${fresh?`<p class="art-next">${next?`다음은 <b>${next.name}</b>예요.`:'일곱 그림이 모두 걸렸어요. 고마워, 형아!'}</p>`:''}`,
    `<button class="primary wide" data-action="close">닫기</button>`,'library-art',id);
  if(fresh&&!motionOff()){const frame=document.querySelector('#sheet .art-frame');if(frame){const c=centerOf(frame);setTimeout(()=>burst(c.x,c.y,{count:30,spread:160,size:14,duration:1200,color:'#ffe08a'}),900);}
    const seal=document.querySelector('#sheet .art-seal');if(seal)setTimeout(()=>{if(!seal.isConnected)return;const c=centerOf(seal);burst(c.x,c.y,{count:12,spread:60,size:10,color:'#fff1c4'});},1750);}
}

// ───────── Tutorial coach, sprout steps, unlocks and event popup ─────────
// Rumi guides the player over the real controls, even before he joins the roster.
const GUIDE='rumi',coach=createCoach({onSkip:()=>skipAsk()});
document.querySelector('.coach .coach-skip').textContent=tx('ui.app.GUIDE.1', {}, '튜토리얼 건너뛰기');
let coachHold=false,tutorialRun=false,tutorialMark=null,castAt=0,dodgeDone=false,dodgeFrom=-1,dodgeTo=-1,movedOnce=false,holdTipDone=false,rewardTipDone=false,tipStep=null;
const qs=s=>document.querySelector(s);
const guideFace=()=>`<span class="coach-art">${image(GUIDE)}</span>`;
function guide(id,target,line,opts={}){
  if(coach.id===id&&!opts.force)return;
  coach.show({id,target,line,name:tx('ui.app.guide.1', {}, '대현자 ')+HERO[GUIDE].name,face:guideFace(),skippable:false,...opts});
  if(telemetry){
    const step=tutorialStepForGuide(id);
    if(step)telemetry.tutorial(step,'shown');
  }
}
function ftueDone(step){if(!p().ftue.done.includes(step)&&act('ftue',{done:step},false).ok)telemetry?.tutorial(step,'completed');}
// Skipping is one decision for the whole tutorial: the first-session steps, the tips and every feature tour (opened or
// not). Unlock news still arrives, so a skipping player still learns what has opened. One confirmation guards a stray tap.
const tutorialLeft=()=>{const f=p().ftue;return !!f&&!f.legacy&&!f.skipped&&(!!FW.ftueNext(p())||FW.TOUR_IDS.some(id=>!f.tours.includes(id)));};
function skipAsk(){
  coach.hide();coachHold=false;if(!tutorialLeft()){tipStep=null;return;}
  show(tx('ui.app.skipAsk.1', {}, '튜토리얼을 건너뛸까요?'),tx('ui.app.skipAsk.2', {}, '루미의 안내'),`<div class="news"><span class="news-face">${image(GUIDE)}</span><p class="news-line">전투 연습이랑 기능 둘러보기를 모두 끌게. 새 기능이 열리면 소식은 계속 알려 줄게, 형아!</p></div><ul class="notes"><li>첫 만남 10회 소환은 소환 화면에 그대로 남아요.</li><li>자동 전투를 켜고, 새 동료를 만났다면 자동 편성으로 맞춰요.</li></ul>`,
    `<div class="dialog-buttons"><button class="secondary" data-action="close">계속 배우기</button><button class="primary" data-action="tutorial-skip">건너뛰기</button></div>`,'skip');
}
function skipTutorial(){
  const step=FW.ftueNext(p());
  if(!act('ftue',{skip:true},false).ok)return;telemetry?.tutorial('all','skipped');tipStep=null;returnTip=false;tour=null;coach.hide();coachHold=false;
  if(!p().settings.auto)act('setting',{id:'auto',value:true},false);
  if(tutorialRun){tutorialRun=false;const b=qs('.toggle-auto');if(b){b.querySelector('b').textContent='ON';b.setAttribute('aria-pressed','true');}}
  // The first ten already brought new companions: put them in the team, as the skipped formation step would have.
  if(step==='formation'&&!p().active)act('deck',{ids:AT.autoDeck(p())},false);
  if(modal==='skip')close();
  toast(p().firstTen?tx('ui.app.skipTutorial.1', {}, '튜토리얼을 건너뛰었어요.'):tx('ui.app.skipTutorial.2', {}, '튜토리얼을 건너뛰었어요. 첫 만남 10회 소환은 그대로 남아 있어요.'));
  if(!run)render();
}
// The cells of a mergeable pair, nearest first, so the drag hint is short.
function mergePair(){
  if(!run)return null;let best=null;
  for(let a=0;a<25;a++)for(let b=0;b<25;b++){if(a===b||!E.canMerge(run.board[a],run.board[b],run))continue;const pa=E.cellPoint(a),pb=E.cellPoint(b),d=Math.hypot(pa.x-pb.x,pa.y-pb.y);if(!best||d<best.d)best={from:a,to:b,d};}
  return best;
}
// A unit and the nearest open cell beside it, for the "you can move" hint.
function movePair(){
  if(!run)return null;let best=null;
  for(let a=0;a<25;a++){const u=run.board[a];if(!u||E.charging(run,u))continue;for(let b=0;b<25;b++){if(run.board[b]||E.closedCell(run,b))continue;const pa=E.cellPoint(a),pb=E.cellPoint(b),d=Math.hypot(pa.x-pb.x,pa.y-pb.y);if(!best||d<best.d)best={from:a,to:b,d};}}
  return best;
}
const cellScreen=i=>{const c=$('arena');if(!c)return null;const r=c.getBoundingClientRect(),q=E.cellPoint(i);return {x:r.left+q.x*r.width/720,y:r.top+q.y*r.height/780};};
function cellsRect(a,b){
  const c=$('arena');if(!c)return null;const r=c.getBoundingClientRect(),k=r.width/720,half=E.BOARD.cell/2*k,A=cellScreen(a),B=cellScreen(b);
  const left=Math.min(A.x,B.x)-half,top=Math.min(A.y,B.y)-half,right=Math.max(A.x,B.x)+half,bottom=Math.max(A.y,B.y)+half;
  return {left,top,right,bottom,width:right-left,height:bottom-top};
}
function castTarget(){
  if(!run)return null;const alive=run.enemies.some(e=>e.hp>0);if(!alive)return null;
  const ready=run.deck.filter(id=>E.bestUnit(run,id)&&run.gauge>=E.skillCost(run,id)&&run.gold>=E.skillGoldCost(id)&&!E.castLock(run,id));
  return ready.includes(GUIDE)?GUIDE:ready.find(id=>['starfall','flurry','freeze'].includes(HERO[id].skill.type))||ready[0]||null;
}
function dodgeCoach(){
  const showing=coach.id==='dodge';
  if(!tutorialRun||!run||screen!=='battle'||modal||!['combat','intermission'].includes(run.phase)){
    if(showing){dodgeDone=true;coach.hide();}coachHold=false;return false;
  }
  if(dodgeDone||!p().ftue.done.includes('merge')||coach.active&&!showing)return false;
  const t=run.telegraph,cells=t&&['seal','storm','stun1','thunder','judgement'].includes(t.pattern)?t.cells:[];
  const lit=cells.find(i=>{const u=run.board[i];return u&&!u.cursed&&!E.charging(run,u)&&!(t.pattern==='judgement'?E.invincible(run,i):E.immune(run,i));});
  if(lit===undefined){if(showing){dodgeDone=true;coachHold=false;coach.hide();}return false;}
  const order=[17,12,16,18,11,13,7,6,8,21,23,2,10,14,20,24,1,3,5,9,15,19,0,4,22];
  const safe=order.filter(i=>!run.board[i]&&!E.closedCell(run,i)&&!cells.includes(i)).sort((a,b)=>
    (Math.abs(a%5-lit%5)+Math.abs(Math.floor(a/5)-Math.floor(lit/5)))-(Math.abs(b%5-lit%5)+Math.abs(Math.floor(b/5)-Math.floor(lit/5))))[0];
  if(safe===undefined){if(showing){dodgeDone=true;coachHold=false;coach.hide();}return false;}
  const changed=lit!==dodgeFrom||safe!==dodgeTo;dodgeFrom=lit;dodgeTo=safe;
  coachHold=true;guide('dodge',()=>cellsRect(dodgeFrom,dodgeTo),tx('ui.app.dodgeCoach.1', {}, '빨간 칸은 보스가 곧 내려칠 자리야! 그 위의 동료를 안전한 칸으로 끌어 줘, 형아!'),{force:showing&&changed,drag:{from:()=>cellScreen(dodgeFrom),to:()=>cellScreen(dodgeTo)}});return true;
}
// The battle half of the tutorial (stage 1): summon, merge, move, one ultimate, the long press, then hand over to auto.
// The first blessing sheet of the run gets one line too.
function battleCoach(step){
  if(!tutorialRun||!run||screen!=='battle'){coachHold=false;if(coach.active&&!modal)coach.hide();return;}
  if(modal){coachHold=false;return;}
  const st=run.stats;
  if(step==='summon'){
    if(tutorialMark&&st.summons>tutorialMark.summons){ftueDone('summon');tutorialMark={...st};return;}
    coachHold=true;guide('summon',()=>qs('[data-action="summon-battle"]'),tx('ui.app.battleCoach.1', {}, '동료가 많을수록 든든하지! 동료 소환을 눌러 봐, 형아.'));return;
  }
  if(step==='merge'){
    if(st.merges>(tutorialMark?.merges||0)){ftueDone('merge');tutorialMark={...run.stats};coachHold=false;coach.hide();selected=-1;updateUnit();return;}
    const pair=mergePair();coachHold=true;
    if(!pair){guide('merge-more',()=>qs('[data-action="summon-battle"]'),tx('ui.app.battleCoach.2', {}, '한 번 더 불러 볼까? 똑같은 동료 둘이 모이면 하나로 합칠 수 있어.'));return;}
    guide('merge:'+pair.from+':'+pair.to,()=>cellsRect(pair.from,pair.to),tx('ui.app.battleCoach.3', {}, '똑같은 동료끼리 끌어다 겹치면 합성! 별이 하나 늘면서 훨씬 세져. (빠밤)'),{drag:{from:()=>cellScreen(pair.from),to:()=>cellScreen(pair.to)}});return;
  }
  if(step==='cast'){
    if(st.skills>(tutorialMark?.skills||0)){ftueDone('cast');castAt=performance.now();coachHold=false;coach.hide();return;}
    const id=castTarget();
    if(!id){
      // While the starlight fills: show once that a companion can be dragged to an empty cell.
      const m=!movedOnce&&['combat','intermission'].includes(run.phase)&&movePair();
      if(m){coachHold=true;guide('move:'+m.from+':'+m.to,()=>cellsRect(m.from,m.to),tx('ui.app.battleCoach.4', {}, '동료는 빈 칸으로 끌어서 옮길 수도 있어. 적이 지나가는 길에 가까울수록 더 잘 맞혀!'),{drag:{from:()=>cellScreen(m.from),to:()=>cellScreen(m.to)}});return;}
      coachHold=false;if(coach.active)coach.hide();return;
    }
    coachHold=true;guide('cast:'+id,()=>qs(`[data-skill="${id}"]`),tx('ui.app.battleCoach.5', {}, '별빛이 가득 찼어! 반짝이는 동료 얼굴을 누르면 필살기가 나가. 지금이야, 형아!'));return;
  }
  if(step==='auto'){
    if(p().settings.auto){ftueDone('auto');coachHold=false;coach.hide();return;}
    if(performance.now()-castAt<2200){coachHold=false;return;}
    coachHold=true;
    if(!holdTipDone){guide('hold',()=>qs('.skills'),tx('ui.app.battleCoach.6', {}, '어떤 필살기인지 궁금하면 동료 얼굴을 꾹 눌러 봐. 무슨 마법인지 바로 보여 줄게!'),{hand:false,next:{label:tx('ui.app.battleCoach.7', {}, '알겠어'),onNext:()=>{holdTipDone=true;coachTick();}}});return;}
    guide('auto',()=>qs('.toggle-auto'),tx('ui.app.battleCoach.8', {}, '역시 형아야! (에헤헤) 이제 자동을 켜 볼까? 소환·합성·필살기는 알아서 하고, 자리 옮기기만 형아 몫이야.'));
  }
}
// After the first session: the full shooting-star jar, the fullscreen button, then the sprout steps. Each tip waits
// for its own control; opening a sheet or leaving home ends the chain.
function tutorialTips(){
  if(screen!=='home'||modal){tipStep=null;coach.hide();return;}
  if(tipStep==='stars'){
    if(idleReward(p(),now())<1){tipStep='full';return tutorialTips();}
    guide('tip-stars',()=>qs('#idle-claim'),tx('ui.app.tutorialTips.1', {}, '저기 별똥별 항아리 보여? 형아가 쉬는 동안에도 별가루가 모여. 지금 가득 찼으니까 눌러서 받아 봐!'));return;
  }
  if(tipStep==='full'){
    const b=$('fullscreen-button');
    if(!b||b.hidden||document.fullscreenElement){tipStep='sprout';return tutorialTips();}
    guide('tip-full',()=>b,tx('ui.app.tutorialTips.2', {}, '화면을 크게 쓰고 싶을 땐 여기! 전체화면으로 바꿀 수 있어.'),{hand:false,next:{label:tx('ui.app.tutorialTips.3', {}, '좋아'),onNext:()=>{tipStep='sprout';tutorialTips();}}});return;
  }
  if(tipStep==='sprout'){
    if(!qs('.lb-sprout')){tipStep=null;coach.hide();return;}
    guide('next',()=>qs('.lb-sprout'),SPROUT_TIP);
  }
}
document.addEventListener('fullscreenchange',()=>{if(tipStep==='full'){tipStep='sprout';setTimeout(tutorialTips,300);}});
// One place decides which coach mark (if any) belongs on screen. Called after renders, sheet changes and in battle.
function coachTick(){
  // A save that cannot be written (broken, or changed in another window) cannot record a step; showing one would loop.
  if(store.broken||store.conflict){coachHold=false;if(coach.active)coach.hide();return;}
  const step=FW.ftueNext(p());
  if(modal==='skip'){coachHold=false;if(coach.active)coach.hide();return;}
  if(dodgeCoach())return;
  if(tutorialRun&&screen==='battle'&&modal==='reward'&&!rewardTipDone){coachHold=false;guide('reward',()=>qs('#sheet .reward-options'),tx('ui.app.coachTick.1', {}, '웨이브를 넘길 때마다 축복 셋 중 하나를 고를 수 있어. 지금 판에 제일 도움이 될 걸로 골라 봐!'));return;}
  if(coach.id==='reward'){rewardTipDone=true;coach.hide();}
  if(!step&&draftCoach())return;
  if(tipStep){if(step||modal||screen!=='home'){tipStep=null;coach.hide();}return;}
  if(!step){coachHold=false;tutorialRun=false;if(tourTick())return;
    if(returnTip){
      if(screen==='adventure'||screen==='battle'||screen==='draft')returnTip=false;
      else if(!modal&&qs('.nav-item[data-nav="adventure"]')){guide('back',()=>qs('.nav-item[data-nav="adventure"]'),tx('ui.app.coachTick.2', {}, '다 둘러봤으면 다시 모험으로 가자! 다음 스테이지가 형아를 기다리고 있어.'),{next:{label:tx('ui.app.coachTick.3', {}, '조금 더 볼래'),onNext:()=>{returnTip=false;coach.hide();}}});return;}
    }
    if(coach.active)coach.hide();return;}
  if(step==='lobby'){
    if(modal==='prepare'){ftueDone('lobby');return coachTick();}
    if(screen==='home'&&!modal&&!lobbyView&&!$('splash'))guide('lobby',()=>qs('.lb-depart'),tx('ui.app.coachTick.4', {}, '형아, 어서 와! 오늘부터 대현자 루미가 하나하나 알려 줄게. 먼저 출격부터! (윙크)'),{skippable:true});else coach.hide();return;
  }
  if(step==='prepare'){
    if(modal==='prepare')guide('prepare',()=>qs('#sheet [data-begin]'),tx('ui.app.coachTick.5', {}, '이 다섯 명이 형아의 첫 동료야. 출격을 누르면 바로 시작!'));
    else if(screen==='home'&&!modal)guide('lobby',()=>qs('.lb-depart'),tx('ui.app.coachTick.6', {}, '형아, 어서 와! 오늘부터 대현자 루미가 하나하나 알려 줄게. 먼저 출격부터! (윙크)'));else coach.hide();return;
  }
  if(['summon','merge','cast','auto'].includes(step)){
    if(screen==='battle')return battleCoach(step);
    if(screen==='home'&&!modal)guide('lobby',()=>qs('.lb-depart'),tx('ui.app.coachTick.7', {}, '같이 싸우러 가자, 형아! 출격!'));else if(modal==='prepare')guide('prepare',()=>qs('#sheet [data-begin]'),tx('ui.app.coachTick.8', {}, '출격!'));else coach.hide();return;
  }
  if(step==='firstTen'){
    if(modal==='result')return guide('ten-go',()=>qs('#sheet [data-action="ftue-summon"]'),tx('ui.app.coachTick.9', {}, '첫 승리 축하해, 형아! 이제 새 동료를 만나러 가자!'));
    if(screen==='summon'&&!modal)return guide('ten',()=>qs('.sm-first'),tx('ui.app.coachTick.10', {}, '첫 만남 열 번은 루미가 쏠게! 한꺼번에 불러 봐. (헤헤)'));
    if(screen==='home'&&!modal)return guide('ten-nav',()=>qs('[data-nav="summon"]'),tx('ui.app.coachTick.11', {}, '새 동료들이 기다리고 있어! 소환으로 가자.'));
    coach.hide();return;
  }
  if(step==='formation'){
    if(modal==='team'){
      const auto=qs('#sheet [data-action="auto-team-pick"]'),pending=[...editingDeck].sort().join()!==AT.autoDeck(p()).sort().join();
      return pending&&auto?guide('team-auto',()=>auto,tx('ui.app.coachTick.12', {}, '새 동료가 왔으니 편성을 바꿔 보자. 자동 편성을 누르면 한 번에 끝나!'))
        :guide('team-save',()=>qs('#sheet [data-action="save-team"]'),tx('ui.app.coachTick.13', {}, '좋아, 이대로 확정!'));
    }
    if(!modal&&screen!=='battle'){team();return;}
    coach.hide();
  }
}
// Tutorial setup when the first main stage starts while the battle steps are still open.
function tutorialStart(){
  const step=FW.ftueNext(p());
  if(step==='prepare')ftueDone('prepare');
  tutorialRun=['summon','merge','cast','auto','prepare'].includes(step)&&run?.mode==='main'&&run.chapter===0;
  if(!tutorialRun)return;
  if(p().settings.auto)act('setting',{id:'auto',value:false},false);
  const b=qs('.toggle-auto');if(b){b.querySelector('b').textContent='OFF';b.setAttribute('aria-pressed','false');}
  tutorialMark={...run.stats};coachHold=true;castAt=0;dodgeDone=false;movedOnce=false;holdTipDone=false;rewardTipDone=false;
}
// The free first ten guarantees one SR or better, then leads to formation.
function firstTen(){
  const result=act('draw',{banner,count:10,first:true},false);if(!result.ok)return;render();bonusItems=null;
  if(banner==='normal')ftueDone('firstTen');reveal(result.items,{count:10,cost:0,label:tx('ui.app.firstTen.1', {v1: result.items.filter(i=>i.fresh).length}, `첫 만남 10회 · 신규 {v1}종`)});
}

// ── 새싹 일곱 걸음: seven steps in a row. Each step is one task and one reward; finishing the task pays that step and
// opens the next. The seventh step's reward is a UR of the player's choice.
const rewardBits=r=>[r.dreams?`${icon('gem')}<b>${fmt(r.dreams)}</b>`:'',r.dust?`${icon('dust')}<b>${fmt(r.dust)}</b>`:'',r.bouquet?`${giftArt('bouquet','mini')}<b>×${r.bouquet}</b>`:'',r.choice?`${icon('crown')}<b>UR 선택</b>`:''].filter(Boolean).join('');
const rewardWords=r=>[r.dreams?tx('ui.app.rewardWords.1', {v1: fmt(r.dreams)}, `꿈의결정 +{v1}`):'',r.dust?tx('ui.app.rewardWords.2', {v1: fmt(r.dust)}, `별가루 +{v1}`):'',r.bouquet?tx('ui.app.rewardWords.3', {v1: r.bouquet}, `꽃다발 +{v1}`):''].filter(Boolean).join(' · ');
const sproutClaimable=st=>st.days.filter(d=>d.claimable).length;
function sproutButton(){
  const st=FW.beginnerState(p());if(!st.active)return '';const n=sproutClaimable(st),done=st.days.filter(d=>d.claimed).length;
  return `<button class="lb-btn lb-sprout" data-action="sprout" aria-label="새싹 일곱 걸음 · ${done}/7 완료">${icon('star')}<span>새싹</span><em class="sprout-count">${done}/7</em>${n?'<i class="dot"></i>':''}</button>`;
}
function mountSprout(){const side=qs('.lb-side');if(!side)return;side.querySelector('.lb-sprout')?.remove();const html=sproutButton();if(html)side.insertAdjacentHTML('afterbegin',html);}
function sproutSheet(){
  const st=FW.beginnerState(p());if(!st.active){close();return;}
  const ur=FW.urChoices(p()),fan=ur.slice(0,5).map((x,i)=>`<span class="sp-face" style="--i:${i}">${image(x.id)}</span>`).join(''),last=st.days[6],left=st.days.filter(d=>!d.claimed).length;
  const anchor=`<section class="sp-anchor${last.claimable?' ready':''}"><div class="sp-fan" aria-hidden="true">${fan}</div><div class="sp-anchor-text"><small>일곱 번째 걸음 보상</small><b>원하는 UR 동료 한 명</b><em>${last.claimed?'받았어요':last.claimable?'지금 고를 수 있어요':`${left}걸음 남았어요`}</em></div></section>`;
  const track=`<ol class="sp-track" aria-hidden="true">${st.days.map(d=>`<li class="${d.claimed?'got':d.claimable?'ready':d.unlocked?'now':''}"></li>`).join('')}</ol>`;
  const row=d=>{const state=d.claimed?'claimed':d.claimable?'ready':d.unlocked?'':'locked';
    return `<div class="mission sp-step ${state}${d.big?' big':''}"><span class="mission-check">${d.claimed?icon('check'):d.unlocked?`<small>${d.day}</small>`:icon('lock')}</span><div><strong>${d.task.text}</strong><small>${d.claimed?'받았어요':d.claimable?'완료 · 보상을 받으세요':d.unlocked?'진행 중':'앞 걸음을 마치면 열려요'}</small></div><span class="sp-reward">${rewardBits(d.reward)}</span>${d.unlocked?`<button class="${d.claimable?'primary':'secondary'}" data-sprout-step="${d.day}" ${d.claimable?'':'disabled'}>${d.claimed?'완료':d.claimable?(d.reward.choice?'고르기':'받기'):'진행'}</button>`:''}</div>`;};
  show(tx('ui.app.sproutSheet.3', {}, '새싹 일곱 걸음'),tx('ui.app.sproutSheet.4', {}, '할 일을 마치면 그 걸음의 보상을 받아요'),`${anchor}${track}<div class="sp-tasks">${st.days.map(row).join('')}</div>`,
    sproutClaimable(st)>1?'<button class="primary wide" data-action="sprout-all">모두 받기</button>':'<button class="secondary wide" data-action="close">닫기</button>','sprout');
}
function claimSprout(day,button){
  const d=FW.beginnerState(p()).days[day-1];if(!d?.claimable){if(d&&!d.unlocked)toast(tx('ui.app.claimSprout.1', {}, '앞 걸음의 할 일을 마치면 열려요.'));return;}
  const chosen=FW.beginnerState(p()).choice;
  if(d.reward.choice&&!chosen){urChoiceSheet();return;}
  const r=act('beginnerClaim',{day,...(d.reward.choice?{choice:chosen}:{})},false);if(!r.ok)return;
  const c=button?centerOf(button):{x:innerWidth/2,y:innerHeight/2};burst(c.x,c.y,{count:d.big?26:12,spread:d.big?140:80,size:d.big?14:11,color:'#ffe39a'});
  toast(rewardWords(r.reward));refreshLobby();mountSprout();sproutSheet();
}
function claimSproutAll(){
  const total={dreams:0,dust:0,bouquet:0};
  for(let day=1;day<=7;day++){
    const st=FW.beginnerState(p()),d=st.days[day-1];if(!d.claimable||d.reward.choice&&!st.choice)continue;
    const r=act('beginnerClaim',{day,...(d.reward.choice?{choice:st.choice}:{})},false);if(r.ok)for(const k of Object.keys(total))total[k]+=r.reward[k]||0;
  }
  const words=rewardWords(total);if(words)toast(words);refreshLobby();mountSprout();
  const after=FW.beginnerState(p());if(after.days[6].claimable&&!after.choice)urChoiceSheet();else if(after.active)sproutSheet();else close();
}
let urPick=null;
function urChoiceSheet(){
  const list=FW.urChoices(p());
  show(tx('ui.app.urChoiceSheet.1', {}, 'UR 동료 선택'),tx('ui.app.urChoiceSheet.2', {}, '새싹 일곱 걸음 · 일곱 번째 걸음'),`<p class="ur-lede">함께할 UR 동료를 한 명 골라요. 이미 있는 동료를 고르면 강화 재료가 돼요.</p><div class="ur-grid">${list.map(x=>`<button class="ur-card${urPick===x.id?' on':''}" data-ur-pick="${x.id}" aria-pressed="${urPick===x.id}">${image(x.id)}<b>${HERO[x.id].name}</b><small>${x.owned?'보유 · 강화':tagLine(x.id)}</small></button>`).join('')}</div>`,
    `<div class="dialog-buttons"><button class="secondary" data-action="sprout">돌아가기</button><button class="primary shine" data-action="ur-confirm" ${urPick?'':'disabled'}>${urPick?`${josa(HERO[urPick].name,'과/와')} 함께하기`:'동료를 골라요'}</button></div>`,'ur-choice');
}
function confirmUr(){
  if(!urPick)return;const r=act('beginnerClaim',{day:7,choice:urPick},false);if(!r.ok)return;urPick=null;const words=rewardWords(r.reward||{});if(words)setTimeout(()=>toast(words),1600);if(!r.hero){close();if(words)toast(words);return;}banner='normal';refreshLobby();mountSprout();
  reveal([{id:r.hero.id,fresh:r.hero.fresh}],{count:1,cost:0,label:tx('ui.app.confirmUr.1', {}, '새싹 일곱 걸음 · 일곱 번째 걸음')});
}

// Fork words for Rumi's lines (the public fork runs on hour cycles, src/tempo.js).
const PACE={guardian:tx('ui.app.PACE.1', {v1: TEMPO.guardianHours}, `{v1}시간마다`),draft:tx('ui.app.PACE.2', {v1: TEMPO.draftHours}, `{v1}시간마다`),draftSpan:tx('ui.app.PACE.3', {}, '이번 회차'),rushSpan:tx('ui.app.PACE.4', {}, '이번 만월'),event:tx('ui.app.PACE.5', {v1: TEMPO.eventHours}, `{v1}시간마다`),basket:tx('ui.app.PACE.6', {v1: T.basketHours*60}, `{v1}분마다`),
  dispatchNews:tx('ui.app.PACE.7', {v1: T.dispatchHours}, `파견이 열렸어! 동료를 보내 두면 {v1}시간 뒤에 별가루랑 꿈의결정을 챙겨 와. 파견 가 있어도 전투엔 그대로 나갈 수 있어!`),
  dispatchBlocked:()=>false};
const LIBRARY_LINES={
  news:tx('ui.app.LIBRARY_LINES.1', {}, '형아한테만 보여 주는 루미의 비밀 서재야. 형아가 스테이지를 이길 때마다 루미가 별을 하나씩 켜 둘게. 별자리가 다 이어지면… 루미가 그린 그림을 한 장씩 걸어 줄게! (두근두근)'),
  step:{id:'star',target:()=>qs('.gal-card.current')||qs('.gal-card.on'),start:()=>{const g=qs('.gal'),i=galleryFocus();if(g){gallerySync(i);galleryCenter(g,i,false);}},
    line:tx('ui.app.LIBRARY_LINES.2', {}, '지금은 이 별자리를 잇는 중이야. 그림이 걸리면 꼭 보러 와야 해?'),next:()=>tx('ui.app.LIBRARY_LINES.3', {}, '약속할게')},
};
const SPROUT_TIP=tx('ui.app.SPROUT_TIP.1', {}, '마지막으로 새싹 일곱 걸음! 할 일을 하나씩 마치면 일곱 번째 걸음에서 원하는 UR 동료를 데려올 수 있어. (초롱초롱)');
const eventMode=()=>activeEvent(now(),eventFlip());
// ── Unlock deliveries: when a stage clear opens a feature, Rumi brings the news once (on whatever screen the player is on
// after the result), with a way there. A feature's tour waits until its news has been seen, so the order never flips.
const UNLOCK_NEWS={
  garden:{name:tx('ui.app.UNLOCK_NEWS.1', {}, '꿈의 온실'),ic:'garden',line:tx('ui.app.UNLOCK_NEWS.2', {}, '형아, 꿈의 온실이 열렸어! 별가루로 화단에 물을 주면 동료들이 다 같이 세져. 선물 바구니도 있으니까 같이 구경 가자!'),go:tx('ui.app.UNLOCK_NEWS.3', {}, '정원으로'),to:()=>{screen='garden';render();}},
  library:{name:tx('ui.app.UNLOCK_NEWS.4', {}, '별의 서재'),ic:'library',line:LIBRARY_LINES.news,go:tx('ui.app.UNLOCK_NEWS.5', {}, '서재로'),to:()=>{screen='library';galleryAt=null;render();}},
  relic:{name:tx('ui.app.UNLOCK_NEWS.6', {}, '유물'),ic:'crown',line:tx('ui.app.UNLOCK_NEWS.7', {}, '유물 소환이 열렸어! 유물은 장착해 두면 편성한 동료 모두에게 힘을 보태 줘. 하루 한 번은 공짜로 뽑을 수 있어!'),go:tx('ui.app.UNLOCK_NEWS.8', {}, '유물 소환으로'),to:()=>{screen='summon';banner='relic';render();}},
  draft:{name:tx('ui.app.UNLOCK_NEWS.9', {}, '유성 드래프트'),ic:'adventure',line:tx('ui.app.UNLOCK_NEWS.10', {}, '유성 드래프트가 열렸어! 두 동료 중 하나씩 다섯 번 골라서, 그 자리에서 꾸린 편성으로 싸우는 거야. 아직 없는 동료도 후보로 나와!'),go:tx('ui.app.UNLOCK_NEWS.11', {}, '모험으로'),to:()=>{screen='adventure';mode='weekly';render();}},
  dispatch:{name:tx('ui.app.UNLOCK_NEWS.12', {}, '파견'),ic:'garden',line:PACE.dispatchNews,go:tx('ui.app.UNLOCK_NEWS.13', {}, '정원으로'),to:()=>{screen='garden';render();}},
  season:{name:tx('ui.app.UNLOCK_NEWS.14', {}, '수호자 소환'),ic:'summon',line:tx('ui.app.UNLOCK_NEWS.15', {v1: PACE.guardian}, `수호자 소환이 열렸어! {v1} 다른 수호자가 찾아오는데, 그때만 데려올 수 있는 동료야. 첫 10회는 공짜니까 바로 만나 보자!`),go:tx('ui.app.UNLOCK_NEWS.16', {}, '소환으로'),to:()=>{screen='summon';banner='season';render();}},
  monthly:{name:tx('ui.app.UNLOCK_NEWS.17', {}, '만월 토벌전'),ic:'crown',line:tx('ui.app.UNLOCK_NEWS.18', {v1: PACE.rushSpan}, `만월 토벌전이 열렸어! 보스만 줄줄이 나오는 도전인데, {v1} 최고 기록만큼 보상을 받아. 기록을 올리면 오른 만큼 더 받고!`),go:tx('ui.app.UNLOCK_NEWS.19', {}, '모험으로'),to:()=>{screen='adventure';mode='monthly';render();}},
  request:{name:tx('ui.app.UNLOCK_NEWS.20', {}, '동료의 부탁'),ic:'heart',line:tx('ui.app.UNLOCK_NEWS.21', {}, '이제 동료들이 가끔 부탁하러 정원에 찾아올 거야. 들어 주면 그 동료랑 훨씬 가까워져!'),go:tx('ui.app.UNLOCK_NEWS.22', {}, '확인'),to:null},
  event:{name:tx('ui.app.UNLOCK_NEWS.23', {}, '이벤트'),ic:'adventure',line:tx('ui.app.UNLOCK_NEWS.24', {v1: PACE.event}, `이벤트가 열렸어! 별빛 서약이랑 쌍성 원정이 {v1} 번갈아 열려. 지금 열린 쪽부터 같이 보자!`),go:tx('ui.app.UNLOCK_NEWS.25', {}, '모험으로'),to:()=>{screen='adventure';mode=eventMode();render();}},
};
// later: what the player was about to do (the next stage from a result). '계속 진행' runs it, so chaining stages never
// skips the news; going to the feature instead leaves a one-line way back to the adventure once its tour is done.
let unlockGo=null,unlockLater=null,returnTip=false;
function maybeUnlockNews(later=null){
  if(modal||screen==='battle'||screen==='draft'||$('splash')||store.broken||store.conflict||FW.ftueNext(p())||coach.active&&!tour)return false;
  const fresh=FW.newlyOpened(p()).filter(id=>UNLOCK_NEWS[id]);if(!fresh.length)return false;
  if(tour){tour=null;coach.hide();}
  for(const id of fresh)act('ftue',{seen:id},false);
  const first=UNLOCK_NEWS[fresh[0]];unlockGo=first.to;unlockLater=later;
  show(fresh.length>1?tx('ui.app.maybeUnlockNews.1', {}, '새로 열렸어요'):first.name,tx('ui.app.maybeUnlockNews.2', {}, '루미의 새 소식'),`<div class="news"><span class="news-face">${image(GUIDE)}</span><p class="news-line">${escapeText(first.line)}</p></div><ul class="news-list">${fresh.map(id=>`<li>${icon(UNLOCK_NEWS[id].ic)}<b>${UNLOCK_NEWS[id].name}</b></li>`).join('')}</ul>`,
    first.to?`<div class="dialog-buttons"><button class="secondary" data-action="close">${later?'계속 진행':'나중에'}</button><button class="primary shine" data-action="unlock-go">${first.go}</button></div>`:'<button class="primary wide" data-action="close">확인</button>','news');
  return true;
}

// ── Feature tours: the first time an opened feature's screen is shown, Rumi points at its main control on the real
// screen (FW.tourOpen). A step either waits for the player to use the control (done) or explains with a button (next).
// Tours are a few taps long, so they carry no skip button. A tour pauses under a sheet unless the step belongs to that
// sheet. Using the control an explaining step points at (or leaving its screen) counts as having read it.
// A challenge already played needs no explaining card.
const played=mode=>p().results.some(r=>r.mode===mode);
const TOURS={
  garden:{screen:'garden',steps:[
    {id:'water',target:()=>qs('[data-bed-grow="rose"]'),start:()=>{gardenTab='dream';bedFocus='rose';refreshGarden();},
      line:()=>qs('[data-bed-grow="rose"]:disabled')?tx('ui.app.TOURS.1', {}, '장미 화단은 동료 모두의 공격력을 올려 줘. 별가루는 전투랑 별똥별에서 모이니까, 모이면 물을 줘 봐!'):tx('ui.app.TOURS.2', {}, '장미 화단은 동료 모두의 공격력을 올려 줘. 한번 물을 줘 봐!'),
      done:t=>p().beds.rose>t.mark.rose,next:()=>qs('[data-bed-grow="rose"]:disabled')?tx('ui.app.TOURS.3', {}, '알겠어'):null},
    {id:'basket',target:()=>qs('#basket-sec'),line:tx('ui.app.TOURS.4', {v1: PACE.basket}, `선물 바구니엔 {v1} 선물이 하나씩 생겨. 동료에게 주면 더 친해질 수 있어!`),next:()=>tx('ui.app.TOURS.5', {}, '좋아')},
  ]},
  library:{screen:'library',steps:[LIBRARY_LINES.step]},
  relic:{screen:'summon',steps:[
    {id:'tab',target:()=>qs('.sm-tabs [data-banner="relic"]'),line:tx('ui.app.TOURS.6', {}, '유물 탭을 눌러 봐!'),done:()=>banner==='relic'},
    {id:'free',target:()=>qs('[data-draw="1"]'),line:()=>freeToday('relic')?tx('ui.app.TOURS.7', {}, '오늘 공짜로 한 번 뽑아 보자!'):tx('ui.app.TOURS.8', {}, '유물은 여기서 뽑을 수 있어!'),done:t=>p().relicDraws>t.mark.relicDraws,next:()=>freeToday('relic')?null:tx('ui.app.TOURS.9', {}, '다음')},
    {id:'equip-go',target:()=>qs('.sm-tabs [data-banner="relic"]'),line:tx('ui.app.TOURS.10', {}, '이제 편성 창에서 유물을 끼워 보자!'),next:()=>tx('ui.app.TOURS.11', {}, '장착하러 가기'),onNext:()=>relicTeam()},
    {id:'auto',sheet:'team',target:()=>qs('#sheet [data-action="auto-relic-pick"]'),line:tx('ui.app.TOURS.12', {}, '자동 장착을 누르면 좋은 유물부터 알아서 끼워 줘.'),
      done:()=>editingRelics.join()===AT.autoRelics(p()).join()},
    {id:'save',sheet:'team',target:()=>qs('#sheet [data-action="save-team"]'),line:tx('ui.app.TOURS.13', {}, '좋아, 이대로 확정!'),done:()=>modal!=='team'},
  ]},
  draft:{screen:'adventure',steps:[
    {id:'tab',target:()=>qs('[data-mode="weekly"]'),line:tx('ui.app.TOURS.14', {}, '유성 드래프트는 여기 있어. 눌러 봐!'),done:()=>mode==='weekly'},
    {id:'card',target:()=>qs('.mode.weekly'),line:tx('ui.app.TOURS.15', {v1: PACE.draft, v2: PACE.draftSpan}, `{v1} 세 번 도전할 수 있어. {v2} 최고 기록만큼 보상이 나오고, 기록을 올리면 오른 만큼 더 받아!`),done:()=>played('weekly'),next:()=>tx('ui.app.TOURS.16', {}, '좋아')},
  ]},
  monthly:{screen:'adventure',steps:[
    {id:'tab',target:()=>qs('[data-mode="monthly"]'),line:tx('ui.app.TOURS.17', {}, '만월 토벌전은 여기! 눌러 봐.'),done:()=>mode==='monthly'},
    {id:'card',target:()=>qs('.mode.monthly'),line:tx('ui.app.TOURS.18', {CHALLENGE_WAVES}, `보스 {CHALLENGE_WAVES}마리와 차례로 싸워. 보스가 코어에 닿으면 끝이니까 최대한 많이 쓰러뜨려 줘!`),done:()=>played('monthly'),next:()=>tx('ui.app.TOURS.19', {}, '좋아')},
  ]},
  event:{screen:'adventure',steps:[
    {id:'tab',target:()=>qs('.adv .tabbar [data-event="1"]'),line:tx('ui.app.TOURS.20', {}, '이벤트는 여기 있어! 눌러 봐.'),done:()=>mode==='oath'||mode==='twin'},
    {id:'card',target:()=>qs('.mode.oath')||qs('.mode.twin'),line:()=>mode==='oath'?tx('ui.app.TOURS.21', {}, '별빛 서약은 일부러 불리한 서약을 걸고 싸우는 거야. 서약을 많이 걸수록 점수가 오르고, 점수 구간마다 보상이 있어!'):tx('ui.app.TOURS.22', {}, '쌍성 원정은 동료를 두 팀으로 나눠서 은빛·금빛 별길을 하나씩 넘는 거야. 같은 동료는 한쪽 팀에만 들어갈 수 있어!'),next:()=>tx('ui.app.TOURS.23', {}, '좋아')},
  ]},
  dispatch:{screen:'garden',steps:[
    {id:'slot',target:()=>qs('[data-dispatch-slot="0"]'),line:tx('ui.app.TOURS.24', {}, '빈 칸을 눌러서 보낼 동료를 골라 봐!'),
      done:()=>modal==='dispatch'||p().dispatches.length>0,next:()=>PACE.dispatchBlocked()?tx('ui.app.TOURS.25', {}, '알겠어'):null},
  ]},
  season:{screen:'summon',steps:[
    {id:'tab',target:()=>qs('.sm-tabs [data-banner="season"]'),line:tx('ui.app.TOURS.26', {}, '수호자 탭을 눌러 봐!'),done:()=>banner==='season'},
  ]},
};
let tour=null;
// A tour step that waits for the player is checked again after every tap (the action may not re-render the screen).
document.addEventListener('click',()=>{if(tour)setTimeout(coachTick,0);});
function endTour(){if(tour)act('ftue',{tour:tour.id},false);tour=null;coach.hide();}
// Called from coachTick when no first-session step is waiting. Returns true while a tour step is on screen.
function tourTick(){
  if(!tour){
    if(modal||screen==='battle'||screen==='draft'||$('splash'))return false;
    const id=FW.TOUR_IDS.find(id=>TOURS[id]&&FW.tourOpen(p(),id)&&p().ftue.seen.includes(id)&&TOURS[id].screen===screen);if(!id)return false;
    tour={id,step:0,mark:{rose:p().beds.rose,relicDraws:p().relicDraws},started:-1};
  }
  const t=tour,def=TOURS[t.id],st=def.steps[t.step];
  if(!st){endTour();return false;}
  // A sheet step whose sheet has been closed ends the tour (the player has left it); other steps wait for their screen.
  if(st.sheet&&modal!==st.sheet){endTour();return false;}
  if(!st.sheet&&(modal||screen!==def.screen)){
    if(t.started===t.step&&st.next?.()&&!st.done?.(t))advanceTour();
    coach.hide();return false;
  }
  if(t.started!==t.step){t.started=t.step;st.start?.();const el=st.target();if(el)el.scrollIntoView({block:'center',behavior:'smooth'});}
  if(st.done?.(t)){advanceTour();return tourTick();}
  const next=st.next?.();
  guide(`tour:${t.id}:${st.id}:${next?'n':'d'}`,st.target,typeof st.line==='function'?st.line():st.line,{hand:next?false:'tap',
    next:next?{label:next,onNext:()=>{const go=st.onNext;advanceTour();go?.();coachTick();}}:null});
  return true;
}
function advanceTour(){if(!tour)return;tour.step++;tour.mark={rose:p().beds.rose,relicDraws:p().relicDraws};if(tour.step>=TOURS[tour.id].steps.length)endTour();}

// ── One popup per event window.
// Line art for the event banner when no painted key visual is built in. Oath: stars joined into a ring around a lantern
// star. Twin: two roads of light parting toward a pair of stars, silver on the left and gold on the right.
const spark=(x,y,r,cls='')=>`<path class="ev-spark ${cls}" d="M${x} ${y-r}Q${x} ${y} ${x+r} ${y}Q${x} ${y} ${x} ${y+r}Q${x} ${y} ${x-r} ${y}Q${x} ${y} ${x} ${y-r}Z"/>`;
function eventMotif(oath){
  if(oath){
    const cx=268,cy=78,ring=Array.from({length:9},(_,i)=>{const a=-Math.PI/2+i*Math.PI*2/9,r=i%2?52:58;return [Math.round(cx+Math.cos(a)*r),Math.round(cy+Math.sin(a)*r*.86)];});
    return `<svg class="ev-motif" viewBox="0 0 360 168" preserveAspectRatio="xMaxYMid slice" aria-hidden="true"><circle class="ev-halo" cx="${cx}" cy="${cy}" r="74"/><polygon class="ev-line" points="${ring.map(p=>p.join(',')).join(' ')}"/>${ring.map(([x,y],i)=>i%3?`<circle class="ev-dot" cx="${x}" cy="${y}" r="2.2"/>`:spark(x,y,7)).join('')}<path class="ev-line faint" d="M${cx-30} ${cy+34}Q${cx} ${cy+52} ${cx+30} ${cy+34}"/>${spark(cx,cy,20,'core')}<circle class="ev-dot" cx="${cx}" cy="${cy}" r="3"/></svg>`;
  }
  const road=(d,cls)=>`<path class="ev-road ${cls}" d="${d}"/>`;
  return `<svg class="ev-motif" viewBox="0 0 360 168" preserveAspectRatio="xMaxYMid slice" aria-hidden="true"><circle class="ev-halo silver" cx="238" cy="50" r="46"/><circle class="ev-halo" cx="296" cy="62" r="46"/>${road('M262 172C258 130 232 104 238 50','silver')}${road('M270 172C278 134 304 112 296 62','gold')}${[[251,140],[243,108],[236,78]].map(([x,y])=>`<circle class="ev-dot silver" cx="${x}" cy="${y}" r="2"/>`).join('')}${[[277,142],[291,112],[299,86]].map(([x,y])=>`<circle class="ev-dot" cx="${x}" cy="${y}" r="2"/>`).join('')}${spark(238,50,17,'core silver')}${spark(296,62,17,'core')}</svg>`;
}
function maybeEventPopup(){
  if(modal||screen!=='home'||FW.ftueNext(p())||coach.active||!FW.featureOpen(p(),'event'))return false;
  const kind=activeEvent(now(),eventFlip()),sn=season(now()),win=eventWindow(now());if(p().eventSeen===win.id)return false;
  act('eventSeen',{id:win.id},false);
  const oath=kind==='oath',name=oath?tx('ui.app.maybeEventPopup.1', {}, '별빛 서약'):tx('ui.app.maybeEventPopup.2', {}, '쌍성 원정'),met=Math.min(9,p().cleared);
  const bosses=oath?oathBosses(sn.index,met):[...twinBosses(sn.index,'left',met),...twinBosses(sn.index,'right',met)];
  const max=oath?OATH_BANDS.reduce((n,b)=>n+b.reward,0):TIER_IDS.reduce((n,t)=>n+TWIN_BANDS.reduce((m,_,i)=>m+twinBandReward(t,i),0),0);
  const desc=oath?tx('ui.app.maybeEventPopup.3', {}, '서약을 걸고 9웨이브를 넘어 점수를 남겨요.'):tx('ui.app.maybeEventPopup.4', {}, '두 편성으로 은빛·금빛 별길을 하나씩 넘어요.');
  const art=!!window.__ASTRA_ASSETS__?.[oath?'event-oath':'event-twin'];
  show(name,tx('ui.app.maybeEventPopup.5', {}, '이벤트'),`<div class="ev-pop" data-kind="${kind}"><div class="ev-banner${art?' has-art':''}">${art?'':eventMotif(oath)}<span class="ev-shade" aria-hidden="true"></span><div class="ev-title"><small>EVENT</small><b>${name}</b><em>${kstTime(win.start)} – ${kstTime(win.end)} · ${countdown(win.end,'남음')}</em></div></div>
    <p class="ev-desc">${desc}</p>
    <div class="ev-bosses">${[...new Set(bosses)].map(b=>`<span class="chip">${BOSSES[b].name}</span>`).join('')}</div>
    <div class="ev-reward"><span>구간 보상</span>${gem(max)}<small>최대</small></div></div>`,
    `<div class="dialog-buttons"><button class="secondary" data-action="close">닫기</button><button class="primary shine" data-action="event-go" data-kind="${kind}">바로 가기</button></div>`,'event');
  return true;
}

// ── Sortie: a quick slanted band with the stage and the five faces while the battle builds underneath.
function sortieWipe(){
  if(!run||$('app').dataset.reduced==='true')return;qs('.sortie')?.remove();
  const label=run.mode==='main'?`STAGE ${stageLabel(run.chapter+1)}`:modeTitle(run.mode,run.side),name=run.mode==='main'?BOSSES[battleChapter(run).bosses[0]].name:(TIERS[run.tier]||TIERS.easy).name;
  const node=document.createElement('div');node.className='sortie';node.setAttribute('aria-hidden','true');
  node.innerHTML=`<span class="sortie-band"><small>${label}</small><b>${escapeText(name)}</b></span><span class="sortie-faces">${run.deck.map((id,i)=>`<i style="--i:${i}">${image(id)}</i>`).join('')}</span>`;
  document.body.append(node);setTimeout(()=>node.remove(),1150);
}

// After every render: the sprout button, the coach, then at most one notice (unlock news first, then the event).
function afterRender(){
  if(screen==='home')mountSprout();
  if(screen==='library')mountGallery();
  markRunLocks();
  coachTick();
  if(screen!=='battle'&&screen!=='draft'&&!modal)setTimeout(()=>{if(!maybeUnlockNews()&&screen==='home')maybeEventPopup();},420);
}
document.addEventListener('click',e=>{
  const b=e.target.closest('button');if(!b||b.disabled)return;const d=b.dataset;
  if(d.sproutStep){claimSprout(Number(d.sproutStep),b);return;}
  if(d.urPick){urPick=d.urPick;urChoiceSheet();return;}
  // The tutorial ends on the formation save (the main handler saves first; this runs after it).
  if(d.action==='save-team'&&FW.ftueNext(p())==='formation'&&editingDeck.length===TEAM_SIZE){ftueDone('formation');setTimeout(()=>{if(modal)return;if(screen!=='home'){screen='home';render();}tipStep='stars';tutorialTips();},80);}
  const a={sprout:sproutSheet,'sprout-all':claimSproutAll,'ur-confirm':confirmUr,'first-ten':firstTen,
    'ftue-summon':()=>{close();screen='summon';banner='normal';render();},'tutorial-skip-ask':skipAsk,'tutorial-skip':skipTutorial,
    'unlock-go':()=>{const go=unlockGo;unlockGo=null;unlockLater=null;close();returnTip=!!go;go?.();},
    'event-go':()=>{if(!eventOpen(d.kind,now(),eventFlip())){close();toast(tx('ui.app.afterRender.1', {}, '지금 열린 이벤트가 아니에요.'));return;}close();screen='adventure';mode=d.kind;render();},
  }[d.action];if(a)a();
});


document.addEventListener('click',e=>{
  const button=e.target.closest('button');
  if(lobbyView){if(!button||button.dataset.action!=='lobby-view'){setLobbyView(false);return;}}
  if(!button||button.disabled)return;const d=button.dataset;sound.click();
  if(d.kw){statusPeek(button,d.kw);return;}
  if(d.nav){if(d.locked==='true'){toast(tx('ui.app.afterRender.2', {v1: UNLOCKS.garden}, `스테이지 {v1} 클리어 후 열려요`));return;}if(screen==='battle'){leave();return;}close();if(d.nav===screen&&d.nav!=='home'){$('content').scrollTo({top:0,behavior:'smooth'});return;}screen=d.nav;render();return;}
  if(d.hero){heroDetail(d.hero);return;}if(d.relic){relicDetail(d.relic);return;}
  if(d.memorial){openMemorial(d.memorial);return;}
  if(d.resultMemory||d.resultArt){resultDetail=true;if(d.resultMemory)openMemorial(d.resultMemory);else artSheet(d.resultArt,true);return;}
  if(d.give){giveGift(d.to,d.give,button);return;}
  if(d.lobby){const on=p().lobby!==d.lobby;if(act('lobby',{id:on?d.lobby:null},false).ok){button.querySelector('span').textContent=on?tx('ui.app.afterRender.3', {}, '로비에서 내리기'):tx('ui.app.afterRender.4', {}, '로비에 걸기');button.setAttribute('aria-pressed',String(on));refreshBehind();toast(on?tx('ui.app.afterRender.5', {v1: HERO[d.lobby].name}, `{v1}의 기억을 로비에 걸었어요.`):tx('ui.app.afterRender.6', {}, '로비를 정원으로 되돌렸어요.'));}return;}
  if(d.collection){collection=d.collection;rarity='all';render();return;}if(d.filter){rarity=rarity===d.filter?'all':d.filter;render();return;}
  if(d.banner){switchBanner(d.banner);return;}if(d.mode){mode=d.mode;render();return;}if(d.tier){challengeTier=d.tier;render();return;}if(d.cycle){cycle=Number(d.cycle);render();return;}if(d.part){focusPart(Number(d.part));return;}
  if(d.garden){gardenTab=d.garden;bedFocus=GARDENS.find(g=>g.id===gardenTab).beds[0];refreshGarden();return;}
  if(!__GARDEN_PUBLIC_WEB__&&d.testTool){if(d.testTool==='arrival'){close();showArrival({part:true,unlocked:[]});return;}if(d.testTool==='late-notice'){close();showLateNotice();return;}const active=p().active;const r=act('testGrant',{kind:d.testTool});if(r.ok){if(['event-flip','trial-day','ftue-reset'].includes(d.testTool)){close();if(d.testTool==='ftue-reset')screen='home';render();return;}if(d.testTool==='request-now'){close();screen='home';render();return;}if(active&&!p().active){saves.reset();run=null;renderer=null;paused=false;screen='adventure';mode=active.mode;}cycle=chapterNow();refreshBehind();}return;}
  if(d.oath){toggleOath(d.oath);return;}
  if(d.twinEnter){twinPrepare(d.twinEnter);return;}if(d.twinBegin){begin('twin',0,d.twinBegin);return;}
  if(d.twinFocus){twinFocus=d.twinFocus;if(d.twinTab)twinTab=d.twinTab;keepScroll(()=>twinFormation(true));return;}if(d.twinTab){twinTab=d.twinTab;keepScroll(()=>twinFormation(true));return;}
  if(d.twinPick){const [kind,id]=d.twinPick.split(':');twinPick(kind,id);return;}
  if(d.twinDrop){const [side,kind,id]=d.twinDrop.split(':');twinDraft[side][kind]=twinDraft[side][kind].filter(x=>x!==id);twinFocus=side;keepScroll(()=>twinFormation(true));return;}
  if(d.request){requestSheet(d.request);return;}if(d.requestThank){thankRequest(d.requestThank,button);return;}
  if(d.requestDecline){if(act('requestDecline',{id:d.requestDecline},false).ok){close();if(screen==='home')render();toast(tx('ui.app.afterRender.7', {}, '부탁을 미뤄 두었어요. 나중에 다시 찾아와요.'));}return;}
  if(d.prepareStage){prepare(Number(d.prepareStage));return;}if(d.begin){begin(d.begin,Number(d.stage));return;}
  if(d.bed){bedFocus=d.bed;refreshGarden();return;}if(d.bedGrow){if(bedHold?.held){bedHold=null;return;}growBed(d.bedGrow);return;}
  if(d.galleryCard!==undefined){galleryTap(Number(d.galleryCard));return;}
  if(d.galleryGo!==undefined){const g=document.querySelector('.gal'),i=Number(d.galleryGo);clearTimeout(galleryTimer);if(g){gallerySync(i);galleryCenter(g,i,true);}return;}
  if(d.libraryArt){artSheet(d.libraryArt);return;}
  if(d.pityPick){pityPick=d.pityPick;pitySheet();return;}
  if(d.draw||d.drawAgain){const n=Number(d.draw||d.drawAgain);draw(n,n===1&&freeToday(banner));return;}
  if(d.castNow){close();battleCommand(E.cast(run,d.castNow));return;}if(d.skillInfo){skillInfo(d.skillInfo);return;}
  if(d.enhance||d.enhanceRelic){const id=d.enhance||d.enhanceRelic,c=centerOf(button);if(act('enhance',{id,kind:d.enhance?'hero':'relic'},false).ok){refreshBehind();(d.enhance?heroDetail:relicDetail)(id);burst(c.x,c.y,{count:14,spread:80,size:11,color:'#ffe39a'});}return;}
  if(d.equip){if(act('equip',{id:d.equip},false).ok){refreshBehind();relicDetail(d.equip);}return;}
  if(d.setPartner){if(act('partner',{id:d.setPartner},false).ok){close();if(screen==='home')render();toast(tx('ui.app.afterRender.8', {v1: HERO[d.setPartner].name}, `파트너 · {v1}`));}return;}
  if(d.rankBoard){ranks?.tab(d.rankBoard);return;}
  if(d.formTab){formation(d.formTab,true);return;}
  if(d.preset!==undefined){loadPreset(Number(d.preset));return;}
  if(d.relicPick){const i=editingRelics.indexOf(d.relicPick);if(i>=0)editingRelics.splice(i,1);else if(editingRelics.length<3)editingRelics.push(d.relicPick);else{toast(tx('ui.app.afterRender.9', {}, '유물은 3개까지 장착해요. 먼저 하나를 빼 주세요.'));return;}formation('relic',true);return;}
  if(d.teamPick){const i=editingDeck.indexOf(d.teamPick);if(i>=0)editingDeck.splice(i,1);else if(editingDeck.length<TEAM_SIZE)editingDeck.push(d.teamPick);else{toast(tx('ui.app.afterRender.10', {TEAM_SIZE}, `편성은 {TEAM_SIZE}명이에요. 먼저 한 명을 빼 주세요.`));return;}formation('hero',true);return;}
  if(d.dispatchSlot){dispatchTap(Number(d.dispatchSlot));return;}
  if(d.send){if(act('dispatch',{id:d.send,slot:Number(d.slot)},false).ok){close();refreshGarden();toast(tx('ui.app.afterRender.11', {v1: HERO[d.send].name, v2: T.dispatchHours}, `{v1} 파견 출발 · {v2}시간`));}return;}
  if(d.draft){draftTipDone=true;if(act('draft',{index:Number(d.draft)},false).ok)render();return;}
  if(d.skill){if(skillHeld){skillHeld=false;return;}if(button.classList.contains('unavailable'))return;battleCommand(E.cast(run,d.skill));return;}if(d.train){battleCommand(E.upgrade(run,d.train));training();return;}if(d.sell){battleCommand(E.sell(run,Number(d.sell)));return;}if(d.reward){battleCommand(E.chooseReward(run,d.reward));close();previousPhase='';return;}
  if(d.setting){if(act('setting',{id:d.setting,value:!p().settings[d.setting]},false).ok)showSettings();return;}if(d.daily){claimDaily([d.daily]);return;}
  const actions={close:()=>{if(modal==='reward')return;if(modal==='draw'&&bonusItems){showBonus();return;}close();},settings:showSettings,partner:partners,team:()=>team(),'relic-team':()=>relicTeam(),'focus-team':()=>formation('hero',true),rates,history,records,daily,ranking:()=>ranks?.open(),'rank-leave-ask':()=>ranks?.askLeave(),'rank-leave':()=>void ranks?.leave(),
    'daily-all':()=>claimDaily(DAILY_MISSIONS.filter(m=>missionDone(todayDaily(),m.id)&&!todayDaily().claimed.includes(m.id)).map(m=>m.id)),
    bond:()=>bondSheet(d.id||p().partner),'gift-tray':()=>toggleTray(button),talk,'lobby-view':()=>setLobbyView(!lobbyView),idle:collectStars,'idle-shard':collectStars,
    'memorial-story':()=>toggleStory(button),fullscreen:toggleFullscreen,'unit-info':unitInfo,'reveal-skip':skipReveal,'spot-skip':skipSpots,
    season:()=>{banner='season';screen='summon';render();},prepare:()=>prepare(Number(d.stage)),'prepare-mode':()=>prepare(Math.min(MAIN_STAGES,p().cleared+1),mode),resume,
    'save-team':saveFormation,
    'go-summon':()=>{close();screen='summon';banner='normal';render();},'go-relic-summon':()=>{close();screen='summon';banner='relic';render();},
    'go-collection':()=>{close();screen='collection';collection='hero';render();},'go-relics':()=>{close();screen='collection';collection='relic';rarity='all';render();},
    'late-close':()=>close(),'late-summon':()=>{afterLate=null;close();screen='summon';banner='normal';render();},'late-info':()=>{if(stageForUnlocks(p())>=LATE_UNLOCK_STAGE)showLateNotice();else show(tx('ui.app.afterRender.12', {}, '신규 동료'),tx('ui.app.afterRender.13', {LATE_UNLOCK_STAGE}, `스테이지 {LATE_UNLOCK_STAGE} 클리어 후`),`<div class="late-notice closed"><p class="late-lede"><b>신규 동료 ${lateNew().length}명</b>이 기다리고 있어요</p><div class="late-grid">${byRarity(lateNew()).map((id,i)=>`<div class="late-card locked" data-rarity="${HERO[id].rarity}" style="--i:${i}"><span class="late-art">${image(id)}</span><span class="late-rar">${HERO[id].rarity}</span><b>???</b><small>${icon('lock')}</small></div>`).join('')}</div><ul class="late-notes"><li>스테이지 ${josa(LATE_UNLOCK_STAGE,'을/를')} 처음 클리어하면 일반 소환과 수호자 소환, 도감에 한꺼번에 합류해요(${lateRarityLine()}).</li></ul></div>`,`<button class="primary wide" data-action="close">확인</button>`,'late-locked');},
    'go-garden':()=>{close();screen='garden';render();},'go-dawn':()=>{close();screen='garden';gardenTab='dawn';bedFocus='crit';render();},'go-home-gift':()=>{close();screen='home';giftTray=true;render();giftTray=true;const t=$('gift-tray');if(t){t.innerHTML=trayMarkup(p().partner);t.hidden=false;}},
    'monthly-claim':claimMonthlyDue,'twin-party':()=>twinFormation(),'save-twin':()=>{if(act('twinParty',twinDraft).ok){twinDraft=null;close();render();}},'oath-retry':()=>{close();oathPrepare();},'monthly-retry':()=>{close();prepare(Math.min(MAIN_STAGES,p().cleared+1),'monthly');},'weekly-retry':()=>{close();prepare(Math.min(MAIN_STAGES,p().cleared+1),'weekly');},
    speed:()=>{speed=speed===1?2:1;button.querySelector('b').textContent=speed+'×';},pause:()=>{if(paused)resumeCombat();else{paused=true;saves.mark();saves.flush();updateBattle();}},
    'summon-battle':()=>battleCommand(E.summon(run)),training,auto:()=>{if(act('setting',{id:'auto',value:!p().settings.auto},false).ok){button.querySelector('b').textContent=p().settings.auto?'ON':'OFF';button.setAttribute('aria-pressed',p().settings.auto);syncBattlePhase();}},
    target:()=>{E.cycleTarget(run,selected);battleCommand({ok:true});},deselect:()=>{selected=-1;updateUnit();},leave,
    retire:retireSheet,'confirm-retire':()=>settle(true),'return-battle':()=>{close();resumeCombat();},'save-leave':()=>{saves.mark();if(saves.flush()){saves.reset();close();screen='home';run=null;renderer=null;render();}},
    export:exportBackup,import:()=>{if(run&&p().active){toast(tx('ui.app.afterRender.16', {}, '진행 중인 전투를 저장하고 홈에서 불러오세요.'));return;}$('backup-input').click();},
    library:()=>{close();screen='library';galleryAt=null;render();},'bonus-reveal':showBonus,
    pity:pitySheet,'pity-claim':claimPity,basket:()=>claimBasket(button),'claim-all':()=>claimDispatches(p().dispatches.filter(x=>x.end<=now()).map(x=>x.slot)),
    'relic-info':relicInfo,'status-all':()=>statusSheet(d.st),'reset-ask':()=>{if(run&&p().active){toast(tx('ui.app.afterRender.17', {}, '진행 중인 전투를 저장하고 홈에서 초기화하세요.'));return;}resetAsk();},'reset-confirm':resetConfirm,'status-back':statusReturn,'draft-info':()=>heroDetail(d.id,{draft:true}),'mode-info':()=>modeInfo(d.kind),'dispatch-info':dispatchInfo,
    'auto-team-pick':()=>{editingDeck=autoDeck(p());formation('hero',true);},'preset-save':()=>{if(act('preset',{slot:presetSlot,deck:editingDeck,relics:featureOpen(p(),'relic')?editingRelics:[]}).ok)formation(formTab,true);},'auto-relic-pick':()=>{editingRelics=autoRelics(p());formation('relic',true);},
    'auto-twin':()=>{twinDraft=autoTwin(p());twinFormation(true);},'auto-oath':()=>{const ids=oathDeck(p(),oathPick);if(!ids){toast(tx('ui.app.afterRender.18', {}, '조건에 맞는 동료가 부족해요'));return;}if(act('deck',{ids},false).ok)oathPrepare();},
    'auto-prepare':()=>{const back=modalInfo,before=teamPower(p()),deck=autoDeck(p()),relics=autoRelics(p()),same=(a,b)=>[...a].sort().join()===[...b].sort().join(),changed=!same(deck,p().deck)||(featureOpen(p(),'relic')&&relics.length&&!same(relics,p().equipped));if(!changed){toast(tx('ui.app.afterRender.19', {}, '지금 편성이 자동 편성과 같아요'));return;}if(!act('deck',{ids:deck},false).ok)return;if(featureOpen(p(),'relic')&&relics.length&&!act('relics',{ids:relics},false).ok)return;prepare(back.stage,back.kind);const after=teamPower(p());toast(after>=before?tx('ui.app.afterRender.20', {v1: fmt(before), v2: fmt(after)}, `전투력 {v1} → {v2}`):tx('ui.app.afterRender.21', {}, '역할을 맞춰 편성했어요'));},
    // An arrival (a new part, a reward companion) has its own screen right after the result; the next sortie waits for it.
    'next-stage':()=>{const arriving=arrival;close();if(arriving)return;const go=()=>lateNoticeThen(()=>prepare(Number(d.stage)));if(!maybeUnlockNews(go))go();},
    ...(!__GARDEN_PUBLIC_WEB__?{
    'trial-start':()=>{if(!UNLOCKED)return;show(tx('ui.app.afterRender.22', {}, '신규 플레이 체험'),'',`<p class="subtext">지금 프로필은 따로 보관하고, 처음 시작하는 프로필로 바꿉니다. 체험을 끝내면 지금 상태로 돌아옵니다.</p>`,`<div class="dialog-buttons"><button class="secondary" data-action="settings">취소</button><button class="primary" data-action="trial-start-confirm">시작</button></div>`,'trial-confirm');},
    'trial-start-confirm':()=>{if(!UNLOCKED||p().trial)return;try{localStorage.setItem(SAVE_KEY+'.backup',store.raw||JSON.stringify(p()));const r=store.import(JSON.stringify(createProfile(Date.now(),{trial:true})));if(!r.ok){toast(r.message);return;}location.reload();}catch{toast(tx('ui.app.afterRender.25', {}, '프로필을 보관할 수 없어요.'));}},
    'trial-end':()=>{if(!UNLOCKED||!p().trial)return;show(tx('ui.app.afterRender.26', {}, '체험 끝내기'),'',`<p class="subtext">보관한 프로필로 돌아갑니다.</p>`,`<div class="dialog-buttons"><button class="secondary" data-action="settings">취소</button><button class="primary" data-action="trial-end-confirm">돌아가기</button></div>`,'trial-confirm');},
    'trial-end-confirm':()=>{if(!UNLOCKED||!p().trial)return;try{const raw=localStorage.getItem(SAVE_KEY+'.backup');if(!raw){toast(tx('ui.app.afterRender.29', {}, '보관된 테스트 프로필이 없어요.'));return;}const r=store.import(raw);if(!r.ok){toast(r.message);return;}localStorage.removeItem(SAVE_KEY+'.backup');location.reload();}catch{toast(tx('ui.app.afterRender.30', {}, '프로필을 복원할 수 없어요.'));}},
    }:{}),
  };actions[d.action]?.();
});
// Every press gets a small sparkle; the summon stage skips to the full result.
document.addEventListener('pointerdown',e=>{
  const b=e.target.closest?.('.primary,.secondary,.nav-item,.lb-btn,.cc,.skill-button,.tabbar button,.slot,.frame,.tray-gift');
  if(b&&!b.disabled)tapSpark(e.clientX,e.clientY,b.classList.contains('primary')?'#ffe39a':'#cfe2ff');
  if(e.target.closest?.('button'))return;
  // The first spotlight tap settles the sequence. The next tap advances one result.
  // Anywhere else on the summon stage, including the meteor, opens every card.
  if(modal==='draw'&&$('sheet').classList.contains('spotting')){advanceSpotlight();return;}
  if(e.target.closest?.('.reveal-stage'))skipReveal();
},{passive:true});
document.addEventListener('change',e=>{if(e.target.id==='quality-select')act('setting',{id:'quality',value:e.target.value},false);});
document.addEventListener('submit',e=>{if(e.target.id!=='rank-form')return;e.preventDefault();void ranks?.register(qs('#rank-id').value);});
$('backup-input').addEventListener('change',async e=>{const file=e.target.files?.[0];e.target.value='';if(!file)return;if(file.size>2*1024*1024){toast(tx('ui.app.afterRender.31', {}, '백업 파일은 2MB 이하만 가능합니다.'));return;}try{const raw=await file.text();if(!JSON.parse(raw)){toast(tx('ui.app.afterRender.32', {}, '올바른 백업 파일이 아닙니다.'));return;}show(tx('ui.app.afterRender.33', {}, '백업을 복원할까요?'),tx('ui.app.afterRender.34', {}, '데이터'),`<p class="subtext">현재 진행 데이터가 선택한 백업으로 교체됩니다. 필요하면 먼저 현재 데이터를 백업하세요.</p>`,`<div class="dialog-buttons"><button class="secondary" data-action="export">현재 데이터 백업</button><button id="confirm-import" class="primary">복원</button></div>`,'import');$('confirm-import').onclick=()=>{const result=store.import(raw);telemetry?.backup('import',result.ok?'success':'failure');toast(result.ok?tx('ui.app.afterRender.37', {}, '백업을 복원했습니다.'):result.message);if(result.ok){close();screen='home';run=null;render();}};}catch{toast(tx('ui.app.afterRender.38', {}, '백업 파일을 읽을 수 없습니다.'));}});
document.addEventListener('keydown',e=>{if(lobbyView&&e.key==='Escape'){setLobbyView(false);e.preventDefault();return;}if(!modal)return;if(e.key==='Escape'){if(modal!=='reward'){close();}e.preventDefault();}if(e.key==='Tab'){const buttons=Array.from($('sheet').querySelectorAll('button:not(:disabled),summary,input,select,[tabindex="0"]')).filter(b=>b.offsetParent!==null),first=buttons[0],last=buttons[buttons.length-1];if(e.shiftKey&&(document.activeElement===first||document.activeElement===$('sheet'))){e.preventDefault();last?.focus();}else if(!e.shiftKey&&(document.activeElement===last||document.activeElement===$('sheet'))){e.preventDefault();first?.focus();}}});
document.addEventListener('visibilitychange',()=>{if(document.hidden){if(run){saves.mark();saves.flush();}sound.suspend();lastFrame=0;accumulator=0;renderClock.reset();}else{lastFrame=0;renderClock.reset();if(!paused)sound.unlock();}});
window.addEventListener('pagehide',()=>{if(run){saves.mark();saves.flush();}});
window.addEventListener('storage',e=>{if(e.key===SAVE_KEY&&e.newValue!==store.raw){store.conflict=true;paused=true;wallet();}});
function frame(time){
  const dt=lastFrame?Math.min(.1,(time-lastFrame)/1000):0;lastFrame=time;
  if(run&&screen==='battle'&&!document.hidden){
    if(!paused&&!modal){
      if(coachHold)accumulator=0;else if(renderer.hitstop>0)renderer.hitstop=Math.max(0,renderer.hitstop-dt);else accumulator+=dt*speed*(slowmo>0?.3:1);slowmo=Math.max(0,slowmo-dt);let ticks=0;
      renderer.watchGold(run.gold);while(accumulator>=.05&&ticks++<5){const before=run.phase;E.step(run,.05);renderer.watchGold(run.gold);performanceStats.steps++;if(before!=='reward'&&run.phase==='reward')autoIn=-.5;autoIn+=.05;if(p().settings.auto&&!pointer&&autoIn>=.32){autoPlay(run);renderer.watchGold(run.gold);autoIn=0;}accumulator-=.05;}
      if(ticks)saves.mark();uiIn+=dt;
      const batch=run.events.splice(0),goldHolds=renderer.goldHolds.length;requestTrack?.observe(run,batch);for(const e of batch){renderer.event(e);if(e.type!=='hit'&&e.type!=='kill')sound.event(e);if(e.type==='skill')cutIn(e);}const spent=renderer.goldSpent;renderer.settleGold();
      saves.schedule();if(uiIn>.18||spent||renderer.goldPulse||goldHolds!==renderer.goldHolds.length){uiIn=0;updateBattle();if(tutorialRun)coachTick();}sound.battle=true;sound.boss=run.enemies.some(e=>e.boss);
      syncBattlePhase();
      if(run&&!paused&&['victory','defeat'].includes(run.phase))settle();
    }
    const renderDt=renderClock.next(time,paused||!!modal);if(run&&renderDt!==null){renderer.draw(run,renderDt);performanceStats.renders++;}
  }else sound.battle=false;
  requestAnimationFrame(frame);
}
// Refresh the rotating content only when it changes. Digits tick in place.
function tickPeriods(at){
  const expired=root=>[...root.querySelectorAll('[data-period-end]')].some(n=>Number(n.dataset.periodEnd)<=at);
  if(expired($('content')))refreshBehind();
  if(modal&&expired($('sheet-body'))){
    if(modal==='rates')rates();
    else if(modal==='pity')pitySheet();
    else if(modal==='records')records();
    else if(modal==='info'){
      if(modalInfo==='oath'||modalInfo==='twin')modeInfo(activeEvent(at,eventFlip()));
      else modeInfo(modalInfo);
    }
  }
  for(const node of document.querySelectorAll('[data-countdown]'))changedText(node,remainingTime(Number(node.dataset.countdown)-at));
}
let lastBasket=-1;
setInterval(()=>{
  tickPeriods(now());
  if(screen==='garden'&&!modal){const st=basketState(p(),now()),ended=p().dispatches.some(d=>d.end<=now()&&document.querySelector(`.slot.running[data-dispatch-slot="${d.slot}"]`));
    if(ended||st.ready!==lastBasket){lastBasket=st.ready;refreshGarden();}else{const b=$('basket-sec')?.querySelector('.basket-info small');if(b&&!st.full)b.textContent=tx('ui.app.lastBasket.1', {v1: hm(st.nextIn)}, `다음 선물까지 {v1}`);}}
  if(screen==='home'&&$('idle-total')){const idle=idleReward(p(),now());$('idle-total').textContent=fmt(idle);$('idle-ring')?.style.setProperty('--fill',idleFill());const button=$('idle-claim');if(button)button.disabled=idle<1;
    const box=$('shards');if(box&&!p().lobby){const markup=shardsMarkup();if(box.childElementCount!==(markup.match(/class="shard"/g)||[]).length)box.innerHTML=markup;}}
  if(screen!=='battle'&&screen!=='draft')navDots();
},1000);
for(const img of document.querySelectorAll('img'))img.onerror=()=>{img.src=fallback('star_boy');};
document.addEventListener('error',e=>{if(e.target instanceof HTMLImageElement&&!e.target.dataset.memorial&&!e.target.dataset.fallback){e.target.dataset.fallback='1';e.target.src=fallback('star_boy');}},true);
// A url() inside a CSS variable is read from the stylesheet that uses it, and the web build keeps that in assets/: pass the full address.
const cssArt=(name,src,tail='')=>document.documentElement.style.setProperty(name,`url("${new URL(src,document.baseURI).href}")${tail}`);
// Bright ships its own portrait lobby room; the night lobby keeps the garden.
if(window.__ASTRA_ASSETS__?.lobby)cssArt('--lobby',window.__ASTRA_ASSETS__.lobby,' 50% 82%/cover');
cssArt('--garden',window.__ASTRA_ASSETS__?.garden||'./assets/merge/garden.webp');
for(const [name,id,path] of [['--greenhouse','greenhouse','./assets/merge/greenhouse.webp'],['--beds','greenhouse-beds','./assets/merge/greenhouse-beds.webp'],['--greenhouse-dawn','greenhouse-dawn','./assets/merge/greenhouse-dawn.webp'],['--beds-dawn','greenhouse-beds-dawn','./assets/merge/greenhouse-beds-dawn.webp'],['--gifts','gifts','./assets/merge/gifts.webp']])cssArt(name,window.__ASTRA_ASSETS__?.[id]||path);
for(const id of ['event-oath','event-twin']){const src=window.__ASTRA_ASSETS__?.[id];if(src)cssArt('--'+id,src);}
cssArt('--altar',window.__ASTRA_ASSETS__?.['summon-altar']||'./assets/merge/summon-altar.webp');
art.ready.then(()=>{if(art.failed.length){telemetry?.error('assets_failed');toast(tx('ui.app.cssArt.1', {}, '일부 그림을 불러오지 못해 대체 이미지로 표시합니다.'));}});
// Title: a quiet garden at night and the logo. The first touch enters (and unlocks sound, which needs a gesture).
// Automated browsers (screenshots, QA) skip it.
{const splash=$('splash');
  if(navigator.webdriver)splash?.remove();
  else if(splash){Promise.race([art.ready,new Promise(r=>setTimeout(r,1400))]).then(()=>setTimeout(()=>splash.classList.add('ready'),250));
    splash.addEventListener('click',()=>{if(!splash.classList.contains('ready')||splash.classList.contains('out'))return;sound.unlock();splash.classList.add('out');setTimeout(()=>splash.remove(),650);
      if(screen==='home'&&!FW.ftueNext(p()))setTimeout(()=>{const hero=HERO[p().partner];say(partnerLines(hero)[0]);},700);setTimeout(coachTick,700);});}}
if(p().beginner&&!p().beginner.closed&&!store.broken)act('tick',{},false);
$('app').dataset.solo=String(SOLO);syncFullscreen();render();requestAnimationFrame(frame);setTimeout(maybeLateNotice,700);
// Read-only diagnostics for offline QA. Mutations use real buttons or fixtures
// written to isolated browser storage before boot, never a production cheat UI.
if(!__GARDEN_PUBLIC_WEB__)window.STAR_GARDEN={get profile(){return p();},get audio(){return {scene:sound.scene(),music:sound.playing?.id||null,loading:sound.loading||null,fallback:sound.failed,voices:sound.voices};},get battle(){return run;},get screen(){return screen;},get performance(){return {...performanceStats,saveWrites:saves.writes,saveFailures:saves.failures,savePending:saves.pending!==null,quality:p().settings.quality,dpr:renderer?.dpr||0,particles:renderer?.particles.length||0,impacts:renderer?.fx.impacts.length||0};}};
