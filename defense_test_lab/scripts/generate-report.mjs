import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {buildEvidence,RARITY_BUDGET} from '../src/model.js';
import {findings,verdictIndex,withNames,riskFor} from '../src/verdicts.js';

// Every sentence with a number is generated from the evidence, so the report cannot drift from the lab.
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),docs=path.join(root,'docs'),check=process.argv.includes('--check'),evidence=buildEvidence();
const index=withNames(verdictIndex(evidence),evidence),names=new Map(evidence.rows.map(r=>[r.hero.id,r.hero.name]));
const f=n=>Number(n).toFixed(1),pct=n=>`${n>=0?'+':''}${(n*100).toFixed(1)}%`,cell=s=>String(s).replace(/\|/g,'\\|');
const lines=[
  '# 시험판 신규 16명 밸런스 감사',
  '',
  `- 기준: \`${evidence.source}\` · 생성 ${evidence.generatedAt} · \`node defense_test_lab/scripts/generate-report.mjs\`로 생성`,
  `- 측정: 1성, 치명타·유물·훈련 없음, 일반 적 ${evidence.method.targets}기(단일 DPS는 1기), ${evidence.method.seconds}초. 조건 꺼짐/대표/최대 세 구간. 팀 효과는 4인 표본 ${evidence.method.teamWindow}초 창.`,
  `- 등급 예산: ${Object.entries(RARITY_BUDGET).map(([k,v])=>`${k} ${v}`).join(' / ')}`,
  '- 범위: 랩과 근거 보고서만 변경. 캐릭터 실제 수치는 변경하지 않음.',
  `- 판정: ${evidence.method.dominance}`,
  '',
  '## 결론',
  '',
];
for(const x of findings(evidence))lines.push(`- **${x.level} · ${x.title}** — ${x.body}`);
lines.push('', '## 신규 16명 조건별 측정', '', '| 동료 | 조건 (꺼짐 → 대표 → 최대) | 5기 DPS | 필살기/별빛100 (5기) | 팀 기여 (대표) | 사건 실측 (최대) | 판정 |', '| --- | --- | ---: | ---: | --- | --- | --- |');
const eventText=e=>!e?'—':e.kind==='kill'?`처치 ${e.kills}기 · +${e.gold}G`:e.kind==='sunBless'?`발동률 ${(e.rate*100).toFixed(1)}% · 발동 시 팀 ${pct(e.triggeredWindow)}`:e.kind==='riposte'?`반격 ${e.ripostes}회 · 1회 ${f(e.damagePerRiposte)}`:e.kind==='merge'?[e.damage&&`파동 ${f(e.damage)}`,e.marked&&`성광 ${e.marked}기`,e.sunBless&&'축복 발동'].filter(Boolean).join(' · ')||'합성':'—';
for(const row of evidence.rows.filter(r=>r.hero.new)){
  const c=evidence.conditions[row.hero.id],m=row.measurements,t=m.representative.team,risk=riskFor(row,index);
  const team=[t.placement>.001&&`배치 ${pct(t.placement)}(${t.beneficiaries}명)`,Math.abs(t.skillWindow)>.001&&`필살기 ${pct(t.skillWindow)}`,t.protection&&`기절 보호 ${f(t.protection)}초`].filter(Boolean).join(' · ')||'—';
  const event=m.max.event||m.representative.event;
  lines.push(`| ${row.hero.name} (${row.hero.rarity}) | ${cell(`${c.off} → ${c.representative} → ${c.max}`)} | ${f(m.off.normalDps)} → ${f(m.representative.normalDps)} → ${f(m.max.normalDps)} | ${f(m.off.skill.value)} → ${f(m.representative.skill.value)} → ${f(m.max.skill.value)} | ${team} | ${cell(eventText(event))} | ${risk.label}${risk.detail.length?`: ${cell(risk.detail.join(', '))}`:''} |`);
}
lines.push('', '## 완전 상위호환 전체 목록 (기존 동료 포함)', '');
const complete=evidence.comparisons.flatMap(c=>['attack','skill'].flatMap(part=>c[`${part}Peers`].filter(p=>p.verdict==='complete').map(p=>`- ${names.get(c.id)} ${part==='attack'?'평타':'필살기'} ⊇ ${p.name}`)));
lines.push(...(complete.length?complete:['- 없음']));
lines.push('', '## 측정 한계', '', ...evidence.method.limits.map(x=>`- ${x}`));
lines.push('', '## 권고', '', '- 위 결론은 조정 후보이며, 실제 수치 패치는 사용자 검증·승인 뒤 별도 PR로 진행한다.', '- 수치를 바꾼 뒤에는 이 랩을 다시 생성해 조건 꺼짐·대표·최대 세 구간과 같은 유형 비교에서 새 열세 축이 생기지 않았는지 확인한다.');
lines.push('', '## 재현', '', '```bash', 'node defense_test_lab/scripts/generate-report.mjs --check', 'node defense_test_lab/scripts/build.mjs --check', 'node --test defense_test_lab/tests/*.test.mjs', 'node defense_test_lab/tests/browser.mjs', '```', '');
// One line per flat object or array (a peer entry, an axis set) keeps the evidence reviewable without a 50k-line diff.
const flat=(open,close)=>new RegExp(`\\${open}\\n\\s*([^{}\\[\\]]*?)\\n\\s*\\${close}`,'g');
const compact=text=>text.replace(flat('{','}'),(_,body)=>`{${body.split(/,\n\s*/).join(',')}}`).replace(flat('[',']'),(_,body)=>`[${body.split(/,\n\s*/).join(',')}]`);
const markdown=lines.join('\n'),json=compact(JSON.stringify(evidence,null,1))+'\n',report=path.join(docs,'BALANCE_REPORT.md'),evidenceFile=path.join(docs,'BALANCE_EVIDENCE.json');
if(check){for(const [file,expected] of [[report,markdown],[evidenceFile,json]])if((await fs.readFile(file,'utf8')).replace(/\r\n/g,'\n')!==expected.replace(/\r\n/g,'\n'))throw new Error(path.basename(file)+' is stale');console.log('Full-roster balance evidence and report verified');}
else{await fs.mkdir(docs,{recursive:true});await Promise.all([fs.writeFile(report,markdown),fs.writeFile(evidenceFile,json)]);console.log(`Balance report · ${evidence.rows.length} heroes · ${evidence.comparisons.length} comparisons`);}
