// A reasonable player model for balance simulations. This one plays like a
// careful person: it places by range and auras, compares summon and training per gold,
// times ultimates (triggers, boss, economy, setup combos, gauge overflow), dodges lit
// boss cells and cleans curses. It only uses the public run commands, never the RNG.
import {HERO,BLESSING} from './content.js';
import * as E from './combat/engine.js';

const L=E.PATH_LENGTH,CELLS=[...Array(25).keys()];
// Later path segments matter more: an enemy there is closer to leaking.
const SAMPLES=Array.from({length:120},(_,i)=>{const d=(i+.5)*L/120;return {...E.pathPoint(d),w:.6+.8*d/L};}),SAMPLE_W=SAMPLES.reduce((n,p)=>n+p.w,0);
const coverCache=new Map();
function coverage(id,cell,h=HERO[id]){
  const key=id+':'+h.shape+':'+h.range+':'+h.radius+':'+cell;let v=coverCache.get(key);if(v!==undefined)return v;
  const at=E.cellPoint(cell);
  if(id==='flame_sage')v=1;
  else{let w=0;for(const p of SAMPLES){const dx=p.x-at.x,dy=p.y-at.y;if(Math.hypot(dx,dy)>h.range)continue;if(h.shape==='cross'&&Math.abs(dx)>h.radius/2&&Math.abs(dy)>h.radius/2)continue;w+=p.w;}v=w/SAMPLE_W;}
  coverCache.set(key,v);return v;
}
// Average enemies one attack reaches, by attack shape.
const aoe=h=>({single:1,beam:1.5,cleave:1.9,pulse:2.4,chain:h.trait.type==='chain'?2.2:1.8,cross:1.6}[h.shape]??(h.shape==='zone'?1+h.radius/45:h.shape==='splash'?1+h.radius/70:1));
// Control and team amplification are not in raw damage.
const ROLE={snow_rabbit:1.9,time_ruler:1.6,frost_witch:1.4,galaxy_whale:1.35,phantom:1.3,guardian:1.3,great_detective:1.5,storm_sage:1.1,avalanche_maid:1.1,aurora:1.1,underdog:1,toffee_apple:1,joker:1,sunflower:1,antropy:1,cure_master:1,ash:1,venom:1};

function unitValue(s,u,i){
  if(!u||u.cursed)return 0;
  const h=E.unitHero(s,u),st=E.combatStats(s,u,i),crit=E.unitCrit(s,u,i);let v=st.damage/st.interval*aoe(h)*coverage(u.hero,i,h)*(ROLE[u.hero]||1)*(crit?1+crit.chance*(crit.damage-1):1);
  if(E.miracleForm(u)==='abyss_wing')v*=1.4; // control and accumulated poison are outside the direct-hit estimate
  const aura=new Set(['siren','ancient_dragon','harmonious']);
  if(u.hero==='behemoth'&&E.neighbors(i).some(n=>{const a=s.board[n];return a&&!a.cursed&&aura.has(a.hero);}))v*=1.12;
  if(aura.has(u.hero)&&E.neighbors(i).some(n=>s.board[n]?.hero==='behemoth'&&!s.board[n].cursed))v*=1.08;
  if(u.hero==='time_magician'){ // every third attack lets each neighbour fire once more at 60%
    for(const n of E.neighbors(i)){const a=s.board[n];if(!a||a.cursed)continue;const ns=E.combatStats(s,a,n);v+=ns.damage*.6*E.rankSupport(u.rank)/(3*st.interval)*aoe(HERO[a.hero])*coverage(a.hero,n);}
  }
  return v;
}
function affected(s,cells){
  const set=new Set();for(const c of cells){set.add(c);for(const n of E.neighbors(c))set.add(n);}
  for(const c of [...set])if(s.board[c]?.hero==='harmonious')for(const n of E.neighbors(c))set.add(n);
  const heroes=new Set([...set].map(c=>s.board[c]?.hero).filter(Boolean));
  for(const id of ['lightning_sage','aurora','cinderella','night_rabbit'])if(heroes.has(id)||id==='night_rabbit'&&[...heroes].some(h=>h.endsWith('_rabbit')))CELLS.forEach(c=>{if(s.board[c]?.hero===id||id==='night_rabbit'&&s.board[c]?.hero==='night_rabbit')set.add(c);});
  return [...set];
}
const valueAt=(s,cells)=>cells.reduce((n,c)=>n+unitValue(s,s.board[c],c),0);
export function boardValue(s){return valueAt(s,CELLS);}
// Value change of a temporary board edit, restored before returning.
function delta(s,cells,apply,revert){
  const before=affected(s,cells);apply();const after=affected(s,cells);revert();
  const all=[...new Set([...before,...after])],v0=valueAt(s,all);apply();const v1=valueAt(s,all);revert();return v1-v0;
}
const tempUnit=(s,hero,rank)=>({uid:-1,hero,rank,cooldown:0,windup:0,target:null,attacks:0,pose:0,born:s.time,birthWave:s.wave,harvest:12,disabled:0,facing:'down',aim:0,idleFor:0,priority:'first'});
function placeDelta(s,unit,cell){return delta(s,[cell],()=>{s.board[cell]=unit;},()=>{s.board[cell]=null;});}
function swapDelta(s,a,b){const sw=()=>{const t=s.board[a];s.board[a]=s.board[b];s.board[b]=t;};return delta(s,[a,b],sw,sw);}

