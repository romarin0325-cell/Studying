import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import worker from '../deploy/cloudflare/worker.mjs';
import {localD1} from '../scripts/local-d1.mjs';
import {RANK_REV,MAX_STAGE,MAX_WAVES,BOARDS,cleanRankId,rankIdKey,cleanRankKey,cleanScores,compareScores} from '../src/ranking-schema.js';
import {MAIN_STAGES,CHALLENGE_WAVES} from '../src/content.js';

const origin='https://game.example',key='a1'.repeat(16),other='b2'.repeat(16),id='별빛_A';
const stage=(cleared=36,perfect=0)=>({cleared,perfect}),run=(waves=18,seconds=null)=>({waves,seconds});
const scores=(main=stage(),draft=null,rush=null)=>({stage:main,draft,rush});
const post=(name=id,record=scores(),secret=key)=>({rev:RANK_REV,id:name,key:secret,scores:record});
function fixture(t){
  const {db,DB}=localD1();t.after(()=>db.close());
  const env={DB,RANKING_ENABLED:'true',RANK_LIMITER:{limit:async arg=>{assert.deepEqual(arg,{key:'public-rank'});return {success:true};}}};
  const call=(method,body,headers={},query='')=>worker.fetch(new Request(origin+'/api/rank'+query,{
    method,headers:{origin,'content-type':'application/json; charset=utf-8',...headers},
    body:typeof body==='string'?body:JSON.stringify(body),
  }),env);
  async function send(body=post()){
    const response=await call('POST',body);assert.equal(response.status,200);return response.json();
  }
  return {db,env,call,send,load:async()=>check(await call('GET'),200)};
}
async function check(response,status,error){
  assert.equal(response.status,status);
  for(const [name,value] of [['Cache-Control','no-store'],['X-Content-Type-Options','nosniff'],['Referrer-Policy','no-referrer']])assert.equal(response.headers.get(name),value);
  if(status===204)return assert.equal(await response.text(),'');
  assert.match(response.headers.get('content-type'),/^application\/json/);
  const data=await response.json();
  if(error)assert.deepEqual(data,{error});
  return data;
}
test('wire constants, NFC, key syntax, full clears and score ordering',()=>{
  assert.equal(MAX_STAGE,MAIN_STAGES);assert.equal(MAX_WAVES,CHALLENGE_WAVES);
  assert.deepEqual(BOARDS,['stage','draft','rush']);assert.equal(RANK_REV,1);
  assert.equal(cleanRankId('  '+'한글_A0'.normalize('NFD')+' '),'한글_A0');
  assert.equal(rankIdKey('한글_A0'),'한글_a0');assert.equal(cleanRankId('힣'.repeat(12)),'힣'.repeat(12));
  for(const bad of ['a','','a'.repeat(13),'ㅁㅁ','a b','x.y','별🌸','１２','가é',null,123,{}])assert.equal(cleanRankId(bad),null);
  assert.equal(cleanRankKey(key),key);
  for(const bad of [key+' ',key.toUpperCase(),key.slice(1),'g'.repeat(32),[key]])assert.equal(cleanRankKey(bad),null);
  for(const good of [scores(stage(0)),scores(stage(36,36),run(1),run()),scores(stage(),run(18,60),run(18,21600))])assert.deepEqual(cleanScores(good),good);
  assert.ok(compareScores('stage',stage(36),stage(35,35))<0);
  assert.ok(compareScores('stage',stage(36,2),stage(36,3))>0);
  for(const board of ['draft','rush']){
    const ordered=[run(18,60),run(18,21600),run(),run(17),run(1)];
    for(const [i,a] of ordered.entries())for(const [j,b] of ordered.entries())assert.equal(Math.sign(compareScores(board,a,b)),Math.sign(i-j));
  }
});
test('one batch, canonical ID, retry, only SHA-256 stored, no analytics or secret returned',async t=>{
  const {db,env,send,load,call}=fixture(t);
  assert.deepEqual(await load(),{rev:1,boards:{stage:[],draft:[],rush:[]}});
  const batches=t.mock.method(env.DB,'batch'),record=scores(stage(10,5));
  const first=await check(await call('POST',post(' '+id.normalize('NFD')+' ',record)),200);
  assert.equal(batches.mock.callCount(),1);
  assert.deepEqual(first,{rev:1,boards:{stage:[{rank:1,id,...record.stage}],draft:[],rush:[]},mine:{id,stage:{rank:1,...record.stage},draft:null,rush:null}});
  const snapshot=()=>db.prepare('SELECT * FROM rank_scores').all(),before=snapshot();
  assert.deepEqual(await send(post(id.toLowerCase(),record)),first);
  assert.deepEqual(snapshot(),before);
  const player=db.prepare('SELECT * FROM rank_players').get(),hash=createHash('sha256').update(key).digest('hex');
  assert.equal(player.key_hash,hash);assert.ok(!JSON.stringify(first).includes(hash));
  for(const table of ['rank_players','rank_budget','rank_scores'])assert.ok(!JSON.stringify(db.prepare('SELECT * FROM '+table).all()).includes(key));
  assert.equal(db.prepare('SELECT used FROM rank_budget').get().used,1);
  for(const table of ['daily_counts','daily_budget'])assert.deepEqual(db.prepare('SELECT * FROM '+table).all(),[]);
  for(const name of [id,id.toLowerCase()])await check(await call('POST',post(name,scores(stage(),run()),other)),409,'taken');
  assert.deepEqual(snapshot(),before);
});
test('racing keys leave exactly one owner and no loser scores, concurrent updates never regress',async t=>{
  const {call,send,db}=fixture(t);
  const bodies=[post(id,scores(stage(2))),post(id.toLowerCase(),scores(stage(),run()),other)];
  const replies=await Promise.all(bodies.map(body=>call('POST',body)));
  const winner=replies.findIndex(r=>r.status===200);
  assert.ok(winner>=0);await check(replies[1-winner],409,'taken');
  const body=bodies[winner],result=await send(body);
  assert.deepEqual(result,await replies[winner].json());
  assert.equal(result.mine.stage.cleared,body.scores.stage.cleared);
  assert.equal(result.mine.draft?.waves,body.scores.draft?.waves);
  assert.equal(db.prepare('SELECT total FROM rank_budget').get().total,1);
  await Promise.all([2,36,4,1].map(n=>send(post(id,scores(stage(36,n)),body.key))));
  assert.equal((await send(body)).mine.stage.perfect,36);
});
test('each board only updates on improvement, tied arrivals keep server order',async t=>{
  const {send,load,db}=fixture(t);
  t.mock.method(Date,'now',()=>1800000000000);
  const initial=scores(stage(36,3),run(17),run(18,100));
  await send(post('ZZ',initial));await send(post('AA',initial));
  const times=()=>Object.fromEntries(db.prepare("SELECT board,reached_at FROM rank_scores WHERE id='ZZ'").all().map(r=>[r.board,r.reached_at]));
  const before=times();
  for(const rows of Object.values((await load()).boards))assert.deepEqual(rows.map(r=>r.id),['ZZ','AA']);
  const first=await send(post('ZZ',scores(stage(36,2),run(),run(18,105))));
  assert.deepEqual(first.mine,{id:'ZZ',stage:{rank:1,...initial.stage},draft:{rank:1,...run()},rush:{rank:1,...initial.rush}});
  const mid=times();assert.equal(before.stage,mid.stage);assert.equal(before.rush,mid.rush);assert.ok(mid.draft>before.draft);
  const next=await send(post('ZZ',scores(stage(36,4),run(15),run(18,90))));
  assert.equal(next.mine.stage.perfect,4);assert.equal(next.mine.rush.seconds,90);assert.equal(times().draft,mid.draft);
  assert.ok(times().stage>mid.stage&&times().rush>mid.rush);
  await send(post('AA',scores(stage(36,5),run(18,21600),run(18,80))));
  const tie=await send(post('ZZ',scores(stage(36,5),run(18,21600),run(18,80))));
  for(const board of BOARDS)assert.equal(tie.mine[board].rank,2);
  const better=await send(post('ZZ',scores(stage(),run(18,60),null)));
  assert.equal(better.mine.draft.rank,1);assert.equal(better.mine.rush.seconds,80);
  assert.deepEqual((await send(post('ZZ',scores(stage(35,35))))).mine,better.mine);
});
test('top 50, exact ranks below cutoff, hiding, restoring, revision isolation and cron retention',async t=>{
  const {send,db,load,env}=fixture(t);
  for(let i=0;i<52;i++)await send(post('P'+i,scores(stage(36,1),run(),run(18,100))));
  const low=post(id,scores(stage(),run(17),run()));
  const {boards,mine}=await send(low);
  for(const board of BOARDS){
    assert.equal(mine[board].rank,53);
    assert.deepEqual(boards[board].map(r=>[r.id,r.rank]),Array.from({length:50},(_,i)=>['P'+i,i+1]));
  }
  db.exec("UPDATE rank_players SET hidden=1 WHERE id IN ('p0','p1','p2')");
  const hidden=await send(post('p0',scores(stage(36,36),run(18,60),run(18,60))));
  assert.deepEqual(hidden.mine,{id:'P0',stage:null,draft:null,rush:null});
  for(const board of BOARDS)assert.equal((await send(low)).mine[board].rank,50);
  db.exec("UPDATE rank_players SET hidden=0 WHERE id='P0'; UPDATE rank_players SET created_at=0");
  await worker.scheduled({},env);
  for(const rows of Object.values((await load()).boards))assert.equal(rows[0].id,'P0');
  db.exec("UPDATE rank_scores SET rev=0 WHERE id='P0'");
  for(const rows of Object.values((await load()).boards))assert.equal(rows[0].id,'P3');
  const fresh=await send(post('p0',scores(stage(2))));
  assert.equal(fresh.mine.stage.rank,51);assert.equal(fresh.mine.rush,null);
  assert.equal(db.prepare('SELECT count(*) AS n FROM rank_scores WHERE rev=0').get().n,3);
});
test('daily and total admission are atomic, independent of updates and not refunded on same-day deletion',async t=>{
  const {db,send,call}=fixture(t);
  await send();db.exec('UPDATE rank_budget SET used=499');
  const race=await Promise.all(['aa','bb'].map(name=>call('POST',post(name))));
  assert.deepEqual(race.map(r=>r.status).sort(),[200,429]);
  await check(await call('POST',post('cc')),429,'busy');
  await check(await call('DELETE',{id:race[0].status===200?'aa':'bb',key}),204);
  await check(await call('POST',post('cc')),429,'busy');
  assert.equal((await send(post(id,scores(stage(36,1))))).mine.stage.perfect,1);
  db.exec("UPDATE rank_budget SET day=date('now','-1 day'),total=19999");
  await send(post('cc'));
  assert.deepEqual({...db.prepare('SELECT total,used FROM rank_budget').get()},{total:20000,used:1});
  await check(await call('POST',post('dd')),429,'busy');
  await check(await call('POST',post(id,scores(),other)),409,'taken');
  assert.equal((await send(post(id,scores(stage(36,2))))).mine.stage.perfect,2);
  await check(await call('DELETE',{id:'CC',key}),204);await send(post('dd'));
});
test('deleting a player authenticates ownership, cascades across revisions and frees the ID',async t=>{
  const {db,send,call,load}=fixture(t);
  const body=post(id,scores(stage(),run(),run()));
  await send(body);db.exec('UPDATE rank_scores SET rev=0');await send(body);
  await check(await call('DELETE',{id,key:other}),403,'forbidden');
  assert.equal((await load()).boards.rush.length,1);
  await check(await call('DELETE',{id:id.toLowerCase(),key}),204);
  await check(await call('DELETE',{id,key}),404,'gone');
  await check(await call('PUT',body),404,'gone');
  for(const table of ['rank_players','rank_scores'])assert.deepEqual(db.prepare('SELECT * FROM '+table).all(),[]);
  assert.equal((await send(post(id,scores(stage(1)),other))).mine.stage.cleared,1);
});
test('production plans use ordered index seeks for all three lists and personal ranks',async t=>{
  const {env,db,send}=fixture(t),prepare=t.mock.method(env.DB,'prepare');
  await send(post(id,scores(stage(),run(),run())));
  const queries=prepare.mock.calls.map(c=>c.arguments[0]),tops=queries.filter(sql=>sql.includes('LIMIT 50'));
  assert.equal(tops.length,3);
  const plan=sql=>db.prepare('EXPLAIN QUERY PLAN '+sql).all().map(r=>r.detail).join('\n');
  for(const sql of tops){
    assert.match(plan(sql),/SEARCH rank_scores USING (?:COVERING )?INDEX rank_top/);
    assert.doesNotMatch(plan(sql),/SCAN|TEMP B-TREE/);
  }
  assert.match(plan(queries.find(q=>q.includes('AS rank'))),/INDEX rank_top/);
  assert.match(plan(queries.find(q=>q.includes('max(reached_at)'))),/INDEX rank_clock/);
});
test('malformed bodies, unknown fields, and out-of-range values never register',async t=>{
  const {call,db}=fixture(t);
  const bad=[null,[],{},stage(),{stage:stage(),draft:null},{...scores(),extra:null},scores(null),scores({cleared:2}),
    scores({...stage(),id}),scores(stage(-1)),scores(stage(37)),scores(stage(1.5)),scores(stage('1')),scores(stage(3,4)),scores(stage(4,-1)),scores(stage(5,1.2))];
  for(const board of ['draft','rush']){
    assert.deepEqual(cleanScores({...scores(stage(29)),[board]:run(1)})[board],run(1));
    for(const value of [0,{},[],{waves:18},{...run(),extra:true},run(0),run(19),run(2.1),run('2'),run(17,60),run(18,59),run(18,21601),run(18,60.1),run(18,'60')])bad.push({...scores(),[board]:value});
  }
  for(const record of bad){assert.equal(cleanScores(record),null);await check(await call('POST',post(id,record)),400,'invalid');}
  for(const body of [{id,key,scores:scores()},{id,key,rev:1},{...post(),save:{}},post('!'),post(id,scores(),other.toUpperCase())])await check(await call('POST',body),400,'invalid');
  await check(await call('POST',{...post(),rev:2}),409,'version');
  for(const method of ['DELETE','POST','PUT']){
    const body=method==='DELETE'?{id,key}:post();
    for(const invalid of [undefined,'{',null,[],{key},{id},{...body,key:null},{...body,id:123},{...body,extra:0},' '.repeat(8192)+JSON.stringify(body)])await check(await call(method,invalid),400,'invalid');
    for(const headers of [{origin:''},{origin:'https://othersite.example'},{'sec-fetch-site':'same-site'},{'content-type':'text/plain'},{'content-length':'8193'}])await check(await call(method,body,headers),400,'invalid');
    await check(await call(method,body,{},'?x=1'),400,'invalid');
  }
  await check(await call('GET',undefined,{},'?x=1'),400,'invalid');
  await check(await call('PATCH',post()),400,'invalid');
  assert.equal(db.prepare('SELECT total FROM rank_budget').get().total,0);
});
test('disabled, limiter failures, DB failure and rollback of a partial multi-board write',async t=>{
  const {call,env,db}=fixture(t);
  for(const setting of [undefined,false,true,'false']){
    env.RANKING_ENABLED=setting;
    await check(await call('POST',post()),503,'unavailable');
  }
  env.RANKING_ENABLED='true';
  const limiter=env.RANK_LIMITER;
  for(const unavailable of [null,{limit:()=>({success:false})}]){
    env.RANK_LIMITER=unavailable;
    for(const [method,body] of [['GET'],['DELETE',{id,key}],['POST',post()]])await check(await call(method,body),429,'busy');
  }
  env.RANK_LIMITER=limiter;
  db.exec("CREATE TRIGGER fail BEFORE INSERT ON rank_scores WHEN NEW.board='rush' BEGIN SELECT raise(ABORT,'fail'); END");
  await check(await call('POST',post(id,scores(stage(),run(),run()))),503,'unavailable');
  assert.deepEqual(db.prepare('SELECT * FROM rank_scores').all(),[]);
  assert.deepEqual(db.prepare('SELECT * FROM rank_players').all(),[]);
  assert.equal(db.prepare('SELECT used FROM rank_budget').get().used,0);
  env.DB=null;await check(await call('GET'),503,'unavailable');await check(await call('DELETE',{id,key}),503,'unavailable');
});
