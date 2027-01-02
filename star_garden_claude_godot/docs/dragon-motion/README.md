# 별빛 정원 · 드래곤 연출 두 번째 테스트

[두 드래곤과 기존 필살기](others.webp) · [골드 하단](bottom3-gold.webp) · [골드 상단](top3-gold.webp) · [레드](bottom3-red.webp) · [실행 파일 해시](builds.sha256) · [HANA 원본 기록 해시](hana-raw.sha256)

비교 기준은 #766의 0c51d246과 직전 테스트 d5c4efad다. 연출은 493a8eb563f807115ddb71f8922aee0df6e7b92b, 테스트 앱 버전·터치 검사는 f1713099b1fccca5559e5eb5093ef830d46fbf06 기준이다. 이번 변경은 전투 계산, 시전 비용, 피해 발생 시점과 저장 형식을 유지한다.

## 화면에서 확인한 차이

![위에서부터 레드, 골드, 별똥별소년, 베히모스, 지크의 착탄](others.webp)

- **레드**의 작은 발사와 반동, 꼬리는 직전 테스트 그대로다. 착탄은 #766에서 쓰던 불길과 개별 적의 화염, 갈라지는 바닥을 복구했다. 같은 화면에서 발사 4·9·13·15·17·19·21프레임은 직전 테스트와 픽셀 차이가 없다. 초기 25·29프레임은 발사 잔광이 겹쳐 #766과 다르다. 34프레임은 착탄 영역만 일치하고 40·47·55·63은 전체 화면이 일치한다. [픽셀 비교](logs/pixels.log)에서 v3impact는 직전 테스트, baselineimpact는 #766이다. 영역은 x 128–609, y 540–799다.
- **골드**는 전용으로 만든 효과 그림을 여러 조각으로 나눴다. 호박색 빛이 모이고, 금빛 별이 올라가 상공에서 번쩍인 뒤 목표를 향해 가속한다. 접지 직후 약 85ms 동안 빛이 눌려 남고, 밝은 결정면과 짙은 주황색 그늘이 갈라져 솟은 뒤 연기가 늦게 피어난다. 결정의 반사광, 파편, 연기의 이동과 소멸을 각각 조절했다. 기존 캐릭터 원화나 용 머리를 띄우지 않는다. 웹판은 차지와 낙하의 순서를 참고했고 질감은 위 세 스킬의 명암, 광택과 색 경계를 기준으로 비교했다.
- 중앙의 큰 폭발이 정점에서 잠시 적 몸체를 가린다. 숫자는 위에 남고 연기가 걷히면 적이 다시 보인다. 상단에서 솟는 폭발도 별도로 확인했다. 이 평가는 Windows의 고정 장면에 한정한다. 실제 휴대폰의 밝기, 발열, 음향과 타격 동기, 장시간 성능은 확인하지 않았다.

![골드의 차지와 상승, 섬광, 낙하, 착탄 및 잔연](bottom3-gold.webp)

## HANA에서 보기

기존 실행 폴더는 `C:\Users\BOMHANA\sgt0102-qa\Play`이다. 이전 게임 데이터 파일과 APK는 그 옆 Dragon02/snapshot/Play에 보관했다. 사용자 저장과 일반판의 override.cfg는 그대로 두었다.

| 항목 | Play 아래 경로 |
|---|---|
| 일반판 | Normal/StarGarden.exe + StarGarden.pck |
| 테스트판 | Tester/StarGardenTest.exe + StarGardenTest.pck |
| Android 테스트 1.2.0-test.2 | Android/StarGardenTest.apk |
| 비교 페이지 | 비교.html |
| 왼쪽 직전 테스트, 오른쪽 이번 수정 | Motion/dragon-compare.mp4 |
| 이번 수정 단독 | Motion/dragon-test2.mp4 |

테스트판 홈 왼쪽 위 **테스트 도구 → 출격 → 드래곤 · 가디언 시연 편성**을 고른 뒤 12 스테이지에 출격한다. **일시 정지 → 설정 → 전투 실험**에서 동료와 별빛을 준비하고 재개한 뒤 하단 얼굴로 시전한다. 1배속, 컷인 끄기, 연출 줄이기 끄기를 권장한다. [기능과 제한 및 이전 비교 기록](../local-test/README.md)에서 프로젝트 경로와 테스트 도구 목록을 볼 수 있다.

## 재현 및 확인 범위

- Windows Godot 4.8 stable 6b1d9928d, AMD Radeon 860M, Vulkan Mobile, 1280×800, 60fps 고정, seed 20270101, 12 스테이지, 1배속. [기존 재현 절차](../local-test/README.md)의 tools/local_test/capture.py로 만든 동일한 외부 스크립트 final.gd, sequence.gd, impact.gd를 각각 영상, 상단, 하단에 사용했다. 연출 비교는 이전 버전과 조건을 맞추기 위해 챕터 규칙을 끈 메모리 전투다. 실제 게임의 규칙은 유지된다.
- [일반판 PCK](logs/cast.log)와 이전 frames-revision.log의 SHOT 555행이 일치한다. 영상에는 가디언 44장과 레드·골드 시전 508장을 순서대로 담았다. 별도 밀집 장면 3장은 영상에서 제외했다. 9.2초 무음 영상으로 실제 기기의 프레임 속도를 측정할 수는 없다.
- 별도로 [tools/art/visual_probe.gd의 dragons 모드](logs/dragon3.log)는 신전 규칙을 켠 채 26개 PASS, 실패 0건이다. 이동 중 레드 좌우 각각 30/30 일치, 골드 좌우 각각 상승 15·낙하 22 표본, 최대 선단 오차 0.000035px 미만이다.
- [빌드 기록](logs/runs.txt)에는 중간 시안도 포함한다. 최종본은 bottom3, top3, dragon3 및 이후 결과다. 일반/테스트 파싱 193/194개 오류 0, release 각 15개와 refinement 각 110개 통과, PCK 프로필 [일반 5](logs/profiles-Normal.log)·[테스트 67](logs/profiles-Tester.log) 통과. [두 EXE](logs/windows.log)를 직접 실행해 오류 없이 종료했고 [390×844 포인터 입력](logs/portrait.log) 59건에서 진행도·재화 조정과 3성 레드 소환 후 복귀를 확인했다. 로컬 교체 전후 게임 파일 해시를 대조했다.
- [Android 패키지](logs/verified.json)는 local.stargarden.claude36.tester, arm64-v8a와 x86_64, API 24 이상이다. [서명 및 CRC](logs/upgrade.log)에서 이전 테스트와 동일 서명, 버전 코드 6 → 7, 2,025개 항목을 확인했다. 기존 앱을 지우지 않고 업데이트할 수 있는 조건을 확인했으며 실기 설치와 저장 승계는 미검증이다. logs는 원본의 UTF-8 LF 사본이다.
