// Pure comparison and verdict rules shared by the evidence builder, the report and the browser page.
// No engine imports here: the page bundles this file.

// kind: damage/value are divided by the rarity budget, raw is compared as is, cost is "lower is better".
// slack: seconds a cost may differ before it counts (a 0.5 s burn tail is not a 5 s charge).
export const AXES=Object.freeze({
  attack:Object.freeze([
    {key:'singleDps',label:'단일 DPS',kind:'damage',main:true},
    {key:'normalDps',label:'5기 DPS',kind:'damage',main:true},
    {key:'range',label:'사거리',kind:'raw'},
    {key:'radius',label:'반경',kind:'raw'},
    {key:'basicStun',label:'평타 기절',kind:'value'},
    {key:'basicSlow',label:'평타 감속',kind:'value'},
    {key:'basicPush',label:'평타 밀침',kind:'value'},
    {key:'basicExposure',label:'평타 노출',kind:'value'},
    {key:'placement',label:'배치 지원',kind:'value'},
    {key:'protection',label:'기절 보호',kind:'value'},
    {key:'gold',label:'골드',kind:'value'},
  ]),
  skill:Object.freeze([
    {key:'skillDamage',label:'필살기 5기 피해',kind:'value',main:'damage'},
    {key:'skillSingle',label:'필살기 단일 피해',kind:'value',main:'damage'},
    {key:'skillTeam',label:'필살기 팀 피해',kind:'value',main:'team'},
    {key:'skillStun',label:'필살기 기절',kind:'value'},
    {key:'skillSlow',label:'필살기 감속',kind:'value'},
    {key:'skillPush',label:'필살기 밀침',kind:'value'},
    {key:'skillExposure',label:'필살기 노출',kind:'value'},
    {key:'skillProtection',label:'필살기 기절 보호',kind:'value'},
    {key:'skillDelay',label:'필살기 피해 지연',kind:'cost',slack:1},
    {key:'selfDisabled',label:'자기 기절',kind:'cost',slack:.25},
    {key:'teamDelay',label:'팀 효과 지연',kind:'cost',slack:1},
  ]),
});
export const EDGE=.05,TOLERANCE=.005;
const PRIMARY=['단일','범위','다중','전체','보조'];

export function attackAxes(personal,team,economy){
  return {singleDps:personal.singleDps,normalDps:personal.normalDps,range:personal.range,radius:personal.radius,basicStun:personal.basicControl.stun,basicSlow:personal.basicControl.slow,basicPush:personal.basicControl.push,basicExposure:personal.basicControl.exposure,placement:team.placement,protection:team.protection,gold:economy?.gold||0};
}
export function skillAxes(personal,team){
  return {skillDamage:personal.skill.value,skillSingle:personal.skill.single,skillExposure:personal.skill.control.exposure,skillTeam:team.skillTeamValue,skillStun:personal.skill.control.stun,skillSlow:personal.skill.control.slow,skillPush:personal.skill.control.push,skillProtection:team.skillProtection,skillDelay:personal.skill.delay,selfDisabled:personal.skill.selfDisabled,teamDelay:team.skillTeamValue>0?team.delay||0:0};
}
const clearlyAbove=(s,p)=>s>0&&s>p+EDGE*Math.abs(p)+1e-9;
// Weaker axes use raw values: a complete upgrade must not lose anything a player would actually see.
function weakerAxes(part,subject,peer){
  return AXES[part].filter(axis=>{
    const s=subject[axis.key],p=peer[axis.key];
    return axis.kind==='cost'?s>p+(axis.slack||0)+TOLERANCE*Math.abs(p)+1e-6:s<p-TOLERANCE*Math.abs(p)-1e-6;
  }).map(axis=>axis.label);
}
// complete: a main axis is clearly higher even after the rarity budget, and no raw axis or unique effect is lower.
// budget: the budget-normalised main axis wins but something else is weaker.
export function judge(part,subject,peer,{subjectBudget,peerBudget,subjectUtility,peerUtility,mainAxes}){
  const won=mainAxes.some(key=>clearlyAbove(subject[key]/subjectBudget,peer[key]/peerBudget));
  if(!won)return {verdict:null,weaker:[],missing:[]};
  const weaker=weakerAxes(part,subject,peer),missing=[...new Set(peerUtility.filter(t=>!subjectUtility.includes(t)))];
  return {verdict:weaker.length||missing.length?'budget':'complete',weaker,missing};
}

