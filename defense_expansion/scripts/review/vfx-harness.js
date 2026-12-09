// Deterministic VFX harness for review captures: the real engine and renderer, stepped by a fixed clock.
// window.__vfx.run(id,mode,{fps,seconds,rank,targets,castAt,full,at,spread}) -> {frames:[dataURL], crop:{x,y,w,h}, cutin:{rarity,until}}
// at: path distance of the pack centre (default: the lab's top-path pack, under the cut-in band).
// spread: enemies spaced along the right, bottom and left paths, as in a real wave.
// scenario: 'merge' merges a same-rank copy into the hero through the real engine move; 'gale' starts the wave gale as the engine does.
import * as E from '../../src/combat/engine.js';
import {roster,defaults,arena,advance,castArena} from '../../src/lab/model.js';
import {Art,Renderer} from '../../src/combat/render.js';
import {HERO} from '../../src/content.js';

let art;
const canvas=document.getElementById('canvas');
function cropFor(a){
  const p=E.cellPoint(a.index),pts=[p,...a.s.enemies.filter(e=>e.hp>0).map(e=>E.pathPoint(e.progress))];
  const xs=pts.map(q=>q.x),ys=pts.map(q=>q.y);
  let x0=Math.min(...xs)-150,x1=Math.max(...xs)+150,y0=Math.min(...ys)-170,y1=Math.max(...ys)+110;
  x0=Math.max(0,x0);y0=Math.max(0,y0);x1=Math.min(canvas.width,x1);y1=Math.min(canvas.height,y1);
  return {x:Math.round(x0),y:Math.round(y0),w:Math.round(x1-x0),h:Math.round(y1-y0)};
}
async function run(id,mode='attack',{fps=30,seconds=mode==='skill'?2.4:1.2,rank=3,targets=5,castAt=.5,full=false,at=null,spread=false,scenario=null}={}){
  if(!art){art=new Art();await art.ready;}
  const h=roster.find(x=>x.id===id);if(!h)throw new Error('no hero '+id);
  const a=arena(h,{...defaults,rank,targets}),renderer=new Renderer(canvas,art);renderer.selected=a.index;
  const live=a.s.enemies;
  if(spread)live.forEach((e,i)=>{e.progress=650+i*(1100/Math.max(1,live.length-1));});
  else if(at!==null)live.forEach((e,i)=>{e.progress=at+(i-(live.length-1)/2)*24;});
  const dt=1/fps,frames=[];let casted=false,cast=null,t=0;
  const crop=full?{x:0,y:0,w:canvas.width,h:canvas.height}:cropFor(a);
  const out=document.createElement('canvas');out.width=crop.w;out.height=crop.h;const octx=out.getContext('2d');
  // Warm up so the first frames already show an attack in flight.
  for(let i=0;i<Math.round((mode==='skill'?.2:.4)/dt);i++){advance(a,dt);for(const ev of a.s.events)renderer.event(ev);a.s.events=[];renderer.draw(a.s,dt);}
  // Attack captures start on a fresh swing so every hero is compared from the same moment.
  if(mode==='attack'&&a.s.board[a.index])a.s.board[a.index].cooldown=0;
  for(let i=0;i<Math.round(seconds/dt);i++){
    if(!casted&&t>=castAt&&scenario==='merge'){
      const spare=a.s.board.findIndex((u,i)=>!u&&i!==a.index);
      a.s.board[spare]={...a.s.board[a.index],uid:9e6,cooldown:1};cast=E.move(a.s,spare,a.index);casted=true;
    }else if(!casted&&t>=castAt&&scenario==='gale'){
      const sec=E.skillDuration(a.s,E.EXPANSION_RULES.sylphid.galeSeconds*E.special(a.s,'sylphid'),'gale');
      a.s.buffs.gale=sec;a.s.buffTotals.gale=sec;E.event(a.s,'gale',{seconds:sec,reason:'wave'});cast={gale:sec};casted=true;
    }else if(mode==='skill'&&!scenario&&!casted&&t>=castAt){cast=castArena(a);casted=true;}
    if(renderer.hitstop>0)renderer.hitstop=Math.max(0,renderer.hitstop-dt);else advance(a,dt);
    for(const ev of a.s.events)renderer.event(ev);a.s.events=[];renderer.draw(a.s,dt);t+=dt;
    octx.drawImage(canvas,crop.x,crop.y,crop.w,crop.h,0,0,crop.w,crop.h);frames.push(out.toDataURL('image/png'));
  }
  const rarity=HERO[id]?.hidden?'UR':HERO[id]?.rarity;
  return {frames,crop,fps,cast,cutin:mode==='skill'?{rarity,from:castAt,until:castAt+(rarity==='UR'?1.6:1.1)}:null};
}
window.__vfx={run,ids:roster.map(h=>h.id)};
document.title='vfx-ready';
