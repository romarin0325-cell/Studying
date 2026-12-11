# 버그 고치기 비교 다시 돌리는 법

`shooter` 폴더에서 실행합니다. 결과를 읽을 때는 [../REPORT.md](../REPORT.md)를 봅니다.

1. 고치기 전 게임을 꺼냅니다: `git archive 270bc6fe shooter | tar -x -C <box의 부모>`. box는 playwright를 찾을 수 있게 이 저장소 안(예: `artifacts/impl-bench/box`)에 둡니다. `base` 폴더에는 그 커밋의 `engine.js`, `arsenal.js`, `app.js`, `render.js`를 따로 복사합니다.
2. `node docs/ai-workers/task4-bugfix/patch-audit.mjs <box>`로 명세와 어긋난 옛 시험 한 줄을 고칩니다.
3. 답 받기: `node docs/ai-workers/task4-bugfix/ask.mjs <deepseek|gpt> prompts/task1.md 답.txt`. 딥시크는 `INFRON_TOOL`에 호출 도구 경로를, `LEVEL`에 추론 단계(기본 high)를 줍니다.
4. 채점: `node docs/ai-workers/task4-bugfix/grade.mjs <과제 번호> 답.txt <box> <base> 결과.json`

| 파일 | 내용 |
|---|---|
| `head.md`, `spec1~4.md` | 공통 지시와 과제별 명세 |
| `prompts/` | 실제로 보낸 글(명세 + 코드 발췌)과 다시 시킬 때 붙인 말 |
| `answers/` | 받은 답 그대로. `-again`은 다시 시킨 답, `-max`·`-low`는 추론 단계 |
| `hidden.test.mjs`, `hidden-screen.mjs` | 모델에 보여 주지 않은 채점 시험 |
| `results.json` | 답마다의 점수, 걸린 시간, 토큰, 비용 |
