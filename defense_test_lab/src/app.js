import {findings,verdictIndex,withNames,riskFor} from './verdicts.js';

const data=window.__FULL_ROSTER_BALANCE__;
const $=id=>document.getElementById(id),esc=s=>String(s).replace(/[&<>'"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;',"'":'&#39;','"':'&quot;'}[c]));
const fmt=n=>Number.isFinite(n)?n.toLocaleString('ko-KR',{maximumFractionDigits:1}):'—',pct=n=>`${n>=0?'+':''}${(n*100).toFixed(1)}%`,sec=n=>`${fmt(n)}초`;
const shapes={single:'단일',splash:'범위',pulse:'주변 범위',beam:'관통',cross:'십자 관통',chain:'연쇄',bounce:'도탄',zone:'장판',cleave:'부채꼴'};
const STATE_NAMES={off:'조건 꺼짐',representative:'대표 조건',max:'최대 조건'};
const VERDICT={complete:'완전 상위호환',budget:'예산 우위'};
const comparison=new Map(data.comparisons.map(x=>[x.id,x])),index=withNames(verdictIndex(data),data);
const state={scenario:'representative'};

$('summary').innerHTML=`<span><b>${data.roster.total}</b>시험판 전체</span><span><b>${data.roster.expansion}</b>신규 동료</span><span><b>${Object.keys(data.conditions).length}</b>전용 조건 모델</span><span><b>${data.method.states.length}</b>조건 구간</span>`;
for(const x of [...new Set(data.rows.map(r=>r.hero.shape))])$('shape').insertAdjacentHTML('beforeend',`<option value="${x}">${shapes[x]||x}</option>`);
for(const x of [...new Set(data.rows.flatMap(r=>r.hero.skillTags))])$('skill').insertAdjacentHTML('beforeend',`<option>${esc(x)}</option>`);

// Findings come from the evidence itself. Danger items stay open; the rest fold so the cards stay reachable on a phone.
const allFindings=findings(data),findingHtml=x=>`<article class="finding" data-level="${x.level}"><b>${x.level} · ${esc(x.title)}</b><small>${esc(x.body)}</small></article>`;
const urgent=allFindings.filter(x=>x.level==='위험'),rest=allFindings.filter(x=>x.level!=='위험');
$('findings').innerHTML=`<div class="finding-grid">${urgent.map(findingHtml).join('')}</div>${rest.length?`<details class="more"><summary>주의·참고 ${rest.length}건 더 보기</summary><div class="finding-grid">${rest.map(findingHtml).join('')}</div></details>`:''}`;
$('method').innerHTML=`<p>${esc(data.method.dominance)}</p><ul>${data.method.limits.map(x=>`<li>${esc(x)}</li>`).join('')}</ul>`;

