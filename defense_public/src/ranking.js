import {RANK_REV,BOARDS,MAX_STAGE,MAX_WAVES,cleanRankId,rankIdKey,cleanRankKey,cleanScores,cleanBoardScore,compareScores,exactFields} from './ranking-schema.js';

export function newRankKey(){
  return Array.from(crypto.getRandomValues(new Uint8Array(16)),b=>b.toString(16).padStart(2,'0')).join('');
}
export function rankScores(profile){
  const {cleared,perfect=[]}=profile,abyssBest=profile.abyssBest?.rev===RANK_REV?profile.abyssBest:null;
  const stage={cleared,perfect:new Set(perfect.filter(n=>Number.isInteger(n)&&n>=1&&n<=cleared)).size};
  const abyss=(board,best)=>cleared===MAX_STAGE&&best?cleanBoardScore(board,{waves:best.round,seconds:best.round===MAX_WAVES?best.seconds??null:null}):null;
  return {stage,draft:abyss('draft',abyssBest?.weekly),rush:abyss('rush',abyssBest?.monthly)};
}
const validId=id=>typeof id==='string'&&cleanRankId(id)===id;
function validRow(board,row,personal){
  if(!row||!Number.isSafeInteger(row.rank)||row.rank<1)return false;
  const {rank,...rest}=row;
  if(personal)return !!cleanBoardScore(board,rest);
  const {id,...score}=rest;
  return validId(id)&&!!cleanBoardScore(board,score);
}
function validData(data,id){
  if(!exactFields(data,id?['rev','boards','mine']:['rev','boards'])||data.rev!==RANK_REV||!exactFields(data.boards,BOARDS))return false;
  const {boards,mine}=data;
  if(id&&(!exactFields(mine,['id',...BOARDS])||!validId(mine.id)||rankIdKey(mine.id)!==rankIdKey(id)))return false;
  for(const board of BOARDS){
    const rows=boards[board],seen=new Set();
    if(!Array.isArray(rows)||rows.length>50)return false;
    for(const [i,row] of rows.entries()){
      if(!validRow(board,row,false)||row.rank!==i+1||i&&compareScores(board,rows[i-1],row)>0)return false;
      const key=rankIdKey(row.id);
      if(seen.has(key))return false;
      seen.add(key);
    }
    if(!mine)continue;
    const own=mine[board],listed=rows.find(row=>rankIdKey(row.id)===rankIdKey(id));
    if(own===null){if(listed)return false;continue;}
    if(!validRow(board,own,true))return false;
    if(listed){
      if(listed.id!==mine.id||listed.rank!==own.rank||compareScores(board,listed,own)!==0)return false;
    }else if(rows.length!==50||own.rank<=50||compareScores(board,rows[49],own)>0)return false;
  }
  return !mine||(!mine.draft&&!mine.rush)||mine.stage?.cleared===MAX_STAGE;
}
const failure=error=>({ok:false,error});
const errors={400:['invalid'],403:['forbidden'],404:['invalid'],409:['version','taken'],429:['busy'],503:['unavailable']};
async function decode(response,method,id){
  if(method==='DELETE'&&response.status===204)return {ok:true,data:null};
  const body=await response.json();
  if(response.status===200&&method!=='DELETE'&&validData(body,id))return {ok:true,data:body};
  if(exactFields(body,['error'])&&errors[response.status]?.includes(body.error))return failure(body.error);
  return failure('network');
}
export function createRanking({enabled,send=globalThis.fetch,timeout=6000}={}){
  enabled=enabled===true;
  async function request(method,input){
    if(!enabled)return failure('unavailable');
    let timer;
    try{
      let body;
      if(method!=='GET'){
        const id=cleanRankId(input?.id),key=cleanRankKey(input?.key);
        if(!id||!key)return failure('invalid');
        body={id,key};
        if(method==='POST'){
          const scores=cleanScores(input.scores);
          if(!scores)return failure('invalid');
          body={rev:RANK_REV,id,key,scores};
        }
      }
      const controller=new AbortController();
      const options={method,credentials:'omit',referrerPolicy:'no-referrer',redirect:'error',cache:'no-store',signal:controller.signal};
      if(body){options.headers={'Content-Type':'application/json'};options.body=JSON.stringify(body);}
      // Bound body decoding too, even for adapters that ignore abort.
      const limit=new Promise(resolve=>{timer=setTimeout(()=>{controller.abort();resolve(failure('network'));},timeout);});
      const result=Promise.resolve(send('/api/rank',options)).then(res=>decode(res,method,body?.id));
      return await Promise.race([result,limit]);
    }catch{return failure('network');}
    finally{clearTimeout(timer);}
  }
  return {enabled,load:()=>request('GET'),submit:input=>request('POST',input),leave:input=>request('DELETE',input)};
}
