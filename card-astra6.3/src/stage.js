'use strict';
// Presentation only: drawn card art, the recruit sheet, battle intro and HP trails.
// Nothing here reads or writes game rules, numbers or saves.
const Stage=(()=>{
  const $=id=>document.getElementById(id);
  const motion=()=>Voyage.enabled.motion;
  const tones={fire:['#ff8a5c','#5a1d1a'],water:['#4cc2ff','#0d2f5c'],nature:['#76dd7d','#123d2c'],wind:['#76dd7d','#123d2c'],light:['#ffdc5e','#4f3a12'],dark:['#b597ff','#271447']};
  const glyphs={
    fire:'M0-46C14-26 30-14 26 8 23 30 8 44 0 46-8 44-23 30-26 8-28-6-18-14-12-22-10-8-4-4 0-2 0-18-6-30 0-46Z',
    water:'M0-46C16-22 30-6 30 12A30 30 0 0 1-30 12C-30-6-16-22 0-46Z',
    nature:'M-30 36C-36-10-4-40 36-42 38-2 10 34-30 36ZM-30 36 22-30',
    wind:'M-30 36C-36-10-4-40 36-42 38-2 10 34-30 36ZM-30 36 22-30',
    light:'M0-17A17 17 0 1 1 0 17 17 17 0 1 1 0-17ZM0-46V-28M0 28V46M-46 0H-28M28 0H46M-32-32-20-20M20 20 32 32M-32 32-20 20M20-20 32-32',
    dark:'M12-42A42 42 0 1 0 12 42 33 33 0 1 1 12-42Z'
  };
  const cache=new Map();

  // A 3:5 painting drawn from the card's element and name, used when no PNG is beside the HTML.
  const elementOf=entity=>{
    if(!entity||typeof entity!=='object') return '';
    if(entity.element) return entity.element;
    if(entity.proto?.element) return entity.proto.element;
    try { return RPG.getCardData(entity.baseCardId||entity.id)?.element||''; } catch { return ''; }
  };
  function paint(entity){
    const known=elementOf(entity);
    const element=known in tones?known:'light';
    const key=element+'|'+String(entity?.id||entity?.name||entity||'');
    if(cache.has(key)) return cache.get(key);
    let h=2166136261;
    for(const ch of key) h=Math.imul(h^ch.charCodeAt(0),16777619);
    const rnd=()=>{h^=h<<13;h^=h>>>17;h^=h<<5;return (h>>>0)/4294967296;};
    const [c,deep]=known in tones?tones[element]:['#86dcff','#13204a'];
    const f=n=>n.toFixed(1);
    let stars='';
    for(let i=0;i<34;i++) stars+=`<circle cx="${f(rnd()*300)}" cy="${f(rnd()*330)}" r="${f(.5+rnd()*1.5)}" opacity="${f(.25+rnd()*.7)}"/>`;
    const points=5+Math.floor(rnd()*4), turn=rnd()*Math.PI;
    let poly='';
    for(let i=0;i<points*2;i++){
      const a=turn+i*Math.PI/points, r=i%2?44:82;
      poly+=(i?'L':'M')+f(150+Math.cos(a)*r)+' '+f(220+Math.sin(a)*r);
    }
    let rays='';
    for(let i=0;i<14;i++){
      const a=rnd()*Math.PI*2, a2=a+.05+rnd()*.05;
      rays+=`M150 220L${f(150+Math.cos(a)*260)} ${f(220+Math.sin(a)*260)}L${f(150+Math.cos(a2)*260)} ${f(220+Math.sin(a2)*260)}Z`;
    }
    const svg=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 500" preserveAspectRatio="xMidYMid slice">
<defs><linearGradient id="b" x2="0" y2="1"><stop stop-color="${deep}"/><stop offset=".55" stop-color="#0b1430"/><stop offset="1" stop-color="#050a18"/></linearGradient>
<radialGradient id="g" cx=".5" cy=".44" r=".5"><stop stop-color="${c}" stop-opacity=".55"/><stop offset=".55" stop-color="${c}" stop-opacity=".12"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></radialGradient>
<linearGradient id="r" x2="0" y2="1"><stop stop-color="#fff" stop-opacity=".16"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient></defs>
<rect width="300" height="500" fill="url(#b)"/><path d="${rays}" fill="url(#r)"/><rect width="300" height="500" fill="url(#g)"/>
<g fill="#fff">${stars}</g>
<g fill="none" stroke="${c}"><circle cx="150" cy="220" r="104" stroke-opacity=".35"/><circle cx="150" cy="220" r="94" stroke-opacity=".6" stroke-dasharray="2 6"/><circle cx="150" cy="220" r="82" stroke-opacity=".5"/><path d="${poly}Z" stroke-opacity=".55"/><circle cx="150" cy="220" r="44" stroke-opacity=".4"/></g>
<g transform="translate(150 220) scale(.78)"><path d="${glyphs[element]}" fill="${c}" fill-opacity=".22" stroke="#fff" stroke-opacity=".9" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round"/></g>
<ellipse cx="150" cy="420" rx="120" ry="18" fill="${c}" opacity=".18"/>
<path d="M0 360C80 330 220 330 300 360V500H0Z" fill="#050a18" opacity=".55"/></svg>`;
    const url='data:image/svg+xml;charset=utf-8,'+encodeURIComponent(svg);
    cache.set(key,url);
    return url;
  }
  const original=Astra.fallback.bind(Astra);
  Astra.fallback=entity=>{
    if(window.DREAMWEAVER_THEME_CARDS?.[document.body.dataset.theme]) return original(entity);
    if(entity?.element||entity?.name) return paint(entity);
    return original(entity);
  };

  // Recruit sheet
  function sync(){
    const tickets=RPG.state?.tickets??0;
    $('recruit-tickets').textContent=tickets;
    const mode=RPG.state?.mode;
    const label=mode==='draft'?'드래프트':['chaos','artifact_chaos'].includes(mode)?'카오스':mode==='puzzle'?'퍼즐':'모집';
    $('recruit').querySelector('span').textContent=label;
    const gacha=getComputedStyle($('menu-gacha-area')).display!=='none';
    $('recruit').toggleAttribute('data-ready',gacha&&tickets>=1);
    $('recruit-title').textContent=label==='모집'?'동료 모집':label;
  }
  let closing;
  function recruit(open=true){
    const sheet=$('recruit-sheet');
    clearTimeout(closing);
    if(open){
      if(document.body.dataset.screen!=='menu') return;
      sync();
      sheet.classList.remove('closing');
      sheet.hidden=false;
      sheet.querySelector('.close').focus({preventScroll:true});
      return;
    }
    if(sheet.hidden) return;
    if(!motion()){ sheet.hidden=true; return; }
    sheet.classList.add('closing');
    closing=setTimeout(()=>{sheet.hidden=true;sheet.classList.remove('closing');},220);
  }

  // The battle opens on a short title band naming the stage and the foe.
  function intro(){
    const screen=$('screen-battle');
    screen.querySelector('.stage-intro')?.remove();
    if(!motion()) return;
    const foe=RPG.battle?.enemy;
    const band=Astra.text('div','','stage-intro');
    band.setAttribute('aria-hidden','true');
    const inner=Astra.text('div','');
    inner.append(Astra.text('small',document.body.dataset.expedition?'EXPEDITION':'STAGE'),Astra.text('b',String((RPG.state?.enemyScale??0)+1).padStart(2,'0')),Astra.text('span',foe?.name||''));
    band.append(Astra.text('i',''),inner,Astra.text('i',''));
    setTimeout(()=>{ const name=inner.querySelector('span'); if(!name.textContent) name.textContent=RPG.battle?.enemy?.name||$('e-name').textContent; });
    screen.append(band);
    const wipe=Astra.text('div','','wipe');
    wipe.append(Astra.text('i',''),Astra.text('i',''));
    document.body.append(wipe);
    setTimeout(()=>{band.remove();wipe.remove();},1400);
  }
  function actors(){
    const b=RPG.battle;
    const p=b?.players?.[b.currentPlayerIdx];
    if(p) $('player-actor-box').dataset.element=elementOf(p);
    if(b?.enemy) $('enemy-actor-box').dataset.element=elementOf(b.enemy);
  }
  function trails(){
    for(const fill of document.querySelectorAll('.actor-hp-fill')){
      const ghost=Astra.text('span','','hp-ghost');
      fill.before(ghost);
      new MutationObserver(()=>{ ghost.style.width=fill.style.width; }).observe(fill,{attributes:true,attributeFilter:['style']});
    }
  }
  function slots(){
    RPG.state.deck.slice(0,3).forEach((id,i)=>{
      const slot=$('slot-'+i), card=id&&RPG.getCardData(id);
      if(card){ slot.dataset.grade=card.grade; slot.dataset.element=card.element; }
      else { delete slot.dataset.grade; delete slot.dataset.element; }
    });
  }

  // Tint the summon light by the best card drawn.
  const order=['transcendence','legend','special','event','epic','rare','normal'];
  const reveal=Effects.reveal;
  Effects.reveal=(list,ids)=>{
    const grades=ids.map(id=>RPG.getCardData(id)?.grade);
    $('modal-gacha').dataset.top=order.find(g=>grades.includes(g))||'normal';
    return reveal(list,ids);
  };
  const party=Astra.renderParty.bind(Astra);
  Astra.renderParty=()=>{
    party();
    [...$('astra-party').children].forEach((button,i)=>{
      const card=RPG.state.deck[i]&&RPG.getCardData(RPG.state.deck[i]);
      if(card) button.dataset.element=card.element; else delete button.dataset.element;
    });
    if(document.body.dataset.screen==='menu') sync();
  };

  document.addEventListener('DOMContentLoaded',()=>{
    const sheet=$('recruit-sheet');
    sheet.addEventListener('click',e=>{
      if(e.target.closest('#menu-gacha-area button,#menu-draft-area button,#menu-chaos-area button')) setTimeout(()=>recruit(false));
    });
    document.addEventListener('keydown',e=>{ if(e.key==='Escape'&&!sheet.hidden) recruit(false); });
    new MutationObserver(()=>{ if(document.body.dataset.screen==='menu') sync(); }).observe($('ui-tickets'),{childList:true,subtree:true,characterData:true});
    Astra.hook('showScreen',id=>{ if(id!=='screen-menu') recruit(false); });
    Astra.hook('showBattleScreen',intro);
    Astra.hook('renderBattlefield',actors);
    Astra.hook('updateDeckSlots',slots);
    trails();
  });
  return {recruit,paint};
})();
