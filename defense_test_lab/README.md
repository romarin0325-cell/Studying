# 별의 정원 시험판 전용 밸런스 랩

`codex/defense-full-roster`의 58명(기본 42명 + 신규 16명)을 비교하는 독립 도구다. 기본판의 `defense/src/lab`, `defense/scripts/build-lab.mjs`, `defense/dist/StarGardenBalanceLab.html`을 수정하거나 출력 대상으로 사용하지 않는다.

```bash
node defense_test_lab/scripts/generate-report.mjs
node defense_test_lab/scripts/build.mjs
node --test defense_test_lab/tests/*.test.mjs
node defense_test_lab/tests/browser.mjs
```

- 결과: `dist/StarGardenFullRosterBalanceLab.html`
- 근거: `docs/BALANCE_EVIDENCE.json`
- 보고서: `docs/BALANCE_REPORT.md` (결론·표·숫자 전부 근거에서 생성)
- 측정 기준 시험판: `codex/defense-full-roster@125f36d`

## 구성

- `src/model.js`: 시험판 전투 엔진으로 조건 꺼짐·대표·최대 세 구간을 측정한다. 합성·처치·보스 반격은 엔진의 `move()`·처치 골드·`stunUnit()` 경로를 실제로 실행한다. 지원형은 조건마다 다른 배치로 잰다.
- `src/verdicts.js`: 완전 상위호환, 예산 우위, 등급 역전 판정과 결론 문장. 페이지와 보고서가 같은 함수를 쓴다.
- `src/mechanics.js`: 측정 축으로 잡히지 않는 고유 효과 표와 랩에서 측정할 수 없는 필살기 목록. 특성·필살기 문장이 바뀌면 함께 고친다.

캐릭터 수치는 바꾸지 않는다. 랩과 보고서가 조정 후보를 제시하며, 실제 밸런스 변경은 별도 승인 후 진행한다.
