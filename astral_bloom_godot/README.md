# 아스트라블룸 Godot · 별의 잔향

[웹 슈터](../shooter/)의 전투와 진행 규칙을 Godot 4.8에서 구현한 독립 프로젝트입니다. 실행에는 Godot Standard와 이 폴더의 파일만 필요합니다.

## 실행

1. Godot 4.8 프로젝트 관리자에서 [game/project.godot](game/project.godot)을 가져옵니다.
2. 이미지·음원·글꼴을 처음 가져오는 작업이 끝나면 F5를 누릅니다.
3. 수호자와 무기를 고르고 하단에서 목적지를 정한 뒤 **출격**을 누릅니다. 첫 출격의 안내에서 조작 연습을 선택할 수 있습니다.

공격은 자동입니다. 캐릭터의 가슴에 표시되는 작은 코어를 지키세요.

| 조작 | PC | 세로 화면 |
|---|---|---|
| 이동 | 방향키, WASD, 마우스 드래그 | 전장 드래그 |
| 정밀 이동 | Shift를 누른 채 이동 | 짧은 드래그 |
| 필살기 | Space, 필살기 버튼 클릭 | 필살기 버튼 터치 |
| 일시정지 | Esc, P | 오른쪽 위 일시정지 |

## 저장과 복원

편집기에서 실행하면 이 폴더의 `saves/`에 기록합니다. Android 실행본은 앱 저장 공간을 사용합니다. 기존 웹판 기록은 `astral-bloom-v1`의 값 전체를 복사하고 **설정 → 기록 관리 → 백업 복원**에서 붙여넣어 미리 보기 후 적용합니다. 진행 중인 출격은 저장하지 않습니다. 과외는 내장 해설로 동작하며 외부 모델 호출과 키 저장은 꺼져 있습니다.

## 코드와 리소스

- [main.tscn](game/main.tscn)과 [main.gd](game/main.gd)가 화면과 메뉴를 연결합니다.
- [sim](game/sim/)과 [state](game/state/)에서 60Hz 전투, 입력, 진행, 저장을 처리합니다.
- [view](game/view/)와 [ui](game/ui/)에서 전장, 카메라, 셰이더, 효과음과 화면 배치를 처리합니다.
- [data](game/data/), [art](game/art/), [display](game/display/), [audio](game/audio/), [type](game/type/)에 데이터, 원화 보정본, 축소 단계별 텍스처, 소리와 글꼴이 있습니다. 기존 저장과의 호환을 위해 수호자·던전의 순서와 유물·의상 ID를 유지하세요.
- [dev](game/dev/)는 편집·검수용입니다. 원화 대조, 과거 자료 비교와 일부 시험에는 별도 제작 자료가 필요합니다. 개발용 스크립트는 [내보내기 설정](game/export_presets.cfg)에서 제외합니다.

## 첫 던전 자동 검사

이 폴더에서 아래 PowerShell 명령을 실행합니다. `godot`은 Godot 4.8 콘솔 실행 파일입니다. 검사용 저장은 `work/qa-save/`를 사용합니다.

```powershell
New-Item -ItemType Directory -Force -Path work, proof | Out-Null
godot --headless --path game --import
godot --path game --resolution 390x844 --audio-driver Dummy --disable-vsync --fixed-fps 60 --quit-after 3300 -- qa playthrough manual_ticks capture
```

[자동 조작](game/dev/playthrough.gd)으로 첫 던전의 세 방을 진행합니다. 콘솔에서 `playthrough DONE 64 FAIL 0`을 확인하고 `proof/playthrough-390x844.json`에서 결과를 확인하세요. 이 검사는 그래픽 화면을 사용할 수 있는 환경이 필요합니다.

[사용권 고지](game/data/legal.json)는 게임 설정에서도 볼 수 있습니다. 배포용 서명 키, 실행본, 로컬 검수 자료와 엔진은 저장소에 포함하지 않습니다.
