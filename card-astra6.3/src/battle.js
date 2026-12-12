'use strict';
const Combat=(()=>{
  const $=id=>document.getElementById(id);
  const active=()=>RPG.battle.players[RPG.battle.currentPlayerIdx];
  const skills=p=>[RPG.NORMAL_ATTACK,...(p.skills||p.proto.skills)];
  const text=(s,cls)=>Astra.text('span',s,cls);
  const current=()=>document.body.dataset.screen==='battle';
  let before=0,round=0,peak=0;

  let fast=false;
  function pace(toggle=true){
    if(toggle){
      fast=!fast;
      try{ localStorage.setItem('dw63.fast',String(fast)); }catch{}
    } else {
      try{ fast=localStorage.getItem('dw63.fast')==='true'; }catch{}
    }
    $('pace').textContent=fast?'2×':'1×';
    $('pace').setAttribute('aria-pressed',fast);
  }
  function delay(){return fast?250:500;}
  function hp(key,actor){
    if(!actor) return;
    $(key+'-vitals').textContent='HP '+Math.max(actor.hp,0)+' / '+actor.maxHp;
    $(key+'-hp-bar').style.width=Math.max(0,100*actor.hp/actor.maxHp)+'%';
    if(key==='p'){
      $('p-mana').textContent='MP '+actor.mp+' / '+(actor.maxMp||100);
      $('p-mp-bar').style.width=100*actor.mp/(actor.maxMp||100)+'%';
    }
  }
  // Only telegraph scheduled mechanics. Never roll enemy actions for a preview.
  function telegraph(enemy,turn){
    if(enemy.isCharging) return [turn,enemy.chargeSkillId||'디바인블레이드'];
    const rules=enemy.skills.map(s=>[s.name,SkillDisplay.enemyRule(enemy,s)]);
    let first=Infinity,skill='';
    for(const [name,rule] of rules){
      const when=rule.split('발동')[0].split('무작위')[0];
      const nums=when.match(/\d+/g)?.map(Number)||[];
      if(rule.includes('마다')||rule.includes('배수')) nums[0]=Math.ceil(turn/nums[0])*nums[0];
      for(const n of nums){
        if(n>=turn&&n<first){ first=n; skill=name; }
        if(n===first&&skill!==name) skill=rule.includes('차지')?'차지':'영혼·차원절단';
      }
    }
    return [first,skill];
  }
  function status(){
    if(!current()) return;
    const {players,enemy,turn,currentPlayerIdx}=RPG.battle;
    const p=active();
    hp('p',p);hp('e',enemy);
    const team=$('team');
    team.replaceChildren();
    players.forEach((a,i)=>{
      if(!a) return;
      const img=ImageAssets.createImage(a);
      img.className=a.isDead?'fallen':i===currentPlayerIdx?'lead':'';
      img.alt=a.name;
      team.append(img);
    });
    if(document.body.dataset.expedition && canSwitch()) team.append(text('교대','swap-label'));
    team.setAttribute('aria-label',canSwitch()?'교대 가능':'출전 순서');
    const [when,name]=telegraph(enemy,turn);
    const intent=$('intent');
    intent.classList.toggle('soon',when-turn<=1);
    intent.textContent=name?(when===turn?'이번 턴':when+'턴')+'  ·  '+name+'  〉':'적 스킬 보기  〉';
    if(!$('field-buff-box').textContent) $('field-buff-box').textContent='필드 효과 없음';
  }
  function guide(){
    const p=active();
    if(!p) return;
    const queue=(RPG.battle.delayedEffects||[]).map(d=>d.turn+'턴 · '+d.skill.name).join('<br>');
    RPG.openInfoModal(p.name+'의 스킬','<p class="statline">'+p.proto.trait.desc+'</p>'+
      (queue?'<p>예약 중<br>'+queue+'</p>':'')+
      skills(p).map(s=>SkillDisplay.html(s,{entity:p.proto})).join('')+'<p>예상 피해는 현재 방어력과 버프를 적용한 적중 기준입니다. 확률 치명타와 발동 직전 효과에 따라 달라질 수 있어요.</p>');
  }
  function canSwitch(){
    const b=RPG.battle;
    return document.body.dataset.expedition && !b.switched && b.players.some((p,i)=>i>b.currentPlayerIdx&&p&&!p.isDead);
  }
  function switchAlly(i){
    const b=RPG.battle;
    const lead=b.currentPlayerIdx;
    const incoming=b.players[i];
    if(!canSwitch()||i<=lead||!incoming||incoming.isDead||b.phase!=='player-ready'||b.isFinished) return;
    b.switched=true;
    // Exchange combat order only. Initial position bonuses stay with their owners.
    [b.players[lead],b.players[i]]=[incoming,b.players[lead]];
    RPG.closeInfoModal();
    RPG.log(incoming.name+' 교대 출전!');
    RPG.renderBattleView();
    RPG.renderBattleControls(incoming);
    Effects.impact('p',incoming.element,'sup',1);
    Voyage.chime([440,587,880],.23);
  }
  function team(){
    const offer=canSwitch()&&RPG.battle.phase==='player-ready';
    const tip=offer?'전투마다 한 번, 턴 소모 없이 교대합니다. 시작할 때 받은 능력치는 유지돼요.':'현재 동료가 쓰러지면 다음 순서가 출전해요.';
    RPG.openInfoModal(offer?'동료 교대':'교대 순서','<p>'+tip+'</p><div class="route"></div>');
    RPG.battle.players.forEach((a,i)=>{
      if(!a) return;
      const line=Astra.text('div','',a===active()?'here':'');
      line.append(ImageAssets.createImage(a),text(a.name),Astra.text('small',a.isDead?'전투 불능':'HP '+a.hp+' / '+a.maxHp));
      if(offer&&i>RPG.battle.currentPlayerIdx&&!a.isDead){
        const btn=Astra.text('button','교대','secondary compact');
        btn.onclick=()=>switchAlly(i);
        line.append(btn);
      }
      document.querySelector('.route').append(line);
    });
  }
  function history(){
    RPG.openInfoModal('전투 기록',$('battle-log').innerHTML);
    $('info-content').scrollTop=$('info-content').scrollHeight;
  }
  function intent(){ RPG.showBattleStat('enemy',0); }
  function estimate(p,s){
    if(!['phy','mag'].includes(s.type)||findDelayedSkillEffect(s)||
      (s.effects||[]).some(e=>/random|roulette/.test(e.type))) return null;
    const {enemy,turn,fieldBuffs,activeTraits}=RPG.battle;
    const {mode,deck,artifacts}=RPG.state;
    if(s===RPG.NORMAL_ATTACK){
      const scale=RPG.hasArtifact('divine_ares')?2.5:RPG.hasArtifact('double_attack')?2:1;
      s={...s,val:(s.val??1)*scale};
    }
    return Logic.calculateDamage(p,enemy,s,fieldBuffs,activeTraits,()=>{},mode,deck,turn,artifacts||[],99.999999).dmg;
  }
  // Show the real stat delta on the current ally, including displaced fields.
  function fieldPreview(p,s){
    const effect=(s.effects||[]).find(e=>e.type==='field_buff');
    if(!effect||findDelayedSkillEffect(s)) return null;
    const {fieldBuffs,turn}=RPG.battle;
    const {mode,artifacts}=RPG.state;
    const name=effect.id;
    if(fieldBuffs.some(f=>f.name===name)) return effect.durationTurns?'지속 시간 갱신':'이미 적용된 필드';
    const capacity=RPG.hasArtifact('buff_overload')?5:GAME_CONSTANTS.MAX_FIELD_BUFFS;
    const next=[...fieldBuffs,{name}].slice(-capacity);
    const values=buffs=>Logic.calculateStats(p,buffs,mode,artifacts||[],turn);
    const start=values(fieldBuffs),end=values(next);
    const changes=[];
    if(name==='arena') changes.push('일반 공격 ×2');
    for(const [key,label] of Object.entries({atk:'물공',matk:'마공',def:'물방',mdef:'마방',crit:'치명타',evasion:'회피'})){
      const d=Math.round(end[key]-start[key]);
      if(d) changes.push(label+' '+(d>0?'+':'')+d+(['crit','evasion'].includes(key)?'%p':''));
    }
    if(fieldBuffs.length>=capacity) changes.push(BUFF_NAMES[fieldBuffs[0].name]+' 해제');
    return changes.join(' · ');
  }
  function controls(p){
    const options=skills(p);
    [...$('battle-controls').children].forEach((button,i)=>{
      const s=options[i];
      if(!s) return;
      const info=SkillDisplay.body(s,{entity:p.proto});
      const power=SkillDisplay.power(s,p.proto);
      const effect=info.slice(power.length).trim().replace(/\.$/,'');
      const damage=estimate(p,s);
      const finish=damage!==null && damage>=RPG.battle.enemy.hp;
      const short=effect.replace(/^자신에게 |^적에게 |^필드 버프 /,'').replace(/ 부여/,'')
        .replace(/^(.*?턴) \((.+)\)$/,(_,duration,desc)=>desc+' · '+duration.split(' ').at(-1));
      const field=fieldPreview(p,s);
      const hint=field||(power.includes('턴')?power:(short||(!i?'MP 소모 없음':power)));
      Voyage.hold(button,()=>{
        const box=$('projection');
        const enemy=RPG.battle.enemy;
        box.replaceChildren(Astra.text('b',s.name+'  ·  MP '+p.mp+' → '+(p.mp-(s.cost||0))),text(info));
        if(field) box.append(Astra.text('div',field,'advantage'));
        box.hidden=false;
        if(damage!==null){
          const remaining=Math.max(0,enemy.hp-damage);
          $('e-vitals').textContent='HP '+enemy.hp+' → '+remaining;
          $('e-hp-bar').style.width=100*remaining/enemy.maxHp+'%';
        }
        $('p-mp-bar').style.width=100*(p.mp-(s.cost||0))/getMaxMana(p)+'%';
      },()=>{
        $('projection').hidden=true;
        if(current()){hp('p',active());hp('e',RPG.battle.enemy);}
      });
      const sign=Astra.icon(({phy:'sword',mag:'wand',sup:'shield'})[s.type]||'star');
      const tag=text(SkillTypes.label(s.type),'power');
      if(damage!==null){
        button.dataset.estimate=damage;
        tag.append(text('≈ '+damage,'estimate'));
      }
      tag.prepend(sign);
      button.prepend(tag);
      button.append(text(finish?'처치 예상':hint,finish?'effect finish':'effect'));
      button.setAttribute('aria-description',(damage===null?'':'예상 피해 '+damage+'. ')+info);
    });
  }
  function pose(key,kind){
    const img=$(key+'-img');
    if(!img || !Voyage.enabled.motion) return;
    const sign=key==='p'?1:-1;
    const moves=kind==='attack'?
      [{transform:'translateX(0)'},{transform:'translateX('+(-sign*5)+'%)',offset:.18},{transform:'translateX('+(sign*24)+'%) scale(1.08)',offset:.43},{transform:'none'}]:
      [{filter:'brightness(3)'},{transform:'translateX('+(-sign*9)+'%)'},{transform:'translateX(3%)'},{}];
    img.parentElement.animate(moves,{duration:330,easing:'ease-out'});
  }
  function hit(key,damage,crit){
    if(!current()) return;
    const node=text((crit?'CRIT  ':'')+'−'+damage,'damage '+(crit?'critical':''));
    $(key+'-img').closest('button').append(node);
    setTimeout(()=>node.remove(),700);
    pose(key,'hurt');
    Voyage.chime(key==='p'?[147,82]:crit?[880,523,220]:[330,165],.18,'triangle');
  }
  function log(message){
    if(!current()||!RPG.battle.enemy) return;
    const match=String(message).match(/class="log-dmg">(\d+)</);
    if(!match) return;
    const enemyTurn=RPG.battle.phase==='enemy-resolving';
    const dmg=Number(match[1]);
    if(enemyTurn){
      pose('e','attack');
      Effects.impact('p',RPG.battle.enemy.element,'phy',2);
    }else peak=Math.max(peak,dmg);
    hit(enemyTurn?'p':'e',dmg,message.includes('Critical!'));
    hp('p',active());hp('e',RPG.battle.enemy);
  }
  function start(){
    peak=0; before=RPG.state.tickets;round=RPG.state.enemyScale+1;
    $('screen-battle').dataset.area=String(Math.floor((round-1)/2)%3);
    $('battle-controls').replaceChildren();
    Voyage.chime([294,440,587],.3,'triangle');
  }
  function victory(message,resolve){
    if(RPG.state.mode==='archive'){
      RPG.openInfoModal('전투 결과',message,()=>resolve());
      return;
    }
    resolve((prompt,yes,no)=>{
      RPG.openInfoModal('전투 결과',message,no);
      const bonus=Astra.text('button','','primary bonus-choice');
      const [question,prize]=prompt.split('\n');
      const kind=question.includes('콜로케이션')?'연어':question.includes('문법')?'문법':'단어';
      bonus.append(text(kind+' 퀴즈 도전'),Astra.text('small',prize.replace(/[()]/g,'').replace('드로우권','티켓').replace('뽑기권','티켓')));
      bonus.onclick=()=>{
        RPG.tempOnClose=yes;
        RPG.closeInfoModal();
      };
      $('info-content').append(bonus);
      $('modal-info').querySelector('.modal-content>button').textContent='로비로';
    });
  }
  function result(title){
    const overlay=$('modal-info');
    const content=$('info-content');
    delete overlay.dataset.outcome;
    overlay.querySelector('.modal-content>button').textContent='닫기';
    content.scrollTop=0;
    if(!['전투 결과','게임 클리어','Game Over'].includes(title)||!current()) return;
    const win=RPG.battle.enemy.hp<=0;
    overlay.dataset.outcome=win?'win':'loss';
    $('info-title').textContent=win?title==='게임 클리어'?'여정 완료':'전투 승리':'전투 패배';
    const strip=Astra.text('div','','result-stats');
    strip.append(text('STAGE '+String(round).padStart(2,'0')),text(RPG.battle.turn+'턴'),text('최대 피해 '+peak));
    if(win&&RPG.state.tickets>before) strip.append(text('티켓 +'+(RPG.state.tickets-before)));
    if(content.innerHTML.startsWith('승리!<br>보상을 획득했습니다.')){
      content.innerHTML=content.innerHTML.replace(/^승리!<br>보상을 획득했습니다\.(<br>)*/,'');
      ImageAssets.hydrate(content);
    }
    const party=Astra.text('div','','survivors');
    for(const p of RPG.battle.players.filter(Boolean)){
      const portrait=ImageAssets.createPortrait(p);
      portrait.classList.toggle('lost',!!p.isDead);
      party.append(portrait);
    }
    content.prepend(party,strip);
    if(win) Effects.victory(party);
    Voyage.chime(win?[523,659,784,1047,1319]:[392,330,262],.6);
  }
  function init(){
    pace(false);
    const projection=Astra.text('div','');
    projection.id='projection';
    projection.hidden=true;
    $('screen-battle').append(projection);
    for(const key of ['p','e']){
      const node=text('','vitals');
      node.id=key+'-vitals';
      $(key+'-hp-bar').parentElement.before(node);
    }
    const mana=text('','mana');
    mana.id='p-mana';
    $('p-mp-bar').parentElement.before(mana);
    $('field-buff-box').tabIndex=0;
    $('field-buff-box').setAttribute('role','button');
    $('field-buff-box').onkeydown=e=>{if([' ','Enter'].includes(e.key)) RPG.showFieldBuffInfo();};
    Astra.hook('showBattleScreen',start);
    Astra.hook('renderBattlefield',status);
    Astra.hook('setupControls',controls);
    Astra.hook('log',log);
    Astra.hook('openInfoModal',result);
    const play=RPG.executeSkill;
    RPG.executeSkill=function(p,e,s,...args){
      if(s.tier>=3 && !fast) Effects.signature(p,s);
      pose('p','attack');
      Effects.impact(s.type==='sup'?'p':'e',p.element,s.type,s.tier);
      const out=play.call(this,p,e,s,...args);
      if(active()===p) hp('p',p);
      return out;
    };
  }
  document.addEventListener('DOMContentLoaded',init);
  return {victory,delay,pace,team,intent,guide,history};
})();