export function primarySkill(hero){return hero.skillTags.find(t=>PRIMARY.includes(t));}

export const FULL_LABEL='디버프 7종',OFF_LABEL='조건 꺼짐';
export function compareRow(row,rows,{budgets,environment,fullEnvironment,peerAt}){
  const h=row.hero,rep=row.measurements.representative,budget=budgets[h.rarity],primary=primarySkill(h);
  const subjectAttack=attackAxes(rep,rep.team,rep.economy),subjectSkill=skillAxes(rep,rep.team);
  // The same subject in an all-debuff environment, so status-conditional peers also get their condition.
  const fullSelf=peerAt(h.id,fullEnvironment),fullAttack=attackAxes(fullSelf,rep.team,rep.economy),fullSkill=skillAxes(fullSelf,rep.team);
  // And with its own condition off, so a conditional hero beating an unconditional one only when the
  // condition holds (the intended design) is not reported as a complete upgrade.
  const off=row.measurements.off||rep,offAttack=attackAxes(off,off.team,off.economy),offSkill=skillAxes(off,off.team);
  const skillMain=primary==='보조'?['skillTeam']:['skillDamage','skillSingle'];
  const subjectUtility=part=>part==='attack'?[...h.traitUtility,...h.traitUnique]:[...h.skillUtility,...h.skillUnique];
  const peerRow=(p,part)=>{
    const pr=p.measurements.representative,personal=peerAt(p.hero.id,environment),full=peerAt(p.hero.id,fullEnvironment),bare=peerAt(p.hero.id,[]),pb=budgets[p.hero.rarity];
    const make=m=>part==='attack'?attackAxes(m,pr.team,pr.economy):skillAxes(m,pr.team);
    const axes=make(personal),fullAxes=make(full),bareAxes=make(bare);
    const valid=part==='attack'||(rep.skill.ok&&fullSelf.skill.ok&&off.skill.ok&&personal.skill.ok&&full.skill.ok&&bare.skill.ok&&!h.skillUnmeasured&&!p.hero.skillUnmeasured);
    const utility=part==='attack'?[...p.hero.traitUtility,...p.hero.traitUnique]:[...p.hero.skillUtility,...p.hero.skillUnique];
    const options={subjectBudget:budget,peerBudget:pb,subjectUtility:subjectUtility(part),peerUtility:utility,mainAxes:part==='attack'?['singleDps','normalDps']:skillMain};
    let result={verdict:null,weaker:[],missing:[]};
    if(valid){
      const here=judge(part,part==='attack'?subjectAttack:subjectSkill,axes,options);
      const extra=here.verdict!=='complete'?[]:[[FULL_LABEL,part==='attack'?fullAttack:fullSkill,fullAxes],[OFF_LABEL,part==='attack'?offAttack:offSkill,bareAxes]].flatMap(([label,s,p])=>{
        const r=judge(part,s,p,options);return r.verdict==='complete'?[]:r.verdict?r.weaker.map(x=>`${x}(${label})`):[`주 축(${label})`];
      });
      result=here.verdict?{verdict:here.verdict==='complete'&&!extra.length?'complete':'budget',weaker:[...here.weaker,...extra],missing:here.missing}:here;
    }
    const main=part==='attack'?axes.normalDps/pb:axes[skillMain[0]]/pb;
    // Axes and utility are kept only where a verdict needs them as evidence; the rest is a ranking entry.
    return {id:p.hero.id,name:p.hero.name,rarity:p.hero.rarity,main,valid,...(result.verdict?{axes,utility,...result}:{verdict:null})};
  };
  const attackPeers=rows.filter(p=>p.hero.id!==h.id&&p.hero.shape===h.shape).map(p=>peerRow(p,'attack')).sort((a,b)=>b.main-a.main);
  const skillPeers=rows.filter(p=>p.hero.id!==h.id&&p.hero.skillTags.includes(primary)).map(p=>peerRow(p,'skill')).sort((a,b)=>b.main-a.main);
  const pick=(list,verdict)=>list.filter(p=>p.verdict===verdict).map(p=>p.id);
  return {id:h.id,environment,primarySkill:primary,skillMain:skillMain[0],skillMains:skillMain,own:{attack:subjectAttack,skill:subjectSkill,attackMain:subjectAttack.normalDps/budget,skillMain:subjectSkill[skillMain[0]]/budget,skillOk:rep.skill.ok&&!h.skillUnmeasured},
    attackPeers,skillPeers,attackDominates:pick(attackPeers,'complete'),skillDominates:pick(skillPeers,'complete'),attackBudget:pick(attackPeers,'budget'),skillBudget:pick(skillPeers,'budget')};
}

