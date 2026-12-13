// The ranking sheet of the public web edition: three boards, one ID, no login. Nothing is sent until the player
// registers an ID; after that a record goes out by itself when it improves. All network code is in ranking.js.
import {newRankKey,rankScores} from './ranking.js';
import {BOARDS,MAX_STAGE,MAX_WAVES,cleanRankId,rankIdKey} from './ranking-schema.js';

const NAMES={stage:'스테이지',draft:'유성 드래프트',rush:'만월 토벌전'};
const EMPTY={stage:'아직 등록된 기록이 없어요.',draft:`심연 난이도 기록만 올라와요. 심연은 스테이지 ${MAX_STAGE} 클리어 후 열려요.`,rush:`심연 난이도 기록만 올라와요. 심연은 스테이지 ${MAX_STAGE} 클리어 후 열려요.`};
const ERRORS={taken:'이미 쓰고 있는 ID예요. 다른 ID를 입력해 주세요.',invalid:'ID는 한글·영문·숫자·_ 2~12자로 입력해 주세요.',forbidden:'이 기기에서 등록한 ID가 아니에요.',
  version:'게임이 업데이트됐어요. 새로고침한 뒤 다시 시도해 주세요.',busy:'지금은 요청이 많아요. 잠시 뒤 다시 시도해 주세요.',unavailable:'랭킹을 잠시 쉬고 있어요.',network:'랭킹에 연결하지 못했어요.'};
export const clearTime=s=>`${Math.floor(s/60)}:${String(s%60).padStart(2,'0')}`;
// What one row says: how far, and the tie-breaker under it.
export function rankScoreText(board,row){
  if(board==='stage')return {main:`스테이지 ${row.cleared}`,sub:row.perfect?`퍼펙트 ${row.perfect}`:''};
  const unit=board==='draft'?'웨이브':'보스';
  return row.seconds!==null?{main:'완주',sub:clearTime(row.seconds)}:{main:`${unit} ${row.waves}/${MAX_WAVES}`,sub:''};
}

