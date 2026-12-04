// Before/after review page for the ultimate and trait texts (2026-12-05).
// It extracts the base ref's defense/src and defense_expansion/src, runs the old and the new engine on the same
// two battle setups per companion, and writes one offline HTML page:
//   node defense/scripts/review-ultimate-text.mjs [--base origin/main] [--out defense/test-results/ultimate-text-review/index.html]
// Real screens come from capture-ultimate-text.mjs (shots.json beside the page) when it has been run first.
// The "before" column is real output of the base engine, not a mock-up. The page does not show the battle canvas.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {pathToFileURL,fileURLToPath} from 'node:url';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');
const arg=(name,fallback)=>{const i=process.argv.indexOf(name);return i>0?process.argv[i+1]:fallback;};
const base=arg('--base','origin/main'),out=path.resolve(root,arg('--out','defense/test-results/ultimate-text-review/index.html'));
const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'ult-review-'));
const tar=path.join(tmp,'base.tar');
execFileSync('git',['archive','--format=tar','-o',tar,base,'defense/src','defense_expansion/src'],{cwd:root});
execFileSync('tar',['-xf','base.tar'],{cwd:tmp});
const load=async dir=>({E:await import(pathToFileURL(path.join(dir,'src/combat/engine.js')).href),C:await import(pathToFileURL(path.join(dir,'src/content.js')).href)});
const engines={
  defense:{old:await load(path.join(tmp,'defense')),now:await load(path.join(root,'defense'))},
  expansion:{old:await load(path.join(tmp,'defense_expansion')),now:await load(path.join(root,'defense_expansion'))},
};

// Same setup for both engines. Units never attack during the preview; enemies stand still.
function arena({E,C},hero,{boss=false,debuffs=false,waveTime=0}={}){
  const deck=[hero,...C.DEFAULT_DECK.filter(id=>id!==hero)].slice(0,5);
  const s=E.newRun({deck,seed:7,crit:null}),template=s.board.find(Boolean);
  s.board.fill(null);s.events=[];
  s.board[12]={...template,uid:s.nextId++,hero,rank:3,priority:'first',cooldown:100,windup:0,disabled:0,cursed:false,birthWave:1,...(hero==='miracle_larva'?{form:'miracle_larva'}:{})};
  const specs=boss?[{kind:'boss',hp:5e6,progress:1600},{kind:'grunt',hp:1e6,progress:1900},{kind:'grunt',hp:1e6,progress:1960}]:[{kind:'grunt',hp:1e6,progress:900},{kind:'grunt',hp:1e6,progress:960},{kind:'grunt',hp:1e6,progress:1020}];
  s.queue=specs.map(p=>({kind:p.kind,hp:p.hp}));
  for(let i=0;i<specs.length;i++){s.spawnIn=0;E.step(s,.001);}
  for(const [i,e] of s.enemies.entries())Object.assign(e,{progress:specs[i].progress,speed:0,skillIn:1e6,shield:0});
  s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=1e6;s.gauge=120;s.gold=200;s.sunlight=3;s.waveTime=waveTime;
  if(debuffs){
    s.health=8;
    for(const e of s.enemies){
      const until=s.time+6;
      e.statusEffects=[...(e.statusEffects||[]),{type:'burn',source:'review:burn',owner:hero,amount:5,until},{type:'divine',source:'review:divine',owner:hero,amount:3,until},{type:'stun',source:'review:stun',owner:null,amount:1,until:s.time+1},{type:'poison',source:'review:poison',owner:hero,amount:24,until:s.time+8,power:40}];
      e.slowEffects=[...(e.slowEffects||[]),{source:'review:slow',owner:hero,amount:.3,until}];
    }
    E.step(s,.001);
  }
  for(const u of s.board)if(u){u.cooldown=100;u.windup=0;}
  return s;
}
const SCENES=[
  {id:'plain',name:'일반 적 3명',note:'보스 없음 · 디버프 없음 · 웨이브 시작 직후',opts:{}},
  {id:'boss',name:'보스 + 조건 충족',note:'보스 1·일반 2(코어 근처) · 화상·성광3·감속·기절·중독24 · 코어 위기 · 웨이브 20초',opts:{boss:true,debuffs:true,waveTime:20}},
];
const preview=(eng,hero,scene)=>{try{const s=arena(eng,hero,scene.opts),p=eng.E.castPreview(s,hero);return p?{name:p.name||null,lines:p.lines,boost:p.boost||null}:{error:'미리보기 없음'};}catch(error){return {error:String(error.message||error)};}};

