'use strict';
const Voyage = (() => {
  const $ = id => document.getElementById(id);
  const el = (tag,text,cls) => Astra.text(tag,text,cls);
  const icon = name => Astra.icon(name);
  const labels = ['선봉','중견','대장'];
  const pref = (key,fallback) => {
    try { return JSON.parse(localStorage.getItem('dw63.'+key) ?? 'null') ?? fallback; }
    catch { return fallback; }
  };
  const enabled = {fx:pref('fx',true), motion:pref('motion',!matchMedia('(prefers-reduced-motion: reduce)').matches)};
  let audio;
  function chime(notes, duration=.14, type='sine') {
    if (!enabled.fx || !window.AudioContext) return;
    try {
      audio ??= new AudioContext();
      if (audio.state==='suspended') audio.resume().catch(()=>{});
      notes.forEach((freq,i)=>{
        const osc=audio.createOscillator(), gain=audio.createGain(), at=audio.currentTime+i*.067;
        osc.type=type; osc.frequency.value=freq;
        gain.gain.setValueAtTime(.0001,at);
        gain.gain.exponentialRampToValueAtTime(.047,at+.009);
        gain.gain.exponentialRampToValueAtTime(.0001,at+duration);
        osc.connect(gain).connect(audio.destination);
        osc.start(at); osc.stop(at+duration+.01);
      });
    } catch { /* Sound is optional on mobile WebViews. */ }
  }
  function option(key) {
    if (key) {
      enabled[key]=!enabled[key];
      try { localStorage.setItem('dw63.'+key,JSON.stringify(enabled[key])); } catch {}
    }
    document.body.dataset.motion=enabled.motion?'on':'off';
    for(const name of Object.keys(enabled)) {
      $(name).textContent=(name==='fx'?'효과음':'화면 연출')+(enabled[name]?' 켜짐':' 꺼짐');
      $(name).setAttribute('aria-pressed',enabled[name]);
    }
  }

  // Holding previews the action. Consume the synthetic click after releasing.
  function hold(button,inspect,release=()=>{}){
    let timeout,shown=false;
    button.addEventListener('pointerdown',event=>{
      if(!event.isPrimary||event.button!==0) return;
      shown=false;
      button.setPointerCapture(event.pointerId);
      timeout=setTimeout(()=>{
        if(!button.isConnected || button.disabled) return;
        shown=true;
        inspect();
      },345);
    });
    button.addEventListener('lostpointercapture',()=>{
      clearTimeout(timeout);
      if(shown) release();
    });
    button.addEventListener('contextmenu',e=>e.preventDefault());
    button.addEventListener('click',event=>{
      if(shown && event.detail){event.stopImmediatePropagation();event.preventDefault();}
      shown=false;
    },true);
  }
  function screen(id) {
    $('astra-toast').classList.remove('visible');
    if (id==='screen-study') {
      const {total,correct}=RPG.state.quiz_stats || {};
      $('quiz-stats').textContent=total?'이번 여정  ·  '+correct+' / '+total+' 정답':'오늘은 어디부터 읽어 볼까?';
    }
    if (id==='screen-title') {
      const record=Storage.loadDetailed(Storage.keys.SAVE);
      const data=record.data;
      if (record.ok && data && Number.isInteger(data.enemyScale))
        $('btn-start-load').querySelector('small').textContent=(Astra.modeNames[data.mode]||'여정')+'  ·  STAGE '+(data.enemyScale+1);
    }
  }
  function modeList() {
    const endless=RPG.tempGameType==='endless';
    document.querySelector('.mode-select-heading h3').textContent=endless?'끝없는 여정':'도전 여정';
    const list=$('mode-list');
    const symbols=['rumi','zeke','jasmine','phoenix','mimic','gray','luna','queen','chaos_mage','joker','fairy_queen','alchemist','guardian','ash','time_ruler','rumi_wedding'];
    for(const button of list.children) {
      const mode=button.id.slice(9);
      const unit=symbols[Object.keys(Astra.modeNames).indexOf(mode)];
      const img=ImageAssets.createImage(RPG.getCardData(unit)); img.alt='';
      button.prepend(img);
      button.addEventListener('click',()=>{
        const desc=$('mode-desc');
        desc.scrollTop=0;
        desc.textContent=desc.innerText.replace('기본 모드.\n(성공조건: 없음 / 무한)','동료를 뽑아 파티를 만들고, 여섯 상대를 돌파하세요. 한 바퀴마다 적이 강해집니다.').replaceAll('\n\n엔드리스 최고 기록\n','\n').replace('(성공조건: 없음 / 무한)','').replace(/\(성공조건: (\d+) 스테이지\)/,'목표 · $1스테이지');
        $('btn-enter-mode').textContent=Astra.modeNames[mode]+' 시작';
      });
    }
    list.firstElementChild?.click();
    list.scrollTop=0;
    $('btn-enter-mode').onclick=()=>{
      const mode=RPG.selectedModeId;
      const begin=()=>{
        if(RPG.initNewGame(mode)===false) return;
        $('modal-mode-select').classList.remove('active');
        if(!['factory','artifact_reserve','perfect_plan'].includes(mode)) RPG.toMenu();
        chime([523,659,784,1046],.42);
      };
      if (Storage.loadDetailed(Storage.keys.SAVE).reason==='missing') begin();
      else RPG.showConfirm('저장된 여정을 덮어쓰고 <b>'+Astra.modeNames[mode]+'</b>에서 새로 시작할까요?<br>기존 여정은 복구할 수 없어요.',begin);
    };
  }

  function availablePack(){
    return !['draft','puzzle','chaos','artifact_chaos'].includes(RPG.state.mode);
  }
  let drawing=false;
  function drawPack() {
    if(!availablePack() || document.body.dataset.screen!=='menu') return;
    if(RPG.state.tickets<3) return Astra.toast('티켓 3장이 필요해요.');
    drawing=true;
    try { for(let i=0;i<3;i++) RPG.openGacha(); } finally { drawing=false; }
    reward(3);
  }
  function reward(n=1) {
    const box=$('gacha-result');
    if(!$('modal-gacha').classList.contains('active')) return;
    const ids=RPG.state.inventory.slice(-n);
    const list=el('div','','pulls');
    $('gacha-title').textContent=n===1?'새로운 동료':'동료 모집';
    ids.forEach((id,i)=>{
      const c=RPG.getCardData(id);
      const button=Astra.cardButton(c,RPG.state.inventory.filter(v=>v===id).length,()=>RPG.showCardInfo(id));
      button.style.setProperty('--delay',i*.12+'s');
      list.append(button);
    });
    const notes=el('p',n===1?RPG.getCardData(ids[0]).trait.desc:'카드를 눌러 특성과 스킬을 확인하세요.');
    const next=el('button','편성하기','primary');
    next.onclick=()=>{ RPG.closeGachaModal(); RPG.openDeck(); };
    box.replaceChildren(list,notes,next);
    if(n===3) {
      const quick=el('button','추천 편성 적용','secondary');
      quick.onclick=()=>{ RPG.closeGachaModal(); suggest(); };
      box.append(quick);
    }
    box.dataset.count=n;
    Effects.reveal(list,ids);
    chime(ids.some(id=>['legend','epic','special'].includes(RPG.getCardData(id).grade))?[392,523,659,784,1047]:[523,659,784],.4);
  }
  function lobby() {
    const {deck,mode,inventory,enemyScale,gameType,hardMode}=RPG.state;
    const enemy=buildBattleEnemy(RPG);
    ImageAssets.load($('next-enemy-img'),enemy,{parent:$('next-enemy-img').parentElement,toggleParent:true,force:true});
    $('enemy-hint').textContent=Astra.elementNames[enemy.element]+'  ·  HP '+enemy.maxHp+'   〉';
    $('astra-mode').textContent=(gameType==='challenge'?'도전':'무한')+'  /  '+Astra.modeNames[mode]+(hardMode?'  HARD':'');
    const trail=document.querySelector('.trail');
    trail.replaceChildren();
    for(let i=0;i<6;i++) trail.append(el('i','',i===enemyScale%6?'now':i<enemyScale%6?'behind':''));
    const count=deck.filter(Boolean).length;
    const have=inventory.length;
    $('astra-party').classList.toggle('waiting',!have);
    $('suggest').disabled=!have;
    $('suggest').textContent=have?'추천 편성  ↗':'보유 0장';
    for(const [i,button] of [...$('astra-party').children].entries()){
      button.firstChild.textContent=labels[i];
      if(deck[i]){
        const c=RPG.getCardData(deck[i]);
        const effective=Logic.getElementalMultiplier(c.element,enemy.element)>1 || c.trait.type==='all_advantage';
        if(effective){
          const badge=button.querySelector('small');
          badge.textContent=Astra.elementNames[c.element]+' · 피해 +20%';
          badge.classList.add('advantage');
        }
      }else{
        button.querySelector('strong').textContent='빈자리';
        button.querySelector('small').textContent=have?'카드 선택':'모집 대기';
        button.querySelector('.portrait').replaceChildren(icon(have?'cards':'star'));
        if(!have) button.onclick=()=>Astra.toast('먼저 아래에서 동료를 모집하세요.');
      }
    }

    $('pack').hidden=!availablePack();
    $('pack').disabled=RPG.state.tickets<3;
    $('btn-challenge-gacha').innerHTML='도전 뽑기<small>퀴즈 1문제</small>';
    if(mode!=='puzzle') $('btn-normal-gacha').innerHTML='1장 뽑기<small>티켓 1장</small>';
    $('pack').innerHTML='3장 뽑기<small>티켓 3장</small>';
    $('btn-normal-gacha').disabled=mode!=='puzzle'&&RPG.state.tickets<1;
    $('btn-challenge-gacha').disabled=RPG.state.tickets<1;
    const needPuzzle=mode==='puzzle'&&!RPG.state.puzzlePiecesClaimed;
    const ready=count>0 && !needPuzzle && (mode!=='puzzle'||count===3);
    const action=ready?'전투 출전':needPuzzle?'퍼즐 조각 획득':have?'파티 편성':mode==='draft'?'드래프트 시작':RPG.state.tickets>=3&&availablePack()?'동료 3장 뽑기':RPG.state.tickets?'동료 1장 뽑기':'축복의 제단';
    $('astra-depart').replaceChildren(icon(ready?'sword':have?'cards':'star'),el('span',action),icon('arrow'));
    $('astra-depart').disabled=false;
    $('astra-depart-help').textContent=ready? (count===3?'동료를 누르면 편성을 바꿀 수 있어요.':count+'명으로 출전해요. 최대 3명까지 편성할 수 있어요.'):
      have?'추천 편성으로 바로 준비하거나 직접 순서를 정하세요.':mode==='draft'?'후보 중 세 명을 골라 파티를 구성하세요.':needPuzzle?'퀴즈로 첫 카드를 모으세요.':'뽑은 동료를 파티에 넣으면 출전할 수 있어요.';
  }
  function depart(){
    const s=RPG.state;
    if(s.mode==='puzzle'&&!s.puzzlePiecesClaimed) return RPG.openPuzzlePieces();
    if(s.deck.some(Boolean)&&(s.mode!=='puzzle'||s.deck.every(Boolean))) return RPG.startBattleInit();
    if(s.inventory.length) return RPG.openDeck();
    if(s.mode==='draft') return RPG.startDraft();
    if(s.tickets>=3&&availablePack()) return drawPack();
    return s.tickets?RPG.openGacha():RPG.openChaosBlessing();
  }

  function scout(){
    const e=buildBattleEnemy(RPG);
    RPG.openInfoModal(e.name,'<p class="statline">HP '+e.hp+'　 물리 방어 '+e.def+'　 마법 방어 '+e.mdef+'</p>'+
      e.skills.map(s=>SkillDisplay.html(s,{entity:e,enemy:true})).join(''));
  }
  function route(){
    const {enemyScale,mode,gameType}=RPG.state;
    const base=enemyScale-enemyScale%6;
    const goal=GameUtils.getClearStage(mode,gameType);
    const text=Number.isFinite(goal)?goal+'스테이지 돌파 목표':RPG.getEndlessRecordText(mode);
    RPG.openInfoModal('여정 지도','<p>'+text+'</p><div class="route"></div><p>표시된 기본 경로에 숨은 보스가 나타날 수 있어요.</p>');
    ENDLESS_ENEMY_ROTATION.forEach((id,i)=>{
      const current=base+i===enemyScale;
      const e=current?RPG.getCurrentStageEnemyData():RPG.getEnemyDataById(id);
      const row=el('div','',current?'here':'');
      row.append(el('b',String(base+i+1).padStart(2,'0')),ImageAssets.createImage(e),el('span',e.name),el('small',current?'현재':base+i<enemyScale?'완료':Astra.elementNames[e.element]));
      document.querySelector('.route').append(row);
    });
  }

  // Rank only owned copies. Prefer placement traits, earlier setup and a finisher.
  let previous;
  function suggest(){
    if(!RPG.state.inventory.length) return;
    const foe=RPG.getCurrentStageEnemyData();
    const pool=RPG.state.inventory.slice();
    const selected=[null,null,null];
    for(const slot of pool.length>=3?[2,0,1]:[0,1]){
      if(!pool.length) break;
      const score=id=>{
        const c=RPG.getCardData(id);
        const s=c.stats;
        const role=slot===2?'dealer':slot===0?'buffer':'debuffer';
        return s.hp/5+s.atk+s.matk+(s.def+s.mdef)/2+(c.role===role?52:0)
          +(c.trait.pos===slot?110:0)
          +(Logic.getElementalMultiplier(c.element,foe.element)>1||c.trait.type==='all_advantage'?50:0)+(selected.includes(id)?-35:0)
          +Math.max(0,...c.skills.map(skill=>Math.min(5,skill.val||0)))*15;
      };
      pool.sort((a,b)=>score(b)-score(a));
      selected[slot]=pool.shift();
    }
    previous=RPG.state.deck.slice();
    RPG.state.deck=selected;
    if(document.body.dataset.screen==='deck') refreshDeck();
    else { RPG.toMenu(); Astra.toast('추천 편성 완료 · 배치 특성과 역할을 반영했어요.'); }
    chime([440,659,880]);
  }
  function undo(){
    if(!previous) return;
    [RPG.state.deck,previous]=[previous,RPG.state.deck];
    refreshDeck();
  }
  function refreshDeck(){
    RPG.updateDeckSlots();
    const empty=RPG.state.deck.indexOf(null);
    RPG.selectDeckSlot(empty<0?Math.max(0,RPG.selectedSlot):empty);
  }
  function highlight(){
    const {deck,inventory}=RPG.state;
    $('undo').disabled=!previous;
    const filled=deck[RPG.selectedSlot];
    $('deck-hint').disabled=!filled;
    $('deck-hint').textContent=labels[RPG.selectedSlot]+(filled?' 상세  〉':'에 배치');
    for(const button of $('deck-card-list').querySelectorAll('[data-card-id]')) {
      const id=button.dataset.cardId;
      const used=deck.filter(x=>x===id).length;
      const total=inventory.filter(x=>x===id).length;
      button.dataset.used=used?'yes':'no';
      button.querySelector('.card-meta span:last-child').textContent=used?used+'/'+total+' 배치':'×'+total;
    }
  }
  function details(){
    const id=RPG.state.deck[RPG.selectedSlot];
    if(id) RPG.showCardInfo(id);
  }
  function openDeck(){
    previous=null;
    RPG.showScreen('screen-deck');
    RPG.selectedSlot=0;
    RPG.renderCardList('deck-card-list',RPG.state.inventory,id=>{
      const {deck,inventory}=RPG.state;
      const slot=RPG.selectedSlot;
      previous=deck.slice();
      if(deck[slot]===id) deck[slot]=null;
      else{
        if(deck.filter(v=>v===id).length>=inventory.filter(v=>v===id).length) deck[deck.indexOf(id)]=deck[slot];
        deck[slot]=id;
      }
      refreshDeck();
    });
    const foe=RPG.getCurrentStageEnemyData();
    for(const button of $('deck-card-list').querySelectorAll('[data-card-id]')){
      const card=RPG.getCardData(button.dataset.cardId);
      const strong=Logic.getElementalMultiplier(card.element,foe.element)>1||card.trait.type==='all_advantage';
      if(strong){
        const stat=button.querySelector('.card-meta span');
        stat.append(' ↑');
        stat.classList.add('advantage');
      }
      hold(button,()=>RPG.showCardInfo(card.id));
    }
    if(!RPG.state.inventory.length){
      const go=el('button','로비에서 동료 모집하기','secondary empty-action');
      go.onclick=()=>RPG.toMenu();
      $('deck-card-list').append(go);
    }
    refreshDeck();
  }
  function init(){
    Effects.init();
    const theme=Astra.setTheme.bind(Astra);
    Astra.setTheme=name=>{
      theme(name);
      document.querySelector('meta[name=theme-color]').content=getComputedStyle(document.body).getPropertyValue('--night').trim();
    };
    Astra.setTheme(document.body.dataset.theme);
    option();
    document.addEventListener('click',e=>{
      if(e.isTrusted&&e.target.closest('button')&&!e.target.closest('.skill-btn')) chime([784],.065);
    },true);
    for(let i=0;i<18;i++){
      const dot=el('i','');
      dot.style.cssText='left:'+i*5.5+'%;top:'+(20+i*31%77)+'%;animation-delay:-'+i*1.32+'s';
      document.querySelector('.light-dust').append(dot);
    }
    const type=document.querySelector('#modal-type-select .modal-content');
    type.querySelector('h3').textContent='여정 선택';
    type.querySelector('p').textContent='처음이라면 무한 여정의 오리진에서 시작하세요.';
    const [infinite,challenge]=type.querySelectorAll('button');
    infinite.innerHTML='<small>ENDLESS</small>무한 여정<span>한계 없이 최고 기록에 도전</span>';
    challenge.innerHTML='<small>CHALLENGE</small>도전 여정<span>특별한 규칙으로 목표 스테이지 돌파</span>';
    const cancel=document.querySelector('#modal-mode-select .modal-content>button:last-child');
    cancel.textContent='여정 다시 선택';
    cancel.onclick=()=>{$('modal-mode-select').classList.remove('active'); RPG.openTypeSelect();};
    const notify=Astra.toast.bind(Astra);
    Astra.toast=message=>{
      notify(message);
      if(message.length<36){
        clearTimeout(Astra.toastTimer);
        Astra.toastTimer=setTimeout(()=>$('astra-toast').classList.remove('visible'),1550);
      }
    };
    const alert=RPG.showAlert.bind(RPG);
    RPG.showAlert=msg=>['저장되었습니다.','불러오기 완료'].includes(msg)?Astra.toast(msg):alert(msg);
    Astra.hook('showScreen',screen);
    Astra.hook('openModeSelect',modeList);
    Astra.hook('runGacha',()=>{ if(!drawing&&!CardChainChallenge.settling) reward(); });
    Astra.hook('closeGachaModal',()=>{if(document.body.dataset.screen==='menu') lobby();});

    // Quiz outcomes can update the ticket count without revisiting the lobby.
    let lastTickets;
    new MutationObserver(()=>{
      if(document.body.dataset.screen!=='menu'||RPG.state.tickets===lastTickets) return;
      lastTickets=RPG.state.tickets;
      lobby();
    }).observe($('ui-tickets'),{childList:true,subtree:true,characterData:true});
    Astra.hook('selectDeckSlot',highlight);
    RPG.openDeck=openDeck;
    const cardButton=Astra.cardButton.bind(Astra);
    Astra.cardButton=(card,count,click)=>{
      const button=cardButton(card,count,click);
      button.dataset.element=card.element;
      button.append(el('span',Astra.gradeNames[card.grade],'rarity'));
      if (button.ariaLabel) button.title=button.ariaLabel;
      return button;
    };
    const scope=$('collection-scope');
    Astra.allCards=true;
    const collection=Astra.renderCollection.bind(Astra);
    Astra.renderCollection=()=>{
      collection();
      scope.textContent=Astra.allCards?'보유만':'전체 보기';
      scope.setAttribute('aria-pressed',String(!Astra.allCards));
      $('collection-title').textContent=Astra.allCards?'전체 도감':'보유 카드';
    };
    screen('screen-title');
  }
  // Install before Astra registers its menu, folder and confirmed-shuffle callbacks.
  const render=Astra.renderParty.bind(Astra);
  Astra.renderParty=()=>{
    render();
    if(document.body.dataset.screen==='menu') lobby();
  };
  document.addEventListener('DOMContentLoaded',init);
  return {hold,details,depart,scout,route,suggest,undo,drawPack,option,chime,enabled};
})();
