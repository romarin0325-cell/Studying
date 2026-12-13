import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {createRanking,newRankKey,rankScores} from '../src/ranking.js';
import {cleanScores,cleanRankKey,MAX_STAGE,RANK_REV} from '../src/ranking-schema.js';
import {localD1} from '../scripts/local-d1.mjs';
import worker from '../deploy/cloudflare/worker.mjs';

const origin='https://game.example',id='Moon_달',key=newRankKey();
const profile={cleared:36,perfect:[1,1,10,36,37,0],abyssBest:{rev:RANK_REV,weekly:{round:18,seconds:100},monthly:{round:15,seconds:null}}};
const scores=rankScores(profile),input={id,key,scores},empty={rev:RANK_REV,boards:{stage:[],draft:[],rush:[]}};
const failed=error=>({ok:false,error});
test('rankScores counts distinct stages and maps abyss results of the current revision',()=>{
  assert.ok(cleanRankKey(key));assert.notEqual(key,newRankKey());
  assert.deepEqual(scores,{stage:{cleared:36,perfect:3},draft:{waves:18,seconds:100},rush:{waves:15,seconds:null}});
  for(let cleared=0;cleared<=MAX_STAGE;cleared++){
    for(const value of [{cleared,perfect:[]},{...profile,cleared}]){
      const record=rankScores(value);
      assert.deepEqual(cleanScores(record),record);
      // An account that had cleared every stage of an older route keeps the abyss with fewer clears, and its records count.
      assert.deepEqual([record.draft,record.rush],value.abyssBest?[scores.draft,scores.rush]:[null,null]);
    }
  }
  assert.deepEqual(rankScores({...profile,abyssBest:{rev:RANK_REV,weekly:null,monthly:{round:18,seconds:null}}}),{stage:scores.stage,draft:null,rush:{waves:18,seconds:null}});
});
test('client calls only the real ranking handler with restricted fetch options',async t=>{
  const {db,DB}=localD1();t.after(()=>db.close());
  const calls=[],env={DB,RANKING_ENABLED:'true',RANK_LIMITER:{limit:()=>({success:true})}};
  const client=createRanking({enabled:true,send:(path,options)=>{
    calls.push({path,...options});
    return worker.fetch(new Request(origin+path,{...options,headers:{...options.headers,origin}}),env);
  }});
  assert.equal(calls.length,0);
  assert.equal(client.enabled,true);
  const first=await client.register({...input,id:' '+id+' '});
  assert.equal(first.ok,true);assert.deepEqual(first.data.mine.draft,{rank:1,waves:18,seconds:100});
  assert.deepEqual(await client.register({...input,id:id.toLowerCase()}),first);
  assert.deepEqual(await client.load(),{ok:true,data:{...empty,boards:first.data.boards}});
  assert.deepEqual(await client.register({...input,key:newRankKey()}),failed('taken'));
  assert.deepEqual(await client.leave({id,key:newRankKey()}),failed('forbidden'));
  for(let i=0;i<51;i++)assert.equal((await client.register({...input,id:'F'+i})).ok,true);
  const last=await client.register({...input,id:'last'});
  assert.equal(last.data.mine.stage.rank,53);assert.equal(last.data.boards.stage.length,50);
  assert.deepEqual(await client.leave({id,key}),{ok:true,data:null});
  assert.deepEqual(await client.leave({id,key}),failed('gone'));
  assert.deepEqual(await client.update({id,key,scores}),failed('gone'),'an update never creates an ID');
  assert.equal((await client.update({...input,id:'F1'})).ok,true);
  env.RANKING_ENABLED='false';assert.deepEqual(await client.load(),failed('unavailable'));
  env.RANKING_ENABLED='true';env.RANK_LIMITER=null;assert.deepEqual(await client.load(),failed('busy'));
  for(const options of calls){
    assert.equal(options.path,'/api/rank');assert.equal(options.credentials,'omit');assert.equal(options.cache,'no-store');
    assert.equal(options.referrerPolicy,'no-referrer');assert.equal(options.redirect,'error');assert.equal(options.signal.aborted,false);
    if(options.method==='GET')assert.equal(options.body,undefined);
    else assert.equal(options.headers['Content-Type'],'application/json');
  }
  assert.deepEqual(JSON.parse(calls[0].body),{rev:RANK_REV,...input});
});
test('disabled and invalid operations issue no requests',async()=>{
  let calls=0;const send=()=>{calls++;throw Error();};
  for(const enabled of [undefined,'true',false]){
    const client=createRanking({enabled,send});assert.equal(client.enabled,false);
    for(const result of [client.load(),client.register(input),client.update(input),client.leave(input)])assert.deepEqual(await result,failed('unavailable'));
  }
  const active=createRanking({enabled:true,send});
  for(const result of [active.leave(),active.register(null),active.register({...input,scores:{...scores,save:1}}),active.register({...input,id:'*'}),active.leave({id,key:'bad'})])assert.deepEqual(await result,failed('invalid'));
  assert.equal(calls,0);
});
test('network failures, abort and stalled response JSON always settle',async()=>{
  let signal;
  const stalled=()=>new Promise(()=>{});
  for(const send of [()=>{throw Error();},async()=>{throw Error();},()=>new Response('{'),()=>null]){
    const client=createRanking({enabled:true,send});
    assert.deepEqual(await client.load(),failed('network'));assert.deepEqual(await client.register(input),failed('network'));assert.deepEqual(await client.leave(input),failed('network'));
  }
  for(const response of [stalled(),{status:200,json:stalled}]){
    const client=createRanking({enabled:true,send:(_,options)=>{signal=options.signal;return response;},timeout:5});
    assert.deepEqual(await client.register(input),failed('network'));assert.equal(signal.aborted,true);
  }
});
test('client rejects bad status, shape, extra data, order, identities and inconsistent mine',async()=>{
  const client=(body,status=200)=>createRanking({enabled:true,send:()=>Response.json(body,{status})});
  const row={rank:1,id,cleared:1,perfect:0},second={...row,id:'Other',rank:2};
  for(const stage of [[null],[{...row,key}],[{...row,id:'*'}],[{...row,perfect:2}],[{...row,rank:0}],[second],[row,{...second,id:id.toLowerCase()}],[row,{...second,cleared:2}],Array.from({length:51},(_,i)=>({...row,id:'n'+i,rank:i+1}))]){
    assert.deepEqual(await client({...empty,boards:{...empty.boards,stage}}).load(),failed('network'));
  }
  for(const bad of [null,[],{}, {...empty,rev:0},{...empty,boards:{stage:[]}},{...empty,mine:null},{...empty,boards:{...empty.boards,draft:[{id,rank:1,waves:1,seconds:60}]}}])assert.deepEqual(await client(bad).load(),failed('network'));
  const mine={id,stage:null,rush:null,draft:null};
  for(const bad of [empty,{...empty,mine:{...mine,id:'Other'}},{...empty,mine:{...mine,stage:{rank:1,...scores.stage}}},{...empty,mine:{...mine,key}}])assert.deepEqual(await client(bad).register(input),failed('network'));
  assert.deepEqual(await client({error:'version'},409).register(input),failed('version'));
  for(const [status,body] of [[500,{error:'busy'}],[409,{error:'busy'}],[409,{error:'taken',key}],[403,{}],[400,{error:'oops'}],[200,{error:'taken'}]])assert.deepEqual(await client(body,status).register(input),failed('network'));
  assert.deepEqual(await client(empty).leave(input),failed('network'));
});
test('Wrangler keeps ranking off and limits it separately from aggregate events',()=>{
  const config=JSON.parse(readFileSync(fileURLToPath(new URL('../deploy/cloudflare/wrangler.jsonc',import.meta.url)),'utf8'));
  assert.equal(config.vars.RANKING_ENABLED,'false');
  assert.deepEqual(config.ratelimits.find(r=>r.name==='RANK_LIMITER'),{name:'RANK_LIMITER',namespace_id:'1002',simple:{limit:120,period:60}});
});
