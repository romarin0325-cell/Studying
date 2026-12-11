export const HEROES = [
  { id: 'rumi', name: '루미', title: '별을 엮는 대현자', en: 'RUMI', color: '#84ebf4', shadow: '#247d9f', sigil: '✧', quote: '가장 어두운 밤에도, 별은 네 곁에.', description: '별을 엮는 마법으로 유도탄과 집중 레이저를 펼치는 수호자.', bomb: '꿈의형태', bombInfo: '별자리를 그린 뒤 유성 8개가 차례로 떨어지고 마지막에 별빛이 한꺼번에 터져요. 4초간 무적이에요.', weapons: [
    { id: 'homing', name: '별의 편지', tag: '유도 · 안정형', description: '별 편지를 양옆으로 띄웠다가, 한 박자 멈춘 뒤 적에게 꽂아요.', power: 3, reach: 5 },
    { id: 'laser', name: '한낮의 태양', tag: '레이저 · 집중형', description: '햇빛 기둥을 계속 비춰요. 한 적을 오래 비출수록 하얗게 달아올라 섬광이 터져요.', power: 5, reach: 3 }
  ] },
  { id: 'luna', name: '루나', title: '달그림자의 암살자', en: 'LUNA', color: '#c7a4ff', shadow: '#6340aa', sigil: '☾', quote: '눈을 감아. 그림자는 내가 벨 테니까.', description: '달빛을 삼킨 칼날로 관통 공격과 근접전을 펼치는 수호자.', bomb: '이클립스', bombInfo: '시간이 멈춘 사이 베기 선을 긋고, 다시 흐르는 순간 한꺼번에 베어요. 2.6초간 무적이에요.', weapons: [
    { id: 'dagger', name: '루나틱위치', tag: '관통 · 고속형', description: '쌍둥이 칼날이 대열을 꿰뚫고 다섯 번째마다 초승달이 날아요. 탄을 스칠수록 손이 빨라져요.', power: 4, reach: 4 },
    { id: 'melee', name: '어쌔신', tag: '근접 · 고위험', description: '그림자가 가장 가까운 적에게 뛰어들어 베어요. 가까울수록 깊게 베고, 앞의 탄도 별로 잘라내요.', power: 5, reach: 2 }
  ] },
    { id: 'zeke', radius: 6, speed: 1100, name: '지크', title: '새벽을 여는 화염검사', en: 'ZEKE', color: '#ffb27e', shadow: '#a04430', sigil: '✦', quote: '길이 없다면, 내가 먼저 열겠어.', description: '불꽃을 두른 대검으로 넓은 화염과 관통 공격을 펼치는 수호자.', bomb: '샤이닝플레임', bombInfo: '불사조가 아래에서 위로 전장을 휩쓸며 적을 태우고 탄을 지워요. 3초간 화력이 올라가요.', weapons: [
    { id: 'spread', name: '프레임윙', tag: '3웨이 · 광역형', description: '불꽃이 천천히 떠났다가 거세게 앞으로 치솟아요. 파워 3부터 양 날개 불꽃이 휘어 들어와요.', power: 3, reach: 5 },
    { id: 'lance', name: '프로미넌스', tag: '관통 · 폭발형', description: '잠깐 숨을 모은 뒤 불의 검을 내질러요. 꿰뚫린 적에게 남은 화상 자국이 곧 터져요.', power: 5, reach: 3 }
  ] },
  { id: 'jasmine', name: '자스민', title: '꽃과 원소의 성녀', en: 'JASMINE', color: '#f5dba2', shadow: '#9f793e', sigil: '❀', quote: '상처 난 하늘에도, 다시 꽃은 피어나요.', description: '꽃과 원소의 기도로 연쇄 번개와 수호 꽃잎을 펼치는 수호자.', bomb: '더홀리', bombInfo: '생명 1개를 회복하고, 3초간 내 위로 빛기둥이 내려와 그 안의 적과 탄을 정화해요.', weapons: [
    { id: 'chain', name: '라이트닝체인', tag: '체인 · 연쇄형', description: '번개가 하늘에서 적에게 내리꽂힌 뒤 가까운 적으로 차례차례 옮겨붙어요.', power: 4, reach: 4 },
    { id: 'petal', name: '홀리플라워', tag: '꽃탄 · 방어형', description: '꽃봉오리가 날아가다 다섯 꽃잎으로 피어나요. 2초마다 몸 주변의 탄을 별로 바꿔요.', power: 3, reach: 4 }
  ] }
];