// Word-level diff (LCS over spaces) for the static texts.
const esc=t=>String(t).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
function diff(a,b){
  const x=String(a).split(/(\s+)/),y=String(b).split(/(\s+)/),n=x.length,m=y.length,L=Array.from({length:n+1},()=>new Int32Array(m+1));
  for(let i=n-1;i>=0;i--)for(let j=m-1;j>=0;j--)L[i][j]=x[i]===y[j]?L[i+1][j+1]+1:Math.max(L[i+1][j],L[i][j+1]);
  const before=[],after=[];let i=0,j=0;
  while(i<n&&j<m){if(x[i]===y[j]){before.push(esc(x[i]));after.push(esc(y[j]));i++;j++;}else if(L[i+1][j]>=L[i][j+1]){before.push(`<del>${esc(x[i])}</del>`);i++;}else{after.push(`<ins>${esc(y[j])}</ins>`);j++;}}
  while(i<n)before.push(`<del>${esc(x[i++])}</del>`);while(j<m)after.push(`<ins>${esc(y[j++])}</ins>`);
  return {before:before.join(''),after:after.join('')};
}

// Why each companion changed. Shared rules are in RULES; these are the companion-specific checks.
const NOTES={
  gold_dragon:['카드: "별빛을 모은 뒤"는 별빛 자원을 모으는 것처럼 읽혀 "힘을 모은 뒤"로 바꿈.','카드: "발사 순간 공격력의 22배"가 개전 특성(+100%)과 연결되지 않아, 언제 쓰면 강해지는지를 22배(웨이브 시작 후 5초 안에 쓰면 44배)로 직접 적음.','카드·전투: 모으는 5초 동안 기본 공격을 하지 않는 대가가 빠져 있어 추가.','전투: "현재 배치 기준", "실제 대상과 피해는 발사 순간에 정해집니다"는 "5초 뒤"에서 복원되는 단서라 삭제. 강화 칩을 다른 조건부 필살기와 같은 강화/강화 대기로 바꾸고, 대기일 때 5초 안에 쓰면 몇 피해인지 알려 줌.'],
  demon_king:['전투: 반경·디버프 종류 수·배율 두 줄을 한 줄(대상 수와 피해 숫자)로 줄임. 디버프 종류 수는 강화 칩에 있음.','전투: 강화 대기 안내를 "1종당 +4배" 공식 대신 1종마다 더해지는 피해 숫자로.'],
  miracle_larva:['전투: "미라클윙 50% · 어비스윙 50%"를 카드와 같은 문장(각각 50% 확률로 …)으로. 확률 정보는 유지.'],
  zeke:['카드·전투: 필살기 화상 지속시간(7초) 추가. 중독 필살기는 "12초간 중독 N중첩"으로 적는데 화상만 빠져 있었음.','전투: 피해와 화상을 한 줄로, 화상은 초당 피해 숫자로.','전투: 강화 칩을 다른 필살기와 같은 \'강화\'로(이유인 코어 생명력은 화면에 보임).'],
  rumi:['꿈의 형태: 연출 문구와 "모두 합쳐 공격력 50배" 공식을 빼고 3번·마지막 한 번 피해와 합계 피해만.'],
  luna:['전투: "처형 기준" 대신 카드와 같은 "체력 40% 이하". 조건부 필살기라 강화 칩(강화 N명/강화 대기) 추가.'],
  cinderella:['전투: 표현만 카드와 같게(10초간 …증가, 기본 공격).'],
  snow_rabbit:['전투: 빙결·감속을 한 줄로. 보스 빙결 시간은 보스가 있을 때만 괄호로.'],
  avalanche_maid:['전투: 조건부(기절·빙결 12배)라 강화 칩 추가. 감속을 같은 줄에.'],
  night_rabbit:['전투: 배율만 뺌.'],
  guardian:['전투: "보스는 절반만 밀려나고 절반 동안 기절합니다" 일반 규칙 문장을 빼고, 보스가 있을 때 그 보스의 실제 밀쳐내기·기절 값을 괄호로.','전투: "밀어내며"를 카드와 같은 "밀쳐내며"로.','카드: \'코어 근처의 적은 … 밀쳐내고 기절시킵니다\'가 적이 하는 일처럼 읽혀 \'밀려나며 … 기절합니다\'로.'],
  storm_sage:['꾹 누르기에서 잘리던 기절 시간(일반·보스) 복구.','전투: "경로 1,234 쪽으로 65% 끌어당깁니다"의 경로 좌표는 플레이어가 읽을 수 없는 숫자라 카드와 같은 "앞쪽으로 끌어당겨"로.','전투: 기절 면역 보스에게는 숫자 대신 (보스 면역).'],
  lightning_sage:['전투: 기절을 한 줄로. 보스 값은 보스가 있을 때만.'],
  red_dragon:['카드·전투: 화상 지속시간(7초) 추가, 초당 피해 숫자.'],
  flame_sage:['카드·전투: 화상 지속시간(7초) 추가. 조건부(화상 10배)라 강화 칩 추가.'],
  mushroom_king:['꾹 누르기에서 잘리던 "중독 20중첩 이상 → 남은 중독 피해 30% 즉시" 복구(대상이 없으면 강화 대기 안내로).','전투: "독"을 상태 이름인 "중독"으로, 중첩당 초당 피해를 같은 줄 괄호로.'],
  great_detective:['전투: "상한까지 늘어납니다" 일반 규칙 문장 삭제(노출 상한은 상태 설명에 있음).'],
  siren:['전투: 다른 필살기 강화와 겹칠 때만 큰 쪽만 적용된다고 알림(하모니어스에만 있던 문장을 같은 효과 모두에).'],
  phantom:['꾹 누르기에서 잘리던 중독 중첩당 초당 피해 복구.','전투: 보스는 절반만 밀려나는 것을 보스가 있을 때만 그 보스의 실제 거리로 괄호 표시.'],
  queen:['전투: "골드 20"을 카드와 같은 "20G"로. 웨이브 1회 규칙 문장은 넣지 않고 "이미 적용 중" 상태만.'],
  galaxy_whale:['꾹 누르기에서 잘리던 4초간 60% 감속 복구, 끌어당기기와 한 줄로.','전투: 경로 좌표 숫자 삭제. 성광 조건부라 강화 칩 추가, 대기일 때 1중첩당 더해지는 피해 숫자.'],
  silver_rabbit:['전투: 카드와 같은 문장 순서. 다른 공격 속도 강화와 겹칠 때만 알림.'],
  ancient_dragon:['전투: 다른 공격력 강화와 겹칠 때만 알림.'],
  time_ruler:['전투: 적이 1명일 때만 다른 문장이던 것을 하나로. "멈춥니다"를 실제 상태인 "기절"로. 보스는 절반만 되돌아가는 것을 보스가 있을 때만 괄호로.','카드·전투: \'6초 전 위치\'는 실제 동작(이동 속도로 6초 동안 이동하는 거리만큼 되돌림)과 달라 감속·기절했던 적에서 어긋나므로 실제 동작대로 고침(GPT Sol 감사).'],
  doom:['전투: "남은 골드 40마다 +1배" 공식과 "골드 40을 사용합니다"(버튼에 40G 표시) 삭제. 지금 피해 숫자만.'],
  santa:['전투: 카드와 같은 문장. 겹침 알림.'],
  jasmine:['꾹 누르기에서 잘리던 "기절·저주 해제" 복구, 피해와 같은 줄로.','전투: 큐어마스터와 같은 "지금 기절·저주 상태인 동료 N명" 표시(같은 효과는 같은 표기).'],
  star_boy:['전투: "써"를 카드와 같은 "소모해"로. 공식은 넣지 않음.'],
  time_magician:['전투: 카드와 같은 문장.'],
  cherry_prince:['전투: "불이 꺼지거나 성광이 흩어지기 전에 맞아야 강화가 유지됩니다"는 강화 칩으로 이미 보이는 상태라 삭제. 대기 안내를 카드 표현(화상 또는 성광 3중첩 상태)으로.'],
  frost_witch:['꾹 누르기에서 잘리던 노출(받는 피해 +15%)과 처치 시 주변 일반 적 빙결 복구.','전투: 4줄을 2줄로(피해+감속+노출 / 겨울 동안 빙결).'],
  harmonious:['전투: "각성·가속 같은 다른 필살기 버프와 겹치면 큰 쪽만" 일반 문장을, 실제로 겹칠 때만 그 효과 이름과 숫자로 알리도록 바꾸고 같은 강화 필살기 모두에 적용.'],
  aurora:['전투: 두 줄을 한 줄로.'],
  behemoth:['전투: 배율·"훈련으로 범위 +N%"(훈련 화면에 표시)·적이 하나일 때 줄 삭제. 지금 한 번에 들어가는 피해 숫자는 유지.'],
  underdog:['전투: 배율만 뺌. 무적·기절 면역 동료 예외는 넣지 않음(면역은 큐어마스터·엔트로피 설명에 있음).'],
  toffee_apple:['전투: 특성 누적(애플봄 N회 · 공격력 +N%)은 유닛 카드 특성 줄에 이미 있어 필살기에서 삭제. 설치 개수를 지금 N/5개로.'],
  joker:['전투: 카오스 상태의 특성(기본 공격 5가지 디버프)은 유닛 카드에 있어 필살기에서 삭제. 카오스가 되는 순간에는 바뀌는 효과라 유지.'],
  sunflower:['전투: "햇빛 N개"를 카드와 같은 "N중첩"으로, 배율 삭제.'],
  antropy:['전투: 카드와 같은 문장. "적 N기"를 "N명"으로.'],
  cure_master:['전투: "행동불능"을 실제 상태 이름(기절·저주)으로. 자스민·대천사와 같은 표기.'],
  ash:['전투: 대상 수 추가, 배율 삭제.'],
  venom:['전투: 팬텀·머쉬룸킹과 같이 중독 중첩당 초당 피해 추가.'],
  ancient_soul:['카드: 마왕과 같은 효과라 같은 문장(디버프 목록, 1종당 +1.5배, 디버프는 유지).','특성: "관통하며"를 "일직선으로 관통하며", 성광 "1중첩(최대 3중첩)" 추가. 화상(4초)이 성광의 7초로 읽히지 않게 화상을 앞으로.','전투: 마왕과 같은 강화 칩과 피해 숫자.'],
  victoria:['특성: 실제 공격 방식(일직선 관통)이 빠져 있어 추가. "여러 빅토리아는 중첩되지 않습니다"는 세이렌·에인션트드래곤 오라와 같은 일반 규칙이라 삭제.','카드·전투: 골드드래곤과 같은 "힘을 모은 뒤", 모으는 동안 기본 공격 없음 추가. "차지 완료 시 다시 결정" 단서 삭제.'],
  deep_lord:['특성: "심해의 인장으로 표시"는 화면에서 보이는 것이라 삭제, "기본 공격 시" 추가.','카드: 조건 배율을 다른 필살기와 같은 괄호 표기(3배(…9배))로, "경로 뒤로 밀친 뒤"를 "밀쳐내며"로.','전투: 강화 칩, 강화된 적의 밀쳐내기·기절.'],
  sakura:['특성: "강한 화상"을 무엇이 강한지(필살기 위력) 알 수 있게, 노출을 다른 동료와 같은 "노출(받는 피해 +10%)"로.','카드: "맞은 적을" 삭제(범위 필살기 공통).','전투: "보스 기절 N초" 별도 줄을 다른 필살기와 같은 괄호 표기로. "기절에 면역인 적" 줄 삭제.'],
  dainichi_nyorai:['특성: 공격 방식(자기 칸 주변 반경 260) 추가. "아군 강화 종류"를 "모든 동료에게 걸린 강화 효과"로, "범위 공격이"를 "기본 공격 시"로.','카드: "압축"이 걸려 있던 강화를 없앤다는 뜻임을 "해제하고"로 분명히. 이후 버프를 다른 필살기와 같은 문장으로.','전투: 지금 해제될 강화 효과 이름을 보여 줌(쓰면 사라지는 비용).'],
  gumiho:['특성: 공격 방식(튀는 공격 65%) 추가. "편성한 5명의 등급이 모두 같으면"을 언더독과 같은 "같은 등급의 동료로만 편성하면"으로. 소환된 임시 동료 문장 삭제(산타 소환도 편성 안에서 나옴).','전투: 같은 적 여러 번 문장 삭제(카드에 있음).'],
  archangel:['특성: "1.5배 피해"를 다른 동료와 같은 "피해가 50% 증가"로, "일직선으로 관통".','카드·전투: 자스민과 같은 "기절과 저주를 해제", 성광 "1중첩".'],
  sylphid:['특성: 연장 조건이 실피드의 처치임을 명시.','카드: 시간순(피해·감속 → 12초 강화)으로, 시간의마술사와 같은 문장.'],
  succubus:['카드: 혹한의마녀와 같은 "N초간 감속과 노출(…)을 부여" 순서, "추가로" 삭제.','전투: 이미 감속 상태 조건이라 강화 칩 추가.'],
  skull_dragon:['카드·전투: 토피애플과 같은 "시전한 스컬드래곤은 …기절합니다". 보호 효과 예외 줄은 토피애플·언더독처럼 넣지 않음.'],
  mad_scientist:['특성: "중첩되지 않습니다" 일반 규칙 삭제. 잠기는 것은 효과를 받는 동료(영웅)의 필살기 전체.','카드: 중독 중첩 수(3중첩)가 빠져 있어 추가. 조건 배율을 괄호 표기로.','전투: 강화 칩, 중독 중첩당 초당 피해.'],
  crystal_dancer:['특성: 공격 방식(튀는 공격 65%) 추가, "회피·되돌려줍니다"를 실제 동작(막고, 피해 주고, 기절)으로.','카드: 조건 배율을 괄호 표기로. 전투: "보스는 절반이며 연속 필살기 제어는 추가로 절반" 일반 규칙을 보스 실제 값 괄호로.'],
  blessing_tail:['특성: 공격 방식(일직선 관통) 추가, 머쉬룸킹과 같은 "…을 합성하면" 표기, 성광 1중첩.','카드: 조건 배율을 괄호 표기로. 전투: 강화 칩.'],
  marshmallow:['특성: "태양의 축복을 남깁니다"를 실제 효과(모든 동료 공격 속도 +20%)로, 합성 표기 통일.','전투: 화상 초당 피해.'],
  mimic:['특성: 여왕과 같은 "1성 기준 NG를 획득합니다(성급당 +NG)" 표기. "저주받지 않은" 일반 규칙 삭제.','카드: "보물상자를 열어" 삭제, "얻습니다"를 "획득합니다"로.'],
  silent_librarian:['특성·카드: "적 전체에"를 "적 전체에게"로, 기절을 다른 필살기와 같은 "N초간 기절시키며"로.'],
};
const RULES=[
  ['꾹 누르기 카드','앞 2줄만 보여 주던 것을 모든 줄을 보여 주도록 바꿈. 사용자가 짚은 누락(자스민·혹한의마녀·머쉬룸킹·팬텀·폭풍의현자·은하고래)은 모두 3번째 줄 이후가 잘린 것이었음. 그래서 줄 수도 최대한 줄임(대부분 1~2줄).'],
  ['피해','지금 들어가는 피해 숫자만 씀. "공격력 N배"는 숫자에 이미 들어 있어 뺌(카드 설명에는 배율 유지). 공식(별빛 1당 0.5배, 햇빛 1중첩당 +4배, 골드 40마다 +1배)은 넣지 않음.'],
  ['상태 효과','카드 설명과 같은 낱말: "N초간 X% 감속", "N초간 기절/빙결", "노출(받는 피해 +N%)", "N초간 중독 N중첩(중첩당 초당 N 피해)", "7초간 화상(초당 N 피해)". 낱말이 상태 사전과 같아 눌러서 설명을 볼 수 있음.'],
  ['보스','"보스는 절반" 같은 일반 규칙 문장은 쓰지 않음. 보스가 전장에 있을 때만 그 보스에게 실제로 걸리는 값(절반, 2초 안에 다시 걸면 또 절반)을 숫자 바로 뒤 괄호로: 1.5초간(보스 0.8초).'],
  ['조건부 필살기','조건이 대상마다 다른 필살기는 모두 같은 강화 칩: 강화 / 강화 N명 / 강화 대기. 대기일 때 조건과 강화된 피해 숫자를 한 줄로.'],
  ['강화 버프','같은 종류 필살기 강화(공격력·공격 속도)는 큰 쪽만 적용되므로, 실제로 겹칠 때만 그 효과 이름과 숫자를 알림.'],
  ['넣지 않은 것','무적·기절 면역 동료 예외(면역 쪽 설명에 있음), 웨이브 1회 규칙(여왕, "적용 중" 표시로 보임), 골드 비용(버튼에 표시), 베히모스 범위(훈련 화면에 표시), 토피애플·조커의 특성 상태(유닛 카드 특성 줄에 표시).'],
];

