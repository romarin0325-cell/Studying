const data=window.__FULL_ROSTER_BALANCE__;
const $=id=>document.getElementById(id),fmt=n=>Number.isFinite(n)?n.toLocaleString('ko-KR',{maximumFractionDigits:1}):'—',pct=n=>`${n>=0?'+':''}${(n*100).toFixed(1)}%`,esc=s=>String(s).replace(/[&<>'"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;',"'":'&#39;','"':'&quot;'}[c]));
const shapes={single:'단일',splash:'범위',pulse:'주변 범위',beam:'관통',cross:'십자 관통',chain:'연쇄',bounce:'도탄',zone:'장판',cleave:'부채꼴'};
const comparison=new Map(data.comparisons.map(x=>[x.id,x]));
const state={scenario:'representative'};

$('summary').innerHTML=`<span><b>${data.roster.total}</b>시험판 전체</span><span><b>${data.roster.expansion}</b>신규 동료</span><span><b>${Object.keys(data.conditions).length}</b>전용 조건 모델</span><span><b>3</b>조건 구간</span>`;
const shapeValues=[...new Set(data.rows.map(r=>r.hero.shape))];$('shape').innerHTML+=shapeValues.map(x=>`<option value="${x}">${shapes[x]||x}</option>`).join('');
const skillValues=[...new Set(data.rows.flatMap(r=>r.hero.skillTags))];$('skill').innerHTML+=skillValues.map(x=>`<option>${x}</option>`).join('');

const fixedFindings=[
  {level:'위험',title:'에인션트소울 평타 ↔ 자스민',body:'같은 UR 범위·성광 계열에서 기본 공격력·사거리·반경이 모두 높고 화상까지 동시에 부여합니다. 자스민의 필살기 지원은 별도이므로 “캐릭터 전체”가 아니라 평타 파트의 완전 상위호환 위험입니다.'},
  {level:'주의',title:'마시멜로 평타 ↔ 애쉬',body:'C 마시멜로의 단일 표적 직격 DPS와 화상 지속은 SR 애쉬보다 높습니다. 애쉬는 사거리·반경·5기 20초 총피해가 우위라 완전 상위호환은 아니지만, 등급 예산 역전 여부를 검토해야 합니다.'},
  {level:'주의',title:'빅토리아 지원 ↔ 자스민',body:'5초 차지 뒤 8초의 실제 4인 표본 DPS 상승은 +128.8%입니다. 자스민의 +50%보다 높지만, 자스민은 즉시 전체 피해와 기절·저주 해제가 있어 완전 상위호환은 아닙니다.'},
  {level:'주의',title:'팀 지원은 피해와 분리',body:'빅토리아·대천사·대일여래·매드사이언티스트는 본인 DPS 순위만으로 평가하지 않습니다. 실제 4인 표본의 배치/필살기 상승률과 방호·제어를 별도 축으로 표시합니다.'},
];
$('findings').innerHTML=fixedFindings.map(x=>`<article class="finding" data-level="${x.level}"><b>${x.level} · ${x.title}</b><small>${x.body}</small></article>`).join('');

function riskFor(row,c){
  if(row.hero.id==='ancient_soul'||row.hero.id==='marshmallow')return {label:'평타 상위호환 위험',danger:true};
  if(row.hero.id==='victoria')return {label:'지원 수치 우위 검토',danger:false};
  if(c.attackDominates.length||c.skillDominates.length)return {label:'정규화 우위 검토',danger:false};
  const off=row.measurements.off,max=row.measurements.max;
  if(max.normalDps>off.normalDps*1.5||max.skillValue>off.skillValue*1.5)return {label:'조건 의존 큼',danger:false};
  return {label:'역할 분리 확인',danger:false};
}
function peerHtml(title,peers){return `<div><b>${title}</b>${peers.slice(0,4).map(p=>`<div class="peer"><b>${esc(p.name)} · ${p.rarity}</b>정규화 ${fmt(p.value)} · 실제 ${fmt(p.raw)}<br>${p.utility.map(t=>`<span class="tag">${esc(t)}</span>`).join('')}</div>`).join('')||'<small>비교 대상 없음</small>'}</div>`;}
function card(row){
  const h=row.hero,m=row.measurements[state.scenario],off=row.measurements.off,c=comparison.get(h.id),risk=riskFor(row,c),condition=data.conditions[h.id];
  const normalDelta=off.normalDps?pct(m.normalDps/off.normalDps-1):'—',skillDelta=off.skillValue?pct(m.skillValue/off.skillValue-1):m.skillValue?'신규':'—';
  const team=Math.max(m.team.placement,m.team.skill);
  return `<article class="card"><div class="card-head"><div><span class="badge">${h.rarity}</span><span class="badge">${shapes[h.shape]||h.shape}</span><h2 style="color:${h.color||'#fff'}">${esc(h.name)}</h2></div><span class="risk ${risk.danger?'danger':''}">${risk.label}</span></div>
    <div>${h.skillTags.map(t=>`<span class="tag">${t}</span>`).join('')}</div>
    <div class="metrics"><div class="metric"><small>20초 평타 DPS</small><b>${fmt(m.normalDps)}</b><span class="delta"> ${normalDelta}</span></div><div class="metric"><small>필살기 순증/별빛100</small><b>${fmt(m.skillValue)}</b><span class="delta"> ${skillDelta}</span></div><div class="metric"><small>팀 DPS 기여</small><b>${team?pct(team):'별도 효용'}</b></div><div class="metric"><small>사거리 / 반경</small><b>${h.range} / ${h.radius}</b></div></div>
    <p class="condition"><b>${esc(condition.kind)} · ${esc(m.condition)}</b><br>${esc(condition.note)}</p>
    <p class="copy"><b>특성</b> ${esc(h.trait.text)}<br><b>${esc(h.skill.name)} · ${h.skill.cost}</b> ${esc(h.skill.text)}</p>
    <details><summary>동일 유형 근거 보기</summary><div class="peers">${peerHtml('같은 평타',c.attackPeers)}${peerHtml(`필살기 · ${c.primarySkill}`,c.skillPeers)}</div><p class="copy">자동 판정: 평타 우위 ${c.attackDominates.map(x=>x.name).join('·')||'없음'} / 필살기 우위 ${c.skillDominates.map(x=>x.name).join('·')||'없음'}. 자동 판정은 보고서의 수동 역할 검토와 함께 사용합니다.</p></details>
  </article>`;
}
function render(){
  state.scenario=$('scenario').value;const q=$('search').value.trim();
  const rows=data.rows.filter(r=>(!$('newOnly').checked||r.hero.new)&&(!$('rarity').value||r.hero.rarity===$('rarity').value)&&(!$('shape').value||r.hero.shape===$('shape').value)&&(!$('skill').value||r.hero.skillTags.includes($('skill').value))&&(!q||`${r.hero.name} ${r.hero.trait.text} ${r.hero.skill.text}`.includes(q)));
  $('status').textContent=`${rows.length}명 · ${$('scenario').selectedOptions[0].textContent} · ${data.method.seconds}초 / ${data.method.targets}표적 · 출처 ${data.source}`;
  $('cards').innerHTML=rows.map(card).join('')||'<p>조건에 맞는 동료가 없습니다.</p>';
}
document.querySelectorAll('.controls input,.controls select').forEach(el=>el.addEventListener(el.type==='search'?'input':'change',render));render();
