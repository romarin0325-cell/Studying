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
function device(env,{fail=()=>false}={}){
  const calls=[],toasts=[],shown=[];let p=createProfile(NOW),modal=null;const memory=new Map();
  const send=async(url,options)=>{calls.push(options.method);const answer=await worker.fetch(new Request(origin+url,{...options,headers:{...options.headers,origin}}),env);if(fail())throw Error('lost');return answer;};
  const view=rankingView({ranking:createRanking({enabled:true,send}),profile:()=>p,act:(name,args)=>command(p,name,args,NOW),
    storage:{getItem:k=>memory.get(k)??null,setItem:(k,v)=>memory.set(k,v),removeItem:k=>memory.delete(k)},sentKey:'sent',
    show:(title,kicker,body,footer,kind)=>{modal=kind;shown.push({title,kicker,body,footer});},isOpen:()=>modal==='ranking',escapeText:t=>String(t).replace(/</g,'&lt;'),icon:()=>'',toast:t=>toasts.push(t),blocked:()=>p.trial});
  return {view,calls,toasts,shown,get p(){return p;},set p(v){p=v;},close(){modal=null;},last:()=>shown.at(-1)};
}
function server(t){const {db,DB}=localD1();t.after(()=>db.close());return {db,env:{DB,RANKING_ENABLED:'true',RANK_LIMITER:{limit:async()=>({success:true})}}};}

test('nothing is sent before a player registers, and a record then goes out only when it changed',async t=>{
  const {env}=server(t),a=device(env);a.p.cleared=7;
  await a.view.update();assert.deepEqual(a.calls,[]);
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