const memory=new WeakMap();
function mem(s){let m=memory.get(s);if(!m){m={dps:0,lastDamage:s.stats.damage,lastTime:s.time,nextOpt:0,sig:'',scale:0};memory.set(s,m);}return m;}
const alive=s=>s.enemies.filter(e=>e.hp>0);
const timeLeft=s=>s.mode==='main'?Math.max(20,(6-s.wave+(['reward','intermission'].includes(s.phase)?0:.5))*50):150;
const remainingFight=(s,dps)=>(alive(s).reduce((n,e)=>n+e.hp+(e.shield||0),0)+s.queue.reduce((n,q)=>n+q.hp,0))/Math.max(1,dps);
// Forecast the new placement-independent buff after the channel, including
// the ultimate-family maximum already active then and the caster's lost attacks.
export function victoriaChargeValue(s,u,remaining,damageScale=1){
  const delay=E.VICTORIA_CHARGE,window=Math.max(0,remaining-delay);if(!u||window<=0)return 0;
  const future={...s,buffs:Object.fromEntries(Object.entries(s.buffs).map(([k,v])=>[k,Math.max(0,v-delay)])),buffScale:{...s.buffScale},buffSpotlight:{...s.buffSpotlight}};
  const before=boardValue(future),duration=E.skillDuration(s,E.ULT_BUFF.victoriaMiracle.seconds*E.special(s,'victoria'),'victoriaMiracle');
  const target=E.has(s,'spotlight')?future.board.reduce((best,ally,index)=>{if(!ally)return best;const damage=E.combatStats(future,ally,index).damage;return !best||damage>best.damage?{ally,damage}:best;},null)?.ally:null;
  future.buffs.victoriaMiracle=duration;future.buffScale.victoriaMiracle=E.rankControl(u.rank);
  if(target)future.buffSpotlight.victoriaMiracle=target.uid;else delete future.buffSpotlight.victoriaMiracle;
  const gain=Math.max(0,boardValue(future)-before)*Math.min(duration,window)*damageScale;
  const lost=unitValue(s,u,s.board.indexOf(u))*Math.min(delay,remaining)*damageScale;
  return Math.max(0,gain-lost);
}
// An immune unit already standing on a lit cell is safe, so it is not a dodge candidate and adds no blocked value.
// The cell itself stays dangerous: empty lit cells, and anywhere an immune unit now stands, are not places to step onto.
const litPatterns=['seal','storm','stun1','judgement','thunder'];
const telegraphCells=s=>s.telegraph&&litPatterns.includes(s.telegraph.pattern)?s.telegraph.cells:[];
const dangerCells=s=>new Set(telegraphCells(s));
// Removal (judgement) is not a debuff: only invincibility keeps a unit safe from it.
const safeFrom=(s,c)=>s.telegraph?.pattern==='judgement'?E.invincible(s,c):E.immune(s,c);
const litCells=s=>new Set(telegraphCells(s).filter(c=>!(s.board[c]&&safeFrom(s,c))));

// Damage-equivalent of one gold: a fresh summon's value over the rest of the stage, per gold.
function goldValue(s,m){const cost=Math.max(8,E.summonCost(s)||10);return summonValue(s)*m.scale*timeLeft(s)/cost;}
function bestCell(s,unit,exclude=new Set()){let best=-1,bv=-Infinity;for(const c of CELLS){if(s.board[c]||exclude.has(c)||E.closedCell(s,c))continue;const v=placeDelta(s,unit,c);if(v>bv){bv=v;best=c;}}return {cell:best,value:bv};}
function summonValue(s){
  const m=mem(s),key=s.board.map(u=>u?u.uid+':'+u.rank+':'+(u.form||''):'').join(',')+'|'+s.deck.map(id=>s.upgrades[id]).join()+'|'+s.wave+'|'+Object.keys(s.buffs).filter(k=>s.buffs[k]>0).join()+'|'+(s.mimicTreasure||0);
  if(m.svKey===key)return m.sv;
  const free=CELLS.filter(c=>!s.board[c]&&!E.closedCell(s,c));m.svKey=key;
  const units=s.board.filter(Boolean).length;
  const per=id=>{const v=Math.max(0,bestCell(s,tempUnit(s,id,1)).value),partner=s.board.some(u=>u&&!u.cursed&&u.rank===1&&(u.hero===id||u.hero==='rumi'||id==='rumi'));return v*(partner?1.6:1);};
  return m.sv=free.length?s.deck.reduce((n,id)=>n+per(id),0)/s.deck.length*(units<10?1.3:1):0;
}
function dividendValue(s,m,delta,goldDamageValue){
  const waves=Math.max(0,E.lastWave(s)-s.wave)+(s.phase==='combat'?1:0);
  return delta*waves*goldDamageValue/Math.max(1e-9,m.scale)/Math.max(1,timeLeft(s));
}
function trainValue(s,m,id){
  if(s.upgrades[id]>=E.trainCap(s))return 0;const cells=CELLS.filter(c=>s.board[c]?.hero===id);if(!cells.length)return 0;
  const all=affected(s,cells),v0=valueAt(s,all),before=id==='queen'?E.dividend(s):0;
  s.upgrades[id]++;const v1=valueAt(s,all),after=id==='queen'?E.dividend(s):0;s.upgrades[id]--;
  return v1-v0+(after>before?dividendValue(s,m,after-before,goldValue(s,m)):0);
}

