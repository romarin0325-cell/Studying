import test from 'node:test';
import assert from 'node:assert/strict';
import {createProfile,command,parseProfile,ProfileStore} from '../src/profile.js';
import {calendar,HOUR} from '../src/economy.js';
import {currentRecord,monthlyReward,monthlyPaid,monthlyDue,validRecord} from '../src/monthly.js';
import {TIERS,TIER_IDS,CHALLENGE_WAVES} from '../src/content.js';
import {clearedRounds} from '../src/battle.js';
import {wavePlan,rushHealth,newRun,step,monthlyBoss} from '../src/combat/engine.js';
const NOW=Date.parse('2026-10-05T03:00:00Z'),NEXT=calendar(NOW).periods.rush.end;
const ready=()=>{const p=createProfile(NOW);p.cleared=3;return p;};
const act=(p,id,args={},time=NOW)=>{const r=command(p,id,args,time);assert.ok(r.ok,r.message);return r;};
function attempt(p,round,damage=0,time=NOW){act(p,'begin',{mode:'monthly',stage:4},time);const token=p.active.token;return act(p,'settle',{token,round,damage,seconds:37},time);}

test('hunt keeps its health curve and pays triple rewards without reversing progression',()=>{
  assert.deepEqual(TIER_IDS.map(tier=>monthlyReward({tier,round:CHALLENGE_WAVES})),[3741,6618,9783]);
  for(const tier of TIER_IDS){
    let reward=-1,hp=0;
    for(let round=0;round<=CHALLENGE_WAVES;round++){
      const next=monthlyReward({tier,round});
      const old=Math.round((100+35*round+(round===CHALLENGE_WAVES?150:0))*TIERS[tier].reward);
      assert.ok(next>reward);assert.ok(next>old*3&&next<=Math.ceil(old*1.11)*3);reward=next;
      if(!round)continue;
      const actual=wavePlan(round,0,'monthly',tier).sequence[0].hp;
      assert.equal(actual,rushHealth(round,tier));assert.ok(actual>hp);hp=actual;
      const index=TIER_IDS.indexOf(tier);
      if(index){const lower=TIER_IDS[index-1];assert.ok(next>monthlyReward({tier:lower,round}));assert.ok(actual>wavePlan(round,0,'monthly',lower).sequence[0].hp);}
    }
    assert.equal(monthlyReward({tier,round:CHALLENGE_WAVES+5}),reward,'completed rewards cap at eighteen bosses');
  }
});

test('the rush keeps rising to the last boss and never jumps',()=>{
  for(const tier of TIER_IDS){
    assert.equal(rushHealth(1,tier),TIERS[tier].rush);
    const growth=Array.from({length:CHALLENGE_WAVES-1},(_,i)=>rushHealth(i+2,tier)/rushHealth(i+1,tier));
    assert.ok(growth.every((g,i)=>g>1.15&&(!i||g<growth[i-1]+.01)),growth.map(g=>g.toFixed(2)).join(' '));
  }
});

test('Astea has less health in the rush only: her rules already halve basic attacks',()=>{
  const spawned=(mode,wave)=>{const s=newRun({mode,tier:'hard',seed:5});s.wave=wave;s.phase='combat';s.queue=[{kind:'boss',hp:10000}];s.spawnIn=0;s.enemies=[];step(s,.05);return s.enemies.find(e=>e.boss);};
  assert.equal(monthlyBoss(9),'astea');const astea=spawned('monthly',9),first=spawned('monthly',10);
  assert.equal(astea.boss,'astea');assert.ok(Math.abs(astea.maxHp/first.maxHp-.7)<.001);
});

