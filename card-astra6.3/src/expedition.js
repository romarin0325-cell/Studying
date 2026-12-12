'use strict';
// A short, self-contained run. Only the combat screen uses the expedition state.
// The regular expedition, study progress and unlocks stay in their own save.
const Expedition=(()=>{
  const key='dw63.daily.v1';
  const $=id=>document.getElementById(id);
  const node=(tag,label,cls)=>Astra.text(tag,label,cls);
  const teams=[
    ['홍련의 날개','red_dragon','zeke','gold_dragon'],
    ['달 토끼 삼총사','night_rabbit','snow_rabbit','silver_rabbit'],
    ['여름의 끝','rumi','world_tree','luna'],
    ['심해의 마녀','siren','frozen_witch','deep_lord'],
    ['검은 무도회','phantom','night_rabbit','luna'],
    ['여명의 기사단','paladin','jasmine','guardian'],
    ['별사탕 축제','pudding_princess','rumi','joker'],
    ['한낮의 유성','ash','sun_priestess','zeke'],
    ['폭풍의 눈','storm_sage','lightning_sage','flame_sage']
  ];
  const gifts={
    furnace:['붉은 혜성','물리 공격력 +35% · 물리 방어력 −15%'],
    moon:['푸른 위성','마법 공격력 +35% · 마법 방어력 −15%'],
    spark:['소원 한 조각','모든 스킬의 MP 소모량 10 감소'],
    bulwark:['지지 않는 별','모든 동료의 최대 HP +45%'],
    ace:['첫 번째 빛','선봉의 두 공격력 +45% · 최대 HP −25%'],
    finish:['마지막 빛','대장의 두 공격력 +80%'],
    quick:['쌍둥이별','선봉과 중견의 두 공격력 +20%'],
    full:['만월','모든 동료의 최대 MP +60'],
    wind:['꼬리별','매 전투 시작 시 적의 물리·마법 방어력 −25%']
  };
  const all=[...Object.keys(gifts),'double_attack','lucky_vicky','blue_moon','gale_storm','shadow_stab','death_roulette'];
  let data, day, team, backup, active=false;
  function label(id){
    if(gifts[id]) return gifts[id];
    const a=GameUtils.getArtifactById(id);
    return [a.name,a.desc];
  }
  function seed(){
    const d=new Date();
    day=d.getFullYear()*10000+(d.getMonth()+1)*100+d.getDate();
    team=teams[Math.floor(Date.UTC(d.getFullYear(),d.getMonth(),d.getDate())/86400000)%teams.length];
  }
  function reset(best=null){
    data={day,best,deck:team.slice(1),wins:0,turns:0,perks:[],ended:false};
  }
  function save(){
    try { localStorage.setItem(key,JSON.stringify(data)); }
    catch { Astra.toast('원정 기록을 저장할 수 없어요.'); }
  }
  function read(){
    seed();
    let old;
    try { old=JSON.parse(localStorage.getItem(key)); } catch {}
    if(old?.day===day && Array.isArray(old.deck) && old.deck.length===3 && team.slice(1).every(id=>old.deck.includes(id))
      && Array.isArray(old.perks) && old.perks.every(id=>all.includes(id)) && new Set(old.perks).size===old.perks.length
      && Number.isInteger(old.wins) && old.wins>=0 && old.wins<=6 && Number.isInteger(old.turns) && old.turns>=0
      && typeof old.ended==='boolean' && (old.ended||old.wins<6)
      && (old.best===null||Number.isInteger(old.best))
      && [old.wins,old.wins-1].includes(old.perks.length)) data=old;
    else reset();
  }
  // Each day offers the same five decisions on retry. Battle RNG is unchanged.
  function choices(){
    let state=day;
    const cards=all.slice();
    for(let i=cards.length-1;i>0;i--){
      state=(Math.imul(state,1664525)+1013904223)>>>0;
      const j=Math.floor((state/4294967296)*(i+1));
      [cards[i],cards[j]]=[cards[j],cards[i]];
    }
    return cards.slice(3*(data.wins-1),3*data.wins);
  }
  function button(name,cls,fn){
    const b=node('button',name,cls);
    b.onclick=fn;
    return b;
  }
  function open(){
    if(active||document.body.dataset.screen!=='title') return;
    read(); show();
  }
  function close(){ $('modal-expedition').classList.remove('active'); }
  function show(){
    const {wins,turns,best,ended,perks,deck}=data;
    $('modal-expedition').classList.add('active');
    $('exp-date').textContent=String(day).replace(/(\d{4})(\d{2})(\d{2})/,'$1 . $2 . $3');
    $('exp-title').textContent=ended?(wins===6?'원정 완료':'원정 실패'):'오늘의 원정';
    $('exp-best').textContent=best?'오늘의 최고 기록  '+best+'턴':'여섯 전투 · 최소 턴 도전';
    const body=$('exp-body');
    const path=node('div','','exp-trail');
    ENDLESS_ENEMY_ROTATION.forEach((id,i)=>{
      const step=node('span',String(i+1),i<wins?'done':i===wins?'now':'');
      if(i<wins) step.replaceChildren(Astra.icon('star'));
      path.append(step);
    });
    body.replaceChildren(path);
    const next=ended?null:RPG.getEnemyDataById(ENDLESS_ENEMY_ROTATION[wins]);
    if(!ended && perks.length<wins){
      body.append(node('h3',wins+'전 승리  ·  누적 '+turns+'턴'),node('p','남은 전투에 적용할 축복을 하나 고르세요.'));
      for(const id of choices()){
        const [name,desc]=label(id);
        const b=button('','gift',()=>{
          data.perks.push(id);
          save(); Voyage.chime([523,784,1047],.3);show();
        });
        b.append(Astra.icon('star'),node('b',name),node('small',desc));
        body.append(b);
      }
      body.append(node('p','다음 상대  ·  '+next.name));
      return;
    }
    body.append(node('h3',ended?wins+'승  ·  '+turns+'턴':team[0]+'  ·  '+turns+'턴'));
    if(!ended) body.append(node('p','동료를 누르면 선봉으로 이동해요.'));
    const cards=node('div','','pulls');
    deck.forEach(id=>{
      const c=RPG.getCardData(id);
      const card=Astra.cardButton(c,1,()=>{
        if(ended||id===data.deck[0]) return RPG.showCardInfo(id);
        data.deck=[id,...deck.filter(v=>v!==id)];
        save(); show();
      });
      card.querySelector('.card-meta').textContent=deck.indexOf(id)===0?'선봉 · 상세':Astra.roleNames[c.role];
      cards.append(card);
    });
    body.append(cards);
    if(perks.length){
      body.append(button(perks.map(id=>label(id)[0]).join('  ·  ')+'  〉','perks',()=>{
        RPG.openInfoModal('원정 축복',perks.map(id=>'<b>'+label(id)[0]+'</b><p>'+label(id)[1]+'</p>').join('<hr>'));
      }));
    }
    if(ended){
      body.append(node('p',wins===6?'여섯 별을 모두 이었어요. 내일은 다른 파티가 기다려요.':'동료의 순서와 축복을 바꿔 다시 도전하세요.'));
      body.append(button('다시 도전','primary',()=>{reset(best);save();show();}));
    } else {
      body.append(node('p','원정은 매일 바뀌며 일반 여정과 따로 저장돼요.'));
      body.append(button((wins+1)+'전  ·  '+next.name+'  〉','primary',fight));
    }
  }
  function fight(){
    if(active||data.ended||data.perks.length!==data.wins) return;
    active=true;
    close();
    backup={state:RPG.state,battle:RPG.battle};
    RPG.state={...createCardRunDefaults(),deck:data.deck.slice(),inventory:data.deck.slice(),mode:'origin',
      gameType:'challenge',enemyScale:data.wins,artifacts:data.perks.filter(id=>!gifts[id])};
    RPG.battle={};
    document.body.dataset.expedition='true';
    RPG.startBattleInit();
  }
  function apply(){
    if(!active||RPG.battle.giftsApplied) return;
    RPG.battle.giftsApplied=true;
    const mult=(a,k,f)=>{a[k]=Math.floor(a[k]*f);};
    for(const id of data.perks){
      if(id==='wind'){
        const e=RPG.battle.enemy;
        mult(e,'def',.75);mult(e,'mdef',.75);
      }
      RPG.battle.players.forEach((p,slot)=>{
        if(id==='furnace'){mult(p,'atk',1.35);mult(p,'def',.85);}
        if(id==='moon'){mult(p,'matk',1.35);mult(p,'mdef',.85);}
        if(id==='spark') for(const s of p.skills) s.cost=Math.max(0,s.cost-10);
        if(id==='bulwark') mult(p,'maxHp',1.45);
        if(id==='full') p.maxMp+=60;
        if(id==='ace'&&slot===0){mult(p,'maxHp',.75);mult(p,'atk',1.45);mult(p,'matk',1.45);}
        if(id==='finish'&&slot===2){mult(p,'atk',1.8);mult(p,'matk',1.8);}
        if(id==='quick'&&slot<2){mult(p,'atk',1.2);mult(p,'matk',1.2);}
        p.hp=p.maxHp;p.mp=p.maxMp;
      });
    }
    RPG.log('원정 '+(data.wins+1)+' / 6'+(data.perks.length?' · '+data.perks.map(id=>label(id)[0]).join(', '):''));
  }
  function finish(win){
    if(RPG.battle.isFinished) return;
    RPG.battle.isFinished=true;
    data.turns+=RPG.battle.turn;
    if(win) data.wins++;
    data.ended=!win||data.wins===6;
    if(data.wins===6) data.best=Math.min(data.best||Infinity,data.turns);
    save();
    Voyage.chime(win?[523,659,784,1047]:[392,330,262],.5);
    // Let the final damage resolve before restoring the ordinary game.
    setTimeout(()=>{
      active=false;
      Object.assign(RPG,backup);
      delete document.body.dataset.expedition;
      RPG.toTitle();show();
    },Voyage.enabled.motion?460:0);
  }
  document.addEventListener('DOMContentLoaded',()=>{
    const render=RPG.renderBattleView;
    RPG.renderBattleView=function(...args){apply();return render.apply(this,args);};
    for(const name of ['winBattle','loseBattle']){
      const original=RPG[name];
      RPG[name]=function(...args){
        if(active) return finish(name==='winBattle');
        return original.apply(this,args);
      };
    }
  });
  return {open,close};
})();
