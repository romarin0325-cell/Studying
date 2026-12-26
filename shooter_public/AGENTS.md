# 별의 잔향 배포판 (shooter_public/) 작업 규칙

목표는 하나다: **앉은 자리에서 끝까지.** 화면 하나를 넣거나 뺄 때마다 "여기서 다음 판을 누를 이유가 있나"로 판단한다.

- 원본은 `shooter/`이고 이 폴더와 따로 고친다. `base/`는 원본의 전투, 그림, 글꼴을 그대로 복사한 것이라 **손으로 고치지 않는다.** 원본이 바뀌면 `node shooter_public/tools/base.mjs`로 차이를 보고 `--sync`로 옮긴다. 시험이 `base/`가 손대지 않은 복사본인지 확인한다.
- 숫자와 켜고 끄기는 `src/release.js` 한 파일에 있다. 난이도, 뽑기권, 이벤트 주기, 응원, 온라인 스위치를 다른 파일에 적지 않는다.
- `src/campaign.js`(받는 것과 다음에 갈 곳)와 `src/game.js`(한 판 안의 규칙)는 화면을 모른다. Godot으로 옮길 때 이 두 파일과 `release.js`가 기준이라 화면 코드를 섞지 않는다.
- 템포를 바꾸면 같은 변경에서 `node shooter_public/tools/tempo.mjs 20 new,clumsy`와 `… 8 steady,new,clumsy hard`를 돌려 [docs/TEMPO.md](docs/TEMPO.md)의 표를 고친다. 봇은 막히는 곳을 찾는 자이고 재미를 재지 않는다.
- 강의, 퀴즈, API 키 입력은 없다. 되살리지 않는다.
- 플레이어가 읽는 말은 소리 내어 읽었을 때 사람이 실제로 할 말이어야 한다. 캐릭터 대사와 던전 이름은 원본의 것이라 여기서 고치지 않는다.
- 안내는 화면 위에 글로만 얹고 손가락을 가로막지 않는다(`#coach`는 `pointer-events:none`). 안내 도중 나가기, 새로고침, 뒤로 가기에서 막히지 않는지 `tests/flow.mjs`가 확인한다.
- 이탈 확인에는 사람, 기기, 세션을 알아볼 값을 넣지 않는다. 보낼 수 있는 말은 `src/online-schema.js`에 있는 것뿐이고 서버도 같은 파일로 거른다.
- 빌드 `node shooter_public/build.mjs`(결과 `dist/AstralBloomPublic.html`을 커밋), 시험 `npm run test:shooter-public`, 화면 `npm run test:shooter-public:browser`. 화면 시험은 사진을 `test-results/`에 남긴다. 푸시 전에는 `npm run verify`.
- 웹에 올리는 방법과 서버는 [docs/WEB_RELEASE.md](docs/WEB_RELEASE.md)에 있다. 저장소의 온라인 스위치는 모두 꺼 둔다.
