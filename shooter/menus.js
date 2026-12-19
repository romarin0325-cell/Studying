import { HEROES, DUNGEONS } from './content.js';
import { artifactText, ARTIFACTS, COLLECTIBLE_ARTIFACTS, DIFFICULTIES, COSTUMES, COSTUME_TIERS, dayKey, weekKey, weeklyEvent, dailyHeroes, heroAvailable, unlockHero, drawArtifact, purchaseCostume, equipCostume, achievementProgress, purchaseShopItem, useRandomResetTicket, randomRemaining, RANDOM_DAILY_LIMIT } from './meta.js';
import { LIBRARY, makeQuestion, recordAnswer } from './learning.js';
import { reviewableMistakes, claimReviewReward } from './learning.js';
import { TutoringUI } from './tutoring-ui.js';
import { icon } from './icons.js';
const esc = value => String(value ?? '').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
function economySnapshot(profile) {
  return { dreamShards: profile.dreamShards, randomResetTickets: profile.randomResetTickets, randomDraws: { ...profile.randomDraws }, owned: [...profile.owned], tickets: profile.tickets.map(ticket => ({ ...ticket })), costumesOwned:[...profile.costumesOwned], costumesEquipped:{...profile.costumesEquipped}, costumeTickets:{...profile.costumeTickets} };
}
function restoreEconomy(profile, snap) {
  profile.dreamShards = snap.dreamShards; profile.randomResetTickets = snap.randomResetTickets; profile.randomDraws = { ...snap.randomDraws };
  profile.owned.splice(0, profile.owned.length, ...snap.owned); profile.tickets.splice(0, profile.tickets.length, ...snap.tickets.map(ticket => ({ ...ticket })));
  profile.costumesOwned=snap.costumesOwned;profile.costumesEquipped=snap.costumesEquipped;profile.costumeTickets=snap.costumeTickets;
}
const $ = id => document.getElementById(id);
const all = (selector, run) => document.querySelectorAll(selector).forEach(run);
const RARITY = { normal: { name: '일반', stars: 1 }, rare: { name: '레어', stars: 2 }, epic: { name: '에픽', stars: 3 } };
// A short question or result window: coloured title plate, text, and its buttons in a fixed place below.
export const popup = ({ chip = '', title, body = '', actions = '', tone = '' }) => `<header class="pop-head ${tone}">${chip ? `<span class="small-caps">${chip}</span>` : ''}<h2>${title}</h2></header><div class="pop-body">${body}</div>${actions ? `<footer class="pop-actions">${actions}</footer>` : ''}`;
export class CampaignUI {
  constructor(options) { Object.assign(this,options); }
  relicImage(id){return `<img src="${this.art.urls.relics[ARTIFACTS.findIndex(a=>a.id===id)]}" alt="">`;}
  offerQuiz(title,copy,yes,no) {
    this.setModal(popup({title:esc(title),body:`<p class="intro-copy">${esc(copy)}</p>`,actions:'<button class="secondary" id="quiz-decline">아니오</button><button class="primary" id="quiz-accept">퀴즈 도전</button>'}));
    $('quiz-accept').onclick=yes; $('quiz-decline').onclick=()=>{this.closeModal();no();};
  }
  chooseHero(index,done,failed=()=>this.closeModal()) {
    if(HEROES[index]?.hidden) return failed();
    if(heroAvailable(this.profile,index)) return done();
    this.offerQuiz(`${HEROES[index].name} 선택`, '오늘은 쉬는 날인 수호자예요. 문법 퀴즈를 맞히면 오늘 하루 함께할 수 있어요.',
      ()=>this.quiz('grammar','문법 퀴즈', correct=>{if(correct){unlockHero(this.profile,index);this.save();done();}else failed();}),failed);
  }
  quiz(kind,title,done,provided = null,review=false) {
    title=kind==='grammar'?'문법 퀴즈':kind==='vocab'?'단어 퀴즈':'숙어 퀴즈';
    const q=provided || makeQuestion(kind), lecture=q.lecture || LIBRARY.grammar.find(l=>l.id===q.lectureId);
    let resolved=false;
    const answerScreen=()=>{
      this.setModal(popup({title:esc(title),body:`<p class="quiz-prompt">${esc(q.prompt)}</p><div id="answers">${q.options.map((o,i)=>`<button class="quiz-answer" data-answer="${i}">${esc(o)}</button>`).join('')}</div>`}));
      all('[data-answer]',b=>b.onclick=()=>{
        if(resolved)return;resolved=true;
        const reviewReward=review && claimReviewReward(this.profile,q);
        const correct=recordAnswer(this.profile,q,q.options[Number(b.dataset.answer)]);this.save();
        this.setModal(popup({tone:correct?'good':'bad',title:correct?'정답이에요!':'아쉬워요',body:`<p class="quiz-prompt">${esc(q.prompt)}</p><p class="answer-key">${esc(q.answer)}</p><p class="lecture-copy">${esc(q.explanation)}</p>`,
          actions:`${lecture?'<button class="secondary" id="explain-lecture">관련 강의</button>':''}<button class="primary" id="quiz-continue">계속</button>`}));
        const next=()=>{this.closeModal();done(correct);};
        if(reviewReward)this.toast('오늘의 오답 복습 · 꿈의결정 +1');
        $('quiz-continue').onclick=next;
        if(lecture)$('explain-lecture').onclick=()=>this.lecture(lecture,next,'계속');
      });
    };
    if(!lecture) return answerScreen();
    this.setModal(popup({title:esc(title),body:`<p class="intro-copy">이 문제와 이어진 강의가 있어요.</p><p class="answer-key">${esc(lecture.title)}</p>`,
      actions:'<button class="secondary" id="read-first">강의 먼저 읽기</button><button class="primary" id="quiz-now">바로 풀기</button>'}));
    $('read-first').onclick=()=>this.lecture(lecture,answerScreen,'문제 풀기');$('quiz-now').onclick=answerScreen;
  }
  menu({kind, title, subtitle='', closeId, onClose, tools='', body='', footer='', compact=false}) {
    this.setModal('<header class="menu-header"><button class="menu-close" id="'+closeId+'" data-dismiss aria-label="닫기">'+icon('back')+'</button><div class="menu-heading"><h2 id="menu-title">'+title+'</h2>'+(subtitle?'<p>'+subtitle+'</p>':'')+'</div><div class="menu-header-actions">'+tools+'</div></header>'+body+(footer?'<footer class="menu-footer">'+footer+'</footer>':''), {menuKind:kind,compact});
    const panel=document.querySelector('.panel');
    panel.setAttribute('aria-labelledby','menu-title');$(closeId).onclick=onClose;
  }
  wallet() { return `<div class="shop-balance pill"><span class="sr-only">꿈의결정 </span><img src="${this.art.urls.shopItems[0]}" alt=""><strong>${this.profile.dreamShards.toLocaleString()}</strong></div>`; }
  costumeArt(costume) { return this.art.urls.costumes[COSTUMES.findIndex(item=>item.id===costume.id)]; }
  lecture(lecture,back,label='도서관으로') {
    const read=this.profile.learning.read=Array.isArray(this.profile.learning.read)?this.profile.learning.read:[];
    if(!read.includes(lecture.id)){read.push(lecture.id);this.save();}
    this.menu({kind:'lecture',title:'루미의 문법 노트',subtitle:'강의 '+lecture.id,closeId:'lecture-close',onClose:back,
      body:'<div class="lecture-mentor"><div class="mentor-portrait"><img src="'+this.art.urls.heroes[0]+'" alt="루미"></div><h3>'+esc(lecture.title)+'</h3></div><article class="menu-scroll lecture-copy">'+esc(lecture.content)+'</article>',
      footer:'<button class="primary" id="lecture-back">'+esc(label)+'</button>'});
    $('lecture-back').onclick=back;
  }
  library(tab='vocab',term='',page=0) {
    this.tutoring ||= new TutoringUI(this);this.tutoring.cancel();
    const l=this.profile.learning;
    this.menu({kind:'library',title:'별빛 도서관',subtitle:'읽은 강의 '+(l.read||[]).length+'/35',closeId:'library-close',onClose:this.onLibraryClose||this.closeModal,
      body:`<button class="library-tutor" id="library-tutor"><span class="library-tutor-art"><img src="${this.art.urls.heroes[0]}" alt="루미"></span><span class="library-tutor-copy"><b>루미의 개인과외</b><span id="library-tutor-note"></span></span><span class="library-tutor-arrow">${icon('next')}</span></button><nav class="menu-tabs library-tabs" aria-label="학습 분류">${[['vocab','단어'],['collocation','숙어'],['grammar','문법'],['mistakes','오답']].map(([id,name])=>`<button data-tab="${id}" class="${id===tab?'selected':''}" aria-pressed="${id===tab}">${name}</button>`).join('')}</nav><div class="library-toolbar"><span id="library-count"></span><label class="search-field" ${term?'':'hidden'}><input id="library-search" aria-label="학습 내용 검색" placeholder="단어 또는 뜻 검색" value="${esc(term)}"></label><button class="icon-button" id="library-search-toggle" aria-label="검색 열기" aria-expanded="${Boolean(term)}">${icon('search')}</button>${tab==='mistakes'?'<button class="text-button" id="mistakes-reset">전체 삭제</button>':''}</div><div class="menu-scroll" id="library-list"></div>`,
      footer:`<nav class="library-pager" aria-label="목록 페이지"><button class="icon-button" id="library-prev" aria-label="이전 페이지">${icon('back')}</button><span id="library-page" aria-live="polite"></span><button class="icon-button" id="library-next" aria-label="다음 페이지">${icon('back','flip')}</button></nav><button class="primary" id="practice">${tab==='mistakes'?'오답 다시 풀기':'연습하기'}</button>`});
    $('library-tutor').onclick=()=>this.tutoring.open();
    all('[data-tab]',b=>b.onclick=()=>this.library(b.dataset.tab));
    const render=()=>{
      const query=$('library-search').value.trim().toLowerCase();
      const rows=(tab==='mistakes'?(l.mistakes||[]):LIBRARY[tab]).map((entry,i)=>({entry,i})).filter(({entry:e})=>{
        const fields=tab==='vocab'?[e.w,e.m,e.tw,e.tm]:tab==='collocation'?[e.expression,e.meaning]:tab==='grammar'?[e.title,e.content]:[e.prompt,e.answer];
        return fields.some(value=>String(value||'').toLowerCase().includes(query));
      });
      const size=30,pages=Math.max(1,Math.ceil(rows.length/size));page=Math.max(0,Math.min(page,pages-1));
      $('library-count').textContent=rows.length.toLocaleString()+'개';
      const list=$('library-list');list.innerHTML=rows.length?rows.slice(page*size,(page+1)*size).map(({entry:e,i})=>tab==='grammar'
        ? '<button class="library-entry grammar-entry" data-lecture="'+i+'"><span class="entry-number">'+(i+1)+'</span><span><b>'+esc(e.title)+'</b><small>'+((l.read||[]).includes(e.id)?'읽음':'새 강의')+' · '+(e.quizzes||[]).length+'문제</small></span><span class="entry-arrow">'+icon('back','flip')+'</span></button>'
        : '<div class="library-entry"><b>'+esc(tab==='vocab'?e.w:tab==='collocation'?e.expression:e.prompt)+'</b><small>'+esc(tab==='vocab'?e.m:tab==='collocation'?e.meaning:e.answer)+'</small>'+(tab==='vocab'&&e.tw?'<small class="word-comparison">'+esc(e.tw)+' — '+esc(e.tm)+'</small>':tab==='mistakes'?'<button class="mistake-delete" data-delete="'+i+'" aria-label="'+esc(e.prompt)+' 오답 삭제">삭제</button>':'')+'</div>').join(''):'<div class="menu-empty">'+icon('star')+'<b>'+(query?'검색 결과가 없어요':'아직 저장된 항목이 없어요')+'</b><p>'+(query?'다른 단어나 뜻으로 찾아보세요.':'연습하다 틀린 문제가 여기에 모여요.')+'</p></div>';
      $('library-page').textContent=(page+1)+' / '+pages;$('library-prev').disabled=page===0;$('library-next').disabled=page===pages-1;
      list.scrollTop=0;
      list.querySelectorAll('[data-lecture]').forEach(b=>b.onclick=()=>this.lecture(LIBRARY.grammar[Number(b.dataset.lecture)],()=>this.library('grammar',query,page)));
      list.querySelectorAll('[data-delete]').forEach(b=>b.onclick=()=>{l.mistakes.splice(Number(b.dataset.delete),1);this.save();render();});
      $('practice').disabled=tab==='mistakes'&&!reviewableMistakes(this.profile).length; // an old save may hold ids without the question
      if($('mistakes-reset'))$('mistakes-reset').disabled=!(l.mistakes||[]).length;
      const count=reviewableMistakes(this.profile).length;
      $('library-tutor').disabled=count===0;
      $('library-tutor-note').textContent=count?(l.reviewRewardDate===dayKey()?'오답 '+count+'개 · 오늘의 복습 보상 완료':'오답을 골라 설명해 줘요 · 첫 복습에 꿈의결정 +1'):'저장된 오답이 생기면 함께 복습해요';
    };
    render();$('library-search').oninput=()=>{page=0;render();};
    $('library-search-toggle').onclick=()=>{
      const field=document.querySelector('.search-field'),open=field.hidden;field.hidden=!open;
      $('library-count').hidden=open;$('library-search-toggle').setAttribute('aria-expanded',String(open));$('library-search-toggle').setAttribute('aria-label',open?'검색 닫기':'검색 열기');
      if(open)$('library-search').focus();else{$('library-search').value='';page=0;render();}
    };
    if(term)$('library-count').hidden=true;
    $('library-prev').onclick=()=>{page--;render();};$('library-next').onclick=()=>{page++;render();};
    if($('mistakes-reset'))$('mistakes-reset').onclick=()=>{
      const query=$('library-search').value;
      this.menu({kind:'confirm',title:'오답을 모두 지울까요?',closeId:'reset-cancel',onClose:()=>this.library('mistakes',query,page),compact:true,
        body:'<div class="confirmation-copy"><p>저장된 오답 <b>'+(l.mistakes||[]).length+'개</b>를 삭제해요.</p><small>정답 기록과 읽은 강의는 그대로예요.</small></div>',footer:'<button class="primary danger" id="reset-confirm">모두 삭제</button>'});
      $('reset-confirm').onclick=()=>{l.mistakes=[];this.save();this.library('mistakes');};
    };
    $('practice').onclick=()=>{const q=tab==='mistakes'?reviewableMistakes(this.profile)[0]:null;this.quiz(q?.kind||tab,'연습',()=>this.library(tab),q,tab==='mistakes');};
  }
  equipment(refresh) {
    const p=this.profile,scroll=document.querySelector('.equipment-list')?.scrollTop||0;
    const exit=()=>{this.closeModal();refresh();};
    const summary=()=>'장착 '+p.equipped.length+'/3 · 수집 '+p.owned.length+'/'+COLLECTIBLE_ARTIFACTS.length;
    const state=a=>p.equipped.includes(a.id)?'착용 중':p.owned.includes(a.id)?'보유':'미보유';
    const slots=()=>[0,1,2].map(i=>{const a=ARTIFACTS.find(item=>item.id===p.equipped[i]);return a?`<button class="relic-slot ${a.rarity}" data-slot="${a.id}" aria-label="${a.name} 장착 해제">${this.relicImage(a.id)}<b>${a.name}</b></button>`:'<div class="relic-slot empty"><i></i><b>빈 칸</b></div>';}).join('');
    // Owned relics come first inside each grade, so the ones that can be used are never buried.
    const listed=rarity=>ARTIFACTS.filter(a=>a.rarity===rarity).sort((a,b)=>p.owned.includes(b.id)-p.owned.includes(a.id));
    const card=a=>`<button class="artifact ${p.equipped.includes(a.id)?'selected ':''}${a.rarity}" data-artifact="${a.id}" ${p.owned.includes(a.id)?'':'disabled'} aria-pressed="${p.equipped.includes(a.id)}"><span class="artifact-art">${this.relicImage(a.id)}${p.owned.includes(a.id)?'':icon('lock')}</span><span class="artifact-name"><b>${a.name}</b><em>${state(a)}</em></span><small>${a.text}</small></button>`;
    this.menu({kind:'equipment',title:'유물함',subtitle:summary(),closeId:'equipment-close',onClose:exit,
      body:`<div class="relic-slots">${slots()}</div><div class="menu-scroll equipment-list">${Object.keys(RARITY).map(rarity=>`<section class="relic-section ${rarity}" aria-label="${RARITY[rarity].name} 아티팩트"><h3><span>${RARITY[rarity].name}</span><small>${listed(rarity).filter(a=>p.owned.includes(a.id)).length} / ${listed(rarity).length}</small></h3><div class="artifact-grid">${listed(rarity).map(card).join('')}</div></section>`).join('')}</div>`,
      footer:`<button class="secondary" id="draw-ticket" ${p.tickets.length?'':'disabled'}><img src="${this.art.urls.shopItems[1]}" alt="">유물 뽑기 <span>${p.tickets.length}</span></button><button class="primary" id="equipment-done">장착 완료</button>`});
    document.querySelector('.equipment-list').scrollTop=scroll;
    const toggle=id=>{
      if(p.equipped.includes(id))p.equipped=p.equipped.filter(a=>a!==id);
      else if(p.equipped.length<3)p.equipped.push(id);
      else return this.toast('유물은 세 개까지 장착할 수 있어요');
      this.save();
      const b=document.querySelector(`[data-artifact="${id}"]`),selected=p.equipped.includes(id);
      b.classList.toggle('selected',selected);b.setAttribute('aria-pressed',String(selected));
      b.querySelector('em').textContent=selected?'착용 중':'보유';
      document.querySelector('.equipment-panel .menu-heading p').textContent=summary();
      const row=document.querySelector('.relic-slots'),held=row.contains(document.activeElement);
      row.innerHTML=slots();bindSlots();if(held)b.focus({preventScroll:true}); // the slot that was pressed is gone
    };
    const bindSlots=()=>all('[data-slot]',b=>b.onclick=()=>toggle(b.dataset.slot));
    bindSlots();
    all('[data-artifact]',b=>b.onclick=()=>toggle(b.dataset.artifact));
    $('equipment-done').onclick=exit;
    $('draw-ticket').onclick=()=>this.drawRelic(refresh);
  }
  drawRelic(refresh) {
    const p=this.profile;
    if(!p.tickets.length)return;
    let resolved=false;
    const draw=correct=>{
      if(resolved)return;resolved=true;
      const snap=economySnapshot(p),result=drawArtifact(p,Math.random,correct);if(!result)return this.equipment(refresh);
      if(!this.save()){restoreEconomy(p,snap);this.toast('저장하지 못해서 뽑기를 취소했어요.');return this.equipment(refresh);}
      const a=result.artifact,done=()=>this.equipment(refresh);
      this.reveal({title:result.duplicate?'다시 만난 유물':'새로운 유물',closeId:'reveal-close',done,tone:a.rarity,kind:'relic-reveal',image:this.relicImage(a.id),grade:RARITY[a.rarity],fresh:!result.duplicate,
        name:a.name,copy:a.text,note:result.duplicate?'이미 있는 유물 · 꿈의결정 <b>+'+result.shardsAwarded+'</b>':'',
        footer:(p.tickets.length?'<button class="secondary" id="reveal-again">한 번 더 <span>'+p.tickets.length+'</span></button>':'')+'<button class="primary" id="reveal-done">유물함으로</button>'});
      $('reveal-done').onclick=done;
      if($('reveal-again'))$('reveal-again').onclick=()=>this.drawRelic(refresh);
    };
    this.setModal(popup({title:'유물 뽑기',body:`<div class="draw-offer"><img src="${this.art.urls.shopItems[1]}" alt=""><p class="intro-copy">단어나 숙어 퀴즈를 맞히면<br><b>레어·에픽 유물</b>이 나올 기회가 올라가요.</p></div>`,
      actions:'<button class="secondary" id="quiz-decline">바로 뽑기</button><button class="primary" id="quiz-accept">퀴즈 풀고 뽑기</button>'}));
    $('quiz-accept').onclick=()=>this.quiz(Math.random()<.5?'vocab':'collocation','',draw);
    $('quiz-decline').onclick=()=>draw(false);
  }
  // Full-screen unveiling shared by relics and costumes: a star falls in the colour of the grade, then the prize.
  // Nothing has to be waited for; the buttons work from the first frame.
  reveal({title,closeId,done,tone,kind,image,grade,fresh,name,copy,note,footer}) {
    this.menu({kind:'reveal',title,closeId,onClose:done,
      body:`<div class="reveal-body ${tone}"><div class="reveal-rays" aria-hidden="true"></div><div class="reveal-stage ${kind} ${tone}">${image}</div><div class="reveal-caption">${fresh?'<em class="sticker">NEW!</em>':''}${grade?`<div class="reveal-stars" aria-label="${grade.name}">${icon('star').repeat(grade.stars)}<span>${grade.name}</span></div>`:''}<h3>${name}</h3><p>${copy}</p>${note?`<div class="reward-note">${note}</div>`:''}</div><div class="reveal-fall" aria-hidden="true"><i></i></div></div>`,footer});
    this.sound?.('reveal',tone);
  }
  costumeReveal(result,done) {
    const c=result.costume;
    this.reveal({title:result.duplicate?'이미 만난 의상':'새로운 의상',closeId:'costume-reveal-close',done,tone:c.tier,kind:'costume-reveal',image:`<img src="${this.costumeArt(c)}" alt="${esc(c.name)}">`,fresh:!result.duplicate,
      name:esc(c.name),copy:HEROES[c.hero].name+'에게 입혔어요. 전투에서도 이 모습이에요.',note:result.duplicate?'이미 있는 의상 · 꿈의결정 <b>+'+result.shardsAwarded+'</b>':'',footer:'<button class="primary" id="costume-reveal-done">확인</button>'});
    $('costume-reveal-done').onclick=done;
  }
  shop(refresh,tab='costumes') {
    const p=this.profile,exit=()=>{this.closeModal();refresh();};
    let busy=false;
    const descriptions={daily:'포근한 하루의 옷장',fantasy:'또 다른 세계의 수호자',special:'특별한 순간을 함께',miracle:'마음에 드는 한 벌을 직접'};
    // Each ticket shows costumes it can give, instead of only a picture of the ticket.
    const cast={daily:['rumi-sailor','night-pajama','rumi-school'],fantasy:['luna-gothic','snow-snowmaid','zeke-paladin'],special:['jasmine-wedding','snow-sakurabunny','zeke-yukata'],miracle:['luna-shadowcat','night-longcoat','jasmine-idol']};
    const castArt=tier=>cast[tier.id].map(id=>`<img src="${this.costumeArt(COSTUMES.find(c=>c.id===id))}" alt="">`).join('');
    const ownedIn=tier=>tier.lineup.filter(c=>p.costumesOwned.includes(c.id)).length;
    const render=()=>{
      const shards=p.dreamShards,remaining=randomRemaining(p),crystal=this.art.urls.shopItems[0];
      const costumeCard=tier=>`<article class="shop-product costume-product ${tier.id}"><div class="shop-product-art" aria-hidden="true">${castArt(tier)}</div><span class="owned-count">${ownedIn(tier)}/${tier.lineup.length}</span><h3>${tier.name}</h3><p>${descriptions[tier.id]}</p><button class="purchase-button" id="buy-costume-${tier.id}" ${shards>=tier.cost||p.costumeTickets[tier.id]?'':'disabled'}>${p.costumeTickets[tier.id]?`<span>보유 티켓 사용</span><b>${p.costumeTickets[tier.id]}장</b>`:`<img src="${crystal}" alt=""><b>${tier.cost}</b><span>${tier.id==='miracle'?'골라 받기':'뽑기'}</span>`}</button></article>`;
      const supplyCard=([name,cost,index,stock,button])=>`<article class="shop-product supply-product"><img src="${this.art.urls.shopItems[index]}" alt=""><div><h3>${name}</h3><p>${stock}</p></div><button class="purchase-button" id="${button}" ${shards>=cost?'':'disabled'} aria-label="${name} 꿈의결정 ${cost}개로 구매"><img src="${crystal}" alt=""><b>${cost}</b><span>구매</span></button></article>`;
      this.menu({kind:'shop',title:'별빛 상점',closeId:'shop-close',onClose:exit,
        tools:`<button class="icon-button shop-lineup-trigger" id="shop-lineup" aria-label="코스튬 티켓 상세 라인업">${icon('info')}</button>${this.wallet()}`,
        body:`<nav class="menu-tabs" aria-label="상점 분류"><button data-shop-tab="costumes" class="${tab==='costumes'?'selected':''}" aria-pressed="${tab==='costumes'}">코스튬</button><button data-shop-tab="supplies" class="${tab==='supplies'?'selected':''}" aria-pressed="${tab==='supplies'}">모험 준비</button></nav><div class="menu-scroll shop-content"><div class="shop-goods" ${tab==='costumes'?'':'hidden'}>${COSTUME_TIERS.map(costumeCard).join('')}</div><div class="shop-supplies" ${tab==='supplies'?'':'hidden'}>${[['아티팩트 뽑기권',5,1,'보유 뽑기권 '+p.tickets.length+'장','buy-ticket'],['랜덤 횟수 리셋권',1,2,'보유 리셋권 '+p.randomResetTickets+'장','buy-reset']].map(supplyCard).join('')}<div class="shop-reset"><div><small>오늘의 랜덤 출격</small><strong>${remaining} <span>/ ${RANDOM_DAILY_LIMIT}</span></strong></div><button class="secondary" id="use-reset" ${p.randomResetTickets>0&&remaining===0?'':'disabled'}>리셋권 사용</button></div><p class="shop-note" id="reset-note">${remaining>0?'오늘 횟수를 모두 쓴 뒤 리셋할 수 있어요.':'리셋하면 오늘 횟수가 3회로 돌아와요.'}</p></div></div>`,
        footer:`<p class="shop-note">${tab==='costumes'?'얻으면 바로 입어요 · 같은 의상은 꿈의결정 3개로 바뀌어요':'뽑기권은 유물함에서 쓸 수 있어요'}</p><button class="text-button" id="shop-back">출격 준비로</button>`});
      $('shop-back').onclick=exit;
      all('[data-shop-tab]',b=>b.onclick=()=>{tab=b.dataset.shopTab;render();});
      COSTUME_TIERS.forEach(tier=>$('buy-costume-'+tier.id).onclick=()=>tier.id==='miracle'?chooseMiracle():settleCostume(tier.id));
      $('buy-ticket').onclick=()=>confirmBuy('artifact','아티팩트 뽑기권',5);
      $('buy-reset').onclick=()=>confirmBuy('reset','랜덤 횟수 리셋권',1);
      $('use-reset').onclick=confirmReset;
      $('shop-lineup').onclick=()=>{
        this.menu({kind:'lineup',title:'코스튬 컬렉션',closeId:'lineup-close',onClose:render,
          body:`<div class="menu-scroll ticket-lineup">${COSTUME_TIERS.map((tier,index)=>`<section class="${tier.id}"><header><img src="${this.art.urls.costumeTickets[index]}" alt=""><h3>${tier.name}</h3><small>결정 ${tier.cost}개</small></header><p>${tier.id==='miracle'?'전체 12벌 중 원하는 의상을 직접 골라요.':tier.lineup.map(c=>`<span class="${p.costumesOwned.includes(c.id)?'owned':''}"><img src="${this.costumeArt(c)}" alt=""><b>${esc(c.name)}</b><small>${HEROES[c.hero].name}</small></span>`).join('')}</p></section>`).join('')}</div>`,
          footer:'<button class="primary" id="shop-lineup-back">상점으로</button>'});
        $('shop-lineup-back').onclick=render;
      };
    };
    const settleCostume=(tier,choice=null)=>{
      if(busy)return;busy=true;
      const snap=economySnapshot(p),result=purchaseCostume(p,tier,Math.random,choice);
      if(!result.ok){busy=false;this.toast(result.reason==='balance'?'꿈의결정이 부족해요.':'의상을 선택해 주세요.');return render();}
      if(!this.save()){restoreEconomy(p,snap);busy=false;this.toast('저장하지 못해서 구매를 취소했어요.');return render();}
      this.costumeReveal(result,()=>{busy=false;render();});
    };
    const chooseMiracle=()=>{
      let selected=null;
      this.menu({kind:'miracle',title:'한 벌 고르기',subtitle:p.costumeTickets.miracle?'보유 미라클 티켓 1장 사용':'미라클 · 꿈의결정 30개',closeId:'miracle-back',onClose:render,
        body:`<div class="menu-scroll miracle-choice">${COSTUMES.map(c=>`<button data-miracle="${c.id}" aria-pressed="false" class="${p.costumesOwned.includes(c.id)?'owned':''}"><img src="${this.costumeArt(c)}" alt=""><b>${esc(c.name)}</b><small>${HEROES[c.hero].name}${p.costumesOwned.includes(c.id)?' · 보유':''}</small></button>`).join('')}</div>`,
        footer:'<p class="selection-note" id="miracle-selection">원하는 의상을 골라 주세요</p><button class="primary" id="miracle-confirm" disabled>이 의상 받기</button>'});
      all('[data-miracle]',b=>b.onclick=()=>{
        selected=COSTUMES.find(c=>c.id===b.dataset.miracle);
        all('[data-miracle]',item=>{item.classList.toggle('selected',item===b);item.setAttribute('aria-pressed',String(item===b));});
        $('miracle-selection').textContent=HEROES[selected.hero].name+' · '+selected.name+(p.costumesOwned.includes(selected.id)?' — 이미 있어서 결정 3개로 바뀌어요':'');
        $('miracle-confirm').disabled=false;
      });
      $('miracle-confirm').onclick=()=>{if(selected)settleCostume('miracle',selected.id);};
    };
    const confirmBuy=(item,name,cost)=>{
      this.menu({kind:'confirm',title:name,closeId:'shop-cancel',onClose:render,compact:true,
        body:`<div class="confirmation-copy"><p>꿈의결정 <b>${cost}개</b>로 구매할까요?</p><small>보유 ${p.dreamShards}개 → ${Math.max(0,p.dreamShards-cost)}개</small></div>`,footer:'<button class="primary" id="shop-confirm">구매</button>'});
      let done=false;
      $('shop-confirm').onclick=()=>{
        if(done||busy)return;done=true;const snap=economySnapshot(p),result=purchaseShopItem(p,item);
        if(!result.ok){this.toast('꿈의결정이 부족해요.');return render();}
        if(!this.save()){restoreEconomy(p,snap);this.toast('저장하지 못해서 구매를 취소했어요.');return render();}
        this.toast('구매했어요.');render();
      };
    };
    const confirmReset=()=>{
      this.menu({kind:'confirm',title:'랜덤 횟수 리셋',closeId:'shop-cancel',onClose:render,compact:true,
        body:'<div class="confirmation-copy"><p>리셋권 1장으로 오늘의 랜덤 출격을<br><b>3회</b>로 되돌려요.</p></div>',footer:'<button class="primary" id="shop-confirm">리셋권 사용</button>'});
      let done=false;
      $('shop-confirm').onclick=()=>{
        if(done||busy)return;done=true;const snap=economySnapshot(p),result=useRandomResetTicket(p);
        if(!result.ok){this.toast('지금은 리셋권을 사용할 수 없어요.');return render();}
        if(!this.save()){restoreEconomy(p,snap);this.toast('저장하지 못해서 사용을 취소했어요.');return render();}
        this.toast('오늘의 랜덤 출격이 3회로 돌아왔어요.');render();
      };
    };
    render();
  }
  wardrobe(refresh,selectedHero=0) {
    const p=this.profile,heroes=[0,1,2,3,4,6],exit=()=>{cancel();this.closeModal();refresh();};
    if(!heroes.includes(selectedHero))selectedHero=0;
    let previewId=p.costumesEquipped[selectedHero]||null,change=null;
    const variantsFor=hero=>[{id:null,name:'기본 의상',hero},...COSTUMES.filter(c=>c.hero===hero)];
    const artOf=c=>c.id?this.costumeArt(c):this.art.urls.heroes[c.hero];
    const currentPreview=()=>variantsFor(selectedHero).find(c=>c.id===previewId)||variantsFor(selectedHero)[0];
    this.menu({kind:'wardrobe',title:'의상실',subtitle:'컬렉션 '+p.costumesOwned.length+'/'+COSTUMES.length,closeId:'wardrobe-close',onClose:exit,
      body:`<div class="wardrobe-scene"><div class="wardrobe-preview"><img class="anchored-art" alt=""><img class="wardrobe-leaving" alt="" aria-hidden="true"><img class="wardrobe-veil" src="${this.art.urls.wardrobeFx}" alt="" aria-hidden="true"><div class="wardrobe-sparks" aria-hidden="true">${icon('star').repeat(7)}</div></div><div class="wardrobe-caption" aria-live="polite" aria-atomic="true"><small></small><h3></h3><span></span></div></div><nav class="wardrobe-heroes" aria-label="의상 변경 캐릭터">${heroes.map(index=>`<button data-wardrobe-hero="${index}"><img src="${this.art.urls.heroes[index]}" alt=""><b>${HEROES[index].name}</b></button>`).join('')}</nav><div class="wardrobe-variants" aria-label="의상 선택">${variantsFor(selectedHero).map(c=>`<button data-preview="${c.id||''}"><img alt=""><b></b><span></span></button>`).join('')}</div>`,
      footer:'<button class="secondary" id="wardrobe-back">돌아가기</button><button class="primary" id="wardrobe-equip"></button>'});
    const scene=document.querySelector('.wardrobe-scene'),portrait=scene.querySelector('.wardrobe-preview'),image=portrait.querySelector('.anchored-art'),leaving=portrait.querySelector('.wardrobe-leaving'),veil=portrait.querySelector('.wardrobe-veil'),sparks=[...portrait.querySelectorAll('.wardrobe-sparks svg')];
    const cancel=()=>{
      if(!change)return;
      change.cancelled=true;change.animations.forEach(animation=>animation.cancel());change=null;portrait.removeAttribute('aria-busy');
    };
    // The old outfit lifts away while the new one steps forward in the same moment: about a third of a second,
    // the character never disappears, and another choice simply starts over from what is on screen.
    const dress=async target=>{
      cancel();const state={cancelled:false,animations:[]};change=state;portrait.setAttribute('aria-busy','true');
      try {
        const ready=new Image();ready.src=target.src;await ready.decode();
        if(state.cancelled||!portrait.isConnected)return;
        leaving.src=image.src;image.src=target.src;image.alt=target.alt;
        const quick='cubic-bezier(.16,.9,.3,1)';
        state.animations=matchMedia('(prefers-reduced-motion: reduce)').matches?[image.animate([{opacity:.5},{opacity:1}],{duration:120})]:[
          leaving.animate([{opacity:1,transform:'none'},{opacity:0,transform:'translateY(-14px) scale(1.04)'}],{duration:170,easing:'ease-out'}),
          image.animate([{opacity:.25,transform:'translateY(16px) scale(.95)',filter:'brightness(1.7)'},{opacity:1,offset:.4},{opacity:1,transform:'none',filter:'brightness(1)'}],{duration:340,easing:quick}),
          veil.animate([{opacity:0,transform:'scale(.72) rotate(-8deg)'},{opacity:.8,offset:.25},{opacity:0,transform:'scale(1.22) rotate(6deg)'}],{duration:420,easing:quick}),
          ...sparks.map((spark,i)=>{const angle=i/sparks.length*Math.PI*2-.6,far=42+i%3*8,x=Math.cos(angle)*far,y=Math.sin(angle)*far;
            return spark.animate([{opacity:0,left:'50%',top:'50%',transform:'translate(-50%,-50%) scale(.2)'},{opacity:1,offset:.3},{opacity:0,left:50+x+'%',top:50+y+'%',transform:`translate(-50%,-50%) scale(${.7+i%2*.6}) rotate(90deg)`}],{duration:430,delay:i%3*18,easing:quick});})
        ];
        this.sound?.('dress');
        await Promise.allSettled(state.animations.map(animation=>animation.finished));
      } catch { if(!state.cancelled)this.toast('의상 그림을 불러오지 못했어요. 다시 선택해 주세요.'); }
      finally { if(change===state){change=null;portrait.removeAttribute('aria-busy');} }
    };
    const render=(hero=selectedHero)=>{
      const changedHero=hero!==selectedHero;
      if(changedHero){selectedHero=hero;previewId=p.costumesEquipped[hero]||null;}
      const variants=variantsFor(hero),preview=currentPreview(),owned=!preview.id||p.costumesOwned.includes(preview.id),equipped=(p.costumesEquipped[hero]||null)===preview.id;
      const target={src:artOf(preview),alt:HEROES[hero].name+' '+preview.name};
      scene.style.setProperty('--accent',HEROES[hero].color);
      if(changedHero||!image.hasAttribute('src')){cancel();image.src=target.src;image.alt=target.alt;}
      else if(change||image.alt!==target.alt)void dress(target);
      document.querySelector('.wardrobe-caption small').textContent=HEROES[hero].name;
      document.querySelector('.wardrobe-caption h3').textContent=preview.name;
      document.querySelector('.wardrobe-caption span').textContent=equipped?'착용 중':owned?'보유':'미보유';
      all('[data-wardrobe-hero]',b=>{const active=Number(b.dataset.wardrobeHero)===hero;b.classList.toggle('active',active);b.setAttribute('aria-pressed',String(active));});
      document.querySelectorAll('[data-preview]').forEach((b,i)=>{
        const c=variants[i],active=preview.id===c.id,has=!c.id||p.costumesOwned.includes(c.id),thumb=b.querySelector('img'),src=artOf(c);
        b.dataset.preview=c.id||'';b.classList.toggle('active',active);b.classList.toggle('locked',!has);b.setAttribute('aria-pressed',String(active));
        if(thumb.getAttribute('src')!==src)thumb.src=src;
        b.querySelector('b').textContent=c.name;
        b.querySelector('span').textContent=(p.costumesEquipped[hero]||null)===c.id?'착용 중':has?'보유':'미보유';
      });
      $('wardrobe-equip').disabled=equipped;
      $('wardrobe-equip').textContent=equipped?'착용 중':owned?'이 의상 착용':'상점에서 만나기';
    };
    all('[data-wardrobe-hero]',b=>b.onclick=()=>render(Number(b.dataset.wardrobeHero)));
    all('[data-preview]',b=>b.onclick=()=>{previewId=b.dataset.preview||null;render();});
    $('wardrobe-back').onclick=exit;
    $('wardrobe-equip').onclick=()=>{
      const preview=currentPreview();
      if(preview.id&&!p.costumesOwned.includes(preview.id)){cancel();return this.shop(refresh);}
      const snap=economySnapshot(p);if(!equipCostume(p,selectedHero,preview.id))return;
      if(!this.save()){restoreEconomy(p,snap);this.toast('저장하지 못해서 의상 변경을 취소했어요.');}
      render();
    };
    render();
  }

