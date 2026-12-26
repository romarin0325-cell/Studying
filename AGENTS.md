# AGENTS.md

> 이 저장소 밖 작업 공간(`게임` 폴더) 전체의 공통 규칙은 `..\AGENT-RULES.md`(역할, 지시문, 검증 단계, 화면 검수, 보고), 폴더 지도는 `..\WORKSPACE.yaml`(사람용 `..\WORKSPACE.md`)에 있다. 이 파일과 각 프로젝트 `AGENTS.md`가 그 위에서 프로젝트별 규칙을 더한다.
> 상위 폴더가 없는 환경(GitHub·다른 PC)에서는 원본 에셋 보호, 비밀(API 키·토큰·`.env`) 커밋 금지, 옛 저장 호환, 임시 worktree 삭제 전 `node_modules` 접합점 먼저 해제, 아래 검증 원칙을 이 저장소 기준으로 적용한다.

## Priority
Functional correctness of the browser app is more important than refactoring or style polish.

## Verification policy
기본 검증(일반 커밋)은 이번 작업에서 바뀐 동작과 직접 관계있는 범위만 수행하고, 푸시 직전·동시 작업 묶음 마감·공용 부분 변경 때는 해당 제품의 전체 확인을 실행한다(상세 기준: `..\AGENT-RULES.md` C1–C4).
- 변경 범위 기반 **기본 검사** 자동 선택: `npm run verify:plan` (픽셀게임은 `node card_pixel/game/tools/verify.mjs`가 공용 파일 여부에 따라 `--quick`/`--full`을 자동 선택한다).
- **전체 확인**은 `verify:plan`이 자동 선택하지 않으므로 대상 제품 명령을 직접 실행한다: `card`/`shooter`는 `npm run verify:full -- --game <게임>`, `card_pixel`은 `node card_pixel/game/tools/verify.mjs --full`, `defense` 계열(`defense`·`defense_public`·`defense_expansion`)은 각 제품 빌드 + `npm run test:defense*` + `npm run test:defense*:browser`(공개판 웹 배포 시 `check:defense-public:web`·`test:defense-public:web` 포함).
- 디펜스 세 판본(`defense`·`defense_public`·`defense_expansion`)의 `src/`는 공용 저장 변환기 `defense/dist/StarGardenSaveMigrator.html`에 함께 묶인다. 어느 판본의 `src/`를 바꾸든 `node scripts/build-defense-migrator.mjs`로 다시 빌드해 같이 커밋한다. 세 판본의 `npm run test:defense*:browser`가 끝에 `test:defense:migrator`로 이를 확인한다(2026-12-09: 공개판 PR 728이 이 빌드를 빠뜨려 CI에서 실패).
- 디펜스 세 판본에서 내용이 같은 파일은 `scripts/defense-editions.json`에 있다. 한 판본에서 고치면 `node scripts/defense-editions.mjs --sync <판본> <파일>`로 나머지에 옮기고, 각 판본 `npm run test:defense*`가 `--check`로 일치를 검사한다(의도적 분리는 `--split`, 사용법은 `defense/AGENTS.md`).
- 푸시 직전에는 CI와 같은 명령 `npm run verify`를 한 번 실행하고, 그 뒤 `git status`에 다시 빌드된 파일이 남았으면 커밋한다(로컬 실행은 산출물을 새로 쓰고, CI는 같은 산출물이 커밋되어 있는지만 본다).
- 일반 문서는 제품 검증이 필요 없다.
- 배포 입력을 수정하면 해당 게임을 한 번 빌드한다.
- 동작 확인이 필요하면 가장 가까운 기존 테스트나 짧은 재현을 사용한다.
- 변경하지 않은 게임, 전체 회귀, 여러 브라우저, 장시간 시뮬레이션, 보고서 재생성은 기본 실행하지 않는다(전체 확인 조건에 해당할 때만 대상 제품에 적용).
- 같은 입력에 대한 검증을 반복하지 않는다.
- 실행한 검사와 확인하지 못한 핵심 사항만 간단히 알린다.

