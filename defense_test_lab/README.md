# 별의 정원 시험판 전용 밸런스 랩

`codex/defense-full-roster`의 58명(기본 42명 + 신규 16명)을 비교하는 독립 도구다. 기본판의 `defense/src/lab`, `defense/scripts/build-lab.mjs`, `defense/dist/StarGardenBalanceLab.html`을 수정하거나 출력 대상으로 사용하지 않는다.

```bash
node defense_test_lab/scripts/generate-report.mjs
node defense_test_lab/scripts/build.mjs
node --test defense_test_lab/tests/*.test.mjs
```

- 결과: `dist/StarGardenFullRosterBalanceLab.html`
- 근거: `docs/BALANCE_EVIDENCE.json`
- 보고서: `docs/BALANCE_REPORT_2026-11-30.md`
- 측정 기준 시험판: `codex/defense-full-roster@125f36d`

캐릭터 수치는 바꾸지 않는다. 랩과 보고서가 조정 후보를 제시하며, 실제 밸런스 변경은 별도 승인 후 진행한다.
