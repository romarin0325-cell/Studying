import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {buildEvidence,RARITY_BUDGET} from '../src/model.js';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),docs=path.join(root,'docs'),check=process.argv.includes('--check'),evidence=buildEvidence();
const byId=new Map(evidence.rows.map(r=>[r.hero.id,r]));
const lines=[
  '# 시험판 신규 16명 밸런스 감사',
  '',
  `- 기준: \`${evidence.source}\``,
  '- 측정: 1성, 치명타·유물·훈련 없음, 일반 적 5기, 20초. 조건 꺼짐/대표/최대 세 구간.',
  `- 등급 예산: ${Object.entries(RARITY_BUDGET).map(([k,v])=>`${k} ${v}`).join(' / ')}`,
  '- 범위: 랩과 근거 보고서만 변경. 캐릭터 실제 수치는 변경하지 않음.',
  '',
  '## 결론',
  '',
  '1. **에인션트소울 평타는 자스민 평타의 완전 상위호환 위험**이다. 둘 다 UR 범위·성광 평타인데 에인션트소울은 기본 공격력 40 대 20, 같은 기본 간격 1.15초, 사거리 520 대 510, 반경 62 대 60이며 화상까지 동시에 부여한다. 대표 조건 20초 DPS도 아래 표처럼 앞선다. 자스민의 전체 강화·해제 필살기는 고유하므로 캐릭터 전체가 아닌 평타 파트 판정이다.',
  '2. **C 마시멜로 평타의 단일 표적 직격 DPS가 SR 애쉬보다 높은 등급 역전 후보**가 있다. 마시멜로는 20/0.9, 애쉬는 28/1.4이고 둘 다 범위 화상이다. 애쉬는 사거리 +40·반경 +2와 5기 20초 총피해에서 앞서므로 완전 상위호환은 아니지만, 마시멜로는 합성 지원까지 가져 예산 검토가 필요하다.',
  '3. **빅토리아는 지원 수치 우위 검토가 필요**하다. 실제 4인 표본에서 대열 지휘는 +22.1%, 5초 차지 뒤 필살기는 +128.8% 팀 DPS다. 자스민의 +50%보다 높지만 자스민은 즉시 전체 피해와 기절·저주 해제가 있어 완전 상위호환은 아니다. 지연을 포함한 13초 창으로 환산해도 빅토리아의 평균 상승은 약 +79.3%다.',
  '4. 신규 조건부 캐릭터 대부분은 조건 미충족과 최대값의 차이가 커서 단일 DPS 숫자로 정렬하면 오판한다. 실피드의 개전, 스컬드래곤의 고립, 구미호의 동일 등급, 대일여래의 강화 수, 3종 디버프 문턱을 별도 구간으로 유지해야 한다.',
  '5. 빅토리아·대천사·대일여래·매드사이언티스트는 팀 기여·방호·제어를 본인 피해에 합산하지 않았다. 미믹 골드, 합성 3종, 수정의무희 반격도 별도 효용이다.',
  '',
  '## 핵심 수치',
  '',
  '| 비교 | 직격 DPS | 조건 꺼짐 20초 DPS | 대표 20초 DPS | 필살기 대표 효율 | 판정 |',
  '| --- | ---: | ---: | ---: | ---: | --- |',
];
for(const [a,b,label,verdict] of [
  ['ancient_soul','jasmine','에인션트소울 / 자스민','평타 상위호환 위험'],
  ['marshmallow','ash','마시멜로 / 애쉬','등급 예산 역전'],
]){
  const am=byId.get(a),bm=byId.get(b);lines.push(`| ${label} | ${am.measurements.off.directDps.toFixed(1)} / ${bm.measurements.off.directDps.toFixed(1)} | ${am.measurements.off.normalDps.toFixed(1)} / ${bm.measurements.off.normalDps.toFixed(1)} | ${am.measurements.representative.normalDps.toFixed(1)} / ${bm.measurements.representative.normalDps.toFixed(1)} | ${am.measurements.representative.skillValue.toFixed(1)} / ${bm.measurements.representative.skillValue.toFixed(1)} | ${verdict} |`);}
