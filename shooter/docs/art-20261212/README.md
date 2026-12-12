# 루나 공격과 루미 빔 발사구 이미지 기록 (2026-12-12)

GPT 6.2 Sol(Codex 이미지 생성)로 8장을 만들었고 모두 채택했다. 참고 그림 없이 글 지시문만 썼다.

- `prompts.json`: 지시문. `palette`가 참인 항목에는 공통 색 지시가 덧붙는다. `sheets.json`: 원본 해시와 시트의 칸 위치.
- 묶은 시트: `../../assets/luna-fx.png`(slash, streak, moon, shatter), `hero-fx.png`(knife, sunflare, shadowburst, eclipse). `tools/pack-fx.mjs`로 묶었다.
- `prepare-assets.mjs`가 이 두 시트만 검은 바탕을 밝기에 따른 투명도로 바꾼다. 같은 그림을 빛으로 더하고, 어두운 바탕 그림자로도 깔아 흰 보스 위에서도 보랏빛이 남게 하기 위해서다.
- 1024 원본은 작업 공간의 `에셋실험/슈터/timeline/2026-12-12__루나-루미-공격이펙트__r01/raw`에 있다.

## 쓰는 곳 (`render.js`)

| 그림 | 쓰는 곳 |
| --- | --- |
| slash | 어쌔신 베기 호. 펼쳐지는 동안은 끝이 흐려지는 5단계 그림(`slashSweep`) |
| streak | 돌진선, 벤 자국, 필살기의 대기 선과 절단 |
| moon | 어쌔신의 달 칼날, 루나틱 위치의 초승달탄 |
| shatter | 베인 자리와 필살기 절단의 파편 |
| knife | 루나틱 위치의 단검과 그림자 단검 |
| shadowburst | 돌진을 시작한 자리의 그림자 |
| eclipse | 필살기 동안 루나를 감싸는 월식 |
| sunflare | 루미 한낮의 태양 발사구 |

루미의 빔 몸통은 그림이 아니라 `beamArt`가 만든다. 아래쪽이 둥글게 좁아지며 사라지므로 강화해도 납작한 끝이 생기지 않는다. `tests/combat-render-flow.mjs`가 폭 3가지와 열 2가지로 이를 검사한다.
