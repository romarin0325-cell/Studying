# 웹에 올리기, 랭킹과 후기 켜기

지금 저장소의 상태: 게임은 파일 하나로 다 되고, 서버가 필요한 세 가지(랭킹, 이탈 확인, 후기)는 만들어 두되 **꺼져 있다.** 꺼져 있을 때 랭킹 자리는 내 기록만 보여 주고, 후기는 글을 복사해 보내는 버튼이 된다.

## 1. 서버 없이 바로 보내기

`dist/AstralBloomPublic.html` 하나를 보내면 된다(약 11 MB). 여는 사람은 설치할 것이 없다.

이 파일은 **아무것도 기록하지 않는다.** 혼자 해 보거나 가까운 사람에게 보일 때 쓴다. 남이 어디서 그만두는지 보려면 2번과 3번처럼 주소로 올리고 기록을 켠 것을 보내야 한다.

## 2. 주소로 열기

```sh
node shooter_public/build.mjs --web          # dist-web/ 을 만든다
node shooter_public/tools/serve.mjs          # 내 컴퓨터에서 랭킹과 후기까지 켜서 열어 보기
```

`dist-web/` 폴더만 올린다. 첫 화면은 작고 그림은 필요한 만큼만 받는다. 이 폴더에는 원본 소스와 소스맵이 없고, 코드는 줄여서 하나로 묶여 있다. 다만 브라우저가 실행하는 코드는 누구나 내려받을 수 있어서 완전히 숨길 수는 없다. **저장소가 공개 상태이면 소스는 그쪽에서 그대로 보인다.** 감추려면 저장소를 비공개로 바꾸는 것이 먼저다.

검색에는 잡히지 않게 해 두었다(`noindex`). 널리 알릴 때 `build.mjs`의 `X-Robots-Tag`, `robots` 줄과 `robots.txt`를 뺀다.

## 3. 랭킹, 이탈 확인, 후기 켜기 (Cloudflare 무료 요금제로 시작할 수 있다)

1. `dist-web`을 켠 상태로 만든다. `release.local.json`에 켤 것만 `true`로 적는다.
   ```json
   { "ranking": true, "analytics": true, "feedback": true }
   ```
   ```sh
   ASTRAL_RELEASE_CONFIG=shooter_public/release.local.json node shooter_public/build.mjs --web
   ```
2. `deploy/cloudflare/wrangler.jsonc`를 `wrangler.local.jsonc`로 복사해 데이터베이스 번호를 넣고 같은 세 가지를 `"true"`로 바꾼다. 두 `.local` 파일은 커밋되지 않는다.
   ```sh
   cd shooter_public/deploy/cloudflare
   npx wrangler d1 create astral-bloom-public
   npx wrangler d1 migrations apply astral-bloom-public --remote -c wrangler.local.jsonc
   npx wrangler deploy -c wrangler.local.jsonc
   ```
3. 끄고 싶으면 서버 쪽 스위치만 `"false"`로 바꿔 다시 올린다. 게임은 그대로 되고 해당 기능만 쉰다.

## 4. 숫자 보기

```sh
npx wrangler d1 execute astral-bloom-public --remote -c wrangler.local.jsonc --file report.sql
```

`report.sql`이 아래를 보여 준다. 처음 볼 것은 1번과 2번이다.

| 묻는 것 | 보는 법 |
| --- | --- |
| 어디까지 왔나 | 페이지를 연 저장 수를 100으로 놓고 첫 판, 첫 클리어, 두 번째 판, 여섯 하늘까지 줄어드는 곳을 본다 |
| 판이 끝난 다음 무엇을 눌렀나 | 새 수호자, 유물, 기록 중 무엇을 받았을 때 다음 판을 누르는지, 몇 초 만에 눌렀는지 |
| 얼마나 했나 | 화면을 내렸을 때 페이지를 연 지 몇 분이었는지. 한 사람이 여러 번 셀 수 있다 |
| 어디서 졌나 | 던전, 스테이지, 보스 페이즈별 횟수 |
| 어디서 떠났나 | 화면, 던전, 스테이지, 보스 앞인지마다 화면을 내린 횟수에서 돌아온 횟수를 뺀 것. 노이즈가 있다 |
| 후기 | 고른 답, 깬 던전 수, 적은 글 |

결과는 이런 모양이다. **아래 숫자는 읽는 법을 보이려고 지어낸 것이다.**

| 1번 step | people | 읽는 법 |
| --- | --- | --- |
| open | 100 | 페이지를 연 저장 100개 |
| first_flight | 81 | 19는 첫 화면에서 닫았다. 첫 화면을 고친다 |
| first_clear | 66 | 첫 던전에서 15가 떠났다. 4번 표에서 몇 스테이지인지 본다 |
| second_flight | 58 | 이긴 사람 대부분이 다음 판을 눌렀다. 템포가 통한다 |
| sky_6 | 17 | 여섯에 하나가 끝까지 갔다 |

| 4번 screen | place | stage | boss | left_for_good | 읽는 법 |
| --- | --- | --- | --- | --- | --- |
| flight | 1 | 3 | 1 | 21 | 둘째 던전 보스에서 가장 많이 떠났다. `release.js`의 둘째 던전 `boss`를 낮춘다 |
| title | none | 0 | 0 | 19 | 첫 화면에서 닫았다 |

## 5. 무엇을 보내고 무엇을 보내지 않나

- **이탈 확인:** `src/online-schema.js`에 적힌 말만 보낸다. 이름, 기기, 주소, 방문 번호, 시각이 없고 서버는 하루 합계만 남긴다. 그래서 같은 사람이 저장을 지우면 두 사람으로 보인다. 90일 뒤 지운다.
- 후기를 켜 두면 여섯 던전을 끝냈을 때와, 같은 곳에서 두 번 지고 나갈 때 한 번만 묻는다.
- **후기:** 고른 답, 글 300자, 깬 던전 수, 판 수 구간, 날짜. 180일 뒤 지운다.
- **랭킹:** 플레이어가 적은 이름과 점수, 수호자, 무기. 이름의 주인은 그 기기에 저장된 열쇠로 확인하고, 서버에는 열쇠를 그대로 두지 않는다. 게임 화면에서 등록을 취소하면 바로 지워진다.
- 점수는 브라우저가 계산해 보내므로 마음먹으면 속일 수 있다. 이상한 이름이나 점수는 `report.sql` 맨 아래 줄로 숨긴다.

공개적으로 알리기 전에는 랭킹 이름과 후기를 받는다는 짧은 안내문(개인정보 처리 안내)을 어디에 둘지 정해야 한다.
