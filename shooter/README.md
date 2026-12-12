# 별의 잔향 · ASTRAL BLOOM

[게임](dist/AstralBloom.html) 파일 하나를 브라우저에서 열면 됩니다. 기본 플레이와 학습은 오프라인으로 동작합니다. 선택 기능인 루미 AI 과외만 네트워크와 본인 API 키를 사용합니다. 일부 모바일 파일 앱은 미리보기에서 JavaScript를 실행하지 않으므로 브라우저로 여세요.

수호자 9명과 무기 18종, 일반 던전 6개와 챌린지 전용 던전 1개, 주간 이벤트 5개가 있습니다. 손가락을 끌어 중앙의 작은 코어를 움직이고, 위급할 때 BLOOM 버튼으로 필살기를 쓰세요. 자세한 조작과 전투 규칙은 [게임 매뉴얼](docs/MANUAL.md)에 있습니다.

## 저장 변환

게임은 기존 `astral-bloom-v1`을 읽을 때 필요한 변환만 적용합니다. 진행 중인 전투는 저장하지 않습니다. 현행 캠페인 v8은 정규화만 거칩니다. 읽을 수 없는 JSON이나 미래 버전은 원본을 덮어쓰지 않습니다.

별도 백업을 변환하려면 로컬 저장소의 `astral-bloom-v1` 값 전체를 [오프라인 변환기](dist/AstralBloomSaveMigrator.html)에 붙여 넣거나 다음 명령을 저장소 루트에서 실행하세요. 캠페인 일부나 과외 API 키는 입력하지 마세요.

```sh
node shooter/tools/migrate-save.mjs backup.json converted.json
```

두 도구는 새 JSON만 만듭니다. 브라우저 저장소를 변경하지 않으며 CLI는 기존 출력 파일도 덮어쓰지 않습니다. 원본을 보관하고 기존 최고 기록, 주간 티켓, 해금 상태를 확인하세요.

## 개발과 검증

저장소 루트에서 실행합니다. [밸런스랩](dist/AstralBloomBalanceLab.html)의 ‘이전과 비교’ 탭은 Git 커밋 `ad9ba240`의 전투 코드를 사용하므로 전체 빌드에는 해당 이력이 필요합니다. 얕은 복제본은 `git fetch --unshallow origin`으로 이력을 가져올 수 있습니다.

```sh
npm ci
npx playwright install chromium
npm run measure --prefix shooter
npm run build --prefix shooter
npm run check:dist --prefix shooter
npm run verify:full -- --game shooter
npm run verify
```

- 전투 규칙이나 측정 코드가 바뀌면 `measure`로 매뉴얼과 밸런스랩 데이터를 갱신합니다. `node shooter/lab/measure.mjs --quick`은 콘솔 확인용입니다. 전체 수치 재현은 `--check`로 검사합니다.
- 빌드는 원본 이미지와 전처리 해시를 확인하고 `generated-assets/`의 WebP 141개를 재사용합니다. 게임·변환기·밸런스랩 HTML을 함께 만듭니다. CI와 `check:dist`는 기존 파일과 비교합니다.
- 학습 원본은 `card/game/`입니다. 내용이 바뀌면 `node shooter/sync-learning.mjs`로 스냅샷과 해시를 갱신합니다.
- [소스 지도와 검증 자료](doc/README.md)에서 전투 구성, 성능 측정 방법, 과거 기록을 찾을 수 있습니다.