test('monthly entries are unlimited, the best record pays at once and a better record pays the rise',()=>{
  const p=ready();const one=attempt(p,3,300);assert.equal(one.reward,monthlyReward({round:3}));assert.equal(one.paidBefore,0);
  const first=p.monthlyBest.token;attempt(p,3,500);const weak=attempt(p,2,9000);
  assert.equal(weak.reward,0);assert.equal(weak.paidBefore,monthlyReward({round:3}));assert.equal(weak.earned,monthlyReward({round:3}));
  assert.equal(p.dreams,600+monthlyReward({round:3}));assert.equal(p.monthlyBest.round,3);assert.equal(p.monthlyBest.damage,500);
  assert.equal(command(p,'claimMonthly',{token:first},NOW).ok,false,'a stale token pays nothing');
  assert.equal(command(p,'claimMonthly',{token:p.monthlyBest.token},NOW).ok,false,'nothing is owed after a settle');
  const up=attempt(p,6,1000);assert.equal(up.reward,monthlyReward({round:6})-monthlyReward({round:3}));assert.equal(up.earned,monthlyReward({round:6}));
  assert.equal(p.monthlyBest.round,6);assert.equal(p.monthlyClaim.round,6);assert.equal(p.dreams,600+monthlyReward({round:6}));
  assert.equal(monthlyDue(p,NOW),0);assert.equal(monthlyPaid(p,NOW),monthlyReward({round:6}));
  // A weaker run pays nothing and lowers nothing.
  act(p,'begin',{mode:'monthly',stage:4,tier:'easy'});act(p,'settle',{token:p.active.token,round:0});assert.equal(p.dreams,600+monthlyReward({round:6}));
  assert.ok(parseProfile(JSON.stringify(p)));
});

test('a save from the claim-once rule is handed what its record is still owed, once',()=>{
  // Claimed at three bosses, then improved to six without pay (the old lock).
  const locked=ready();attempt(locked,3,300);locked.monthlyBest={...locked.monthlyBest,round:6,token:'later'};assert.ok(parseProfile(JSON.stringify(locked)));
  assert.equal(monthlyDue(locked,NOW),monthlyReward({round:6})-monthlyReward({round:3}));
  act(locked,'claimMonthly',{token:'later'});assert.equal(locked.dreams,600+monthlyReward({round:6}));assert.equal(command(locked,'claimMonthly',{token:'later'},NOW).ok,false);
  // A record that was never claimed.
  const waiting=ready();attempt(waiting,4,100);waiting.monthly=null;waiting.monthlyClaim=null;waiting.dreams=600;assert.ok(parseProfile(JSON.stringify(waiting)));
  assert.equal(monthlyDue(waiting,NOW),monthlyReward({round:4}));
  // Its next run pays the whole record, improved or not.
  const next=attempt(waiting,1,10);assert.equal(next.reward,monthlyReward({round:4}));assert.equal(waiting.dreams,600+monthlyReward({round:4}));
  // An unknown paid amount keeps the period closed to prevent duplicate payment.
  const closed=ready();closed.monthly=calendar(NOW).month;attempt(closed,5,100);assert.equal(closed.dreams,600);assert.equal(monthlyDue(closed,NOW),0);
});

test('eight-hour hunt rollover resets the paid best and keeps the lifetime record',()=>{
  const p=ready();attempt(p,50,30000);
  for(let i=0;i<35;i++)attempt(p,1,10);assert.equal(p.results.length,30);assert.equal(p.monthlyLifetime.round,50);
  assert.equal(currentRecord(p,NEXT-1),p.monthlyBest);assert.equal(currentRecord(p,NEXT),null);assert.equal(monthlyPaid(p,NEXT),0);
  assert.equal(command(p,'claimMonthly',{token:p.monthlyBest.token},NEXT).ok,false);
  const before=p.dreams;attempt(p,2,50,NEXT);assert.equal(p.monthlyBest.round,2);assert.equal(p.monthlyLifetime.round,50);
  assert.equal(p.dreams,before+monthlyReward({round:2}),'the new period pays its own record from zero');
  act(p,'begin',{mode:'monthly'},NEXT);const token=p.active.token;act(p,'settle',{token,round:4,damage:100},NEXT+8*HOUR);
  assert.equal(p.monthlyBest.period,calendar(NEXT+8*HOUR).month,'a crossing attempt belongs to its completion period');
});