const RARITY_ORDER={C:0,R:1,SR:2,UR:3};
const skillText=(c,s,p)=>c.skillMain==='skillTeam'?`별빛 100당 팀 추가 피해 ${s.skillTeam.toFixed(1)} 대 ${p.skillTeam.toFixed(1)}`:`별빛 100당 5기 피해 ${s.skillDamage.toFixed(1)} 대 ${p.skillDamage.toFixed(1)}, 단일 피해 ${s.skillSingle.toFixed(1)} 대 ${p.skillSingle.toFixed(1)}`;
const PART_NAME={attack:'평타',skill:'필살기'};
export function verdictIndex(evidence){
  const rows=new Map(evidence.rows.map(r=>[r.hero.id,r])),index=new Map(evidence.rows.map(r=>[r.hero.id,{dominates:[],dominatedBy:[],budget:[],inversions:[]}]));
  for(const c of evidence.comparisons)for(const part of ['attack','skill'])for(const peer of c[`${part}Peers`]){
    if(peer.verdict==='complete'){index.get(c.id).dominates.push({id:peer.id,part});index.get(peer.id).dominatedBy.push({id:c.id,part});}
    if(peer.verdict==='budget'){
      const entry={id:peer.id,part,weaker:peer.weaker,missing:peer.missing};index.get(c.id).budget.push(entry);
      // A rarity inversion: the lower rarity is ahead on every raw main axis, not only after the budget.
      const subject=rows.get(c.id).hero,other=rows.get(peer.id).hero,mains=part==='attack'?['singleDps','normalDps']:c.skillMains;
      const raw=mains.every(k=>c.own[part][k]>=peer.axes[k]*(1-TOLERANCE))&&mains.some(k=>c.own[part][k]>peer.axes[k]*(1+EDGE));
      // Only within the same role: a peer with a utility or unique effect the subject lacks does another job.
      if(RARITY_ORDER[subject.rarity]<RARITY_ORDER[other.rarity]&&raw&&!peer.missing.length)index.get(c.id).inversions.push(entry);
    }
  }
  return index;
}
export function riskFor(row,index){
  const v=index.get(row.hero.id),name=id=>index.names?.get(id)||id;
  const up=v.dominates.map(x=>`${PART_NAME[x.part]} ⊇ ${name(x.id)}`),down=v.dominatedBy.map(x=>`${PART_NAME[x.part]} ⊆ ${name(x.id)}`);
  if(up.length||down.length)return {label:up.length&&down.length?'상위·하위호환 위험':up.length?'완전 상위호환 위험':'하위호환 위험',danger:true,detail:[...up,...down]};
  if(v.inversions.length)return {label:'등급 역전 검토',danger:false,detail:v.inversions.map(x=>`${PART_NAME[x.part]} > ${name(x.id)}`)};
  const m=row.measurements;
  if(row.hero.new&&m.off&&m.max&&(m.max.normalDps>m.off.normalDps*1.5||m.max.skill.value>Math.max(1,m.off.skill.value)*1.5))return {label:'조건 의존 큼',danger:false,detail:[]};
  return {label:'역할 분리',danger:false,detail:[]};
}
export function withNames(index,evidence){index.names=new Map(evidence.rows.map(r=>[r.hero.id,r.hero.name]));return index;}

