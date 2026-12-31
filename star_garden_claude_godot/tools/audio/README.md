# 소리 제작 도구

이 폴더의 스크립트는 원래 `work/audio/`에서 실행했습니다(원본 음원 `raw/`는 용량이 커서 Git에 넣지 않았습니다). 경로를 옮겨 쓰려면 파일 위쪽의 경로만 고치면 됩니다.

| 파일 | 하는 일 |
|---|---|
| `lyria.py`, `run.sh` | 지시문(`prompts/`)으로 Lyria 4 곡을 만든다. 키는 환경 변수 `GEMINI_API_KEY`에서만 읽고 출력하지 않는다. 누적 비용이 한도를 넘으면 멈춘다 |
| `shape.py` | 시간별 음량과 박자 격자를 잰다 |
| `loop.py` | 음색·음량을 맞추고, 앞뒤가 가장 닮은 마디를 찾아 반복 지점을 만들고, `game/audio/music/*.ogg`로 저장한다. 결과 위치는 `loops.json` |
| `seam.py` | 이음새 앞뒤 7초를 이어 붙인 확인용 파일을 만든다 |
| `sfx.py` | 효과음 합성(컷인, 별똥별, 달빛, 뿔나팔, 스티커, 범위별 타격음, UR 합주) |
| `listen.py` | 소리를 이해하는 모델에게 청취 평가를 맡긴다 |

엔진에서 반복 이음새가 정확한지는 `game/tools/loop_check.gd`로 확인합니다.

곡별 지시문: 타이틀 `lobby_c`, 로비 `lobby_d`, 정원·밤 로비 `lobby_b`, 소환 `summon`, 1부 전투 `battle1`, 2부 전투 `battle2`, 보스 `boss_b`, 최종 보스 `final`, 도전 `challenge`, 승리 `result`, UR 합주 `hits`, 두 번째 무리 신호 `horn`. 모든 Lyria 4 지시문 끝에는 `tail.txt`가 붙습니다.
