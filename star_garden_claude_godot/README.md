# 별빛 정원 · 클로드판

Godot 4.8 Standard에서 [game/project.godot](game/project.godot)을 가져오고 첫 임포트가 끝나면 F5로 실행합니다. 이 폴더는 두 판의 차이를 살펴보고 필요한 기능을 골라 옮기기 위해 보존한 독립 판본입니다. 프로젝트 설정에 남은 `1.2.0`은 클로드판 내부 버전입니다.

## 비교할 판본

| 폴더 | 구성 | 비교할 때 볼 부분 |
| --- | --- | --- |
| [star_garden_public_godot](../star_garden_public_godot/) | 체험판 1.1.0 · 36스테이지 | 클로드판과 같은 규모에서 전투, 조작, 난이도를 비교합니다. |
| star_garden_claude_godot | 클로드판 · 36스테이지 | 새 화면과 필살기 연출, 필살기 예약, 웨이브 골드 예고, 장별 규칙, 재도전 보너스를 살펴봅니다. |
| [star_garden_godot](../star_garden_godot/) | 정식판 1.1.0 · 108스테이지 | 기능을 옮기기 전에 정식판의 학습 보상, 일일 진행과 저장 호환성을 확인합니다. |

저장소 루트에서 아래 명령을 실행하면 Git에 기록된 두 체험판의 파일 차이를 볼 수 있습니다. 첫 줄은 변경 규모를 보여 주고 두 번째 줄은 전투 코드의 차이를 보여 줍니다.

```sh
git diff --stat HEAD:star_garden_public_godot/game HEAD:star_garden_claude_godot/game
git diff HEAD:star_garden_public_godot/game/combat HEAD:star_garden_claude_godot/game/combat
```

## 출처와 범위

클로드판은 [체험판 커밋 195e9709](https://github.com/romarin0325-cell/Studying/commit/195e9709b955416be8792eb75c715d1547af54a7)의 `game/`과 같은 파일에서 출발했습니다. 클로드 작업 저장소의 첫 커밋은 `17840fb`입니다. 이 폴더에 가져온 기준은 루나 그림과 도감 수정까지 포함한 `c5af4496c6842c55acf2178d725b46b936ce49d6`입니다. 가져올 때의 `game/` Git 트리 해시는 `9cf04684611a4c8b7e2ed569a43c74d7fb8476f6`입니다.

[설계 기록](DESIGN.md)과 [인수인계](인수인계.md)의 짧은 커밋 번호와 로컬 경로는 원 작업 환경 기준입니다. 인수인계에 나오는 실행본은 수정 전인 `3473900`에서 만든 것입니다. 실행본, 비교용 영상과 페이지, 엔진, 서명 키, 저장 파일은 포함하지 않습니다. [기존 설명서](README-astra.md)는 개편 전 체험판 기록입니다.

## 검사

Windows에서 Godot 4.8 Standard 실행 파일과 콘솔 실행 파일을 `tools/godot/`에 놓습니다. Python 3과 Git Bash가 있는 환경에서 이 폴더로 이동해 `bash tools/run/fullqa.sh check`를 실행하고 `work/check.txt`에서 항목별 결과를 확인합니다. Android 서명에는 JDK 17 경로를 `JAVA_HOME` 또는 `--jdk`로 지정하고 별도로 `work/android/apksig.jar`를 준비합니다.
