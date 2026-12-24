# 별의 잔향 배포판

이름은 임시다. `src/release.js`의 `title`만 고치면 게임 안의 이름이 모두 바뀐다.

설치 없이 누르면 바로 시작하고, 앉은 자리에서 끝까지 가는 웹 슈터다. 원본(`shooter/`)은 그대로 두고 따로 만들었다.

- **해 보기:** `dist/AstralBloomPublic.html`을 휴대폰이나 PC 브라우저로 연다. 파일 하나로 되고 인터넷이 없어도 된다.
- **숫자 바꾸기:** `src/release.js`를 고치고 `node shooter_public/build.mjs`.
- **왜 이렇게 했는지, 메모와 다른 점:** [docs/TEMPO.md](docs/TEMPO.md)
- **웹에 올리기, 랭킹과 후기 켜기:** [docs/WEB_RELEASE.md](docs/WEB_RELEASE.md)

| 폴더 | 내용 |
| --- | --- |
| `base/` | 원본에서 복사한 전투, 그림, 글꼴. 고치지 않는다 |
| `src/` | 배포판의 흐름, 화면, 규칙, 숫자 |
| `deploy/cloudflare/` | 랭킹, 이탈 확인, 후기를 받는 서버 |
| `tools/` | 원본 가져오기, 템포 재기, 내 컴퓨터에서 웹판 열기 |
| `tests/` | 규칙 시험과 화면 시험 |
