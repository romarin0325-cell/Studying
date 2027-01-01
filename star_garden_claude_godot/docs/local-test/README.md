# 별빛 정원 클로드판 · Windows 로컬 테스트

**HANA에서 `C:\Users\BOMHANA\sgt0102-qa\Play\비교.html`을 열면 #766과 이번 빌드를 나란히 볼 수 있습니다.** 아래 이미지는 저장소에서도 바로 볼 수 있습니다. 플레이를 시작하려면 각 폴더의 EXE를 실행하세요. 같은 이름의 PCK와 설정 파일은 옆에 둡니다.

| 판 | 실행 파일과 게임 데이터 | 프로젝트 |
|---|---|---|
| 일반 | `C:\Users\BOMHANA\sgt0102-qa\Play\Normal\StarGarden.exe` · `StarGarden.pck` | `C:\Users\BOMHANA\sgt0102\star_garden_claude_godot\game\project.godot` |
| 테스트 전용 | `C:\Users\BOMHANA\sgt0102-qa\Play\Tester\StarGardenTest.exe` · `StarGardenTest.pck` | `C:\Users\BOMHANA\sgt0102-qa\PlayProject-Tester\project.godot` |

일반판은 새 저장으로 시작합니다. 테스트판은 36개 스테이지, 동료 42명과 유물 30종이 열려 있으며 꿈의결정과 별가루는 각각 99,999개입니다. 자동 시전은 꺼져 있습니다. 첫 실행에서 생성된 테스트 기본 계정은 그대로 두었습니다. 입력 검사에는 별도 복사본을 썼습니다.

## 두 브레스 바로 보기

1. 테스트판 홈 왼쪽 위 **테스트 도구** 또는 **F8**을 누릅니다. 설정에서도 열 수 있습니다.
2. **출격 → 드래곤 · 가디언 시연 편성**을 누른 뒤 스테이지 12를 선택하고 출격합니다. 편성은 가디언, 골드 드래곤, 레드 드래곤, 루나, 지크입니다.
3. 속도를 1배로 맞춥니다. 컷인과 연출 줄이기를 끄면 비교 영상에 가깝습니다. **일시 정지 → 설정 → 전투 실험**에서 동료를 지정 소환하고 별빛을 채웁니다.
4. 일시 정지를 풀고 적이 들어올 때 하단 동료 얼굴을 누릅니다. 골드는 차지를 기다립니다. 비교용으로 고정한 적의 위치와 체력은 실제 플레이에서는 달라집니다.