lines.push('', '## 신규 16명 조건·유형 감사', '', '| 동료 | 평타 | 필살기 태그 | 대표 조건 | 꺼짐→대표 DPS | 팀/고유 효용 | 판정 |', '| --- | --- | --- | --- | ---: | --- | --- |');
const verdicts={
  blessing_tail:'C 성광·합성 역할로 분리',marshmallow:'직격 예산 역전 검토',mimic:'처치 경제로 역할 분리',silent_librarian:'낮은 피해·노출/합성으로 분리',
  succubus:'4타 제어·선행 감속 조건으로 분리',skull_dragon:'고립 +125% 구간·자기기절 관찰',mad_scientist:'오라와 100 비용을 함께 평가',crystal_dancer:'보스 반격 고유 역할',
  dainichi_nyorai:'3강화부터 급증, 소비 대가 관찰',gumiho:'동일 등급 편성 대가로 분리',archangel:'방호·성광 지원 고유',sylphid:'개전 10초 창으로 분리',
  ancient_soul:'자스민 평타 상위호환 위험',victoria:'지원 수치 우위 검토',deep_lord:'3디버프 문턱으로 분리',sakura:'4타 자가 준비·밀집 조건으로 분리',
};
for(const row of evidence.rows.filter(r=>r.hero.new)){
  const c=evidence.conditions[row.hero.id],off=row.measurements.off,rep=row.measurements.representative,team=Math.max(rep.team.placement,rep.team.skill),cmp=evidence.comparisons.find(x=>x.id===row.hero.id);
  const verdict=verdicts[row.hero.id]||(cmp.attackDominates.length||cmp.skillDominates.length?'자동 우위 후보 수동 검토':'고유 역할 유지');
  lines.push(`| ${row.hero.name} (${row.hero.rarity}) | ${row.hero.shape} | ${row.hero.skillTags.join('·')} | ${c.representative} | ${off.normalDps.toFixed(1)} → ${rep.normalDps.toFixed(1)} | ${team?`팀 DPS +${(team*100).toFixed(1)}%`:row.hero.traitUtility.join('·')||'피해'} | ${verdict} |`);
}
lines.push('', '## 권고', '', '- 우선 검토: 에인션트소울 평타의 기본 공격력 또는 자가 상태 강화폭을 낮춰 자스민의 성광 3중첩 평타가 최소 한 축에서 우위가 되게 한다.', '- 우선 검토: 마시멜로의 직격 DPS를 C 예산으로 낮추거나 애쉬의 화상 평타 정체성을 강화한다.', '- 우선 검토: 빅토리아 필살기의 공격력·공속 합산 상승 또는 지속시간을 조정해 5초 지연을 포함한 평균 팀 상승률을 다른 UR 지원기와 맞춘다.', '- 수치 변경 전 이 랩의 대표 조건과 최대 조건을 모두 재측정하고, 조정 후 동일 유형의 열세 축이 생겼는지 다시 확인한다.', '- 실제 수치 패치는 사용자 검증·승인 뒤 별도 PR로 진행한다.', '', '## 재현', '', '```bash', 'node defense_test_lab/scripts/generate-report.mjs --check', 'node defense_test_lab/scripts/build.mjs --check', 'node --test defense_test_lab/tests/*.test.mjs', '```', '');
const markdown=lines.join('\n'),json=JSON.stringify(evidence,null,2)+'\n',report=path.join(docs,'BALANCE_REPORT_2026-11-30.md'),evidenceFile=path.join(docs,'BALANCE_EVIDENCE.json');
if(check){for(const [file,expected] of [[report,markdown],[evidenceFile,json]])if((await fs.readFile(file,'utf8')).replace(/\r\n/g,'\n')!==expected.replace(/\r\n/g,'\n'))throw new Error(path.basename(file)+' is stale');console.log('Full-roster balance evidence and report verified');}
else{await fs.mkdir(docs,{recursive:true});await Promise.all([fs.writeFile(report,markdown),fs.writeFile(evidenceFile,json)]);console.log(`Balance report · ${evidence.rows.length} heroes · ${evidence.comparisons.length} expansion comparisons`);}
