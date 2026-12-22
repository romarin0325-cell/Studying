# 원화, 사운드와 콘텐츠 관리

## 교체 전에

[game/tools/Studio.tscn](game/tools/Studio.tscn)을 Godot 4.8에서 열고 F6을 누릅니다. Ctrl+F로 이름 또는 ID를 검색합니다. 루미의 ID는 `rumi`입니다. 원화와 축소 화면을 함께 보고 네 방향의 발 위치, 반투명 경계, 필살기 구도와 효과음을 확인하세요.

- 표정 탭에서 1은 원화, 2는 반쯤 감기, 3은 감기, 4는 웃음, 0은 자동입니다. Space로 인사합니다. 눈 밑과 볼 사이의 피부색 단차, 앞머리나 안경과 눈꺼풀의 겹침을 비교합니다.
- 그림 교체에서 같은 확장자의 PNG 또는 WebP를 불러옵니다. 겹쳐 보기로 확인한 뒤 **수정안에 담기**로 모아 작업 사본을 만듭니다. 원화가 바뀌면 기존 표정과 장식의 위치를 다시 검수합니다.
- [content](game/content/)와 원본 그림을 관리합니다. `art/catalog`와 `content/regions.json`은 다시 만들 수 있는 파일입니다. 편집기 캐시인 `.godot`은 버전 관리에서 제외합니다.

## 구도 변경

| 위치 | 관리 방법 |
|---|---|
| `textures.json` | 각 텍스처의 프로젝트 경로와 시트의 열·행 수를 정합니다. |
| `companions.json`과 `card_frames.json` | 동료의 방향, 초상과 카드에서 보이는 범위를 확인합니다. |
| `compositions.json` | 홈에서 원화를 가로·세로 화면에 맞춰 보여 주는 구도를 확인합니다. |
| `portrait_crops.json`의 `memory` | 기억 목록용 범위를 원화 픽셀 기준으로 지정합니다. 값 순서는 왼쪽, 위, 너비, 높이입니다. 비율은 2대 3이며 원본 경계 안에 둡니다. |
| `portrait_crops.json`의 `boss` | 보스별 정사각 시트 한 칸 안의 눈 중심 `eye`와 정사각형 크기 `window`를 정합니다. 전장 크기 `field`, 발 기준선 `feet`를 함께 확인합니다. |
| `lids.json`과 `drape.json` | 표정과 움직이는 장식의 위치 및 해당 원화 버전을 확인합니다. |
| `cues.json`, `effects.json`, `audio` | 소리 ID와 해당 WAV, 타격 시점 및 필살기 유형을 맞춥니다. 자동 전투와 빠른 연속 조작에서 소리가 겹칠 때도 확인합니다. |

## 직접 등록한 자산 반영

작업 사본의 이 폴더에서 콘솔용 Godot 실행 파일을 사용합니다.

```powershell
godot --headless --path game --script res://tools/catalog_check.gd -- --sources
godot --headless --path game --script res://tools/rebuild_art.gd -- --dry-run
godot --headless --path game --script res://tools/rebuild_art.gd
godot --headless --path game --import
godot --headless --path game --script res://tools/catalog_check.gd
```

오류가 없더라도 변경된 파일과 실제 화면을 살펴보세요. 검수를 마친 뒤에만 이 사본의 [기준표](game/audit/manifest.json)를 갱신합니다.

```powershell
godot --headless --path game --script res://tools/catalog_check.gd -- --record
godot --headless --path game --script res://tools/catalog_check.gd -- --strict
godot --headless --path game --script res://tools/rebuild_art.gd -- --check
```

## 신규 동료 등록

1. 기존 ID를 유지하고 새 ID를 지정합니다. 예를 들어 `garden_fox`를 `companions.json`에 추가하고 등급, 공격, 특성, 스킬, 궁합을 설정합니다. `journey.json`, `garden.json`과 `profile/economy.gd`에서 획득 경로와 확률을 확인합니다.
2. `art/cast`, `art/memory`, `art/eyes`에 원화를 넣습니다. `unit-garden_fox`, `memory-garden_fox`, `eyes-garden_fox`를 `textures.json`에 등록합니다. 네 방향 시트는 정사각형 2×2 격자에 투명 배경을 쓰며 전체 크기는 최소 1024×1024입니다. 기억 범위도 등록합니다.
3. `effects.json`에 스킬을 연결합니다. 기존에 없는 동작은 `combat`의 공격과 상태 효과, 자동 판단 및 `field`의 연출을 구현합니다.
4. `dialogue.json`, `garden.json`의 선물 취향, `memories.json`의 이야기와 `requests.json`의 부탁 세 건을 연결합니다.
5. 자산을 재생성하고 소환, 편성, 전투, 파견, 선물, 기억과 기존 백업 복원을 확인합니다. `tools/check_release.gd`에 고정된 기대 인원도 검토합니다. 세 프로젝트의 파일은 독립적입니다. 여러 판본에 넣을 때에는 판본별 밸런스와 저장 이관을 따로 확인합니다.

학습 문항은 `course.json`에 있습니다. 강의와 용어 ID, 문항 ID는 풀이 기록의 키입니다. 선택지 배열에서 정답 번호는 0부터 셉니다. 문항을 교체하면 기존 오답의 선택지 인덱스와 일본어 글꼴의 글자 범위를 확인하세요. `GardenStudy.ttf`는 Noto Sans JP에서 필요한 글자를 모아 별도 이름으로 저장한 글꼴입니다.
