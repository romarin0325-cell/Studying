'use strict';
const Effects=(()=>{
  const $=id=>document.getElementById(id);
  const art={water:4,fire:3,nature:5,wind:5,light:6,dark:7};
  // Draw only transient particles. No persistent render loop while a panel is idle.
  const atlas=new Image();
  const rects=[[0,0,418,400],[418,0,418,398],[836,0,418,394],
    [0,400,418,380],[418,398,418,382],[836,394,418,386],
    [0,780,418,440],[418,780,418,440],[836,780,418,440]];
  function burst(host,x,y,width,tiles,duration){
    if(!Voyage.enabled.motion||!atlas.naturalWidth||!host.clientWidth) return;
    const cv=document.createElement('canvas');
    cv.className='fx-canvas';
    const scale=Math.min(2,window.devicePixelRatio||1);
    cv.width=host.clientWidth*scale;cv.height=host.clientHeight*scale;
    host.append(cv);
    const g=cv.getContext('2d');
    g.scale(scale,scale);
    g.globalCompositeOperation='lighter';
    const start=performance.now();
    const frame=now=>{
      const t=Math.min(1,Math.max(0,(now-start)/duration));
      if(t>=1||!cv.isConnected||!host.clientWidth) {cv.remove();return;}
      g.clearRect(0,0,cv.width,cv.height);
      g.save();g.translate(x,y);
      tiles.forEach((tile,i)=>{
        const u=Math.max(0,t-i*.09);
        if(u===0) return;
        const size=width*(.22+.83*(1-Math.pow(1-u,4)));
        g.save();
        g.globalAlpha=Math.min(1,u*12)*Math.pow(1-t,1.15)*(i ? .51 : .82);
        g.rotate(tile===0?-.35+u*.28:tile===1?0:(tile%2?1:-1)*u*1.55);
        g.drawImage(atlas,...rects[tile],-size/2,-size/2,size,size);
        g.restore();
      });
      for(let i=0;i<25;i++){
        const r=width*(.16+.49*(i%7)/7)*(1-(1-t)**3);
        g.save();g.rotate(i*2.4);
        g.fillStyle=i%2?'#fff5b5':'#bbf5ff';
        g.globalAlpha=(1-t)**1.4;
        g.fillRect(r,0,Math.max(1,(1-t)*width*.07),1.6);
        g.restore();
      }
      g.restore();requestAnimationFrame(frame);
    };
    requestAnimationFrame(frame);
  }
  function impact(target,element,type,tier){
    const stage=document.querySelector('.visual-stage');
    const a=stage.getBoundingClientRect(),b=$(target+'-img').getBoundingClientRect();
    const core=type==='phy'?0:type==='sup'?2:(art[element]??1);
    const extra=type==='phy'?(art[element]??6):type==='sup'?6:1;
    burst(stage,b.x-a.x+b.width/2,b.y-a.y+b.height/2,b.width*(tier>=3?2.35:1.76),tier>=2?[core,extra]:[core],tier>=3?615:430);
  }
  function reveal(list,ids){
    ids.forEach((id,i)=>{
      const card=RPG.getCardData(id);
      const rare=['legend','epic','transcendence','special'].includes(card.grade);
      setTimeout(()=>{
        if(!list.isConnected) return;
        const a=list.getBoundingClientRect(),b=list.children[i].getBoundingClientRect();
        burst(list,b.x-a.x+b.width/2,a.height*.44,b.width*2.3,rare?[6,8]:[art[card.element]??6],rare?850:530);
      },145+i*120);
    });
  }
  function victory(party){
    setTimeout(()=>burst(party,party.clientWidth/2,party.clientHeight/2,party.clientWidth*.75,[8],920),60);
  }
  function signature(player,skill){
    if(!Voyage.enabled.motion) return;
    const rail=Astra.text('div','','signature');
    const img=ImageAssets.createImage(player);
    rail.append(img,Astra.text('b',skill.name));
    rail.setAttribute('aria-hidden','true');
    $('battle-log').before(rail);
    setTimeout(()=>rail.remove(),650);
  }
  let favorites=['luna','rumi','jasmine'];
  function cover(){
    const root=$('cover-deck');
    root.querySelectorAll('button').forEach(b=>b.remove());
    favorites.forEach((id,index)=>{
      const c=RPG.getCardData(id);
      const b=Astra.text('button','','cover-card');
      b.setAttribute('aria-label',c.name+' · '+(index===1?'카드 상세':'가운데로 이동'));
      b.append(ImageAssets.createPortrait(c));
      b.onclick=()=>{
        if(index===1) return RPG.showCardInfo(id);
        [favorites[index],favorites[1]]=[favorites[1],favorites[index]];
        cover();
      };
      root.append(b);
    });
  }
  function init(){
    atlas.src=getComputedStyle(document.body).getPropertyValue('--impact').trim().slice(5,-2);
    try{
      const id=localStorage.getItem('dw63.cover');
      if(id&&RPG.getCardData(id)) { const other=favorites.filter(v=>v!==id); favorites=[other[0],id,other.at(-1)]; }
    }catch{}
    cover();
    Astra.hook('showCardInfo',id=>{
      const body=$('md-skills');
      $('modal-card').querySelector('.modal-scroll').scrollTop=0;
      const pin=Astra.text('button',favorites[1]===id?'타이틀 대표 카드':'타이틀에 표시','pin');
      pin.disabled=favorites[1]===id;
      pin.onclick=()=>{
        const other=favorites.filter(v=>v!==id);
        favorites=[other[0],id,other.at(-1)];
        try{localStorage.setItem('dw63.cover',id);}catch{}
        cover();pin.textContent='타이틀 대표 카드';pin.disabled=true;
      };
      body.prepend(pin);
    });
  }
  return {init,reveal,impact,signature,victory};
})();