test('a hunt record timestamp must be inside the rush period encoded by its ID',()=>{
  const p=ready();attempt(p,3,200);const r=p.monthlyBest,{id,start,end}=calendar(r.at).periods.rush;
  assert.equal(r.period,id);assert.ok(validRecord({...r,at:start}));assert.ok(validRecord({...r,at:end-1}));
  for(const at of [start-1,end])assert.equal(validRecord({...r,at}),false);
  for(const period of [calendar(r.at).week,'2026-10',calendar(end).month])assert.equal(validRecord({...r,period}),false);
  const bad=structuredClone(p);bad.monthlyBest.at=end;assert.equal(parseProfile(bad),null);
  for(const period of [calendar(r.at).week,'2026-10']){bad.monthlyBest=r;bad.monthly=period;bad.monthlyClaim=null;assert.equal(parseProfile(bad),null);}
});

test('legacy paid attempts cannot be paid again, but a legacy ongoing entry is allowed to finish and is paid',()=>{
  const legacy=ready();delete legacy.monthlyBest;delete legacy.monthlyLifetime;delete legacy.monthlyClaim;delete legacy.settings.quality;
  legacy.monthly=calendar(NOW).month;legacy.results=[{at:NOW,mode:'monthly',stage:4,round:5,reward:400,won:false}];
  const paid=parseProfile(legacy);assert.ok(paid);assert.equal(paid.monthlyClaim.round,5);assert.equal(command(paid,'claimMonthly',{token:paid.monthlyBest.token},NOW).ok,false);
  act(paid,'begin',{mode:'monthly'});assert.ok(paid.active);
  const oldActive=ready();act(oldActive,'begin',{mode:'monthly'});oldActive.monthly=calendar(NOW).month;delete oldActive.monthlyBest;delete oldActive.monthlyLifetime;delete oldActive.monthlyClaim;
  const ongoing=parseProfile(oldActive);assert.ok(ongoing);assert.equal(ongoing.monthly,null);
  act(ongoing,'settle',{token:ongoing.active.token,round:2});assert.equal(ongoing.dreams,600+monthlyReward({round:2}));
});

test('an owed reward is an atomic cross-window receipt and malformed records are rejected',()=>{
  const p=ready();attempt(p,3,200);p.monthly=null;p.monthlyClaim=null;p.dreams=600;let raw=JSON.stringify(p);const storage={getItem:()=>raw,setItem:(k,v)=>{raw=v;}},a=new ProfileStore(storage,NOW),b=new ProfileStore(storage,NOW);
  assert.ok(a.transact('claimMonthly',{token:p.monthlyBest.token},NOW).ok);assert.equal(b.transact('claimMonthly',{token:p.monthlyBest.token},NOW).ok,false);assert.ok(b.conflict);
  for(const mutate of [r=>r.damage=NaN,r=>r.round=1001,r=>r.deck=['missing'],r=>r.seconds=-1]){const bad=structuredClone(p);mutate(bad.monthlyBest);assert.equal(parseProfile(bad),null);}
});

test('the current hunt keeps the record that pays most across tiers',async()=>{
  const {betterMonth,betterRecord,monthlyReward}=await import('../src/monthly.js');
  const easy={tier:'easy',round:18,damage:1},hard={tier:'hard',round:0,damage:9};
  assert.ok(monthlyReward(easy)>monthlyReward(hard));
  assert.equal(betterMonth(hard,easy),false);assert.equal(betterMonth(easy,hard),true);
  assert.equal(betterRecord(hard,easy),true,'the lifetime order still ranks the tier first');
  const hard9={tier:'hard',round:9,damage:1};assert.equal(betterMonth(hard9,easy),monthlyReward(hard9)>monthlyReward(easy));
});

test('a round counts as beaten from its last enemy on, also in the pause after the blessing',()=>{
  for(const [phase,rounds] of [['combat',2],['reward',3],['intermission',3],['victory',3],['defeat',2]])assert.equal(clearedRounds({wave:3,phase}),rounds,phase);
  assert.equal(clearedRounds({wave:0,phase:'intermission'}),0);
});
