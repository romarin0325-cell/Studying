# Card 대체 화면 폐기 기록

2026-12-01에 소유자가 Card 화면은 `card/`와 `card_legacy/`만 유지하기로 정하고, 나머지 대체 화면 폴더를 제거했다. 폐기 사유는 기록되어 있지 않다.

| 제거한 폴더 | 내용 |
| --- | --- |
| `card_astra/` | Card의 아스트라 화면. `card/src`의 스타일 위에 자체 `edition.css`·`edition.js`를 얹은 단일 HTML |
| `card_lumen/` | 밝은 Postcard 화면과 자체 `lumen.js`·`lumen.css`. 별도 스모크 테스트 보유 |
| `card_claude/` | Claude UI 비교 빌드. 의존 파일 목록이 빌드 스크립트에 고정되어 있어 연속 도전(`chain_challenge.js`)과 기록 옮기기(`progress_transfer.js`)를 읽지 않았고, 루트 검증 스크립트(`verify_plan.js`·`verify_card_uis.mjs`)에 연결되어 있지 않았다 |
| `card_meridian/` | 별도 기록 [card-meridian.md](card-meridian.md) |

- 모두 `card/game/`의 규칙·데이터를 읽는 화면이었고 게임 규칙을 따로 갖지 않았다(각 빌드 스크립트 기준).
- 마지막으로 포함된 기준 커밋: 39f3af0618ca1f9235a3a7bda6731213e7f12665
- 복구 방법: 위 커밋 또는 그 이전 Git 이력에서 해당 폴더 경로를 복원한다. 예: `git checkout 39f3af06 -- card_astra`
- 함께 바꾼 것: `package.json`의 해당 빌드·테스트 스크립트, `scripts/verify_plan.js`와 그 테스트, `scripts/verify_card_uis.mjs`(Legacy만 검사), `.gitignore`, 루트 README·AGENTS.
- 그대로 둔 것: `card_pixel/plan/structure.*`는 시험판 시점의 기록이라 고치지 않았다. `defense*/tests/independence.test.mjs`의 폴더 이름 목록은 "없어야 한다"는 검사라 제거 후에도 통과한다.
