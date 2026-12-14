# Star Garden 확장본 (defense_expansion/) 작업 규칙

**이 폴더는 원본 `defense/`에 카드 동료 16명을 더한 별도 판본이다. 본편에 넣을지는 소유자가 나중에 판단한다(2026-12-02 결정). 그 전까지 `defense/`의 기본 판본으로 옮기지 않는다.**

- 내력: 브랜치 `codex/defense-full-roster`(PR 701·707·711·713)의 작업이다. 2026-12-02에 main으로 병합하면서 `defense/`가 아닌 이 폴더에 두었다. 병합 시점의 원본 진행(origin/main b5e03a75: 온보딩, PM 문제, 골드드래곤 범위 필살기 등)을 모두 반영했다. 그 브랜치와 `디펜스테스트` 작업 폴더는 더 쓰지 않는다.
- 이름: 이 폴더는 "확장본"이다. 원본 안의 강한 오토·무한 자원 **테스트 빌드**(`defense/dist-test`, `--unlocked`)와 다르다. 확장본에도 같은 테스트 빌드가 있다(`dist-test/StarGardenExpansionBrightTest.html`).
- 원본을 따라가기: `defense/`의 새 진행은 이 폴더에도 옮긴다. 원본과 같은 파일은 `scripts/defense-editions.json`에 있고 `node scripts/defense-editions.mjs --sync defense <파일>`로 옮긴다(각 판본 시험이 `--check`로 일치를 검사한다). 확장본이 바꾼 파일(지금 목록은 `node scripts/defense-editions.mjs --report`: `app.js`·`content.js`·`data.js`·`combat/engine.js`·`smart-auto.js` 등과 확장본에만 있는 `expansion-*.js`·`combat/expansion-vfx.js`)은 파일째 덮어쓰지 말고 차이를 보고 옮긴다. 옮긴 뒤 `npm run test:defense-expansion`과 `node defense_expansion/scripts/build.mjs`를 돌린다.
- 학습(2026-12-14, PR 746): 원본에 들어간 기초 과목(영어·일본어 단어·문법, AI 상식)과 단계 해금은 확장본에 옮기지 않는다. 확장본 학습은 PM 과목만이고, 그래서 `src/quiz.js`·`src/tutor.js`·`tests/study.test.mjs`는 원본과 갈라진 파일이다. PM 문항·해설이나 PM 퀴즈 흐름의 버그 수정은 바뀐 부분만 옮긴다. 이유와 범위: [../defense_public/docs/ORIGINAL_DIFFERENCES.md](../defense_public/docs/ORIGINAL_DIFFERENCES.md) H.
- 저장 키는 `astra.star-garden.expansion.v1`(테스트 빌드는 `expansion-unlocked`·`expansion-preview`·`expansion-solo`)이다. 확장본 칸이 비어 있으면 첫 실행에서 원본의 같은 칸을 읽어 시작점으로 쓴다(원본 칸은 읽기만 한다).
- 빌드: `node defense_expansion/scripts/build.mjs` 한 번으로 `dist/StarGardenExpansion.html`(밤)·`StarGardenExpansionBright.html`(맑음)·`StarGardenExpansionBalanceLab.html`(밸런스 랩)을 만든다. 테스트 빌드는 `--preview`(`dist-test/`), 동료 도감은 `scripts/build-companion-guide.mjs`.
- 밸런스 랩은 원본 랩(`defense/src/lab`)과 같은 화면이며, 신규 16명의 조건(인접·행열 배치, 합성, 보스 처치, n번째 공격, 같은 등급 편성 등)을 "개인 특성" 칩으로 더했다. 옛 독립 시험판 랩(`defense_test_lab/`, StarGardenFullRosterBalanceLab.html)은 이 랩으로 대체해 가져오지 않았다(기록은 `codex/defense-full-roster` 브랜치에 남아 있다).
- 신규 16명의 설계 기록: [docs/EXPANSION_20261122.md](docs/EXPANSION_20261122.md). 밸런스 패치 기록: [docs/EXPANSION_BALANCE_20261202.md](docs/EXPANSION_BALANCE_20261202.md).

- 게임 규칙·UI(390×844)·문구·밸런스 예산·에셋 일관성·메모리얼·방향 검수·도구·빌드 및 에셋 배포의 공통 지침은 [../defense/AGENTS.md](../defense/AGENTS.md)를 그대로 따른다(경로의 `defense/`는 이 폴더에서는 `defense_expansion/`으로 읽는다). 이 파일에는 확장본에만 있는 규칙을 적는다.
- 문서: 원본과 공통인 규칙·설계·측정 기록은 원본 `defense/docs/`가 하나뿐인 기준이다. 이 폴더 `docs/`에는 확장본 고유 문서(신규 16명, 침묵 상태, `ur-kit4` 등), 판본별 생성 자료(`CURRENT_VALUES.md`, `ASSET_*.json`, `BALANCE_SNAPSHOT.json`), 확장본 도구가 입력으로 읽는 파일만 둔다(2026-12-10, 도구가 읽지 않는 복사본 614개를 지움). 원본 기록을 여기로 다시 복사하지 말고 `../../defense/docs/...`로 링크한다. 저장 변환·유지보수 원칙은 [../defense/docs/SAVE_MIGRATION.md](../defense/docs/SAVE_MIGRATION.md)와 [../defense/docs/MAINTENANCE_REVIEW.md](../defense/docs/MAINTENANCE_REVIEW.md)를 따른다.