const rarityOf=(C,id)=>Object.entries(C.RARITY_GROUPS||{}).find(([,ids])=>ids.includes(id))?.[0]||C.HERO[id]?.rarity||'';
const companions=[];
for(const [product,pair] of Object.entries(engines)){
  const ids=product==='defense'?pair.now.C.HEROES.map(h=>h.id).filter(id=>!pair.now.E.MIRACLE_FORMS?.[id]||id==='miracle_larva'):pair.now.C.HEROES.map(h=>h.id).filter(id=>!engines.defense.now.C.HERO[id]);
  for(const id of ids){
    const oldHero=pair.old.C.HERO[id],newHero=pair.now.C.HERO[id];
    companions.push({id,product,name:newHero.name,rarity:newHero.rarity||rarityOf(pair.now.C,id),skillName:newHero.skill.name,cost:newHero.skill.cost,gold:newHero.skill.goldCost||0,
      skill:diff(oldHero.skill.text,newHero.skill.text),skillChanged:oldHero.skill.text!==newHero.skill.text,
      trait:diff(oldHero.trait.text,newHero.trait.text),traitChanged:oldHero.trait.text!==newHero.trait.text,
      scenes:Object.fromEntries(SCENES.map(scene=>[scene.id,{old:preview(pair.old,id,scene),now:preview(pair.now,id,scene)}])),
      notes:NOTES[id]||[]});
  }
}
fs.rmSync(tmp,{recursive:true,force:true});

