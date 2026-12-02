# AGENTS.md

> 이 저장소 밖 작업 공간(`게임` 폴더) 전체의 공통 규칙은 `..\AGENT-RULES.md`(역할, 지시문, 검증 단계, 화면 검수, 보고), 폴더 지도는 `..\WORKSPACE.md`에 있다. 이 파일과 각 프로젝트 `AGENTS.md`가 그 위에서 프로젝트별 규칙을 더한다.

## Priority
Functional correctness of the browser app is more important than refactoring or style polish.

## Verification policy
검증은 이번 작업에서 바뀐 동작과 직접 관계있는 범위만 수행한다.
- 일반 문서는 제품 검증이 필요 없다.
- 배포 입력을 수정하면 해당 게임을 한 번 빌드한다.
- 동작 확인이 필요하면 가장 가까운 기존 테스트나 짧은 재현을 사용한다.
- 변경하지 않은 게임, 전체 회귀, 여러 브라우저, 장시간 시뮬레이션, 보고서 재생성은 기본 실행하지 않는다.
- 같은 입력에 대한 검증을 반복하지 않는다.
- 실행한 검사와 확인하지 못한 핵심 사항만 간단히 알린다.

## Targets
- `card/`: Card game (`card/dist/DREAMWEAVER.html`)
- `card_legacy/`: Original dark UI using the current `card/game` source and loader manifest (`card_legacy/dist/DREAMWEAVER-Legacy.html`). Build with `npm run build:card-legacy`; focused Legacy check: `npm run test:card-uis`.
- `card_pixel/`: Pixel relay roguelite renewal of the card game: plan (`card_pixel/plan/`), work history (`card_pixel/history/`), sprite sources (`card_pixel/art/`) and the RELAYMARE game (`card_pixel/game/dist/Relaymare.html`), whose battle rules live in `card_pixel/game/core/` (copied from `card/game` on 2026-11-21, now independent). Rules for this folder are in `card_pixel/AGENTS.md`. Build `node card_pixel/game/build.mjs`; tests `node --test card_pixel/game/tests/bridge.test.mjs card_pixel/game/tests/rules.test.mjs card_pixel/game/tests/run.test.mjs card_pixel/game/tests/music.test.mjs card_pixel/game/tests/daily.test.mjs card_pixel/game/tests/assets.test.mjs card_pixel/game/tests/rulebook.test.mjs card_pixel/game/tests/effect-plan.test.mjs`; screen gallery `node card_pixel/game/tests/screens.mjs`.
- `shooter/`: Astral Bloom shooter (`shooter/dist/AstralBloom.html`)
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