## Targets
- `card/`: Card game (`card/dist/DREAMWEAVER.html`)
- `card_legacy/`: Original dark UI using the current `card/game` source and loader manifest (`card_legacy/dist/DREAMWEAVER-Legacy.html`). Build with `npm run build:card-legacy`; focused Legacy check: `npm run test:card-uis`.
- `card_pixel/`: Pixel relay roguelite renewal of the card game: plan (`card_pixel/plan/`), work history (`card_pixel/history/`), sprite sources (`card_pixel/art/`) and the RELAYMARE game (`card_pixel/game/dist/Relaymare.html`), whose battle rules live in `card_pixel/game/core/` (copied from `card/game` on 2026-11-21, now independent). Rules for this folder are in `card_pixel/AGENTS.md`. Verify with `node card_pixel/game/tools/verify.mjs` (`--quick` / `--full`); build `node card_pixel/game/build.mjs`; screen gallery `node card_pixel/game/tests/screens.mjs`.
- `shooter/`: Astral Bloom shooter (`shooter/dist/AstralBloom.html`)
- `shooter_public/`: Astral Bloom public edition (2026-12-25): one sitting from the first tap to the last dungeon, no lectures or quizzes, two difficulties, relics drawn all at once, an hourly event, challenge ranking, exit counts and a review form (`shooter_public/dist/AstralBloomPublic.html`). `base/` is an untouched copy of `shooter/`'s combat and art. Build with `npm run build:shooter-public`; rules in `shooter_public/AGENTS.md`, numbers in `shooter_public/src/release.js`, reasons in `shooter_public/docs/TEMPO.md`.
- `defense/`: Star Garden defense (`defense/dist/StarGardenDefense.html`, Bright skin `defense/dist/StarGardenDefenseBright.html`). Build both with `npm run build:defense`; rules for this game are in `defense/AGENTS.md`.
- `defense_public/`: Star Garden public web-test fork (2026-11-21): hours-long cycles instead of days/weeks, no study quiz or API input (`defense_public/dist/StarGardenPublic.html`, Bright `StarGardenPublicBright.html`). Build both with `npm run build:defense-public`; rules in `defense_public/AGENTS.md`, tempo and income in `defense_public/docs/PUBLIC_TEMPO.md`.
- `defense_expansion/`: Star Garden expansion (2026-12-02): the original game plus the sixteen card companions from branch `codex/defense-full-roster`, kept as a separate version; whether they join the original is decided later. Not the original's unlocked test build. Output `defense_expansion/dist/StarGardenExpansion.html` (Bright, balance lab alongside). Build with `npm run build:defense-expansion`; rules in `defense_expansion/AGENTS.md`.
- `survivor/`: Astra Nocturne survivor game (`survivor/dist/AstraNocturne.html`)
- `rpg/`: Turn RPG: Legend Edition, one self-contained page (`rpg/new.html`: UI, rules, data, SVG fallbacks and WebAudio music; character/enemy art is the card game's 3:5 PNGs placed beside it); no build or tests.

The former `defense_legacy/`, `idle/`, `english_vocab_version/` and the old Hero Core Defense were removed; recover them from Git history if ever needed. `defense/` was promoted from `defense_test/` (Star Garden) and is the only Defense.

`card_astra/`, `card_lumen/`, `card_claude/` and `card_meridian/` were retired on 2026-12-01 (last included in `39f3af06`); only `card/` and `card_legacy/` remain as Card presentations. See `docs/archive/card-ui-variants.md`.

## Core guidelines

- Defense SD character generation, regeneration, proportions, four-direction consistency or portrait-art work starts with `.agents/skills/star-garden-sd-art/SKILL.md` and `defense/docs/art/sd-pipeline/RUNBOOK.md`. Use the repository's A–G runner and complete cumulative checks; previous chat context is not the workflow store. This does not change unrelated games or imply permission to publish or regenerate approved art.
- Prefer the smallest diff that restores working behavior (bug fixes). Design, UI and effect work in `defense/` follows `defense/AGENTS.md` instead (read it first when working there).
- If UI behavior cannot be fully verified, state exactly what remains unverified.
- For frontend tasks, use image inputs/output when helpful and compare against the requested behavior.

`card_legacy/` now provides a fresh comparison build of the current `card/game/index.html`; do not restore its former outdated data or rules. It uses the same shared ordered loader manifest as `card/`.