HEROES.push(
  { id: 'snow', radius: 4, name: '눈토끼', title: '겨울을 깨우는 설원 마법사', en: 'SNOW RABBIT', color: '#a5eaff', shadow: '#467dad', sigil: '❄', quote: '차가운 바람도, 우리 편으로 만들면 돼.', description: '얼음 결정으로 적을 늦추고 튕기는 눈꽃을 펼치는 수호자.', bomb: '프로즌 월드', bombInfo: '3초간 눈보라로 공격하고 마지막에 얼음이 깨져요. 그 뒤로도 5초간 적과 적탄이 느려져요.', weapons: [
    { id: 'frost', name: '프로즌 샤드', tag: '빙결 · 제어형', description: '쌍얼음창이 적을 꿰뚫고 느리게 해요. 처음 맞은 적에게서 얼음 조각이 양옆으로 튀어요.', power: 4, reach: 4 },
    { id: 'snowflake', name: '스노우 바운드', tag: '도약 · 추적형', description: '눈꽃이 적을 따라가 맞힌 뒤 다른 적에게 연속으로 튕겨요.', power: 3, reach: 5 }
  ] },
  { id: 'cinderella', hidden: true, lifeBonus: 1, name: '신데렐라', title: '자정을 거스르는 유리 마법사', en: 'CINDERELLA', color: '#ffc4e3', shadow: '#a35196', sigil: '♢', quote: '열두 시가 지나도, 우리의 마법은 계속돼.', description: '자정을 거스르는 유리 마법으로 관통창과 폭발 표식을 펼치는 수호자.', bomb: '미드나잇 · 미라클', bombInfo: '열두 번 종이 울릴 때마다 유리가 터지고, 자정에 크게 폭발해요. 3.6초간 무적이에요.', weapons: [
    { id: 'glass', name: '크리스탈 킥', tag: '유리창 · 관통형', description: '두 유리창이 앞에서 엇갈려요. 엇갈리는 거리에서 맞히면 크게 깨져요.', power: 5, reach: 3 },
    { id: 'midnight', name: '미드나잇 스펠', tag: '표식 · 폭발형', description: '시계 탄이 적을 따라가요. 세 번 맞힌 적의 표식이 폭발해요.', power: 4, reach: 4 }
  ] }
);
HEROES.push(
    { id: 'night', bombBonus: 1, name: '밤토끼', title: '잠들지 못한 밤의 친구', en: 'NIGHT RABBIT', radius: 4, color: '#dcadff', shadow: '#785494', sigil: '☽', quote: '잠이 오지 않으면, 나랑 조금만 더 있자.', description: '밤의 마법으로 묵직한 달과 오래 머무는 꿈의 영역을 펼치는 수호자.', bomb: '굿나잇 허그', bombInfo: '별 담요가 덮여 일반 적이 잠들고 보스는 공격을 멈춰요. 3초간 피해를 줘요. 파워가 1단계 내려가요.', weapons: [
    { id: 'nightfall', name: '문드롭', tag: '대형탄 · 일격형', description: '달이 천천히 떠올랐다가 앞으로 세게 떨어져요. 맞은 자리 주변까지 함께 부서져요.', power: 4, reach: 4 },
    { id: 'dreamfield', name: '슬립리스 나이트', tag: '장판 · 지속형', description: '별탄을 쏘면서, 꿈의 씨앗이 적 곁에 내려앉아 잠시 뒤 장판으로 피어나요.', power: 3, reach: 5 }
  ] },
  { id: 'sisters', bombBonus: 1, name: '루나&자스민', hidden: true, lifeBonus: 1, radius: 6, title: '이야기 속에서만 만난 내일', en: 'AN UNWRITTEN TOMORROW', color: '#e3c4fa', shadow: '#866599', sigil: '∞', quote: '이 이야기에서만큼은, 끝까지 손을 놓지 말자.', description: '서로의 진심을 이해한 미래를 그리며 두 사람의 빛을 함께 펼치는 수호자.', bomb: '끝나지 않는 이야기', bombInfo: '두 빛이 ∞ 모양으로 돌며 지나가는 적을 맞히고 마지막에 함께 터져요. 4초간 무적이에요.', weapons: [
    { id: 'promise', name: '이어 쓴 내일', tag: '약속 · 추적형', description: '두 빛이 서로 감기며 적을 따라가요. 맞힌 자리에 반향이 한 번 더 울려요.', power: 5, reach: 5 },
    { id: 'haven', name: '우리의 작은 집', tag: '영역 · 집중형', description: '빛이 적에게 날아가 닿은 곳에 작은 안식처를 세워 계속 피해를 줘요.', power: 5, reach: 4 }
  ] },
  { id: 'time', name: '시간의마술사', hidden: true, lifeBonus: 1, title: '열두 시에 남겨진 소망', en: 'THE TIME MAGICIAN', color: '#efa5ed', shadow: '#875397', sigil: '◷', quote: '이번에는… 다른 결말일 수 있을까.', description: '멈춰 세운 시간의 바늘과 멈춘 궤도로 전장을 다시 쓰는 수호자.', bomb: '다크신데렐라', bombInfo: '약한 전체 공격 뒤 10초간 검은 유리탄을 쏘는 모습으로 변해요. 무적은 처음 2초예요.', weapons: [
    { id: 'stillhand', name: '멈춘 초침', tag: '시계침 · 지연형', description: '쏜 초침이 공중에 멈춰 쌓이다가, 3초마다 째깍 하고 한꺼번에 날아가요. 멈춘 초침에 닿은 적은 잠깐 멈춰요.', power: 5, reach: 4 },
    { id: 'orbit', name: '멈춰 버린 내일', tag: '회전 · 근접형', description: '전방을 넓게 도는 두 시계가 큰 피해를 주고, 초침이 움직일 때마다 닿은 탄을 지워요.', power: 5, reach: 3 }
  ] }
);
export const STAGES = [
  { id: 0, name: '푸른 시간의 유적', en: 'THE AZURE RUINS', boss: '인조마신', subtitle: '별을 모방한 마음', color: '#7de4f5', dark: '#071d34', pattern: ['프리즘 세례', '청금석의 궤도', '불완전한 태양'], intro: '나는… 누구의 소원을 위해 태어났지?', outro: '따뜻해… 이게 진짜 별빛이구나.', duration: 42, hp: 5500 },
  { id: 1, name: '영원한 장미 정원', en: 'THE ETERNAL GARDEN', boss: '사랑의 여신 아이리스', subtitle: '놓아주지 못한 사랑', color: '#ffb4da', dark: '#321831', pattern: ['장미의 약속', '포옹의 나선', '영원이라는 새장'], intro: '여기 머물러요. 영원히 사랑받을 수 있도록.', outro: '사랑은… 붙잡는 것만은 아니었군요.', duration: 46, hp: 7200 },
  { id: 2, name: '빛을 잃은 성당', en: 'THE HOLLOW CATHEDRAL', boss: '저주의 여신 아일스', subtitle: '일곱 빛깔의 저주', color: '#cea1ff', dark: '#201330', pattern: ['깨진 무지개', '금단의 회랑', '일곱 번째 저주'], intro: '예쁜 빛일수록, 부서질 때 더 반짝이거든.', outro: '이런 결말도… 나쁘지는 않네.', duration: 50, hp: 9400 },
  { id: 3, name: '검은 태양의 왕좌', en: 'THRONE OF THE ECLIPSE', boss: '마신 벨제뷔트', subtitle: '마지막 밤의 군주', color: '#ed9bff', dark: '#1b102c', pattern: ['심연의 칙령', '멸망의 왕관', '검은 태양'], intro: '별은 꺼진다. 너희의 작은 소원도.', outro: '이 작은 빛들이… 밤을 끝내는가.', duration: 54, hp: 17000 }
];