  achievements() {
    const rows=achievementProgress(this.profile),complete=rows.filter(row=>row.complete).length;
    this.menu({kind:'achievements',title:'심연 업적',closeId:'achievements-close',onClose:this.closeModal,tools:this.wallet(),
      body:`<p class="intro-copy">달성 ${complete}/${rows.length} · 던전마다 심연 첫 클리어에 꿈의결정 3개</p><div class="menu-scroll achievement-list">${rows.map(row=>`<div class="achievement ${row.complete?'complete':''}" style="--dungeon-art:url('${this.art.urls.worlds[row.dungeon]}')"><span><b>${esc(DUNGEONS[row.dungeon].name)}</b><small>${row.complete?'달성했어요':'심연 난이도로 클리어'}</small></span><em>${row.complete?icon('check'):`<img src="${this.art.urls.shopItems[0]}" alt="꿈의결정">3`}</em></div>`).join('')}</div>`});
  }
  dungeons(selected,mode,done,scroll=0) {
    const week=weekKey(), event=weeklyEvent(), choices=[...DUNGEONS.slice(0,7),event];
    if(DUNGEONS[selected]?.event)selected=event.id;
    const claimed=d=>Boolean(this.profile.claims[`${week}:${d.event?7:d.id}`]),reward=()=>DIFFICULTIES.find(d=>d.id===mode).tickets;
    this.menu({kind:'dungeon',title:'어디로 갈까요?',closeId:'dungeon-close',onClose:this.closeModal,
      body:`<div class="menu-scroll dungeon-list">${choices.map(d=>`<button class="dungeon-card ${d.event?'event-card':d.challengeOnly?'challenge-card':''}" ${d.challengeOnly?'id="challenge-mode"':`data-dungeon="${d.id}"`} data-choice="${d.id}" style="--dungeon-art:url('${this.art.urls.worlds[d.id]}')"><small>${d.event?'이번 주 이벤트':d.challengeOnly?'21스테이지':`던전 ${d.id+1}`}</small><b>${d.challengeOnly?'챌린지':d.name}</b><span>${d.challengeOnly?'일곱 던전을 한 번에':d.boss}</span><em></em></button>`).join('')}</div><div class="dungeon-setup"><p class="dungeon-description"></p><div class="difficulty-list" role="group" aria-label="난이도">${DIFFICULTIES.map(d=>`<button data-difficulty="${d.id}"><b>${d.name}</b><small>뽑기권 ${d.tickets}장</small></button>`).join('')}</div><p class="tiny-note">첫 클리어 보상은 던전마다 일주일에 한 번 · 이벤트는 월요일에 바뀌어요</p></div>`,
      footer:'<button class="primary" id="dungeon-done"></button>'});
    const list=document.querySelector('.dungeon-list');
    // Only the marks and labels change when another sky or difficulty is picked; the cards stay where they are.
    const render=()=>{
      all('[data-choice]',b=>{const d=DUNGEONS[Number(b.dataset.choice)],on=d.id===selected;b.classList.toggle('selected',on);b.setAttribute('aria-pressed',String(on));b.classList.toggle('claimed',claimed(d));b.querySelector('em').textContent=claimed(d)?'이번 주 보상 완료':`첫 클리어 뽑기권 ${reward()}장`;});
      all('[data-difficulty]',b=>{const on=b.dataset.difficulty===mode;b.classList.toggle('selected',on);b.setAttribute('aria-pressed',String(on));});
      document.querySelector('.dungeon-description').textContent=DUNGEONS[selected].mechanic;
      $('dungeon-done').textContent=`${selected===6?'챌린지':DUNGEONS[selected].name} 선택`;
    };
    render();list.scrollTop=scroll;
    all('[data-dungeon]',b=>b.onclick=()=>{selected=Number(b.dataset.dungeon);render();});
    all('[data-difficulty]',b=>b.onclick=()=>{mode=b.dataset.difficulty;render();});
    $('challenge-mode').onclick=()=>{
      const at=list.scrollTop;
      this.setModal(popup({chip:`챌린지 · ${DIFFICULTIES.find(d=>d.id===mode).name}`,title:'일곱 하늘 이어 날기',body:'<ul class="point-list"><li>마도제국부터 천계의 계단까지 <b>21스테이지</b>를 이어가요.</li><li>보스 퀴즈를 맞힐 때마다 유물을 하나 더 골라요. 최대 <b>9개</b>까지 함께해요.</li><li>부활 기회는 여행 전체에서 <b>한 번</b>이에요.</li></ul>',actions:'<button class="secondary" id="challenge-back">던전 선택</button><button class="primary" id="challenge-done">챌린지 선택</button>'}));
      $('challenge-done').onclick=()=>{this.closeModal();done(0,mode,true);};$('challenge-back').onclick=()=>this.dungeons(selected,mode,done,at);
    };
    $('dungeon-done').onclick=()=>{this.closeModal();done(selected===6?0:selected,mode,selected===6);};
  }
  runArtifacts(game,back) {
    this.setModal(popup({title:'함께하는 유물',body:`<p class="intro-copy">유물 ${game.artifacts.size}/9 · 생명 ${game.player.lives}/${game.maxLife} · 봄 ${game.bombs}/${game.maxBombs}</p><div class="run-artifact-list">${[...game.artifacts].map(id=>{const a=ARTIFACTS.find(a=>a.id===id);return `<div class="run-artifact ${a.rarity}">${this.relicImage(id)}<span><b>${a.name}</b><small>${artifactText(a,true)}</small></span></div>`;}).join('')||'<p class="intro-copy">아직 함께하는 유물이 없어요.</p>'}</div>`,actions:'<button class="primary" id="run-artifacts-back">돌아가기</button>'}));
    $('run-artifacts-back').onclick=back;
  }
  challengeReward(game,done) {
    const ids=game.challengeChoices();
    if(!ids.length){game.completeQuiz();done();return;}
    this.setModal(popup({tone:'good',title:'유물 하나 고르기',body:`<p class="intro-copy">이번 챌린지 동안 함께해요.</p><div class="challenge-choices">${ids.map(id=>{const a=ARTIFACTS.find(a=>a.id===id);return `<button class="run-artifact ${a.rarity}" data-challenge-artifact="${id}">${this.relicImage(id)}<span><b>${a.name}</b><small>${artifactText(a,true)}</small></span></button>`;}).join('')}</div>`,actions:`<button class="secondary" id="choice-equipped">지금 가진 유물 ${game.artifacts.size}/9</button>`}));
    all('[data-challenge-artifact]',b=>b.onclick=()=>{if(game.chooseChallengeArtifact(b.dataset.challengeArtifact))done();});
    $('choice-equipped').onclick=()=>this.runArtifacts(game,()=>this.challengeReward(game,done));
  }
  rotationLabel() { return dailyHeroes().length===6?'일요일은 모두 출격할 수 있어요':`오늘의 수호자 ${dailyHeroes().map(i=>HEROES[i].name).join(' · ')}`; }
}
