# 별빛 정원 Godot · 정식판

[defense](../defense/)의 규칙과 콘텐츠로 만든 Godot 4.8 독립 프로젝트입니다. 날짜별 출석과 학습 연동에 맞춘 판본입니다. 비교 기준은 `ef5c9e69`입니다.

54스테이지씩 두 부로 구성됩니다. 누적 출석과 일자별 미션은 보상을 따로 받습니다. 소환과 도전은 정식판 달력을 따릅니다. 별의 서재에 강의 30개, 용어 100개, 문항 290개가 들어 있습니다. 꿈의결정 10회 소환 전 퀴즈와 오답 복습, 파견 가속을 이용할 수 있습니다.

## 실행

1. Godot 4.8 Standard에서 [game/project.godot](game/project.godot)을 가져옵니다.
2. 첫 임포트가 끝나면 F5로 게임을 시작합니다. 별도 웹 서버나 JavaScript 런타임은 필요하지 않습니다.
3. 홈에서 **출격** 또는 **다시 도전**을 누릅니다. 모험 화면에서는 이미 열린 스테이지와 도전 모드를 선택할 수 있습니다.

| 동작 | 마우스·터치 | 키보드 |
|---|---|---|
| 이동·교환·합성 | 동료를 잡아 도착할 칸에서 놓기 | 방향키와 Enter 또는 Space |
| 소환·훈련 | 전장 아래 버튼 | S · T |
| 필살기 | 동료 카드 선택 | 1~5 |
| 자동·배속·일시정지 | 전투 화면 버튼 | A · V · P |

빈칸에 놓으면 이동합니다. 같은 동료와 등급 등 합성 조건이 맞으면 합성하고, 합성할 수 없는 일반 동료와는 자리를 바꿉니다. 수동 이동은 손을 떼는 즉시 다음 입력을 받습니다. 서약의 이동 제한 등 전투 규칙은 그대로 적용됩니다.

## 저장과 복원

**설정 → 진행 기록**에서 백업 파일을 내보내거나 불러옵니다. 내용을 확인한 뒤 적용하세요. 정식 웹판의 진행 기록을 읽습니다. 구 90스테이지 체험판은 체험판의 복원 메뉴를 이용하세요. 진행 중인 전투 기록을 읽을 수 없으면 복원 안내를 확인하세요.

- 편집기는 프로젝트별 `user://`, Windows 실행본은 실행 파일 옆 `GardenSave`, Android는 앱 전용 저장 공간을 사용합니다.
- 저장 키는 `astra.star-garden.test.v1`, Android 패키지는 `local.stargarden.garden108`입니다. 다른 판본과 별도로 관리합니다.
- 문제의 한국어 해설을 내장했습니다. 외부 모델을 호출하는 웹판의 추가 과외와 개인 API 키 입력은 제공하지 않습니다. 이 프로젝트는 플레이 중 외부로 데이터를 보내지 않습니다.

## 개발과 확인

[Garden.tscn](game/scenes/Garden.tscn)과 [game.gd](game/game.gd)가 화면을 엽니다. [combat](game/combat/)은 50ms 간격 전투, [profile](game/profile/)은 진행과 저장, [field](game/field/)는 전장과 연출, [ui](game/ui/)는 PC·세로 화면, [audio](game/audio/)는 음악과 효과음을 담당합니다. [에셋 교체와 검수](ASSETS.md)에서 동료 등록과 구도 변경 방법을 확인하세요.

이 폴더에서 `godot`을 4.8 콘솔 실행 파일로 지정해 실행합니다. 검사는 플레이어 저장을 열지 않습니다. 마지막 명령은 그래픽 환경에서 실제 게임 화면에 입력을 전달합니다.

```powershell
godot --headless --path game --import
godot --headless --path game --script res://tools/catalog_check.gd -- --strict
godot --headless --path game --script res://tools/rebuild_art.gd -- --check
godot --headless --path game --script res://tools/check_release.gd
godot --path game --resolution 390x844 --audio-driver Dummy --fixed-fps 60 --disable-vsync --script res://tools/check_controls.gd
```

[내보내기 설정](game/export_presets.cfg)은 Windows x86-64와 Android ARM64를 포함합니다. 같은 버전의 내보내기 템플릿이 필요합니다. Android 서명 키와 빌드 산출물은 저장소에 포함하지 않습니다. 검수실과 검사 스크립트는 내보내기에서 제외합니다.

### Android의 짧은 드래그

Godot 4.8의 [터치 좌표 처리](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/android_input_handler.cpp#L144-L234)를 보완합니다. [touch_release.gd](game/core/touch_release.gd)는 한 손가락의 마지막 이동점과 손을 뗀 위치가 다를 때만 실제 끝점을 Android 뷰의 이동 이벤트로 한 번 전달합니다. 원래 손 떼기 이벤트는 그대로 통과합니다. 멀티터치, 펜과 마우스, 취소 동작에는 개입하지 않습니다. Android 외 플랫폼과 브리지가 없는 환경에서는 기본 입력을 사용합니다.

엔진을 바꾸거나 표면에 터치 리스너를 등록하는 플러그인을 설치하면 이 보완이 계속 필요한지 확인하세요. 테스트할 때는 첫 출격의 합성 안내에서 같은 열 두 칸을 빠르게 내려 합성한 뒤 바로 한 칸 위로 옮겨 보세요. 다른 동료가 의도하지 않게 움직이거나 합성이 두 번 발생하는지도 확인합니다.
