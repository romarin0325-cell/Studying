# 밤토끼 꿈 이펙트 이미지 기록 (2026-12-20)

GPT(Codex 이미지 생성)로 8장을 만들었고 모두 첫 결과를 채택했다. 참고 그림으로 게임에 들어 있는 밤토끼 일러스트 한 장을 함께 주고, 색과 분위기만 맞추고 캐릭터는 그리지 말라고 지시했다.

- `prompts.json`: 지시문. `common`과 `palette`가 모든 항목 앞에 붙는다. `sheets.json`: 원본 해시와 시트의 칸 위치.
- 묶은 시트: `../../assets/night-fx.png`(dreamfield, moonrabbit, quilt, dreamburst), `../../assets/dream-fx.png`(dreamseed, lullstar, sleepmoon, sleepmark). `tools/pack-fx.mjs`로 묶었다.
- 루나 시트와 같이 검은 바탕을 밝기에 따른 투명도로 바꾼다. 밝은 배경 위에서도 색이 하얗게 날아가지 않는다.
- 1024 원본은 작업 공간의 `에셋실험/슈터/timeline/2026-12-20__밤토끼-꿈-이펙트__r01/raw`에 있다.

## 쓰는 곳 (`render.js`)

| 그림 | 쓰는 곳 |
| --- | --- |
| dreamfield | 슬립리스 나이트의 꿈 장판(`drawDream`). 구름 안쪽의 밝은 테두리가 실제 피해 반경과 같다 |
| dreamburst | 장판이 피어나는 순간, 문 드롭의 착탄, 굿나잇 허그의 타격과 마지막 폭발 |
| dreamseed | 장판이 되는 꽃봉오리 탄 |
| lullstar | 슬립리스 나이트의 별 탄 |
| sleepmoon | 문 드롭의 달 |
| quilt | 굿나잇 허그의 별 담요. 세로로 늘이지 않고 같은 천을 위로 접어 이어 붙인다 |
| moonrabbit | 굿나잇 허그 동안 적 뒤에서 달을 안고 자는 밤하늘 토끼 |
| sleepmark | 잠든 적 위의 표시 |
