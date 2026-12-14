import {BOARDS,RANK_REV,rankIdKey} from '../../src/ranking-schema.js';

const register=`INSERT INTO rank_players(id,key_hash)
  SELECT ?,? FROM rank_budget WHERE total<20000 AND (day<>date('now') OR used<500)
  ON CONFLICT(id) DO NOTHING`;
// Serialize equal clock ticks in commit order, including improvements by older IDs.
const improve=`INSERT INTO rank_scores(id,hidden,rev,board,cleared,perfect,waves,seconds,reached_at)
  SELECT id,hidden,?,?,?,?,?,?,max(?,coalesce((SELECT max(reached_at) FROM rank_scores),0)+1)
  FROM rank_players WHERE id=? AND key_hash=?
  ON CONFLICT(id,rev,board) DO UPDATE SET
    cleared=excluded.cleared,perfect=excluded.perfect,waves=excluded.waves,
    seconds=excluded.seconds,reached_at=excluded.reached_at
  WHERE (excluded.progress_order,excluded.tie_order)<(progress_order,tie_order)`;
const top=`SELECT id,cleared,perfect,waves,seconds FROM rank_scores
  WHERE rev=? AND board=? AND hidden=0
  ORDER BY progress_order,tie_order,reached_at,id LIMIT 50`;
// Row-value comparison seeks only on its first column, so a tie of thousands would be read in full. These four disjoint
// ranges read just the rows ahead of the player.
const mine=`SELECT me.board,me.cleared,me.perfect,me.waves,me.seconds,1+(
  (SELECT count(*) FROM rank_scores s WHERE s.rev=me.rev AND s.board=me.board AND s.hidden=0 AND s.progress_order<me.progress_order)
 +(SELECT count(*) FROM rank_scores s WHERE s.rev=me.rev AND s.board=me.board AND s.hidden=0 AND s.progress_order=me.progress_order AND s.tie_order<me.tie_order)
 +(SELECT count(*) FROM rank_scores s WHERE s.rev=me.rev AND s.board=me.board AND s.hidden=0 AND s.progress_order=me.progress_order AND s.tie_order=me.tie_order AND s.reached_at<me.reached_at)
 +(SELECT count(*) FROM rank_scores s WHERE s.rev=me.rev AND s.board=me.board AND s.hidden=0 AND s.progress_order=me.progress_order AND s.tie_order=me.tie_order AND s.reached_at=me.reached_at AND s.id<me.id)
) AS rank FROM rank_scores me WHERE me.id=? AND me.rev=? AND me.hidden=0
  AND EXISTS(SELECT 1 FROM rank_players WHERE id=me.id AND key_hash=?)`;
const fields=(board,row)=>board==='stage'?{cleared:row.cleared,perfect:row.perfect}:{waves:row.waves,seconds:row.seconds};
async function digest(key){
  const hash=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(key));
  return Array.from(new Uint8Array(hash),b=>b.toString(16).padStart(2,'0')).join('');
}
export async function rankings(db,input){
  const batch=[],add=(sql,...args)=>batch.push(db.prepare(sql).bind(...args))-1;
  let owner,personal;
  if(input){
    const {id,key,scores,join}=input,name=rankIdKey(id),hash=await digest(key);
    // Every mutation checks ownership inside the same transaction as admission.
    if(!scores){
      const [lookup]=await db.batch([
        db.prepare('SELECT key_hash=? AS owns FROM rank_players WHERE id=?').bind(hash,name),
        db.prepare('DELETE FROM rank_players WHERE id=? AND key_hash=?').bind(name,hash),
      ]);
      const player=lookup.results[0];
      return !player?[404,{error:'gone'}]:player.owns?[204]:[403,{error:'forbidden'}];
    }
    // Only an explicit registration creates an ID: an old backup or a second window must not bring a deleted one back.
    if(join)add(register,id,hash);
    owner=add('SELECT id,key_hash=? AS owns FROM rank_players WHERE id=?',hash,name);
    const now=Date.now()*1000;
    for(const board of BOARDS){
      const score=scores[board];
      if(score)add(improve,RANK_REV,board,score.cleared??null,score.perfect??null,score.waves??null,score.seconds??null,now,name,hash);
    }
    personal=add(mine,name,RANK_REV,hash);
  }
  const lists=BOARDS.map(board=>add(top,RANK_REV,board)),results=await db.batch(batch);
  const data={rev:RANK_REV,boards:{}};
  if(input){
    const player=results[owner].results[0];
    if(!player)return input.join?[429,{error:'busy'}]:[404,{error:'gone'}];
    if(!player.owns)return [409,{error:'taken'}];
    data.mine={id:player.id,stage:null,draft:null,rush:null};
    for(const row of results[personal].results)data.mine[row.board]={rank:row.rank,...fields(row.board,row)};
  }
  BOARDS.forEach((board,i)=>{
    data.boards[board]=results[lists[i]].results.map((row,index)=>({rank:index+1,id:row.id,...fields(board,row)}));
  });
  return [200,data];
}
