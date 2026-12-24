// 배포판의 숫자와 켜고 끄기는 모두 이 파일에 있다.
// 템포를 바꾸고 싶으면 여기만 고치고 `node shooter_public/build.mjs`로 다시 빌드한다.
// 전투 규칙과 그림은 base/(원본 슈터의 복사본)에 있고 배포판은 그 파일을 고치지 않는다.
//
// 목표는 하나다: 앉은 자리에서 끝까지. 그래서 한 판이 끝날 때마다 다음 판을 누를 이유가 있어야 한다.

const calm = { density: 'easy', hp: .82, speed: .86, interval: 1.14 };

export const RELEASE = {
  // 게임 이름. 여기만 고치면 첫 화면, 불러오는 화면, 탭 제목, 후기 글이 함께 바뀐다. 지금 이름은 임시다.
  title: { name: '별의 잔향', sub: 'ASTRAL BLOOM' },

  // ── 난이도 ────────────────────────────────────────────────
  // base는 원본 난이도 이름(easy, normal, hard, abyss)이다. 어려움은 심연이 바탕이다.
  // 더 쉽게 하고 싶으면 'hard'로 고치면 된다. 둘을 비교한 값은 docs/TEMPO.md에 있다.
  // dungeons는 던전 순서(0~5, 6은 챌린지의 천계의 계단)마다 원본에 곱하는 값이다. 비우면 원본 그대로다.
  //   density: 탄 밀도를 빌려 올 원본 난이도, hp: 적 체력, boss: 보스 체력, speed: 탄 속도, interval: 쏘는 간격
  difficulties: {
    normal: {
      name: '보통', base: 'normal', tickets: 3,
      dungeons: [calm, { ...calm, hp: .9, boss: .78, speed: .88, interval: 1.12 }, { hp: .95, speed: .95 }, {}, {}, { hp: .95, boss: .97, speed: .97 }, { hp: .9, speed: .95 }],
      event: { level: 2.6, hp: .82, boss: .8, speed: .92 }
    },
    hard: {
      name: '어려움', base: 'abyss', tickets: 5,
      dungeons: [{}, { hp: .88, boss: .86, speed: .92, interval: 1.06 }, { hp: .92, speed: .93 }, { hp: .97, speed: .98 }, { hp: .92, boss: .9, speed: .94, interval: 1.04 }, { hp: .94, boss: .92, speed: .95 }, { hp: .9, speed: .94 }],
      event: { level: 3.2, hp: .86, boss: .84, speed: .93 }
    }
  },
  // 어려움은 같은 던전의 보통을 깨면 열린다. false면 처음부터 열려 있다.
  hardAfterNormal: true,

  // ── 한 판 안에서 ───────────────────────────────────────────
  run: {
    freeRevives: 1,          // 한 판에 한 번, 퀴즈 없이 부활
    checkpoint: true,        // 졌을 때 쓰러진 스테이지부터 이어서 다시
    choices: 2,              // 스테이지 사이에 고르는 유물 수(회복 한 칸은 따로)
    rareChoice: .34,         // 고를 유물이 레어 이상일 확률
    clearSkip: 1.2,          // 스테이지를 깬 뒤 기다리는 3.4초에서 덜어 낼 시간
    introSkip: .8,           // 둘째, 셋째 스테이지가 열릴 때 기다리는 2초에서 덜어 낼 시간
    emptySky: .4,            // 화면에 적이 없으면 이 초 뒤에 다음 적이 온다(원본은 정해진 시각까지 기다린다). null이면 원본대로
    // 고르는 순간 도움이 보이는 유물만 내놓는다. 손해가 먼저 읽히거나 부활, 점수에만 쓰이는 것은 뺐다.
    // 챌린지는 원본처럼 모든 유물에서 고른다.
    offered: ['holysword', 'chocolate', 'blessing', 'fairycloak', 'leaf', 'slipper', 'kaleidoscope', 'dew', 'moonlight', 'pendant', 'dream', 'core', 'mirror', 'steelshield', 'crystal', 'origin', 'witch', 'silver', 'holy', 'boots', 'magnet', 'clover', 'frozen', 'will']
  },
  // 별의 응원: 같은 던전에서 질 때마다 강해지고, 깨면 사라진다. 챌린지에는 없다.
  cheer: { attack: .10, max: 5, lifeEvery: 2, maxLives: 2 },

  // ── 뽑기 ─────────────────────────────────────────────────
  draw: {
    noDuplicates: true,      // 이미 있는 유물은 나오지 않는다. 다 깨면 48종이 모두 모인다
    rates: { normal: .60, rare: .31, epic: .09 },
    rarePerBatch: true,      // 한 번에 3장 이상 뽑으면 레어 이상 하나는 확정
    epicEvery: 9,            // 에픽 없이 지나가는 최대 장수
    firstEpic: ['holysword', 'chocolate', 'blessing'], // 첫 뽑기의 확정 에픽
    leftoverShards: 3        // 유물을 다 모은 뒤 뽑기권 한 장이 바뀌는 꿈의결정
  },

  // 장착 칸은 셋에서 시작해 던전 셋째, 다섯째를 깰 때 하나씩 는다. 그래야 뒤에 뽑은 유물도 바로 쓰인다.
  slots: { start: 3, more: [3, 5] },

  // ── 판이 끝날 때 ────────────────────────────────────────────
  // 져도 깬 스테이지만큼 꿈의결정이 남는다. 열 개가 모이면 이긴 다음 새 의상 하나가 알아서 온다.
  shards: { perRoom: 1, clear: 3, hardClear: 2, rankS: 2 },
  costumeCost: 10,
  // 던전을 처음 깨면 만나는 수호자. 숫자는 base/content.js의 HEROES 순서다.
  guardians: {
    start: [0],
    normal: [1, 2, 3, 4, 6, null],
    hard: [null, 5, null, 7, null, 8]
  },

  // ── 이벤트 던전과 챌린지 ──────────────────────────────────────
  event: { enabled: true, minutes: 60, unlockAfter: 2 },
  challenge: { enabled: true, unlockAfter: 6 },

  // ── 서버가 필요한 것 ──────────────────────────────────────────
  // 이 파일을 그대로 열 때는 모두 꺼져 있다. 웹에 올릴 때 release.json으로 켠다(docs/WEB_RELEASE.md).
  online: { ranking: false, analytics: false, feedback: false }
};

export const online = name => (globalThis.__ASTRAL_RELEASE__?.[name] ?? RELEASE.online[name]) === true;