// ── Ultimate values, in damage units (team damage per second times seconds, or direct damage).
function ultValue(s,m,id,gv){
  const h=HERO[id],u=E.bestUnit(s,id);if(!u)return -Infinity;
  const type=h.skill.type,P=E.combatStats(s,u).damage,list=alive(s),dps=Math.max(1,m.dps),rem=remainingFight(s,dps),cap=E.gaugeCap(s);
  const taken=e=>1+(e.takenBonus||0)+(e.boss&&HERO[id].bossDamage?HERO[id].bossDamage-1:0);
  const hit=(f,e)=>Math.min(f*P*taken(e),e.hp+(e.shield||0));
  const strike=f=>list.reduce((n,e)=>n+hit(f,e),0);
  const health=s.health,danger=list.filter(e=>e.progress>L*(e.boss?.5:.62)),urgency=1+Math.max(0,14-health)/6;
  const control=sec=>danger.reduce((n,e)=>n+Math.min(e.hp,dps*sec*(e.progress/L)),0)*urgency+dps*sec*.15*Math.min(1,list.length/4);
  const fam=(key,family,x)=>{ // gain of an ultimate-family buff given what is already active
    const cur=family==='power'?Math.max(s.buffs.awaken>0?E.ULT_BUFF.awaken.power:0,s.buffs.radiance>0?E.ULT_BUFF.radiance.power:0,s.buffs.harmony>0?E.ULT_BUFF.harmony.power:0)
      :Math.max(s.buffs.haste>0?E.ULT_BUFF.haste.speed:0,s.buffs.march>0?E.ULT_BUFF.march.speed:0,s.buffs.festive>0?E.ULT_BUFF.festive.speed:0,s.buffs.harmony>0?E.ULT_BUFF.harmony.speed:0);
    return (1+Math.max(x,cur))/(1+cur)-1;};
  const buff=(gain,sec)=>dps*gain*Math.min(sec,rem);
  const scale=E.rankControl(u.rank),boss=list.find(e=>e.boss),strongest=list.reduce((a,b)=>!a||b.maxHp>a.maxHp?b:a,null);
  const thunderCancel=()=>s.telegraph?.pattern==='thunder'&&list.some(e=>e.judging)?[...litCells(s)].reduce((n,c)=>n+(s.board[c]?unitValue(s,s.board[c],c):0),0)*m.scale*4:0;
  // A big damage ultimate that could follow a setup (exposure, mirror) right after.
  const follow=()=>Math.max(0,...s.deck.filter(o=>o!==id&&E.bestUnit(s,o)&&s.gauge-E.skillCost(s,id)>=E.skillCost(s,o)&&s.gold>=E.skillGoldCost(o)&&!['expose','mirror'].includes(HERO[o].skill.type)).map(o=>{const t=HERO[o].skill.type;return ['deathhand','royal','execute','fortune','inferno','combust','thunder','ice_court','dragon','crush','flurry','singularity','vortex','glassfall','goddess','trauma','nightmare','dividend','starfall'].includes(t)?ultValue(s,m,o,gv)*.6:0;}));
  switch(type){
    case 'miracle_proof':return victoriaChargeValue(s,u,rem,m.scale);
    case 'ultimate_breath':{
      if(rem<E.GOLD_DRAGON.charge+E.GOLD_DRAGON.flight)return 0;
      const pack=E.goldBreathTargets(s).targets;if(!pack.length)return 0;
      const factor=E.goldBreathPower(s,u)/Math.max(1e-9,P)*E.GOLD_DRAGON.factor;
      return Math.max(0,pack.reduce((n,e)=>n+hit(factor,e),0)-unitValue(s,u,s.board.indexOf(u))*m.scale*E.GOLD_DRAGON.charge);
    }
    case 'deathhand':return E.deathhandTargets(s).targets.reduce((n,e)=>n+hit(E.deathhandFactor(s,e),e),0);
    case 'miracle_eclose':{
      const pending=E.pendingMiracles(s);if(!pending.length)return 0;
      const before=boardValue(s),saved=pending.map(a=>a.form);let projected=0;
      try{for(let sample=0;sample<4;sample++){pending.forEach((a,i)=>{a.form=(i+sample)%4<2?'miracle_wing':'abyss_wing';});projected+=boardValue(s)/4;}}
      finally{pending.forEach((a,i)=>{a.form=saved[i];});}
      return Math.max(0,projected-before)*m.scale*Math.min(30,Math.max(8,rem),timeLeft(s));
    }
    case 'echo':return E.rumiDream(s,u)?strike(E.RUMI_DREAM.phases.reduce((n,p)=>n+p.factor,0)):buff(E.ULT_BUFF.echo.ratio*scale,E.ULT_BUFF.echo.seconds);
    case 'haste':return buff(fam('haste','speed',E.ULT_BUFF.haste.speed*scale),E.ULT_BUFF.haste.seconds);
    case 'march':return buff(fam('march','speed',E.ULT_BUFF.march.speed*scale),E.ULT_BUFF.march.seconds)+dps*.04*Math.min(8,rem);
    case 'awaken':return buff(fam('awaken','power',E.ULT_BUFF.awaken.power*scale),E.ULT_BUFF.awaken.seconds);
    case 'harmony':{const p=fam('harmony','power',E.ULT_BUFF.harmony.power),q=fam('harmony','speed',E.ULT_BUFF.harmony.speed);return buff((1+p)*(1+q)-1,E.ULT_BUFF.harmony.seconds);}
    case 'goddess':{const freed=CELLS.reduce((n,c)=>{const a=s.board[c];return n+(a&&(a.cursed||a.disabled>0)?unitValue(s,{...a,cursed:false},c)*m.scale*Math.min(8,a.cursed?rem:a.disabled):0);},0);
      return strike(5)+buff(fam('radiance','power',E.ULT_BUFF.radiance.power*scale),E.ULT_BUFF.radiance.seconds)+freed;}
    case 'trauma':{const mags=CELLS.filter(c=>s.board[c]?.hero==='time_magician');return strike(4)+mags.reduce((n,c)=>n+unitValue(s,s.board[c],c)*m.scale*(2.1*1.35-1)*Math.min(10,rem),0);}
    case 'glassfall':{const top=E.topCinderella(s),i=top?s.board.indexOf(top):-1;return strike(E.CINDERELLA.ult)+(top?unitValue(s,top,i)*m.scale*1.9*Math.min(10,rem):0);}
    case 'gift':return (summonValue(s)*m.scale*timeLeft(s))+buff(fam('festive','speed',E.ULT_BUFF.festive.speed*scale),E.ULT_BUFF.festive.seconds);
    case 'dividend':return strike(4)+(E.QUEEN_TAX+(s.edictWave!==s.wave?E.waveIncome(s.wave)*.5:0))*gv;
    case 'treasure_bite':{
      // Casting resets the stacks. Waiting is worth the convex gold curve g(n)=(15+training)·n·(1.2+.2n): casting now and again
      // at the end of the run earns g(n)+g(r), one late cast earns g(n+r), so the cost of casting early is .4·(15+training)·n·r gold.
      // The stacks' attack power (+10% each) is also lost for the stretch they take to regrow.
      const {factor,gold,stacks}=E.resolvedUltimate(s,u),R=E.EXPANSION_RULES.mimic;
      const later=Math.max(0,E.lastWave(s)-s.wave),waitGold=.4*(15+(s.upgrades[id]||0))*stacks*later;
      const bonus=stacks*R.powerPerStack,lostPower=unitValue(s,u,s.board.indexOf(u))*m.scale*bonus/(1+bonus)*(rem+.5*Math.min(timeLeft(s),later*50));
      return strike(factor)+(gold-waitGold)*gv-lostPower;
    }
    case 'skull_breath':{
      // 17x on the densest crowd, paid for by every ally's ultimates being silenced for ten seconds (basic attacks go on):
      // the ultimates that could be cast right now are the ones that wait, the rest are only delayed.
      const fx=E.resolvedUltimate(s,u),crowd=E.areaTargets(s,fx.radius).targets,left=s.gauge-E.skillCost(s,id);
      const delayed=s.deck.filter(o=>o!==id&&E.bestUnit(s,o)).reduce((n,o)=>{
        const v=ultValue(s,m,o,gv),ready=left>=E.skillCost(s,o)&&s.gold>=E.skillGoldCost(o);
        return n+(Number.isFinite(v)&&v>0?v*(ready?.5:.15):0);},0);
      return crowd.reduce((n,e)=>n+hit(fx.factor,e),0)-delayed;
    }
    case 'tempest_claw':{
      // All enemies, doubled while the gale blows; the gale itself adds team crit chance, counted only for the seconds it extends.
      const fx=E.resolvedUltimate(s,u),windy=s.buffs.gale>0,crit=E.unitCrit(s,u,s.board.indexOf(u)),sec=Math.max(0,fx.seconds-(windy?s.buffs.gale:0));
      return strike(windy?fx.boostFactor:fx.factor)+buff(E.EXPANSION_RULES.sylphid.galeChance*((crit?.damage??2)-1),sec);
    }
    case 'experiment':{
      // Dense-crowd hit, poison (.1·attack per stack per second) on the survivors, and exposure weighted by the crowd's share of enemy health.
      const fx=E.resolvedUltimate(s,u),crowd=E.areaTargets(s,fx.radius).targets,total=list.reduce((n,e)=>n+e.hp,0)||1;
      const poison=crowd.reduce((n,e)=>n+Math.min(Math.max(0,e.hp+(e.shield||0)-hit(fx.factor,e)),fx.poison*P*.1*fx.poisonSeconds),0);
      return crowd.reduce((n,e)=>n+hit(fx.factor,e),0)+poison+buff(fx.exposure,fx.seconds)*crowd.reduce((n,e)=>n+e.hp,0)/total;
    }
    case 'marshmallow_bomb':{
      // Dense-crowd hit and a long slow; the slow counts as stopping that share of the enemies for slow·seconds.
      const fx=E.resolvedUltimate(s,u),crowd=E.areaTargets(s,fx.radius).targets;
      return crowd.reduce((n,e)=>n+hit(fx.factor,e),0)+control(fx.slow*fx.slowSeconds)*(list.length?crowd.length/list.length:0);
    }
    case 'fortune':return strike(E.fortuneFactor(s.gold-E.skillGoldCost(id),s.upgrades[id]||0))-E.skillGoldCost(id)*gv;
    case 'expose':{const ex=E.detectiveExposure(s,u),lasting=list.reduce((n,e)=>n+e.hp,0)>dps*4;return strike(3)+(lasting?dps*ex*Math.min(10,rem):0)+follow()*ex;}
    case 'mirror':{if(!strongest)return 0;const share=strongest.boss?.75:1/Math.max(1,list.length);return Math.min(strongest.hp,12*P+E.mirrorRatio(s,u)*(dps*5*share+follow()*share));}
    case 'royal':return strongest?hit(24*(strongest.burnTime>0||strongest.divine>=3&&strongest.divineTime>0?2:1),strongest):0;
    case 'starfall':return s.gauge>=cap-2&&strongest?hit(E.STARFALL_FACTOR*s.gauge,strongest):0;
    case 'execute':{const order=[...list].sort((a,b)=>Number(!!b.boss)-Number(!!a.boss)||b.maxHp-a.maxHp).slice(0,5);return order.reduce((n,e)=>n+hit(e.hp/e.maxHp<=E.executeThreshold(e,s)?30:16,e),0);}
    case 'inferno':return strike(7*(E.coreCrisis(s)?2:1))+strike(.6)*1.5;
    case 'combust':return list.reduce((n,e)=>n+hit(e.burnTime>0?10:4,e),0)+strike(.6)*1.5;
    case 'plague':return strike(3)+list.reduce((n,e)=>n+Math.min(e.hp,8*P*.1*12),0);
    case 'thunder':return strike(E.THUNDER_FACTOR)+control(1.2*scale)+thunderCancel();
    case 'ice_court':{const have=list.reduce((n,e)=>Math.max(n,e.takenBonus||0),0),seconds=E.winterDuration(s,u);return strike(9)+control(E.WINTER_COURT.slow*scale*seconds)+buff(Math.max(0,E.WINTER_EXPOSURE-have),seconds);}
    // The shared sunlight stack is worth saving: below two stacks the burst is not worth the starlight, at two only a
    // crisis (the danger rule above) pays for it, at three it is a full 11x. Casting also drops the wider burst.
    case 'solarflare':{
      const n=Math.min(E.SUNFLOWER.max,s.sunlight||0);if(n<2)return 0;
      const i=s.board.indexOf(u),lost=(i>=0?unitValue(s,u,i):0)*m.scale*Math.min(rem,24)*.1*n;
      return Math.max(0,strike(E.SUNFLOWER.base+E.SUNFLOWER.per*n)*(n>=3?1:.6)-lost);
    }
    case 'roulette':return strike((E.jokerReady(s)||E.jokerChaos(s))?E.JOKER.chaosRoulette:E.JOKER.roulette);
    case 'bigshow':return Math.max(0,strike(E.UNDERDOG.factor)-dps*E.UNDERDOG.stun);
    case 'applebomb':{
      if((s.bombs||[]).length>=E.APPLEBOMB.max||!list.length)return 0;
      let sum=0;
      for(const e of list){
        const p=E.pathPoint(e.progress);
        sum+=list.reduce((n,t)=>{const q=E.pathPoint(t.progress);return n+(Math.hypot(q.x-p.x,q.y-p.y)<=E.APPLEBOMB.radius?hit(E.APPLEBOMB.factor,t):0);},0);
      }
      // The apple waits on the road, so its value is discounted as before (x0.75).
      return sum/list.length*.75-unitValue(s,u,s.board.indexOf(u))*m.scale*E.APPLEBOMB.stun;
    }
    case 'requiem':{
      const marked=list.filter(e=>(e.statusEffects||[]).some(x=>x&&x.until-s.time>1e-9)||(e.slowEffects||[]).some(x=>x&&x.until-s.time>1e-9)).length;
      return Math.max(0,strike(E.REQUIEM.factor)-Math.min(dps*1.2,dps*.12*marked));
    }
    case 'lemonade':{
      const blocked=litCells(s).size&&['seal','storm','stun1','thunder','judgement'].includes(s.telegraph?.pattern)?[...litCells(s)].reduce((n,c)=>n+(s.board[c]&&!safeFrom(s,c)?unitValue(s,s.board[c],c):0),0)*m.scale*4:0;
      const freed=CELLS.reduce((n,c)=>{const a=s.board[c];return n+(a&&(a.cursed||a.disabled>0)?unitValue(s,{...a,cursed:false},c)*m.scale*Math.min(8,a.cursed?rem:a.disabled):0);},0);
      return blocked+freed;
    }
    // A one- or two-enemy pack is not worth deleting an ally, unless a boss is standing in it.
    case 'armageddon':{
      const best=E.areaTargets(s,E.ARMAGEDDON.radius).targets;
      if(best.length<3&&!best.some(e=>e.boss))return 0;
      const vic=CELLS.map(i=>s.board[i]&&s.board[i].uid!==u.uid?{i,ally:s.board[i]}:null).filter(Boolean).sort((a,b)=>a.ally.rank-b.ally.rank||a.ally.uid-b.ally.uid)[0];
      const lost=vic&&!E.invincible(s,vic.i)?unitValue(s,vic.ally,vic.i)*m.scale*Math.min(24,rem)*.15:0;
      return best.reduce((n,e)=>n+hit(E.ARMAGEDDON.factor,e),0)-lost;
    }
    case 'venomplague':return strike(E.VENOM_PLAGUE.factor)+list.reduce((n,e)=>{const st=E.statusState(s,e);return n+Math.min(e.hp,((e.burn||0)+st.poisonDps)*E.VENOM_PLAGUE.seconds*E.VENOM_PLAGUE.amp);},0);
    case 'crush':{if(!list.length)return 0;let sum=0;for(const e of list){const p=E.pathPoint(e.progress);sum+=list.reduce((n,t)=>{const q=E.pathPoint(t.progress);return n+(Math.hypot(q.x-p.x,q.y-p.y)<=E.crushRadius(s)?hit(E.CRUSH.factor,t):0);},0);}return sum/list.length*E.CRUSH.hits;}
    case 'freeze':return strike(3)+control(E.SNOW_RABBIT.freeze*scale+E.SNOW_RABBIT.skillSlow*scale*E.SNOW_RABBIT.seconds)+thunderCancel();
    case 'avalanche':return list.reduce((n,e)=>n+hit(e.controlTime>0?12:4,e),0)+control(2);
    case 'dragon':return E.areaTargets(s,180).targets.reduce((n,e)=>n+hit(14,e)+hit(.6*5*.5,e),0);
    case 'flurry':return [...list].sort((a,b)=>b.progress-a.progress).slice(0,9+2*new Set(s.board.filter(a=>a&&a.hero!=='night_rabbit'&&a.hero.endsWith('_rabbit')).map(a=>a.hero)).size).reduce((n,e)=>n+hit(9,e),0);
    case 'vortex':return strike(5)+control(1.5*scale+2.4)*1.2+thunderCancel();
    case 'singularity':return list.reduce((n,e)=>n+hit(E.WHALE.factor*(1+E.WHALE.perMark*(e.divine||0)),e),0)+control(1)+thunderCancel();
    case 'quake':return strike(E.QUAKE_FACTOR)+control(2.5*scale)+thunderCancel();
    case 'nightmare':return strike(4)+control(2)+dps*.25*Math.min(6,rem)*.6;
    case 'rewind':return strike(3)+control(6)+thunderCancel();
    default:return strike(3);
  }
}
function pickUltimate(s,m){
  if(s.phase!=='combat')return null;const list=alive(s);if(!list.length)return null;
  const gv=goldValue(s,m),cap=E.gaugeCap(s),dps=Math.max(1,m.dps);
  const ready=s.deck.filter(id=>E.bestUnit(s,id)&&s.gauge>=E.skillCost(s,id)&&s.gold>=E.skillGoldCost(id)&&!E.castLock(s,id));if(!ready.length)return null;
  const options=ready.map(id=>({id,value:ultValue(s,m,id,gv),cost:HERO[id].skill.type==='starfall'?s.gauge:E.skillCost(s,id)})).filter(o=>o.value>0);
  if(!options.length)return null;
  const byRate=[...options].sort((a,b)=>b.value/b.cost-a.value/a.cost),byValue=[...options].sort((a,b)=>b.value-a.value);
  const boss=list.some(e=>e.boss),bossWave=boss||s.queue.some(q=>q.kind==='boss'),nextBoss=s.mode==='main'&&(s.wave+1)%3===0;
  const danger=list.some(e=>e.progress>L*(e.boss?.55:.72));
  // Love Iris drains a full gauge: spend it before the lit test resolves.
  if(s.telegraph?.pattern==='starlust'&&s.gauge>=cap-1)return byValue[0].id;
  if(danger&&byValue[0].value>=dps*1.5)return byValue[0].id;
  if(s.gauge>=cap-8)return byValue[0].id;
  // Early waves: economy ultimates compound.
  if(s.mode!=='monthly'&&s.wave<=2&&!bossWave){const eco=options.find(o=>['dividend','gift'].includes(HERO[o.id].skill.type));if(eco)return eco.id;}
  if(boss)return byRate[0].value>=dps*2.5?byRate[0].id:null;
  if(bossWave||nextBoss)return null; // keep the gauge for the boss
  return s.gauge>=cap*.8&&byRate[0].value>=dps*4?byRate[0].id:null;
}

