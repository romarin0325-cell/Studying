import test from 'node:test';
import assert from 'node:assert/strict';
import {rankingView,rankScoreText} from '../src/ranking-view.js';
import {createRanking} from '../src/ranking.js';
import {RANK_REV} from '../src/ranking-schema.js';
import worker from '../deploy/cloudflare/worker.mjs';
import {localD1} from '../scripts/local-d1.mjs';
import {createProfile,command,parseProfile,validateProfile} from '../src/profile.js';
import {CHALLENGE_WAVES,MAIN_STAGES} from '../src/content.js';

const NOW=Date.UTC(2026,11,14,3),origin='https://garden.test';
// The screen asks the server on its own. Wait until no request is open and none follows; hashing takes longer on a busy machine.
let open=0;
const settled=async()=>{for(let quiet=0;quiet<25;quiet=open?0:quiet+1)await new Promise(r=>setImmediate(r));};
function device(env,{fail=()=>false,wait=()=>null,memory=new Map()}={}){
  const calls=[],toasts=[],shown=[];let p=createProfile(NOW),modal=null;
  const send=async(url,options)=>{calls.push(options.method);open++;try{await wait(options.method);const answer=await worker.fetch(new Request(origin+url,{...options,headers:{...options.headers,origin}}),env);if(fail())throw Error('lost');return answer;}finally{open--;}};
  const view=rankingView({ranking:createRanking({enabled:true,send}),profile:()=>p,act:(name,args)=>command(p,name,args,NOW),
    storage:{getItem:k=>memory.get(k)??null,setItem:(k,v)=>memory.set(k,v)},sentKey:'sent',
    show:(title,kicker,body,footer,kind)=>{modal=kind;shown.push({title,kicker,body,footer});},isOpen:()=>modal==='ranking',escapeText:t=>String(t).replace(/</g,'&lt;'),icon:()=>'',toast:t=>toasts.push(t),blocked:()=>p.trial});
  return {view,memory,calls,toasts,shown,get p(){return p;},set p(v){p=v;},close(){modal=null;},last:()=>shown.at(-1)};
}
function server(t){const {db,DB}=localD1();t.after(()=>db.close());return {db,env:{DB,RANKING_ENABLED:'true',RANK_LIMITER:{limit:async()=>({success:true})}}};}

test('nothing is sent before a player registers, and a record then goes out only when it changed',async t=>{
  const {env}=server(t),a=device(env);a.p.cleared=7;
  await a.view.update();assert.deepEqual(a.calls,[]);a.view.open();await settled();assert.deepEqual(a.calls.splice(0),['GET']);
  await a.view.register('별 지기');assert.deepEqual(a.calls,[]);assert.match(a.last().body,/2~12자/);
  await a.view.register('별지기');assert.deepEqual(a.calls,['POST']);assert.equal(a.p.rank.id,'별지기');assert.ok(validateProfile(a.p));
  assert.match(a.last().body,/class="rank-row mine" data-top="1"><b>1<\/b><span>별지기<\/span><em>스테이지 7/);
  a.close();await a.view.update();assert.equal(a.calls.length,1);
  a.p.cleared=8;await a.view.update();assert.equal(a.calls.length,2);assert.match(a.toasts.at(-1),/스테이지 랭킹 1위/);
});

test('an ID in use is refused and stays with its owner; leaving removes only the own entry',async t=>{
  const {env,db}=server(t),a=device(env),b=device(env);a.p.cleared=3;b.p.cleared=9;
  a.view.open();b.view.open();await a.view.register('Luna');await b.view.register('LUNA');
  assert.equal(b.p.rank,undefined);assert.match(b.last().body,/이미 쓰고 있는 ID/);
  await a.view.leave();assert.equal(a.p.rank,undefined);assert.equal(db.prepare('SELECT count(*) n FROM rank_players').get().n,0);
  await b.view.register('LUNA');assert.equal(b.p.rank.id,'LUNA');
});

test('an answer lost on the way does not lock the player out of the new ID',async t=>{
  const {env}=server(t);let lost=true;const a=device(env,{fail:()=>lost});
  await a.view.register('미르');assert.equal(a.p.rank,undefined);lost=false;
  await a.view.register('미르');assert.equal(a.p.rank.id,'미르');
});

test('an ID whose answer was lost is taken back after the page reloads',async t=>{
  const {env}=server(t);let lost=true;const a=device(env,{fail:()=>lost});
  await a.view.register('미르');assert.equal(a.p.rank,undefined);lost=false;
  const b=device(env,{memory:a.memory});b.view.open();assert.match(b.last().body,/value="미르"/);
  await b.view.register('미르');assert.equal(b.p.rank?.id,'미르');
});