export const DUNGEONS = [
  { id: 0, name: '마도제국', en: 'ARCANE EMPIRE', sentinel: '프리즘 집행관', special: '폭주 마력핵', mechanic: '격파 후 경고 원이 터져요. 자폭 범위를 벗어나세요.', rooms: ['제국의 외곽', '프리즘 관문', '인조 신의 실험실'] },
  { id: 1, name: '빛의 신전', en: 'TEMPLE OF LIGHT', sentinel: '장미의 성전기사', special: '분열의 세라핌', mechanic: '격파하면 작은 고속 적 세 마리로 분열해요.', rooms: ['장미의 회랑', '서약의 관문', '영원한 사랑의 제단'] },
  { id: 2, name: '어둠의 신전', en: 'TEMPLE OF SHADOW', sentinel: '황혼의 심판관', special: '저주 시계', mechanic: '시계가 차기 전에 격파하세요. 늦으면 탄막이 터져요.', rooms: ['그림자 회랑', '저주의 관문', '일곱 빛의 파멸'] },
  { id: 3, name: '혼돈의 틈', en: 'RIFT OF CHAOS', sentinel: '심연의 문지기', special: '혼돈의 배아', mechanic: '느린 대형탄이 다가오면 여러 탄으로 갈라져요.', rooms: ['균열의 가장자리', '심연의 관문', '검은 태양의 왕좌'] }
];
// Keep ordering and save migration explicit: the former fourth dungeon is now last.
STAGES.splice(3,0,
  { id:3,name:'요정의 숲',en:'FOREST OF FAIRIES',boss:'꽃의 여신 플로라',subtitle:'다시 피어나는 소원',color:'#ffb4de',dark:'#112a29',pattern:['꽃잎의 윤무','봄의 미로','만개'],intro:'작은 꽃도 자신의 계절을 기다려요.',outro:'당신의 소원도… 피어나기를.',duration:54,hp:11900 },
  { id:4,name:'해저신전',en:'THE SUNKEN TEMPLE',boss:'해신 포세이돈',subtitle:'깊은 바다의 심판',color:'#77e6ff',dark:'#082636',pattern:['해류의 창','해신의 십자','대해일'],intro:'심연을 건넌 자여, 파도를 견뎌라.',outro:'너희의 의지… 바다에도 새겨 두마.',duration:58,hp:14500 }
);
DUNGEONS.splice(3,0,
  {id:3,name:'요정의 숲',en:'FOREST OF FAIRIES',sentinel:'꽃숲의 파수꾼',special:'공간의 요정',mechanic:'강인한 요정이 꽃무늬 예고 지점으로 순간이동해요.',rooms:['꽃빛의 오솔길','수호목의 관문','만개하는 성소']},
  {id:4,name:'해저신전',en:'THE SUNKEN TEMPLE',sentinel:'해저의 성기사',special:'반향의 해령',mechanic:'해령의 탄은 5초 동안 화면 가장자리에서 반사돼요.',rooms:['가라앉은 회랑','해류의 관문','해신의 왕좌']}
);
STAGES[5].id=5;DUNGEONS[5].id=5;
DUNGEONS[5].mechanic='최종 도전 · 높은 체력과 빠른 탄막, 분열탄과 심연의 레이저가 겹쳐요. 유물을 준비하세요.';
STAGES.forEach((stage, i) => { stage.name = DUNGEONS[i].name; stage.en = DUNGEONS[i].en; });
STAGES[0].pattern = ['아이스빔', '프리즘 세례', '파괴의 형태'];
STAGES[1].pattern = ['홀리 레이', '소울 드레인', '더 홀리'];
STAGES[2].boss = '저주의 여신 아이리스'; STAGES[2].pattern = ['프레임 샷', '금단의 회랑', '아포칼립스'];
STAGES[5].pattern = ['다크니스', '멸망의 왕관', '제노사이드'];