const shotsFile=path.join(path.dirname(out),'shots.json'),shots=fs.existsSync(shotsFile)?JSON.parse(fs.readFileSync(shotsFile,'utf8')):[];
const data=JSON.stringify({shots,base,made:new Date().toLocaleString('ko-KR',{dateStyle:'medium',timeStyle:'short'}),scenes:SCENES.map(({id,name,note})=>({id,name,note})),rules:RULES,companions}).replace(/</g,'\\u003c');
const html=`<!doctype html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>필살기 설명 전후 비교</title>
<style>
:root{--bg:#0f1226;--card:#171b36;--line:#2a3060;--text:#eef0ff;--sub:#a9afd6;--dim:#6f76a8;--gold:#f6d27a;--ins:#1f6f4a;--del:#7a2c3a;--cut:#3a2030}
@media (prefers-color-scheme: light){:root:not([data-theme=dark]){--bg:#f4f5fb;--card:#fff;--line:#d9dcef;--text:#1b1e33;--sub:#4a4f75;--dim:#8a8fb3;--gold:#9a6a10;--ins:#c9efd9;--del:#f6d0d6;--cut:#f7e3e6}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:14px/1.6 system-ui,-apple-system,"Malgun Gothic",sans-serif;word-break:keep-all}
header{padding:20px 16px 8px;max-width:1180px;margin:auto}h1{font-size:20px;margin:0 0 4px}header p{margin:0;color:var(--sub)}
.rules{max-width:1180px;margin:10px auto;padding:0 16px}.rules details{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:10px 14px}
.rules summary{cursor:pointer;font-weight:700}.rules dl{display:grid;grid-template-columns:120px 1fr;gap:6px 12px;margin:10px 0 0}.rules dt{color:var(--gold);font-weight:700}.rules dd{margin:0}
.bar{position:sticky;top:0;z-index:5;background:var(--bg);border-bottom:1px solid var(--line)}.bar>div{max-width:1180px;margin:auto;padding:10px 16px;display:flex;flex-wrap:wrap;gap:8px;align-items:center}
.seg{display:inline-flex;border:1px solid var(--line);border-radius:999px;overflow:hidden}.seg button{border:0;background:transparent;color:var(--sub);padding:6px 12px;font:inherit;cursor:pointer}.seg button[aria-pressed=true]{background:var(--gold);color:#241a00;font-weight:700}
input[type=search]{flex:1;min-width:140px;padding:7px 12px;border-radius:999px;border:1px solid var(--line);background:var(--card);color:var(--text);font:inherit}
label.chk{color:var(--sub);display:inline-flex;gap:6px;align-items:center}.count{color:var(--dim);font-size:12px}
main{max-width:1180px;margin:auto;padding:12px 16px 60px;display:grid;gap:14px}
.co{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:14px}
.co h2{font-size:16px;margin:0;display:flex;gap:8px;align-items:baseline;flex-wrap:wrap}.co h2 small{color:var(--sub);font-weight:400}.tag{font-size:11px;padding:1px 7px;border-radius:999px;border:1px solid var(--line);color:var(--sub)}
.pair{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-top:10px}@media (max-width:720px){.pair{grid-template-columns:1fr}}
.col h3{font-size:12px;color:var(--dim);margin:0 0 4px;font-weight:600}
.tip{background:#0c1030;color:#e9ecff;border:1px solid #3b4384;border-radius:12px;padding:9px 11px;font-size:12.5px}
.tip .hd{display:flex;justify-content:space-between;gap:8px;margin-bottom:3px}.tip .hd b{font-size:14px;color:#fff}.tip .hd span{color:#f6d27a;font-size:11px;font-weight:800}
.chip{display:inline-block;margin:2px 0 4px;padding:1px 8px;border-radius:999px;font-size:11px;font-weight:800;border:1px solid #5a6199;color:#aab0e0}.chip.on{background:linear-gradient(180deg,#fff1b8,#f4c95d);color:#2b1a00;border-color:#ffe39a}
.tip p{margin:2px 0}.tip p.hint{color:#9aa1d4;font-size:11px}.tip p.cut{color:#ffb3c0;background:#3a1a28;text-decoration:line-through;text-decoration-color:#ff6b81;border-radius:6px;padding:0 4px}
.cutnote{font-size:11px;color:#ff9fb0;margin-top:4px}
.txt{background:transparent;border:1px dashed var(--line);border-radius:10px;padding:8px 10px}
del{background:var(--del);text-decoration:line-through;border-radius:3px}ins{background:var(--ins);text-decoration:none;border-radius:3px}
.notes{margin:10px 0 0;padding-left:18px;color:var(--sub)}.same{color:var(--dim);font-size:12px}
.sec{margin-top:12px;font-weight:700;font-size:13px}
.err{color:#ff9fb0}
.shots{display:grid;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:10px;margin-top:10px}.shots figure{margin:0}.shots img{width:100%;border-radius:10px;border:1px solid var(--line)}.shots figcaption{font-size:12px;color:var(--sub)}
</style></head><body>
<header><h1>필살기·특성 설명 전후 비교</h1><p>왼쪽은 기준 <b id="base"></b>의 실제 엔진 출력, 오른쪽은 이번 수정입니다. 같은 전투 상황을 두 엔진에 넣어 뽑았습니다. <span id="made"></span></p></header>
<section class="rules"><details open><summary>공통 기준 (모든 필살기에 같게 적용)</summary><dl id="rules"></dl></details></section>
<div class="bar"><div>
<span class="seg" id="prod"><button data-v="all" aria-pressed="true">전체</button><button data-v="defense" aria-pressed="false">원본·공개판</button><button data-v="expansion" aria-pressed="false">확장본 신규 16</button></span>
<span class="seg" id="scene"></span>
<label class="chk"><input type="checkbox" id="changed" checked>바뀐 것만</label>
<input type="search" id="q" placeholder="동료·필살기 이름 검색"><span class="count" id="count"></span>
</div></div>
<section class="rules" id="screens"></section>
<main id="list"></main>
<script>
const D=${data};
const $=id=>document.getElementById(id),esc=t=>String(t).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
$('base').textContent=D.base;
const NAME=Object.fromEntries(D.companions.map(c=>[c.id,c.name]));
if(D.shots.length){const fig=(s,cap)=>'<figure><img loading="lazy" src="shots/'+s.file+'" alt="'+esc(cap)+'"><figcaption>'+esc(cap)+'</figcaption></figure>';
  const tips=D.shots.filter(s=>s.kind==='tip'&&s.size==='390'),heroes=[...new Set(tips.map(s=>s.hero))];
  const pick=(k,v)=>D.shots.find(s=>s.kind===k&&s.version===v);
  $('screens').innerHTML='<details open><summary>실제 게임 화면 (같은 저장 전투를 이전·이후 빌드로 열어 필살기 버튼을 꾹 누른 상태)</summary>'+
   '<p class="same">390×844 기준. 보스 1·코어 근처 일반 적 2, 웨이브 20초. 정원 도착 알림은 시험용 저장에서 뜨는 것입니다.</p>'+
   heroes.map(h=>'<div class="sec">'+esc(NAME[h]||h)+'</div><div class="shots">'+['old','now'].map(v=>{const s=tips.find(t=>t.hero===h&&t.version===v);return s?fig(s,(v==='old'?'이전':'이후')+' · '+(NAME[h]||h)):'';}).join('')+'</div>').join('')+
   '<div class="sec">작은 화면 360×740 (이후)</div><div class="shots">'+D.shots.filter(s=>s.kind==='tip'&&s.size==='360').map(s=>fig(s,'360 · '+(NAME[s.hero]||s.hero))).join('')+'</div>'+
   '<div class="sec">편성 버튼: 동료 상세 창 (이전 · 이후) 과 출격 준비 창 (기준)</div><div class="shots">'+[['hero-sheet','old','동료 상세 · 이전 (편성이 오른쪽 금색)'],['hero-sheet','now','동료 상세 · 이후 (편성이 왼쪽 남색)'],['prepare-sheet','now','출격 준비 · 편성은 왼쪽 남색']].map(([k,v,c])=>pick(k,v)?fig(pick(k,v),c):'').join('')+'</div></details>';}$('made').textContent='생성 '+D.made;
$('rules').innerHTML=D.rules.map(([k,v])=>'<dt>'+esc(k)+'</dt><dd>'+esc(v)+'</dd>').join('');
let prod='all',scene=D.scenes[0].id;
$('scene').innerHTML=D.scenes.map((s,i)=>'<button data-v="'+s.id+'" aria-pressed="'+(i===0)+'" title="'+esc(s.note)+'">'+esc(s.name)+'</button>').join('');
const tip=(c,p,old)=>{if(p.error)return '<div class="tip err">'+esc(p.error)+'</div>';
  const shown=old?p.lines.slice(0,2):p.lines,hidden=old?p.lines.slice(2):[];
  return '<div class="tip"><div class="hd"><b>'+esc(p.name||c.skillName)+'</b><span>★'+c.cost+(c.gold?' · '+c.gold+'G':'')+'</span></div>'+
   (p.boost?'<span class="chip'+(p.boost.on?' on':'')+'">'+esc(p.boost.label)+'</span>':'')+
   shown.map(l=>'<p>'+esc(l)+'</p>').join('')+hidden.map(l=>'<p class="cut">'+esc(l)+'</p>').join('')+
   (p.boost&&p.boost.hint?'<p class="hint">'+esc(p.boost.hint)+'</p>':'')+'</div>'+(hidden.length?'<div class="cutnote">줄 그은 '+hidden.length+'줄은 이전 꾹 누르기 카드에서 잘려 보이지 않던 내용입니다.</div>':'');};
const changed=c=>c.skillChanged||c.traitChanged||D.scenes.some(s=>JSON.stringify(c.scenes[s.id].old)!==JSON.stringify(c.scenes[s.id].now));
function render(){
  const q=$('q').value.trim(),only=$('changed').checked;
  const list=D.companions.filter(c=>(prod==='all'||c.product===prod)&&(!only||changed(c))&&(!q||(c.name+c.skillName).includes(q)));
  $('count').textContent=list.length+'명';
  $('list').innerHTML=list.map(c=>{const sc=c.scenes[scene];return '<article class="co"><h2>'+esc(c.name)+' <small>'+esc(c.skillName)+'</small><span class="tag">'+(c.product==='defense'?'원본·공개판':'확장본')+'</span>'+(c.rarity?'<span class="tag">'+esc(c.rarity)+'</span>':'')+'</h2>'+
    '<div class="sec">꾹 눌렀을 때 · '+esc(D.scenes.find(s=>s.id===scene).name)+'</div><div class="pair"><div class="col"><h3>이전</h3>'+tip(c,sc.old,true)+'</div><div class="col"><h3>이후</h3>'+tip(c,sc.now,false)+'</div></div>'+
    '<div class="sec">필살기 카드 설명 (동료 화면)'+(c.skillChanged?'':' <span class="same">· 변경 없음</span>')+'</div>'+(c.skillChanged?'<div class="pair"><div class="col"><h3>이전</h3><div class="txt">'+c.skill.before+'</div></div><div class="col"><h3>이후</h3><div class="txt">'+c.skill.after+'</div></div></div>':'')+
    (c.traitChanged?'<div class="sec">특성</div><div class="pair"><div class="col"><h3>이전</h3><div class="txt">'+c.trait.before+'</div></div><div class="col"><h3>이후</h3><div class="txt">'+c.trait.after+'</div></div></div>':'')+
    (c.notes.length?'<ul class="notes">'+c.notes.map(n=>'<li>'+esc(n)+'</li>').join('')+'</ul>':'')+'</article>';}).join('')||'<p class="same">조건에 맞는 동료가 없습니다.</p>';
}
for(const [id,set] of [['prod',v=>prod=v],['scene',v=>scene=v]])$(id).addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;set(b.dataset.v);for(const x of $(id).children)x.setAttribute('aria-pressed',String(x===b));render();});
$('q').addEventListener('input',render);$('changed').addEventListener('change',render);render();
</script></body></html>`;
fs.mkdirSync(path.dirname(out),{recursive:true});fs.writeFileSync(out,html);
const changedCount=companions.filter(c=>c.skillChanged||c.traitChanged||SCENES.some(s=>JSON.stringify(c.scenes[s.id].old)!==JSON.stringify(c.scenes[s.id].now))).length;
const errors=companions.flatMap(c=>SCENES.flatMap(s=>['old','now'].filter(k=>c.scenes[s.id][k].error).map(k=>`${c.id} ${s.id} ${k}: ${c.scenes[s.id][k].error}`)));
console.log(`${companions.length} companions, ${changedCount} changed -> ${path.relative(root,out)}`);if(errors.length)console.log(errors.join('\n'));