test('a cancelled ID is not brought back by a second window or an old backup',async t=>{
  const {env,db}=server(t),a=device(env),b=device(env);a.p.cleared=6;
  await a.view.register('Nova');b.p.cleared=7;b.p.rank=structuredClone(a.p.rank);
  await a.view.leave();b.view.open();await settled();
  assert.equal(db.prepare('SELECT count(*) n FROM rank_players').get().n,0);assert.equal(b.p.rank,undefined);
  assert.match(b.last().body,/등록이 풀렸어요/);assert.match(b.last().body,/id="rank-form"/);
});

test('a backup whose ID belongs to someone else lets go of it and leaves their record alone',async t=>{
  const {env,db}=server(t),a=device(env),b=device(env);
  await a.view.register('Mira');const backup=structuredClone(a.p.rank);await a.view.leave();
  b.p.cleared=9;await b.view.register('mira');a.p.rank=backup;a.view.open();await settled();
  assert.equal(a.p.rank,undefined);assert.equal(db.prepare('SELECT count(*) n FROM rank_players').get().n,1);
});

test('a late cancel answer does not unlink the ID a restored backup brought in, nor show its rows as ours',async t=>{
  const {env}=server(t),b=device(env);b.p.cleared=4;await b.view.register('Bora');
  let release;const hold=new Promise(r=>{release=r;}),a=device(env,{wait:method=>method==='DELETE'?hold:null});a.p.cleared=8;
  await a.view.register('Alice');const leaving=a.view.leave();
  a.p.rank=structuredClone(b.p.rank);a.p.cleared=4;release();await leaving;
  assert.equal(a.p.rank?.id,'Bora');a.view.open();await settled();
  assert.match(a.last().body,/class="rank-row mine"[^>]*><b>1<\/b><span>Bora/);assert.doesNotMatch(a.last().body,/Alice/);
});

test('a failed refresh says that the rows are older, and a fresh start is not announced as a new best',async t=>{
  const {env}=server(t),a=device(env);a.p.cleared=7;await a.view.register('Luna');
  a.p.cleared=8;env.RANKING_ENABLED='false';a.view.open();await settled();
  assert.match(a.last().body,/rank-error[^>]*>[^<]*이전에 받은 순위/);assert.match(a.last().body,/rank-row mine/);
  env.RANKING_ENABLED='true';await a.view.update();a.close();const said=a.toasts.length,rank=a.p.rank;
  a.p=createProfile(NOW);a.p.rank=rank;for(const cleared of [1,2]){a.p.cleared=cleared;await a.view.update();}
  assert.equal(a.toasts.length,said);
});

test('abyss battles feed the draft and rush boards, other tiers do not, and an old balance revision starts over',()=>{
  const p=createProfile(NOW);p.cleared=MAIN_STAGES;
  const play=(mode,tier,args)=>{p.active=null;p.weeklyRuns=0;const begun=command(p,'begin',{mode,tier},NOW);assert.ok(begun.ok,begun.message);
    while(p.active.mode==='weekly'&&p.active.deck.length<5)assert.ok(command(p,'draft',{index:0},NOW).ok);
    const out=command(p,'settle',{token:p.active.token,damage:1,merges:0,...args},NOW);assert.ok(out.ok,out.message);};
  play('monthly','hard',{won:false,round:9,seconds:300});assert.equal(p.abyssBest,undefined);
  play('monthly','abyss',{won:false,round:0,seconds:9});assert.equal(p.abyssBest,undefined);
  play('monthly','abyss',{won:false,round:11,seconds:300});assert.deepEqual(p.abyssBest.monthly,{round:11,seconds:null});
  play('weekly','abyss',{won:true,round:CHALLENGE_WAVES,seconds:700.4});assert.deepEqual(p.abyssBest.weekly,{round:CHALLENGE_WAVES,seconds:700});
  play('weekly','abyss',{won:true,round:CHALLENGE_WAVES,seconds:900});assert.equal(p.abyssBest.weekly.seconds,700);
  play('weekly','abyss',{won:false,round:4,seconds:90});assert.equal(p.abyssBest.weekly.seconds,700);
  assert.ok(parseProfile(JSON.stringify(p)));
  p.abyssBest.rev=RANK_REV-1;play('monthly','abyss',{won:false,round:2,seconds:30});assert.deepEqual(p.abyssBest,{rev:RANK_REV,weekly:null,monthly:{round:2,seconds:null}});
});

test('rows state how far a player got and the tie-breaker',()=>{
  assert.deepEqual(rankScoreText('stage',{cleared:12,perfect:3}),{main:'스테이지 12',sub:'퍼펙트 3'});
  assert.deepEqual(rankScoreText('draft',{waves:9,seconds:null}),{main:'웨이브 9/18',sub:''});
  assert.deepEqual(rankScoreText('rush',{waves:18,seconds:605}),{main:'완주',sub:'10:05'});
});