const FRESH=60000;
export function rankingView({ranking,profile,act,storage,sentKey,show,isOpen,escapeText,icon,toast,blocked=()=>false,clock=Date.now}){
  let board='stage',data=null,at=0,busy=false,error='',draft='',request=0,pending=null,joining=false;
  const me=()=>profile().rank||null;
  const scores=()=>JSON.stringify(rankScores(profile()));
  const sent=()=>{try{return storage.getItem(sentKey);}catch{return null;}};
  const remember=value=>{try{if(value===null)storage.removeItem(sentKey);else storage.setItem(sentKey,value);}catch{}};
  const row=(r,own)=>{const t=rankScoreText(board,r);return `<li class="rank-row${own?' mine':''}" data-top="${r.rank<=3?r.rank:''}"><b>${r.rank}</b><span>${escapeText(r.id)}</span><em>${t.main}${t.sub?`<small>${t.sub}</small>`:''}</em></li>`;};
  function list(){
    if(!data)return busy?'<p class="empty rank-wait">불러오는 중이에요.</p>':`<p class="empty">${escapeText(error||ERRORS.network)}</p>`;
    const rows=data.boards[board],mine=data.mine?.[board],name=data.mine?.id;
    if(!rows.length)return `<p class="empty">${EMPTY[board]}</p>`;
    const listed=mine&&rows.some(r=>rankIdKey(r.id)===rankIdKey(name));
    return `<ol class="rank-list">${rows.map(r=>row(r,name&&rankIdKey(r.id)===rankIdKey(name))).join('')}${mine&&!listed?row({...mine,id:name},true):''}</ol>`;
  }
  function body(){
    const tabs=`<div class="tabbar rank-tabs">${BOARDS.map(b=>`<button data-rank-board="${b}" aria-pressed="${board===b}"><b>${NAMES[b]}</b>${b==='stage'?'':'<small>심연</small>'}</button>`).join('')}</div>`;
    const join=me()?'':`<form class="rank-join" id="rank-form"><label for="rank-id">랭킹에 표시할 ID</label><div><input id="rank-id" maxlength="12" autocomplete="off" spellcheck="false" placeholder="2~12자" value="${escapeText(draft)}"><button class="primary" type="submit" ${joining?'disabled':''}>등록</button></div>
      <p class="${error?'rank-error':''}" role="status">${escapeText(error||'등록하면 ID와 최고 기록이 모두에게 보여요. 그다음부터는 기록이 자동으로 올라가요.')}</p></form>`;
    return tabs+join+list();
  }
  function render(){
    const id=me()?.id;draft=input()??draft;
    show('랭킹',id?`내 ID · ${id}`:'',body(),`<div class="dialog-buttons">${id?'<button class="secondary" data-action="rank-leave-ask">등록 취소</button>':''}<button class="primary" data-action="close">확인</button></div>`,'ranking');
  }
  const repaint=()=>{if(isOpen())render();};
  // One answer fills the sheet; an older answer never replaces a newer one.
  async function call(run){
    const turn=++request;busy=true;error='';repaint();
    const out=await run();
    if(turn!==request)return null;
    busy=false;
    if(out.ok&&out.data){data=out.data;at=clock();}
    else if(!out.ok)error=ERRORS[out.error]||ERRORS.network;
    return out;
  }
  async function send(identity){
    const value=scores(),out=await call(()=>ranking.submit({...identity,scores:JSON.parse(value)}));
    if(out?.ok)remember(value);
    return out;
  }
  const ready=()=>ranking.enabled&&!blocked();
  return {
    get enabled(){return ready();},
    open(){
      render();
      const id=me();
      if(id&&sent()!==scores())void send(id).then(repaint);
      else if(!data||clock()-at>FRESH)void (id?send(id):call(()=>ranking.load())).then(repaint);
    },
    tab(next){if(BOARDS.includes(next)){board=next;render();}},
    async register(text){
      if(joining)return;
      const id=cleanRankId(text);
      if(!id){error=ERRORS.invalid;render();return;}
      // The same key is used again for the same ID, so an answer lost on the way cannot lock the player out of it.
      if(pending?.id!==id)pending={id,key:newRankKey()};
      joining=true;
      const identity=pending,out=await send(identity);joining=false;
      if(out?.ok){if(act('rank',identity,false).ok){draft='';pending=null;toast(`${id} · 랭킹에 등록했어요`);}}
      repaint();
    },
    askLeave(){show('랭킹 등록을 취소할까요?',me()?.id||'','<p class="subtext">랭킹에서 내 ID와 기록이 지워져요. 게임 진행은 그대로예요.</p>','<div class="dialog-buttons"><button class="secondary" data-action="ranking">돌아가기</button><button class="primary danger" data-action="rank-leave">등록 취소</button></div>','rank-leave');},
    async leave(){
      const id=me();if(!id)return;
      const out=await call(()=>ranking.leave(id));
      // An unknown ID is already gone from the server.
      if(out?.ok||out?.error==='invalid'){act('rank',{});remember(null);data=null;error='';this.open();toast('랭킹 등록을 취소했어요');}
      else if(out)toast(error);
    },
    // After a battle: send an improved record and say where it landed. A failed send is tried again next time.
    async update(){
      const id=me();if(!ready()||!id||sent()===scores())return;
      const before=sent(),out=await send(id);if(!out?.ok)return;
      const old=before?JSON.parse(before):{},now=rankScores(profile()),rose=BOARDS.filter(b=>now[b]&&JSON.stringify(now[b])!==JSON.stringify(old[b]??null)&&data.mine?.[b]);
      if(rose.length&&!isOpen())toast(rose.map(b=>`${NAMES[b]} 랭킹 ${data.mine[b].rank}위`).join(' · '));
    },
  };
  function input(){return globalThis.document?.getElementById('rank-id')?.value;}
}