// Findings are generated from the evidence: complete upgrades first, then rarity inversions, then support numbers.
export function findings(evidence){
  const index=withNames(verdictIndex(evidence),evidence),rows=new Map(evidence.rows.map(r=>[r.hero.id,r])),out=[],seen=new Set();
  const name=id=>rows.get(id).hero.name,cmp=new Map(evidence.comparisons.map(c=>[c.id,c]));
  const pct=n=>`${n>=0?'+':''}${(n*100).toFixed(1)}%`,num=n=>Number(n).toFixed(1);
  for(const c of evidence.comparisons)for(const part of ['attack','skill'])for(const peer of c[`${part}Peers`]){
    if(peer.verdict!=='complete'||!(rows.get(c.id).hero.new||rows.get(peer.id).hero.new))continue;
    const s=c.own[part],main=part==='attack'?`5기 DPS ${num(s.normalDps)} 대 ${num(peer.axes.normalDps)}, 단일 DPS ${num(s.singleDps)} 대 ${num(peer.axes.singleDps)}, 사거리 ${s.range} 대 ${peer.axes.range}, 반경 ${num(s.radius)} 대 ${num(peer.axes.radius)}`:skillText(c,s,peer.axes);
    out.push({level:'위험',ids:[c.id,peer.id],part,title:`${name(c.id)} ${PART_NAME[part]} ⊇ ${name(peer.id)}`,body:`${rows.get(c.id).hero.rarity}·${rows.get(peer.id).hero.rarity} 실제 수치의 모든 축이 같거나 높고 등급 예산을 맞춘 주 축도 앞서며, ${name(peer.id)}의 효용·고유 효과(${peer.utility.join('·')||'없음'})를 모두 가집니다. 조건 꺼짐·디버프 7종 환경에서도 같습니다. ${main}.`});
    seen.add(`${c.id}|${peer.id}|${part}`);
  }
  for(const c of evidence.comparisons){
    if(!rows.get(c.id).hero.new)continue;
    for(const inv of index.get(c.id).inversions){
      const peer=c[`${inv.part}Peers`].find(p=>p.id===inv.id),s=c.own[inv.part];
      const main=inv.part==='attack'?`단일 DPS ${num(s.singleDps)} 대 ${num(peer.axes.singleDps)}, 5기 DPS ${num(s.normalDps)} 대 ${num(peer.axes.normalDps)}`:skillText(c,s,peer.axes);
      out.push({level:'주의',ids:[c.id,inv.id],part:inv.part,title:`${name(c.id)} ${PART_NAME[inv.part]} > ${name(inv.id)} (등급 역전)`,body:`낮은 등급 ${rows.get(c.id).hero.rarity}가 ${rows.get(inv.id).hero.rarity}보다 실제 수치에서 앞섭니다. ${main}. 열세 축: ${[...inv.weaker,...inv.missing.map(t=>`효용 ${t}`)].join('·')}. 완전 상위호환은 아닙니다.`});
    }
  }
  for(const row of evidence.rows.filter(r=>r.hero.new&&r.hero.skillTags.includes('보조'))){
    // Team numbers do not depend on enemy statuses, so the peer's own representative team measurement is used.
    const c=cmp.get(row.hero.id),t=row.measurements.representative.team,teamOf=id=>rows.get(id).measurements.representative.team;
    const best=c.skillPeers.filter(p=>p.valid).sort((a,b)=>teamOf(b.id).skillTeamValue-teamOf(a.id).skillTeamValue)[0],peerTeam=best?teamOf(best.id):null;
    out.push({level:'참고',ids:[row.hero.id,best?.id].filter(Boolean),part:'skill',title:`${row.hero.name} 필살기 팀 효과`,body:`4인 표본 ${evidence.method.teamWindow}초 창 평균 ${pct(t.skillWindow)}, 최고 ${pct(t.skillPeak)}${t.delay?` (발동 ${num(t.delay)}초 뒤)`:''}, 별빛 100당 팀 추가 피해 ${num(t.skillTeamValue)}.${best?` 같은 보조 계열 최고는 ${best.name} ${pct(peerTeam.skillWindow)} · ${num(peerTeam.skillTeamValue)}.`:''}`});
  }
  return out;
}