// The seventh sky belongs only to the continuous challenge.
DUNGEONS.push({id:6,challengeOnly:true,name:'천계의 계단',en:'STAIRWAY TO ETERNITY',sentinel:'빛의 문지기',special:'천계의 수호자',mechanic:'공간을 넘는 수호자와 분열하는 빛 너머, 창조신이 기다려요.',rooms:['여명의 계단','갈라지는 빛의 관문','창조의 옥좌']});
STAGES.push({id:6,name:'천계의 계단',en:'STAIRWAY TO ETERNITY',boss:'창조신 아스테아',subtitle:'모든 하늘의 시작',color:'#ffe1a3',dark:'#211d37',pattern:['앱솔루트 라이트','디바인 블레이드','저지먼트'],intro:'이곳까지 닿은 너희의 소망을 보여 주렴.',outro:'너희가 걸어갈 하늘은, 이제 너희의 것이란다.',duration:62,hp:23100});
export const EVENT_DUNGEONS = [
  {id:7,event:true,asset:'harmonious',name:'디저트킹덤',en:'DESSERT KINGDOM',boss:'하모니어스',specialType:1,color:'#ffb8d6',dark:'#301b35',sentinel:'슈가 크라운',special:'분열하는 마카롱',mechanic:'분열한 작은 적은 0.5초 동안 피해를 받지 않아요.',rooms:['설탕빛 거리','마카롱 관문','하모니어스의 무대'],pattern:['슈가 왈츠','마카롱 리본','스위트 하모니'],intro:'달콤한 별빛에 맞춰 함께 춤춰요!',outro:'우리의 다음 무대에도 놀러 와요.'},
  {id:8,event:true,asset:'gold-dragon',name:'용의둥지',en:'GOLDEN NEST',boss:'골드드래곤',specialType:4,color:'#ffdc7d',dark:'#2b2115',sentinel:'황금 비늘의 파수꾼',special:'반향의 용린',mechanic:'용린의 탄은 해저신전처럼 5초 동안 가장자리에서 반사돼요.',rooms:['황금빛 절벽','비늘의 관문','보물의 둥지'],pattern:['황금 비늘','드래곤 윙','태양의 보물'],intro:'내 보물보다 빛나는 별이 있구나.',outro:'그 빛은 너희가 가져도 좋겠지.'},
  {id:9,event:true,asset:'ancient-soul',name:'속삭임의동굴',en:'WHISPERING CAVERN',boss:'에인션트소울',specialType:3,color:'#ffc184',dark:'#252138',sentinel:'고대 불꽃의 문지기',special:'공간을 건너는 혼령',mechanic:'혼령이 빛나는 예고 지점으로 순간이동해요.',rooms:['메아리의 입구','혼령의 관문','고대 불꽃의 방'],pattern:['혼령의 메아리','속삭이는 나선','영원의 불씨'],intro:'오래된 불꽃도 너희의 발소리를 기억해.',outro:'이 동굴에 새로운 이야기가 남겠구나.'},
  {id:10,event:true,asset:'behemoth',name:'봉인된대지',en:'SEALED EARTH',boss:'베히모스',specialType:0,color:'#c6ed8b',dark:'#1c2b29',sentinel:'사슬의 집행자',special:'붕괴하는 봉인핵',mechanic:'격파 후 큰 경고 원이 터져요. 마도제국보다 넓은 범위를 벗어나세요.',rooms:['균열의 황야','사슬의 관문','봉인의 심장'],pattern:['대지의 맥동','끊어진 사슬','거인의 각성'],intro:'이 사슬 너머까지 버틸 수 있겠어?',outro:'좋아, 너희가 내 봉인을 넘어섰다.'},
  {id:11,event:true,asset:'time-ruler',name:'시간의도서관',en:'LIBRARY OF TIME',boss:'시간의지배자',specialType:2,color:'#b9d4ff',dark:'#191f32',sentinel:'시계탑의 기록자',special:'멈추지 않는 시계',mechanic:'시계가 차기 전에 격파하세요. 3초마다 많은 탄을 발사해요.',rooms:['기억의 서가','시계의 관문','열두 시의 기록실'],pattern:['시계의 정원','정지한 문장','다시 흐르는 시간'],intro:'아직 쓰이지 않은 순간을 보여줄래?',outro:'다음 장의 시간은 너희에게 맡길게.'}
];
for(const dungeon of EVENT_DUNGEONS) {
  DUNGEONS.push(dungeon);
  STAGES.push({...dungeon,subtitle:'이번 주의 특별한 하늘',duration:60,hp:18200});
}
const weaponNames={dagger:'루나틱 위치',spread:'프레임 윙',chain:'라이트닝 체인',petal:'홀리 플라워',nightfall:'문 드롭'};
HEROES.forEach(hero=>hero.weapons.forEach(weapon=>{if(weaponNames[weapon.id])weapon.name=weaponNames[weapon.id];}));