function chooseBlessing(s,m){
  const gv=goldValue(s,m),dps=Math.max(1,m.dps),T=timeLeft(s),nextBoss=(s.wave+1)%3===0;
  const score={arrival:summonValue(s)*2.35*m.scale*T,surge:dps*.25*50*(nextBoss?1.6:1),training:30*gv*Math.max(0,6-s.wave)/3,oath:dps*.06*T,purse:35*gv,
    mend:dps*(s.health<14?3*(1+(14-s.health)/4):.4)*3+dps*20*.06};
  return [...s.reward].sort((a,b)=>(score[b]||0)-(score[a]||0))[0];
}

function dodge(s,m,allowSwap=true){
  if(E.moveWait(s)>0)return false;
  const danger=dangerCells(s);if(!danger.size)return false;
  const lit=litCells(s);
  // A person moves the key units out, not the whole board: two per stun, every unit for the judgement.
  const key=s.telegraph.uid+":"+s.telegraph.ends.toFixed(2);if(m.dodgeKey!==key){m.dodgeKey=key;m.dodged=0;}
  if(s.telegraph.pattern!=="judgement"&&m.dodged>=2)return false;
  const judgement=s.telegraph.pattern==='judgement',units=[...lit].filter(c=>s.board[c]&&!s.board[c].cursed&&!safeFrom(s,c)).sort((a,b)=>unitValue(s,s.board[b],b)-unitValue(s,s.board[a],a));
  for(const c of units){
    const u=s.board[c];s.board[c]=null;const free=bestCell(s,u,danger);s.board[c]=u;
    if(free.cell>=0){E.move(s,c,free.cell);m.dodged++;return true;}
    // No safe empty cell: swap with the weakest unit outside the light.
    const weak=allowSwap?CELLS.filter(i=>!danger.has(i)&&!E.closedCell(s,i)&&s.board[i]&&!E.charging(s,s.board[i])).sort((a,b)=>unitValue(s,s.board[a],a)-unitValue(s,s.board[b],b))[0]:undefined;
    if(weak!==undefined&&unitValue(s,s.board[weak],weak)<unitValue(s,u,c)*.6){E.move(s,c,weak);m.dodged++;return true;}
  }
  return false;
}
// Retained for the frozen previous-helper benchmark only.
export const dodgeLit=s=>dodge(s,mem(s),false);
function helperMemory(s){const m=mem(s),bv=boardValue(s);if(!m.scale)m.scale=.6;m.dps=Math.max(m.dps||0,bv*m.scale*.7);return m;}
export const chooseBlessingFor=s=>chooseBlessing(s,helperMemory(s));
export const pickUltimateFor=s=>pickUltimate(s,helperMemory(s));
// The value the smart auto gives one ultimate right now, in damage units (used by the tests).
export const ultimateValueFor=(s,id)=>{const m=helperMemory(s);return ultValue(s,m,id,goldValue(s,m));};
function bestMerge(s,m,gv){
  let best=null;const cells=CELLS.filter(c=>s.board[c]);
  for(let x=0;x<cells.length;x++)for(let y=0;y<cells.length;y++){
    const a=cells[x],b=cells[y];if(a===b||!E.canMerge(s.board[a],s.board[b],s))continue;
    const A=s.board[a],B=s.board[b],hero=B.hero==='rumi'?A.hero:B.hero,rank=B.rank+1;
    const queenMerge=hero==='queen',before=queenMerge?E.dividend(s):0;
    let after=0;
    const d=delta(s,[a,b],()=>{
      s.board[b]={...tempUnit(s,hero,rank),...(hero==='miracle_larva'?{form:'miracle_cocoon'}:{}),priority:B.priority};s.board[a]=null;
      if(queenMerge)after=E.dividend(s);
    },()=>{s.board[a]=A;s.board[b]=B;});
    let v=d+12*Math.max(1,m.dps)*.06/Math.max(1e-9,m.scale);
    if(queenMerge)v+=dividendValue(s,m,after-before,gv);
    if(HERO[hero].trait.type==='sacrifice')v+=E.doomRefund(A.rank)*gv/Math.max(1e-9,m.scale)/Math.max(1,timeLeft(s));
    if(A.cursed||B.cursed)v+=Math.abs(d)+1;
    if(!best||v>best.v)best={from:a,to:b,v};
  }
  const free=CELLS.filter(c=>!s.board[c]&&!E.closedCell(s,c)).length;
  return best&&(best.v>0||free<=2)?best:null;
}
function spendGold(s,m,place=true){
  const reserve=s.deck.includes('doom')&&E.bestUnit(s,'doom')&&(s.enemies.some(e=>e.boss)||s.queue.some(q=>q.kind==='boss'))&&s.gauge>=HERO.doom.skill.cost-20?85:0;
  const budget=s.gold-reserve,free=CELLS.filter(c=>!s.board[c]&&!E.closedCell(s,c)).length,options=[];
  const sc=E.summonCost(s);if(free>0)options.push({kind:'summon',cost:sc,value:summonValue(s)*(free<=2?.6:1)});
  for(const id of s.deck){const c=E.upgradeCost(s,id),v=trainValue(s,m,id);if(v>0)options.push({kind:'train',id,cost:c,value:v});}
  if(!options.length)return false;
  options.sort((a,b)=>b.value/Math.max(1,b.cost)-a.value/Math.max(1,a.cost));
  const best=options[0];
  if(best.cost<=budget)return act(s,best,place);
  // Save for the best option when it is close; otherwise take the best affordable one that is nearly as good.
  if(budget>=best.cost*.6)return false;
  const alt=options.find(o=>o.cost<=budget&&o.value/Math.max(1,o.cost)>=best.value/Math.max(1,best.cost)*.75);
  return alt?act(s,alt,place):false;
}
function act(s,o,place=true){
  if(o.kind==='summon'){const r=E.summon(s);if(r.ok){if(place)placeNew(s,r.index);return true;}return false;}
  return E.upgrade(s,o.id).ok;
}
function placeNew(s,index){
  if(E.moveWait(s)>0)return;
  const u=s.board[index];if(!u)return;s.board[index]=null;const {cell}=bestCell(s,u,dangerCells(s));s.board[index]=u;
  if(cell>=0&&cell!==index&&!E.closedCell(s,cell)&&placeDelta(s,u,cell)>0)E.move(s,index,cell);
}
function optimize(s,m){
  if(E.moveWait(s)>0)return false;
  const lit=dangerCells(s),total=Math.max(1e-9,boardValue(s));let best=null;
  const units=CELLS.filter(c=>s.board[c]&&!s.board[c].cursed).sort((a,b)=>unitValue(s,s.board[b],b)-unitValue(s,s.board[a],a));
  const support=new Set(['siren','ancient_dragon','harmonious','time_magician','lightning_sage','behemoth']);
  const pick=[...new Set([...units.slice(0,10),...units.filter(c=>support.has(s.board[c].hero))])];
  for(const a of pick)for(const b of CELLS){if(a===b||lit.has(b)||E.closedCell(s,a)||E.closedCell(s,b)||E.charging(s,s.board[a])||E.charging(s,s.board[b]))continue;const d=swapDelta(s,a,b);if(!best||d>best.d)best={a,b,d};}
  if(best&&best.d>total*.03){E.move(s,best.a,best.b);return true;}
  return false;
}