[진행 편집 화면](editor.png) · [전투 실험 화면](battle-tools.png) · [발사부터 착탄까지](flight.webp) · [#766과 폭발 비교](before.webp) · [기존 필살기와 비교](others.webp) · [가디언과 밀집 전투](scenes.webp)

## 웹 테스트판에서 옮긴 기능과 차이

`defense_public/src/test-unlock.js`의 지급·초기화 15종과 웹 앱의 테스트 메뉴, 재화 클릭, 신규 체험, 안내 다시 보기를 기준으로 삼았습니다. `defense`의 정식판 설정도 대조했습니다. 이 빌드의 목표는 36스테이지입니다.

| 위치 | 할 수 있는 일 |
|---|---|
| 진행 | 클리어 수 0~36, 꿈의결정·별가루 각각 0~9,999,999. 숫자 직접 입력, 증감, 구간 선택 후 적용. 빠른 지급은 두 재화 +10,000, 꿈의결정 +100,000, 별가루 +1,000,000. 홈의 재화 표시를 눌러도 두 재화 +10,000. 웹의 stage60, stage90은 이 판의 24, 36까지 올리기에 대응합니다. |
| 성장 | 동료·유물 해금, 호감도 최대와 기억 해금, 강화 재료 +30과 선물 +100, 보유 동료 강화 +15 또는 0, 새벽 온실 30·25·49 또는 0, 파견 즉시 귀환, 방치 보상과 바구니 채우기. |
| 콘텐츠 | 하루치 일일 보상·무료 소환·쓰다듬기 갱신, 방치·바구니·파견·부탁 1시간 앞당기기, 부탁 도착, 첫 10회와 무료 소환 복구. 서약·쌍성 전환, 주간·월간·시즌 초기화, 18스테이지 클리어 연출과 신규 동료 안내 다시 보기. |
| 출격 | 해금된 스테이지 선택, 시연 편성, 진행 중인 원정 확인. 원정 중에는 클리어 수 변경과 새 시연 편성을 막습니다. |
| 계정 | 현재 테스트 계정과 전투를 보관한 채 신규 플레이 체험, 튜토리얼 중에도 홈 F8로 기존 기록 복원. 체험 중첩 방지. 튜토리얼·초보자 미션 재시작, 원정 취소, 기본 계정 초기화. |
| 전투 실험 | 전투·준비 중 일시 정지 상태에서 별빛 최대, 전투 골드 +1,000, 현재 편성의 동료를 빈칸에 1성·3성·규칙상 최대 성급으로 소환. 일반 소환 비용·횟수는 유지합니다. 재개 후 기존 전투 규칙을 따릅니다. 튜토리얼 전투는 제외합니다. |

**기록을 낮출 때 주의할 점**　이후 스테이지의 퍼펙트 기록과 다시 잠기는 슬롯의 파견은 사라집니다. 이미 보유한 동료와 유물은 남습니다. 주간·월간·시즌 초기화는 해당 모드의 진행 중인 전투도 지웁니다. 처음부터 잠시 플레이할 때는 신규 체험을 권합니다. 체험 중의 진행은 이전 계정으로 돌아갈 때 사라집니다.

웹의 재접속 보충과 달리 직접 낮춘 재화·진행도는 재시작해도 유지됩니다. 하루·시간 조정은 해당 보상과 타이머에만 작용합니다. 시스템 날짜, 월력 전체를 바꾸지 않습니다. 정식판 108스테이지 전용 콘텐츠, 별도 웹 수치 분석기, 적 생성·피해 수식 편집, 강제 승리·무적은 포함하지 않았습니다.

## 실제 효과와 판정

![두 드래곤의 발사와 착탄을 각 12프레임으로 비교](flight.webp)

- **레드**는 작은 SD 시전자의 움직임과 반동을 유지하고, 좁은 불줄기가 목표에 닿는 순간 강한 중심광에서 말려 올라가는 화염과 불씨로 전개합니다. 웹의 짧은 이동 구간 0.16초를 참고해 기존 타격 시점에 맞췄습니다.
- **골드**는 추가 용 머리를 없앴습니다. 차지한 빛에서 광선이 솟고, 표적 상공에 섬광이 맺힌 뒤 선단이 가속하며 지면까지 내려옵니다. 웹 `combat/gold-dragon-vfx.js`의 차지·상공 섬광·낙하 순서를 반영했습니다. 기존 정지 광선과 용 머리 이미지를 사용하지 않습니다. 궤적과 불규칙한 가장자리, 불씨, 금빛 파편은 그리는 시점의 좌표와 셰이더로 움직입니다. 기존 캐릭터, 공통 타격광과 숫자를 유지했습니다.
- **폭발**은 같은 적 무리에서 별똥별소년·베히모스·지크와 대조했습니다. 타격의 중심과 피해 숫자, 퍼진 뒤 사라지는 꼬리는 기존 필살기와 함께 봐도 선명합니다. 레드는 폭발 절정에서 적 일부를 더 넓게 가리며 약 0.25초 뒤 윤곽이 다시 보입니다. 골드는 밝은 길 위에서 가는 파편 일부의 대비가 약합니다. 상용 품질의 최종 승인은 사람의 플레이 평가로 남깁니다.
- **가디언**은 원본의 짧은 번쩍임에서 #765의 확장 파동으로, #766에서 더 옅은 테두리로 바뀌었습니다. 이번 빌드는 #766의 평타를 유지했습니다. 25명 대 52명 장면의 피해 숫자 겹침은 남습니다. 전투 수치, 범위, 발동·피해 시점, 생존 판정은 수정하지 않았습니다.

### 동일 조건과 자료 위치

| HANA의 `Play\Motion` | 게임 소스 | 기록 |
|---|---|---|
| original.mp4 | #762 `a3a85a77c9b564548002a243f6a75853d7dc70ca` | 30fps |
| integrated.mp4 | #765 `5632f7885628396ed2df6015e7ddc18760197b66` | 30fps |
| followup.mp4 | #766 `0c51d2462e243d7c224dc51cad5505b3d80d7829` | 30fps |
| revision.mp4 | `ac5d8f837bb95bb81f4fbfefebb1a8fa3239e368` 일반판 PCK | 60fps |
| versus-766.mp4 | 좌 #766 · 우 이번 일반판 | 좌 2회씩 표시, 우 60fps |

동일한 9.2초 무음 영상입니다. 0초 가디언, 약 0.73초 레드, 2.43초 골드, 약 7.4초부터 상승과 섬광을 볼 수 있습니다. 기기 성능 측정용 영상으로는 쓸 수 없습니다. 비교 문서와 같은 폴더에 #766까지의 전체 이력을 담은 `renewal-comparison.html`도 있습니다.

- Windows Godot 4.8.stable.official.6b1d9928d, Vulkan Mobile, AMD Radeon 860M, 1280×800, 고정 60틱, 속도 1, 시드 20270101, 메모리 계정 시각 1797894000000. 12스테이지에서 지역 효과를 끄고 밝은 화면, 컷인·연출 줄이기 끔, 레벨 12·강화 1·호감도 10을 사용했습니다. 일반 플레이의 지역 규칙은 그대로입니다.
- 가디언 7번, 드래곤 17번 칸과 고정된 길 위의 체력 900만 적 13명. 밀집 장면 세 장을 포함해 이전 판마다 279개 표본, 이번 빌드는 555개 표본을 남겼습니다. 공통 279개에서 프레임 번호·시뮬레이션 시간·투사체 수가 모두 맞았습니다. 이번 일반판 PCK의 레드 19장, 골드 30장과 가디언 1장이 수정 후 프로젝트의 RGBA16F 원본과 바이트 단위로 같았습니다.
- 별도 하단 착탄 비교는 시전자 7번, 적 7명, 길 진행도 1394에서 44씩 간격을 두었습니다. `before.webp`는 #766 레드, 이번 레드, #766 골드, 이번 골드 순입니다. `others.webp`는 레드·골드·별똥별소년·베히모스·지크의 25·351·19·16·38번 프레임을 각 행의 기준으로 삼고 0·4·9·15·22·38프레임을 더한 열입니다. 공격별 첫 타격은 다르며 베히모스와 지크는 뒤쪽 열에서 타격을 볼 수 있습니다.
- 원본 프레임·로그는 `C:\Users\BOMHANA\sgt0102-qa`의 `original`, `integrated`, `followup`, `revision`, `baselineimpact`, `v3impact`, `dragons4`, `ui-Tester-wide-ready`, `ui-Tester-portrait-ready`, `ui-Normal-wide`, `ui-Normal-portrait` 등입니다. 저장소에는 동영상, 실행 파일, 세이브를 넣지 않았습니다.

## 저장 격리와 실행 검증

제품 트리 `51b9c9272b8ddfe5be8089ab4dc2e6fbdbad8426`, 테스터 생성 코드 `2d4d4d4dd0f0a055278f18d9d034c6c5e3489f2b`. 테스트 코드는 game 밖에서 별도 프로젝트를 만들 때만 삽입합니다. 두 EXE의 해시는 동일한 Windows Godot 템플릿이라 같습니다. 두 PCK의 해시와 포함 리소스는 다릅니다.

- 일반판은 `Normal\GardenSave\astra.star-garden.public.v1.json`, 테스트판은 `Tester\TesterSave\astra.star-garden.claude-tester-36.v1.json`에 저장합니다. 에디터와 일반 EXE의 사용자 폴더도 QA용으로 분리했습니다. 테스트판은 전용 에디션 식별자가 있는 저장만 허용합니다. 기존 설치본·이전 QA 등의 저장 파일 6개는 실행 전후 SHA-256이 모두 같았습니다. 저장 내용과 개인정보는 검사 자료에서 제외했습니다.
- 두 EXE의 실제 Windows 시작과 자동 종료에서 오류 0. 같은 해시의 테스트판 별도 복사본에서 해당 프로세스에만 Windows 마우스 입력을 보내 타이틀 → 재화 +10,000 → 테스트 도구 → 18·10,000·1,000 → 적용·확인으로 실제 전용 JSON을 확인했습니다. 초기 두 번은 숨겨진 창의 핸들·DPI에 따른 크기 차이로 입력을 보내지 못했습니다. 대상 프로세스의 창과 실제 클라이언트 크기를 구해 세 번째에 성공했습니다.
- 두 PCK를 Godot 4.8로 각각 불러 마우스 1280×800과 합성 터치 390×844를 검사했습니다. 일반판 6건씩, 테스트판 58건씩 통과했습니다. 각 해상도에서 타이틀, 설정, 진행 편집, 강화, 이벤트, 안내, 체험 복원, 12스테이지 출격, 3성 레드 지정 소환, 전투 자원과 재개를 확인했습니다. 일반판은 테스트 메뉴·명령·F8이 비활성이고 전용 리소스가 없습니다. 검사 중 누락된 포인터 이동과 잘못된 체크포인트 필드 참조를 바로잡은 후의 최종 기록입니다.
- 프로필 검사 일반 5건, 테스트 67건. 상호 저장 거부, 재시작, 진행 중인 전투를 포함한 체험 복원, 초기화와 잘못된 입력을 검사했습니다. 단일 버튼마다 실제 Windows 입력을 보낸 범위는 위 진행도와 재화 경로입니다.
- 두 프로젝트 import·Windows export 성공. 파싱 일반 193개, 테스트 194개, 출시 점검 각 15건. 일반판 연출 105건, 양방향 드래곤 27건, 지역 규칙 334건 오류 0. 9개 모드 출력은 #765 당시 HANA 기록과 완전 일치했습니다. 좌우 각각 골드 상승 6개·낙하 22개 표본, 레드 이동 중 시전자 30/30을 확인했습니다.
- 실제 스마트폰, 실기 터치 키보드, 사람의 36스테이지 완주, 오디오, 이번 빌드의 장시간 성능은 확인하지 않았습니다. 이전 밀집·장기 지표를 이번 빌드로 환산하지 않았습니다. 웹 동작은 소스의 시간 구간을 참조했고 동등 조건 영상은 네 Godot 판본입니다.

[최종 검사 요약](logs/runs.txt) · [Windows 실행](logs/windows-launch.txt) · [실제 클릭과 저장값](logs/windows-mouse3.txt) · [드래곤 좌우](logs/dragons4.txt) · [테스트판 세로 UI](logs/ui-Tester-portrait-ready.txt) · [저장·복원](logs/profiles-final-Tester.txt) · [실행 파일·영상 SHA-256](play.sha256) · [HANA 원문 SHA-256](hana-raw.sha256) · [저장소 증거 SHA-256](evidence.sha256)

### 재현

Godot 4.8 Windows 템플릿과 Python 3.10 이상에서 저장소의 `star_garden_claude_godot` 폴더를 기준으로 실행합니다. 새 경로를 사용합니다. 아래는 PowerShell 예시입니다. `$gd`는 Godot 4.8 콘솔 실행 파일의 전체 경로입니다. 각 명령의 종료 코드, 검사 수와 FAIL·ERROR·DIFF를 별도로 확인합니다.

```powershell
$qa = Join-Path $env:TEMP ("sg-" + [guid]::NewGuid())
$normal = (Resolve-Path "./game").Path
$tester = "$qa/tester-project"
$tools = (Resolve-Path "./tools/local_test").Path.Replace("\","/")
python "$tools/stage.py" $tester
python "$tools/capture.py" "$qa/probes"
foreach ($item in @(@($normal,"StarGarden"),@($tester,"StarGardenTest"))) {
    $project,$stem = $item
    $dir = "$qa/$stem"
    New-Item -ItemType Directory -Path $dir
    & $gd --headless --path $project --import
    & $gd --headless --path $project --script res://tools/parse_all.gd
    & $gd --headless --path $project --script res://tools/check_release.gd
    & $gd --headless --path $project --export-release Windows "$dir/$stem.exe"
    & $gd --headless --path $dir --main-pack "$dir/$stem.pck" --script "$tools/check_profiles.gd"
    foreach ($aspect in "wide","portrait") {
        $size = if ($aspect -eq "wide") { "1280x800" } else { "390x844" }
        & $gd --path $dir --main-pack "$dir/$stem.pck" --resolution $size --fixed-fps 60 --disable-vsync --audio-driver Dummy --script "$tools/ui_probe.gd" -- "$dir/$aspect" $aspect
    }
}
& $gd --path "$qa/StarGarden" --main-pack "$qa/StarGarden/StarGarden.pck" --resolution 1280x800 --fixed-fps 60 --disable-vsync --audio-driver Dummy --script "$qa/probes/final.gd" -- compare "$qa/revision"
```

`capture.py`는 #766의 고정된 비교 도구를 Git에서 읽습니다. 원본 비교에는 `sequence.gd`, 60fps 최종본에는 `final.gd`, 하단 비교에는 `impact.gd`를 사용합니다. 생성된 세 스크립트가 촬영 당시 원문과 바이트 단위로 일치함을 확인했습니다. 좌우 드래곤 단언은 이번 브랜치의 `tools/art/visual_probe.gd`에 `-- dragons <출력 경로>`를 사용합니다. `logs`는 원문을 UTF-8 LF로 정리한 사본입니다. 원문과 촬영용 변환 도구의 해시는 `hana-raw.sha256`에 있습니다.