// What each guardian's habit does, in the player's words (rules live in traits.js).
const heroTraits=[
  ['별자리','적을 쓰러뜨리거나 탄을 스치면 별이 남아요. 다섯 개가 이어지면 별자리 선이 적을 때리고 탄을 지워요.'],
  ['달그림자 걸음','탄을 스칠 때마다 걸음이 쌓여 손이 빨라지고, 다섯 걸음이면 그림자 칼날이 함께 날아요.'],
  ['역경의 불꽃','맞으면 불길이 터져 주변 적을 태워요. 생명이 하나 남으면 화력이 20% 올라가요.'],
  ['꽃의 기도','보물 40개를 모으면 보호막이 피어나요.'],
  ['고요한 설원','천천히 움직이면 서리 원이 펼쳐져, 그 안의 탄이 느려져요.'],
  ['열두 번의 종','탄을 열두 번 스치면 종이 울려요. 주변 탄이 별로 바뀌고 유리 조각이 사방으로 튀어요.'],
  ['졸음 가루','맞은 적은 졸려서 느려져요. 쓰러뜨리면 그 주변 탄도 별로 바뀌어요.'],
  ['놓지 않는 손','보스를 만나기 전에 두 사람의 보호막이 생겨요.'],
  ['되감기','맞는 순간 2초 전 자리로 되돌아가 생명을 지켜요. 방마다 한 번, 돌아갈 자리는 분홍 잔상으로 보여요.']
];
HEROES.forEach((hero,i)=>{hero.trait={name:heroTraits[i][0],text:heroTraits[i][1]};});

export const LIMITS = Object.freeze({ enemies: 40, bullets: 500, shots: 170, particles: 180, pickups: 55, effects: 40 });
export const clamp = (n, a, b) => Math.max(a, Math.min(b, n));