function updateMemory(s){
  const m=mem(s),list=alive(s),bv=boardValue(s);
  if(s.phase==='combat'&&list.length&&s.time>m.lastTime+.2){const rate=(s.stats.damage-m.lastDamage)/(s.time-m.lastTime);m.dps=m.dps?m.dps*.85+rate*.15:rate;}
  m.lastDamage=s.stats.damage;m.lastTime=s.time;
  if(bv>0&&m.dps>0&&s.time>8)m.scale=m.scale?m.scale*.9+(m.dps/bv)*.1:m.dps/bv;
  if(!m.scale)m.scale=.6;
  m.dps=Math.max(m.dps||0,bv*m.scale*.7);
  return m;
}
// Owner rule, 2026-11-07: auto summons, merges, casts and trains; the player owns positions.
// smartAutoPlay remains the full measurement auto for simulations.
export function playerAutoPlay(s){
  if(s.phase==='reward')return E.chooseReward(s,s.reward.includes('oath')?'oath':chooseBlessing(s,mem(s)));
  if(!['combat','intermission'].includes(s.phase))return;
  const m=updateMemory(s),merge=bestMerge(s,m,goldValue(s,m));
  if(merge){E.move(s,merge.from,merge.to);return;}
  const ult=pickUltimate(s,m);if(ult&&E.cast(s,ult).ok)return;
  spendGold(s,m,false);
}
export function smartAutoPlay(s){
  if(s.phase==='reward'){const id=chooseBlessing(s,mem(s));return E.chooseReward(s,id);}
  if(!['combat','intermission'].includes(s.phase))return;
  const m=updateMemory(s);
  if(dodge(s,m))return;
  // A cursed low-rank unit with no partner only blocks a cell.
  for(const c of CELLS){const u=s.board[c];if(u?.cursed&&u.rank<=2&&!CELLS.some(o=>o!==c&&E.canMerge(u,s.board[o],s))&&s.board.filter(Boolean).length>1){E.sell(s,c);return;}}
  const gv=goldValue(s,m),merge=bestMerge(s,m,gv);if(merge){E.move(s,merge.from,merge.to);return;}
  const ult=pickUltimate(s,m);if(ult&&E.cast(s,ult).ok)return;
  if(spendGold(s,m))return;
  const sig=s.board.map(u=>u?u.uid+':'+u.rank+':'+(u.form||''):'').join(',');
  if(sig!==m.sig||s.time>=m.nextOpt){m.sig=sig;m.nextOpt=s.time+4;optimize(s,m);}
}
