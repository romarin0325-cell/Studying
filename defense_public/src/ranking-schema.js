export const RANK_REV=1,MAX_STAGE=36,MAX_WAVES=18;
export const BOARDS=Object.freeze(['stage','draft','rush']);
export function cleanRankId(text){
  if(typeof text!=='string')return null;
  const id=text.normalize('NFC').trim();
  return /^[가-힣A-Za-z0-9_]{2,12}$/u.test(id)?id:null;
}
export const rankIdKey=id=>id.toLowerCase();
export const cleanRankKey=key=>typeof key==='string'&&/^[0-9a-f]{32}$/.test(key)?key:null;
export const exactFields=(obj,keys)=>!!obj&&typeof obj==='object'&&!Array.isArray(obj)&&Object.keys(obj).length===keys.length&&keys.every(k=>Object.hasOwn(obj,k));
const integer=(n,min,max)=>Number.isInteger(n)&&n>=min&&n<=max;
export function cleanBoardScore(board,score){
  if(board==='stage'){
    if(!exactFields(score,['cleared','perfect']))return null;
    const {cleared,perfect}=score;
    return integer(cleared,0,MAX_STAGE)&&integer(perfect,0,cleared)?{cleared,perfect}:null;
  }
  if(!exactFields(score,['waves','seconds']))return null;
  const {waves,seconds}=score;
  // Reaching wave 18 without winning still counts, but has no clear time.
  return integer(waves,1,MAX_WAVES)&&(seconds===null||waves===MAX_WAVES&&integer(seconds,60,21600))?{waves,seconds}:null;
}
export function cleanScores(scores){
  if(!exactFields(scores,BOARDS))return null;
  const stage=cleanBoardScore('stage',scores.stage);
  if(!stage)return null;
  const result={stage,draft:null,rush:null};
  for(const board of ['draft','rush']){
    if(scores[board]===null)continue;
    const score=cleanBoardScore(board,scores[board]);
    if(stage.cleared!==MAX_STAGE||!score)return null;
    result[board]=score;
  }
  return result;
}
export function compareScores(board,a,b){
  if(board==='stage')return b.cleared-a.cleared||b.perfect-a.perfect;
  return b.waves-a.waves||(a.seconds??21601)-(b.seconds??21601);
}
