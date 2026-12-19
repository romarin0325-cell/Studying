import { HEROES, DUNGEONS } from '../content.js';
import { COLLECTIBLE_ARTIFACTS as ARTIFACTS, DIFFICULTIES, COSTUME_TIERS, COSTUMES, artifactText } from '../meta.js';
import { LIBRARY } from '../learning.js';
import { MANUAL_BALANCE } from './manual-data.js';
import { SPELLS, SENTINEL_SPELLS, SPELL_TIME, bossCardHp } from '../spells.js';

export const MANUAL_TABS=[['guide','진행'],['heroes','캐릭터'],['stages','스테이지'],['artifacts','유물'],['content','콘텐츠']];
const escape=value=>String(value??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const number=value=>Number(value).toLocaleString('ko-KR',{maximumFractionDigits:1});
const table=(headers,rows)=>'<div class="manual-table-wrap"><table><thead><tr>'+headers.map(h=>'<th scope="col">'+escape(h)+'</th>').join('')+'</tr></thead><tbody>'+rows.map(row=>'<tr>'+row.map(cell=>'<td>'+escape(cell)+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>';
const block=(title,body)=>'<section class="manual-section"><h3>'+escape(title)+'</h3>'+body+'</section>';
export const weaponEffects={
  homing:'별 편지가 양옆 뒤로 튀어 올라 0.2초 머문 뒤 적에게 날아가 꽂힌다. P1/P3/P5에서 2/3/4발. 피하면서도 맞는다.',
  laser:'햇빛 기둥을 계속 비춘다. 한 적을 오래 비출수록 굵고 하얗게 달아올라 최대 +65%. 3.25초를 채우면 섬광이 터져 주변까지 때린다. 0.15초 넘게 벗어나면 처음부터.',
  dagger:'쌍둥이 관통 칼날. 다섯 번째마다 초승달 네 개가 부채꼴로 나간다. 걸음이 쌓이면 최대 35% 빨라지고, 다섯 걸음이면 그림자 칼날이 더해진다.',
  melee:'적이 앞쪽 부채꼴 칼끝 안에 들어오면 저절로 벤다. 칼이 닿는 거리는 P1/P3/P5에서 몸 앞 165/175/185, 좌우 48도씩이고 화면에 그려지는 칼자국의 바깥 테두리까지가 공격 범위다. 두 번 가볍게, 세 번째는 세 배로 깊게 벤 뒤 0.8초 숨을 고른다. 칼에 닿은 적탄은 별로 바뀐다. 세 번째 베기로 탄을 베거나 탄을 스치면 걸음이 쌓여 최대 20% 빨라지고, 다섯 걸음이면 숨을 고르는 동안 달그림자가 대신 벤다. 적이 칼 밖에 있으면 작은 초승달만 던진다.',
  spread:'불꽃 세 갈래가 천천히 떠나 앞으로 치솟는다. P3부터 양 날개 불꽃이 휘어 들어온다.',
  lance:'0.12초 숨을 모은 뒤 불의 검을 내지른다. 꿰뚫린 적에게 남은 화상 자국이 0.35초 뒤 터진다.',
  chain:'하늘에서 적에게 번개가 떨어진 뒤, 220 이내의 다음 적으로 차례로 옮겨붙는다. P1/P3/P5에서 2/3/4번. 적이 없으면 쏘지 않는다.',
  petal:'꽃봉오리 세 개가 날아가다 0.3초 뒤 다섯 꽃잎으로 피어난다. P5 꽃잎은 적을 따라간다. 2.2초마다 몸 주변의 탄을 별로 바꾼다.',
  frost:'쌍얼음창이 꿰뚫고 적을 1.6초(P5 2초) 느리게 한다. 처음 맞은 적에게서 얼음 조각이 양옆으로 튄다.',
  snowflake:'눈꽃이 적을 따라가 맞힌 뒤 300 이내의 다른 적으로 세 번(P5 네 번) 튄다.',
  glass:'두 유리창이 약 200 앞에서 엇갈린다. 그 거리에서 맞히면 크게 깨져 추가 피해를 준다.',
  midnight:'시계 탄이 적을 따라간다. 세 번 맞은 적에게 시계가 나타나 0.32초 뒤 폭발한다. 반경 100, P5 120.',
  nightfall:'달이 천천히 떠올랐다가 앞으로 세게 떨어진다. 맞은 자리 반경 70의 다른 적도 부서진다. P5에서 달이 커진다.',
  dreamfield:'별탄을 쏘면서 1.15초마다 씨앗을 보낸다. 씨앗은 1.45초 뒤 또는 적에게 닿으면 장판으로 피어난다.',
  promise:'두 빛이 서로 감기며 적을 따라간다. 맞힌 자리에서 반경 80(P5 96)의 다른 적에게 30% 반향이 울린다.',
  haven:'빛이 닿은 곳에 안식처를 세워 계속 피해를 준다. 반경 100, P5 110.',
  stillhand:'0.15초마다 초침 하나가 30~150 앞으로 날아가 공중에 멈춘다. 멈춘 초침은 피해를 주지 않고 쌓이다가, 3초마다(첫 번째는 1.5초) 째깍 하는 순간 모두 함께 앞으로 날아가며 꿰뚫는다. 적탄은 막지 못한다. 닿은 일반 적은 0.6초 멈춘다(같은 적은 2.5초에 한 번).',
  orbit:'전방을 도는 두 시계가 초침처럼 또각또각 움직이며 때린다. 시계마다 0.12초에 한 번씩 피해를 준다. 초침이 움직일 때마다(1초에 2.4번) 시계에 닿은 적탄을 지운다. 변신 중에는 멈춘다.'
};
const bombEffects=[
  '별자리를 그린 뒤 유성 여덟 개가 차례로 떨어지고, 마지막에 별빛이 한꺼번에 터진다.',
  '시간이 1.3초 멈춘 사이 베기 선이 그려지고, 다시 흐르는 순간 한꺼번에 베인다.',
  '불사조 띠가 아래에서 위로 쓸고 지나가며 적을 태운다. 3초간 일반 공격이 1.75배가 된다. 아래 피해 수치는 그 일반 공격을 뺀 값이다.',
  '플레이어 위로 빛기둥이 내려와 그 안의 적과 탄만 정화한다. 자리를 잡아야 온전히 맞는다. 생명 1 회복(상한 적용). 광기의가면으로 생명을 낸 봄은 회복하지 않는다.',
  '눈보라가 화면을 얼리고 3초 뒤 깨진다. 발동부터 8초 동안 적탄이 원래의 35% 속도로 느려진다. 무적은 처음 3초.',
  '열두 번 종이 울릴 때마다 유리가 터지고, 자정에 크게 폭발한다.',
  '별 담요가 덮여 일반 적이 잠들고 보스는 공격을 멈춘다. 파워 1단계와 누적 P를 쓰며 P1 아래로 내려가지 않는다.',
  '두 빛이 ∞ 모양으로 돌며 지나가는 적을 맞히고 마지막에 함께 터진다.',
  '약한 전체 공격 뒤 10초 동안 검은 유리를 쏘는 모습으로 변한다. 무적은 처음 2초다.'
];
// One line per boss phase: what it looks like and what to do about it.
export const spellMotions=[
  ['도는 광선 세 줄과 조준 쌀알탄. 광선과 같은 방향으로 돈다.','수정 고리가 멈췄다가 일제히 나를 향한다. 멈춘 사이 자리를 옮긴다.','탄으로 별을 그린 뒤 펼친다. 이어서 다섯 줄 광선이 돈다.'],
  ['빛기둥 사이 빈 줄 하나를 찾는다. 하트가 휘어 들어온다.','바깥에 생긴 하트가 여신에게 빨려 든다. 등 뒤를 조심한다.','내 자리를 하트 새장이 둘러싼다. 열린 틈으로 빠져나간다.'],
  ['휘는 칼날 부채와 무지개 유리 벽. 벽의 빈칸을 통과한다.','좌우로 흔들리는 통로 안을 따라간다. 갈수록 좁아진다.','2.2초마다 탄의 버릇이 바뀌는 나선과 일곱 빛 광선.'],
  ['엇갈려 도는 두 겹의 꽃잎 고리.','발치에 심긴 씨앗이 1.9초 뒤 꽃으로 터진다. 씨앗에서 떨어진다.','꽃 모양 탄막이 거듭 피고, 큰 꽃이 다가와 갈라진다.'],
  ['던진 창이 멈췄다가 되돌아온다.','지금 서 있는 자리로 물길 두 줄이 교차한다. 대각선으로 피한다.','파도 벽의 빈틈을 차례로 통과한다. 네 번째는 두 겹이다.'],
  ['화면 가장자리의 별이 검은 태양으로 빨려 들고 고리가 퍼진다.','여덟 줄 광선 왕관이 돈다. 광선 사이에 들어가 같이 돈다.','내 자리로 탄이 모여든다. 늘 화면 안쪽으로 열린 틈이 있다.'],
  ['다섯 줄 새벽빛이 반대편까지 쓸고 간다.','하늘에 떠오른 검이 한꺼번에 떨어진다. 빈 줄로 들어간다.','화면 절반에 심판이 내린다. 반대편으로 건너간다.'],
  ['세 박자 왈츠. 첫 박자에 하트 고리가 크게 퍼진다.','좌우로 꼬이는 하트 리본과 다가오면 갈라지는 마카롱.','과자 분수와 커다란 케이크. 케이크는 1.3초 뒤 갈라진다.'],
  ['금화가 분수처럼 솟았다가 비처럼 떨어진다.','날개가 한쪽 끝에서 전장을 쓸어내린다. 표시된 틈으로 간다.','도는 태양 광선과 금화 고리.'],
  ['거울 자리에서 같은 공격이 한 번 더 메아리친다.','휘어 퍼지는 불꽃 나선과 잠깐 멈췄다 달려드는 등불.','잔불이 흩날리고, 꺼진 고리가 되살아나 나를 향한다.'],
  ['땅이 두 줄로 갈라진 뒤 출구 하나를 남긴 고리가 퍼진다.','예고선을 따라 사슬 다섯 줄이 뻗고, 끊어지며 옆으로 흩어진다.','예고된 자리를 주먹이 내리치고 바위가 떨어진다.'],
  ['눈금 탄이 시계판을 이룬 뒤 바람개비처럼 열린다.','별 나선이 돌다가 시간이 멈춘다. 멈춘 탄 사이에 미리 자리를 잡는다.','시침과 분침이 좁혀 오고, 날아간 칼날이 되돌아온다.']
];

function guide() {
  return block('출격에서 클리어까지','<ol><li>수호자와 공격 스타일을 고르고 유물을 최대 3개 장착한다. 기본 생명·봄은 아래 난이도 표에, 캐릭터 추가 수치는 캐릭터 항목에 있다.</li><li>던전과 난이도를 선택해 출격한다. 공격은 자동이다. 각 던전은 일반 구간 → 중간보스 관문 → 최종보스의 3스테이지다.</li><li>1·2스테이지 종료 후 단어·숙어 퀴즈를 선택적으로 풀고, 정답이면 생명 1 또는 봄 1을 회복한다. 거절·오답도 다음 구간으로 진행한다.</li><li>마지막 문법 퀴즈 정답은 퀴즈 당시 점수 +10%. 이후 타임어택·랭크 보너스를 더한다. 주간 첫 클리어 보상을 받아 유물과 의상을 수집한다.</li></ol>')+
    block('조작과 생존','<p>화면을 누른 뒤 상대 드래그로 이동한다. 그림 대신 중앙의 작은 코어에만 피격 판정이 있다. 방향키/WASD 이동, Shift 정밀 이동, Space 또는 BLOOM 봄, Esc 일시정지. 키보드 기본 속도는 390, 정밀 속도는 160 게임 좌표/초이며 유물 속도 배율이 적용된다. 드래그 추적 한계는 캐릭터 탭에 별도로 표시한다.</p><p>봄은 적탄·광선·위험 구역을 지우고 잠시 무적을 부여한다. 보호막이 깨질 때는 가까운 탄만 지워진다. 지속 중 다른 봄은 쓸 수 없다. 일반 피격 후 무적은 2.5초, 기본 파워는 1 감소한다. 생명이 0이 되면 선택 문법 퀴즈로 부활할 수 있다. 정답 시 생명 2(상한 적용). 기본 기회는 런 전체에서 1회, 불사조의깃털은 1회를 추가한다. 오답·거절도 기회를 소모하며 다음 스테이지에서 재충전되지 않는다.</p>')+
    block('파워와 점수','<p>P1에서 시작해 P5까지 성장한다. 보통 P 3개마다 한 단계, 루미·루나&amp;자스민은 4개다. 일반 적은 크기에 따라 1~4점이며 7점어치를 쓰러뜨릴 때마다 90%로 P가 나온다. 엘리트와 중간보스는 90%, 챌린지 일반 몬스터는 처치당 20%에서 P가 나온다. 회복 아이템은 매 37번째 처치가 드랍 후보이며, 후보의 70%에서 등장한다(기존 대비 약 70%). 모든 모드에 적용하며 퀴즈·스테이지·봄의 회복은 그대로다. 화면 위쪽 32%에서는 자동 흡인한다(카오스카니발 제외). 기본 근접 흡인 반경은 125다.</p><p>일반 적 연속 처치 10회마다 배율 +1, 최대 5배. 보스·보스 경고 중에는 1배다. 콤보 기본 유지 시간 3.6초이며 퀴즈·정리·적이 없는 동안 감소하지 않는다. 가까운 적탄을 스치면 스침 점수를 얻는다. 보스의 페이즈를 한 번도 맞지 않고 제한 시간 안에 넘기면 퍼펙트 보너스를 얻는다. 봄을 써도 받을 수 있다.</p><p>보스 60/80/100초 이내 격파: 15,000/10,000/5,000점. 던전 S/A/B는 피격 0/1~3/4회 이상, 보너스 4,000/2,000/0점. 챌린지 S/A/B는 피격 5회 이하/6~15/16회 이상, 보너스 10,000/5,000/0점. 보호막으로 막은 피격은 이 피격 횟수에 포함되지 않는다.</p>')+
    block('유물 없는 기본 난이도',table(['난이도','생명/최대','봄/최대','적 HP','탄속'],DIFFICULTIES.map(d=>[d.name,`${d.lives}/${d.maxLife}`,'3/5',`×${d.hp}`,`×${d.speed}`]))+'<p>심연은 여기에 던전별 일반 적·중간보스·보스 체력 배율과 강화 패턴을 더한다. 캐릭터의 추가 생명·봄, 유물 보너스는 각각 적용된다.</p>');
}
function heroes() {
  return block('DPS 측정 기준','<p>유물 없음·60Hz·고정 시드 41. 코어 (225,700), 정지 표적 (225,500), 표적 반경 38, 준비 3초 후 15초간 실제 적중 피해/초. P1/P3/P5를 각각 측정했다. 근거리 열은 표적 (225,620)의 P3다. 레이저 집중과 표식·장판을 포함하고, 봄·추가 페어리·다수 적 연쇄는 제외한다. 표적 크기·거리·이동·적 수에 따라 실전 DPS가 달라진다.</p>')+
    HEROES.map((hero,i)=>{
      const measured=MANUAL_BALANCE.heroes[i],bomb=measured.bomb;
      return '<details class="manual-detail" data-manual-hero="'+hero.id+'"'+(i===0?' open':'')+'><summary>'+escape(hero.name)+(hero.hidden?' · 랜덤 전용':'')+'</summary>'+block(hero.title,
        table(['난이도','생명/최대','봄/최대'],measured.modes.map(m=>[DIFFICULTIES.find(d=>d.id===m.id).name,`${m.lives}/${m.maxLife}`,`${m.bombs}/${m.maxBombs}`]))+
        '<p>피격 반경 <b>'+measured.radius+'</b> · 드래그 최대 추적 <b>'+measured.speed+'</b>/초 · 파워업 P <b>'+measured.powerRequirement+'</b>개. 게임 좌표는 전장 폭 450을 기준으로 한다. 의상은 전투 수치를 바꾸지 않는다.</p><p><b>고유 특성 · '+escape(hero.trait.name)+'</b> · '+escape(hero.trait.text)+'</p>')+
        hero.weapons.map((weapon,j)=>{const w=measured.weapons[j];return block(weapon.name+' · '+weapon.tag,table(['DPS P1','P3','P5','근거리 P3'],[[w.dps[1],w.dps[3],w.dps[5],w.closeDps]])+'<p>'+escape(weaponEffects[weapon.id])+'</p>');}).join('')+
        block(hero.bomb,'<p>한 적이 전 시간 살아 있고 적중하는 경우의 직접 피해 <b>'+number(bomb.damage)+'</b>'+(bomb.transformedDamage?' + 변신탄 <b>'+number(bomb.transformedDamage)+'</b> (P3, 정면)':'')+' · 지속 <b>'+bomb.duration+'초</b> · 무적 <b>'+bomb.invincibility+'초</b>.</p><p>'+escape(bombEffects[i])+'</p>')+'</details>';
    }).join('')+block('코로나와 피해 합산','<p>황금의태양은 캐릭터 봄을 직접 피해 '+number(MANUAL_BALANCE.corona.damage)+'의 코로나로 교체한다. 지속·무적 1초이며 캐릭터 고유 회복·강화·감속·변신·파워 소모를 대체한다.</p><p>상시·조건부 공격력은 합산해 한 번 적용한다. 일반 공격 전용 보너스는 봄에서 제외한다. 봄 전용 배율은 별도로 곱한다. 캐릭터 고유 배율은 그 뒤가 아니라 각 공격 기본 피해에 포함된다. 유물 항목에서 개별 효과와 챌린지 변형을 확인할 수 있다.</p>');
}
function stages() {
  return block('1~100 상대 난이도','<p>일반 6던전, 챌린지 전용 천계, 주간 이벤트 5종의 36스테이지 × 4난이도에 점수를 부여했다. 점수가 클수록 설계상 압박이 크다. HP·일반탄 속도/간격·웨이브 시간·기믹 가중치를 사용한 개발 참고 지수이며 사람의 클리어율 측정은 아니다. 챌린지의 누적 자원 소모와 추가 유물은 이 기본값에 포함하지 않는다.</p>')+
    DUNGEONS.map(d=>{
      const rows=MANUAL_BALANCE.stages.filter(s=>s.dungeon===d.id);
      return '<details class="manual-detail" data-manual-dungeon="'+d.id+'"'+(d.id===0?' open':'')+'><summary>'+escape(d.name)+(d.challengeOnly?' · 챌린지 전용':d.event?' · 주간 이벤트':'')+'</summary>'+block('각 스테이지 점수',table(['구간','쉬움','보통','어려움','심연'],rows.map(s=>[`${s.room+1} ${s.name}`,...DIFFICULTIES.map(m=>s.modes[m.id].score)]))+table(['보통 기준','웨이브 초','일반 적 HP','관문 HP'],rows.map(s=>[`${s.room+1}스테이지`,s.modes.normal.waveSeconds,number(s.modes.normal.enemyHp),s.modes.normal.gateHp?number(s.modes.normal.gateHp):'없음'])))+
        block('주요 기믹','<p><b>1. '+escape(d.special)+'</b> · '+escape(d.mechanic)+'</p><p><b>2. '+escape(d.sentinel)+'</b> · 일반 기믹과 중간보스를 격파해야 종료된다.</p><p><b>3. '+escape(d.boss)+'</b> · 일반 구간 뒤 최종보스. 세 페이즈로 싸운다. 페이즈가 시작되는 동안에는 보스가 피해를 받지 않는다. 중간보스의 공격은 ‘'+escape(SENTINEL_SPELLS[d.id].name)+'’.</p>'+table(['페이즈','제한 시간','보통 HP','모양과 대처'],SPELLS[d.id].map((card,i)=>[card.name,(card.time??SPELL_TIME)+'초',number(bossCardHp(d.id,i)),spellMotions[d.id][i]]))+'<p>예고: 광선은 0.75초 이상, 바닥은 0.9초 이상. 빗금과 줄어드는 테두리가 다 차면 터진다. 기믹 가중치 '+rows[0].mechanicWeight+'.</p>')+'</details>';
    }).join('')+block('재현 가능한 계산식','<p>R = 12·log₂(1+일반 적 HP/40) + 9·log₂(1+관문 HP/1000) + 웨이브 초/4 + 일반탄 속도/12 + 10/일반탄 발사 간격 + 기믹 가중치. 보스 관문 HP는 세 페이즈의 합이다.</p><p>점수 = 1 + round(99·(R−최솟값)/(최댓값−최솟값)). 현재 R 범위 '+number(MANUAL_BALANCE.scoreRange.min)+'~'+number(MANUAL_BALANCE.scoreRange.max)+'. 기믹 가중치는 개발자가 정한 비교용 값이고 나머지는 엔진에서 계산했다. 체력은 캐릭터·유물이 없는 적의 값이다. 밸런스 패치 후에는 같은 기준으로 다시 생성한다.</p>');
}
function abyssPatterns() {
  return block('난이도별 탄막',
    '<p>보스의 공격은 모든 난이도에서 같은 모양이며, 난이도는 탄의 수와 속도, 공격 간격만 바꾼다. 안전 통로의 폭과 예고 시간은 어느 난이도에서나 최소값을 지킨다.</p>'+
    table(['난이도','탄 수','탄 속도','공격 간격'],DIFFICULTIES.map(d=>[d.name,{easy:'×0.72',normal:'×1',hard:'×1.18',abyss:'×1.32'}[d.id],'×'+d.speed,'×'+d.interval])));
}
function artifacts() {
  return block('수집과 장착','<p>기본 지급은 마도서·프로즌하트·마나수정. 보유 유물은 중복 없이 3개 장착한다. 일반 '+ARTIFACTS.filter(a=>a.rarity==='normal').length+'종·레어 '+ARTIFACTS.filter(a=>a.rarity==='rare').length+'종·에픽 '+ARTIFACTS.filter(a=>a.rarity==='epic').length+'종. 챌린지에서는 퀴즈 보상으로 최대 9개까지 함께할 수 있다.</p><p>동일한 공격 계열 증가는 합산하며 생명 최소 1, 피격 반경 최소 1, 봄 상한 최소 0이다. 회복은 상한을 넘지 않는다. 페어리 두 종류는 함께 사용할 수 있다.</p>')+
    ['normal','rare','epic'].map(rarity=>block(({normal:'일반',rare:'레어',epic:'에픽'})[rarity],ARTIFACTS.filter(a=>a.rarity===rarity).map(a=>'<article class="manual-artifact" data-manual-artifact="'+a.id+'"><h4>'+escape(a.name)+'</h4><p>'+escape(a.text)+'</p>'+(artifactText(a,true)!==a.text?'<p class="manual-note">챌린지: '+escape(artifactText(a,true))+'</p>':'')+'</article>').join(''))).join('')+
    block('조건과 예외','<p>드림초콜릿은 최종보스와 중간보스에 적용한다. 마녀의계약서는 일반 적, 은탄은 엘리트·중간보스에 적용한다. 광기의가면은 봄 0·생명 2 이상일 때 런당 3회. 저주의검은 회복 아이템 드랍을 없애며 퀴즈·스테이지 회복은 유지한다. 버닝코어의 파워 초기화는 강철방패로 막을 수 있다.</p><p>챌린지의 기사회생·기적의증명은 시작 또는 획득 즉시 발동하고 부활 때 반복하지 않는다. 시작의보석도 획득 즉시 P+1. 레인보우링으로 줄어든 봄 상한은 즉시 적용된다. 유리구두·네잎클로버·여신의가호의 보호막은 중첩되지 않는다.</p><p>물망초는 두 페어리의 기본 탄 피해를 15에서 30으로 올린다. 초신성은 보호막에 막힌 피격에서는 봄을 소모하지 않으며, 수호방패와 함께 쓰면 방패 소모와 별도로 봄 1을 추가 소모한다. 성검은 피격 순간의 캐릭터와 적 중심 거리를 d, 전장 대각선을 D로 두고 공격력 +50% × (1−(d/D)²)를 적용한다. 거리 0은 +50%, 화면 반대 끝은 +0%, 대각선 절반 거리는 +37.5%다. 일반 공격과 봄에 같은 합산 규칙을 적용한다.</p><p>홀리플레임은 기본 피해 20000, 지속·무적 2초다. 남은 봄 전부와 파워를 소모해 P1·누적 P0으로 돌아간다. 봄이 없을 때 광기의가면 조건을 충족하면 생명으로 발동할 수 있다. 코로나와 함께 장착하면 홀리플레임이 우선하며 캐릭터 고유 회복·변신·강화·감속을 대체한다. 기존 공격력 및 봄 공격력 유물 보너스는 적용한다. 전설 2종은 예약 데이터로만 존재해 목록·소지품·장착·뽑기·챌린지 보상에 포함되지 않는다.</p>');
}
function content() {
  return block('요일·랜덤·도전','<p>월·화 루미/루나, 수·목 지크/자스민, 금·토 눈토끼/밤토끼, 일요일 일반 6명 전원. 다른 요일의 일반 수호자는 문법 정답으로 당일 해금한다. 신데렐라·루나&amp;자스민·시간의마술사는 랜덤 전용.</p><p>랜덤은 9명 각각 같은 확률, 하루 기본 3회. 결과 공개 시 차감하며 취소·재추첨도 횟수를 사용한다. 횟수 0에서 리셋권으로 3회 복구한다. 챌린지는 마도제국부터 천계까지 21스테이지를 연속 진행하며 생명·봄·파워와 획득 유물을 이어간다. 각 던전 보스 뒤 퀴즈 정답으로 새 유물 하나를 선택한다.</p><p>일반 6던전·챌린지·그 주의 이벤트가 출격 대상이다. 5개 이벤트는 매주 하나씩 순환한다. 각각 주간 첫 클리어에 쉬움/보통 1장, 어려움/심연 2장. 난이도를 바꿔도 같은 주에 중복 수령하지 않는다. 월요일 0시 갱신이며 요일과 날짜는 기기의 현지 시간 기준이다. 12개 던전별 심연 첫 클리어 업적은 각각 꿈의결정 3개를 한 번 지급한다.</p>')+
    block('도서관과 학습','<p>단어 '+LIBRARY.vocab.length+'개, 숙어 '+LIBRARY.collocation.length+'개·'+LIBRARY.collocation.reduce((n,e)=>n+(e.quizzes?.length||1),0)+'문항, 문법 '+LIBRARY.grammar.length+'강·'+LIBRARY.grammar.reduce((n,e)=>n+(e.quizzes?.length||0),0)+'문항. 검색·강의 읽기·연습·오답 재풀이를 제공한다. 숙어 사전은 숙어 단위, 퀴즈와 오답은 문항 단위다. 오답 최대 200개를 실제 문제 내용과 함께 저장하고 해당 문항을 맞히면 삭제한다.</p><p>문법 퀴즈 전에는 연결 강의 읽기를 제안한다. 유물 뽑기 전 단어 또는 숙어 퀴즈 정답은 해당 1회 뽑기에 보너스를 준다. 오답 전체 삭제는 정답 기록과 읽은 강의를 보존한다. 기록은 이 브라우저·기기에 저장된다.</p>')+
    block('상점·의상','<p>유물 뽑기권 꿈의결정 5개, 랜덤 리셋권 1개. 중복 유물은 일반/레어/에픽 각각 결정 1/3/5개로 환급한다. 뽑기권은 결과 생성 시 한 장 소모한다.</p>'+table(['코스튬 티켓','가격','획득 방식'],COSTUME_TIERS.map(t=>[t.name,t.cost,t.id==='miracle'?'12벌 중 직접 선택':'해당 4벌 중 랜덤']))+'<p>6명의 수호자에게 '+COSTUMES.length+'벌. 구매·사용 즉시 획득하고 해당 캐릭터에게 착용한다. 중복 의상은 꿈의결정 3개 환급. 과거 보유 티켓을 먼저 사용한다. 초상화로 의상실을 열어 기본 의상과 코스튬을 고를 수 있다. 외형만 바뀌며 피격 판정과 능력은 같다.</p>')+
    block('밸런스 확인','<p>이 매뉴얼의 기본 수치는 유물을 장착하지 않은 상태다. 실제 출격 값은 선택한 난이도·캐릭터·유물과 전투 상황에 따라 달라진다. 난이도 점수는 게임 설계 비교용, DPS는 명시한 정지 표적 조건의 실측값이다. 수치 데이터에는 전투 소스 해시를 함께 보관해 밸런스 패치 때 다시 생성·검증한다.</p>');
}
export function renderManual(tab='guide') {return ({guide,heroes,stages:()=>stages()+abyssPatterns(),artifacts,content}[tab]||guide)();}

function markdown(html) {
  const plain=text=>text.replace(/<[^>]+>/g,'').replace(/&amp;/g,'&').replace(/&lt;/g,'<').replace(/&gt;/g,'>').replace(/&quot;/g,'"').replace(/&#39;/g,"'");
  return html.replace(/<table>[\s\S]*?<\/table>/g,table=>{
    const rows=[...table.matchAll(/<tr>([\s\S]*?)<\/tr>/g)].map(row=>[...row[1].matchAll(/<t[hd][^>]*>([\s\S]*?)<\/t[hd]>/g)].map(cell=>plain(cell[1]).replace(/\|/g,'\\|')));
    return '\n\n'+rows.map((row,i)=>'| '+row.join(' | ')+' |'+(i===0?'\n| '+row.map(()=>'---').join(' | ')+' |':'')).join('\n')+'\n\n';
  }).replace(/<summary>/g,'\n\n### ').replace(/<\/summary>/g,'\n\n')
    .replace(/<h3>/g,'\n\n### ').replace(/<\/h3>/g,'\n\n').replace(/<h4>/g,'\n\n#### ').replace(/<\/h4>/g,'\n\n')
    .replace(/<p[^>]*>/g,'\n\n').replace(/<\/p>/g,'\n\n').replace(/<li>/g,'\n- ').replace(/<\/li>/g,'\n')
    .replace(/<br\s*\/?\s*>/g,'\n').replace(/<b>/g,'**').replace(/<\/b>/g,'**').replace(/<[^>]+>/g,'')
    .replace(/&amp;/g,'&').replace(/&lt;/g,'<').replace(/&gt;/g,'>').replace(/&quot;/g,'"').replace(/&#39;/g,"'")
    .replace(/\n{3,}/g,'\n\n').trim();
}
export function renderManualDocument() {
  return '# Astral Bloom 게임 매뉴얼\n\n진행 안내와 밸런스 수치를 관리하는 문서입니다. `node shooter/docs/generate-manual.mjs`로 현재 엔진에서 다시 생성합니다. 게임의 단일 HTML에는 매뉴얼과 측정 데이터를 포함하지 않습니다.\n\n'+
    MANUAL_TABS.map(([id,title])=>'## '+title+'\n\n'+markdown(renderManual(id))).join('\n\n')+'\n';
}
