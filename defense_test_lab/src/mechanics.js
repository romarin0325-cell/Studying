// Effects the lab's measured axes do not capture, read from each trait and skill text (2026-12-01).
// A peer that owns one of these cannot be called a complete upgrade target unless the subject owns the
// same entry. A trait that multiplies attack power is listed on the skill too, because skills hit with that
// power. Costs and restrictions (random targeting, ally stun, sacrifice) are not listed: a weaker
// peer never needs protecting from them. Update this table when a trait or skill text changes.
export const UNIQUE=Object.freeze({
  star_boy:{trait:['웨이브 주기'],skill:['웨이브 주기','별빛 전량 소모']},
  silver_rabbit:{trait:['처치 별빛'],skill:['아군 평타 성광']},
  night_rabbit:{trait:['토끼 연계'],skill:['토끼 연계']},
  mushroom_king:{trait:['합성 중독'],skill:[]},
  underdog:{trait:['C 편성 강화'],skill:['C 편성 강화']},
  joker:{trait:['색 순환 디버프'],skill:['카오스 룰렛']},
  sunflower:{trait:['햇빛'],skill:['햇빛']},
  great_detective:{trait:['보스 우선'],skill:[]},
  guardian:{trait:[],skill:['코어 근처 강화']},
  santa:{trait:['처치 골드'],skill:['동료 소환']},
  aurora:{trait:['짝수 편성 강화'],skill:['짝수 편성 강화','거울 저장 피해']},
  toffee_apple:{trait:['애플봄 누적'],skill:['설치 폭탄']},
  antropy:{trait:['기절·저주 면역'],skill:['적 디버프 해제']},
  demon_king:{trait:['치명타 피해'],skill:[]},
  storm_sage:{trait:[],skill:['끌어당김']},
  lightning_sage:{trait:['번개 연결'],skill:['번개 연결']},
  time_magician:{trait:['인접 추가 공격'],skill:['동종 전원 변신']},
  cure_master:{trait:['저주·소멸 면역'],skill:['기절·저주 해제']},
  miracle_larva:{trait:['우화'],skill:['우화']},
  zeke:{trait:['코어 근처 강화'],skill:['코어 근처 강화','코어 위기 강화']},
  luna:{trait:['보스 우선','보스 피해'],skill:['보스 우선','처치 연쇄']},
  jasmine:{trait:[],skill:['기절·저주 해제']},
  queen:{trait:['웨이브 골드'],skill:['즉시 골드']},
  rumi:{trait:['만능 합성'],skill:['반향 추가 공격']},
  cherry_prince:{trait:['보스 우선','보스 피해'],skill:[]},
  venom:{trait:[],skill:['지속 피해 2배']},
  behemoth:{trait:['오라 2배'],skill:['오라 2배']},
  gold_dragon:{trait:['개전 강화'],skill:['개전 강화']},
  time_ruler:{trait:['웨이브 주기'],skill:['웨이브 주기','되감기']},
  galaxy_whale:{trait:[],skill:['끌어당김']},
  doom:{trait:['합성 골드'],skill:['골드 비례 피해']},
  cinderella:{trait:[],skill:['자정의 종 가속']},
  frost_witch:{trait:['처치 감속 확산'],skill:['처치 빙결']},
  dainichi_nyorai:{trait:[],skill:['강화 압축']},
  sylphid:{trait:['개전 강화'],skill:[]},
  crystal_dancer:{trait:['보스 반격'],skill:['기절 연장']},
  blessing_tail:{trait:['합성 성광'],skill:[]},
  marshmallow:{trait:['합성 공속'],skill:[]},
  mimic:{trait:['처치 골드'],skill:['처치 골드']},
  silent_librarian:{trait:['합성 파동'],skill:[]},
});
// Skills whose value the fixed-target arena cannot produce. They stay visible but are left out of skill verdicts.
export const UNMEASURED_SKILL=Object.freeze({
  toffee_apple:'적이 다가와야 터지는 설치 폭탄이라 멈춘 표적 측정에서 피해가 나오지 않음',
  miracle_larva:'우화 변신의 가치가 전투 스탯 밖에 있음',
  rumi:'반향 추가 공격은 전투 스탯 밖이라 4인 표본 팀 피해에 잡히지 않음',
});
export const uniqueFor=(id,part)=>UNIQUE[id]?.[part]||[];