function peerHtml(title,peers,main){
  const list=peers.slice(0,6).map(p=>`<div class="peer"><b>${esc(p.name)} · ${p.rarity}${p.verdict?` <span class="verdict ${p.verdict}">${VERDICT[p.verdict]}</span>`:''}${p.valid?'':' <span class="verdict">판정 제외</span>'}</b>정규화 ${fmt(p.main)}${p.weaker?.length?`<br>이 동료가 열세: ${esc(p.weaker.join('·'))}`:''}${p.missing?.length?`<br>이 동료에게 없는 효과: ${esc(p.missing.join('·'))}`:''}</div>`).join('');
  return `<div><b>${title}</b><small class="own">이 동료 정규화 ${fmt(main)}</small>${list||'<small>비교 대상 없음</small>'}</div>`;
}
function eventText(e){
  if(!e)return '';
  if(e.kind==='kill')return e.hp?`처치 실측: 체력 ${fmt(e.hp)} 일반 적 ${e.kills}기 처치 · 미믹 추가 ${e.gold}G`:'처치 없음 · 미믹 추가 0G';
  if(e.kind==='sunBless')return `합성 실측 ${e.samples}회 중 태양의 축복 ${(e.rate*100).toFixed(1)}% 발동 · 발동 시 4인 팀 ${data.method.teamWindow}초 평균 ${pct(e.triggeredWindow)}${e.fired===null?` · 합성 1회 기대 팀 피해 ${fmt(e.teamExtra)}`:e.fired?' · 이 상태는 발동 후 측정':''}`;
  if(e.kind==='riposte')return `보스(${e.boss}) 기절 패턴 실행: 반격 ${e.ripostes}회 · 1회 피해 ${fmt(e.damagePerRiposte)} · 보스 기절 ${sec(e.bossStun)} · 자신 기절 ${sec(e.selfDisabled)}`;
  if(e.kind==='merge')return `합성 실행${e.merged?'':' 실패'}${e.damage?` · 파동 피해 ${fmt(e.damage)}`:''}${e.marked?` · 성광 ${e.marked}기`:''}${e.sunBless?' · 태양의 축복 발동':''}`;
  return '';
}
function axesHtml(h,m){
  const support=h.skillTags.includes('보조'),b=m.basicControl,s=m.skill.control,chips=[
    b.stun&&`평타 기절 ${sec(b.stun)}`,b.slow&&`평타 감속 ${sec(b.slow)}`,b.push&&`평타 밀침 ${fmt(b.push)}`,b.exposure&&`평타 노출 ${fmt(b.exposure)}`,
    s.stun&&`필살기 기절 ${sec(s.stun)}/100`,s.slow&&`필살기 감속 ${sec(s.slow)}/100`,s.push&&`필살기 밀침 ${fmt(s.push)}/100`,s.exposure&&`필살기 노출 ${fmt(s.exposure)}/100`,
    m.team.protection&&`기절 보호 ${sec(m.team.protection)}`,m.team.skillProtection&&`필살기 기절 보호 ${sec(m.team.skillProtection)}`,
    support?m.team.delay>=1&&`팀 효과 지연 ${sec(m.team.delay)}`:m.skill.delay>=1&&`필살기 피해 지연 ${sec(m.skill.delay)}`,m.skill.selfDisabled&&`자기 기절 ${sec(m.skill.selfDisabled)}`,m.economy.gold&&`골드 +${m.economy.gold}G`,
  ].filter(Boolean);
  return chips.length?`<div class="axes">${chips.map(x=>`<span class="tag">${esc(x)}</span>`).join('')}</div>`:'';
}
function card(row){
  const h=row.hero,modelled=!!row.measurements.off,key=modelled?state.scenario:'representative',m=row.measurements[key],off=row.measurements.off||m,c=comparison.get(h.id),risk=riskFor(row,index),condition=data.conditions[h.id];
  const delta=(a,b)=>modelled&&key!=='off'&&b?`<span class="delta">${pct(a/b-1)}</span>`:'';
  const t=m.team,place=t.placement>.001,burst=Math.abs(t.skillWindow)>.001;
  const teamText=place||burst?[place&&`배치 ${pct(t.placement)} · ${t.beneficiaries}명`,burst&&`필살기 ${pct(t.skillWindow)}`].filter(Boolean).join('<br>'):'없음';
  const same=condition?.same?.[key],event=eventText(m.event);
  const conditionHtml=condition?`<p class="condition"><b>${esc(condition.kind)} · ${esc(m.condition)}</b>${same?` <small>(${STATE_NAMES[same]}와 같은 조건)</small>`:''}<br>${esc(condition.note)}${event?`<br><span class="event">${esc(event)}</span>`:''}</p>`:'<p class="condition"><b>기존 동료 · 조건 모델 없음</b><br>대표 상태 하나만 측정합니다. 상태 선택과 무관합니다.</p>';
  return `<article class="card" data-id="${h.id}"><div class="card-head"><div><span class="badge">${h.rarity}</span><span class="badge">${shapes[h.shape]||h.shape}</span>${h.new?'<span class="badge new">신규</span>':''}<h2 style="color:${esc(h.color||'#fff')}">${esc(h.name)}</h2></div><div class="risk-box"><span class="risk ${risk.danger?'danger':''}">${risk.label}</span>${risk.detail.length?`<small>${esc(risk.detail.slice(0,4).join(' · '))}${risk.detail.length>4?` 외 ${risk.detail.length-4}`:''}</small>`:''}</div></div>
    <div>${h.skillTags.map(x=>`<span class="tag">${esc(x)}</span>`).join('')}</div>
    <div class="metrics"><div class="metric"><small>단일 DPS</small><b>${fmt(m.singleDps)}</b>${delta(m.singleDps,off.singleDps)}</div><div class="metric"><small>5기 DPS</small><b>${fmt(m.normalDps)}</b>${delta(m.normalDps,off.normalDps)}</div><div class="metric"><small>필살기/별빛100 (5기·단일)</small><b>${m.skill.ok?`${fmt(m.skill.value)} · ${fmt(m.skill.single)}`:'발동 불가'}</b></div><div class="metric"><small>팀 기여</small><b>${teamText}</b></div></div>
    ${axesHtml(h,m)}${conditionHtml}
    <p class="copy"><b>특성</b> ${esc(h.trait.text)}<br><b>${esc(h.skill.name)} · ${h.skill.cost}</b> ${esc(h.skill.text)}${h.skillUnmeasured?`<br><small class="warn">필살기 판정 제외: ${esc(h.skillUnmeasured)}</small>`:''}</p>
    <details><summary>동일 유형 근거 보기</summary><p class="copy">사거리 ${m.range} · 반경 ${fmt(m.radius)} · 평타 효과 ${esc([...h.traitUtility,...h.traitUnique].join('·')||'없음')} · 필살기 효과 ${esc([...h.skillUtility,...h.skillUnique].join('·')||'없음')}</p><div class="peers">${peerHtml('같은 평타',c.attackPeers,c.own.attackMain)}${peerHtml(`필살기 · ${c.primarySkill}`,c.skillPeers,c.own.skillMain)}</div><p class="copy">비교 대상은 이 동료의 대표 적 상태(${esc(c.environment.join('·')||'없음')})에서 다시 측정했습니다. 완전 상위호환은 조건 꺼짐과 디버프 7종 환경에서도 성립해야 합니다.</p></details>
  </article>`;
}
function render(){
  state.scenario=$('scenario').value;const q=$('search').value.trim();
  const rows=data.rows.filter(r=>(!$('newOnly').checked||r.hero.new)&&(!$('rarity').value||r.hero.rarity===$('rarity').value)&&(!$('shape').value||r.hero.shape===$('shape').value)&&(!$('skill').value||r.hero.skillTags.includes($('skill').value))&&(!$('risky').checked||riskFor(r,index).label!=='역할 분리')&&(!q||`${r.hero.name} ${r.hero.trait.text} ${r.hero.skill.text}`.includes(q)));
  $('status').textContent=`${rows.length}명 · ${$('scenario').selectedOptions[0].textContent} · ${data.method.seconds}초 / ${data.method.targets}표적 · 출처 ${data.source}`;
  $('cards').innerHTML=rows.map(card).join('')||'<p>조건에 맞는 동료가 없습니다.</p>';
}
document.querySelectorAll('.controls input,.controls select').forEach(el=>el.addEventListener(el.type==='search'?'input':'change',render));render();
