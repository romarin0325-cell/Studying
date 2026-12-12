import {HERO,ASSET_PATHS,BOSSES,CHAPTERS,TRANSFORM_ART} from '../content.js';
import {BOARD,cellPoint,pathPoint,PATH,canMerge,charging,formationCells,neighbors,silenceState,unitForm,unitHero,unitStunned,topCinderella} from './engine.js';
import {CombatFX,drawAttackRange,isUR} from './effects.js';
import {COMPANION_VISUALS} from './companion-vfx.js';
import {RAGNAROK_LIFE} from './blade-vfx.js';
import {drawLightningChain,LIGHTNING_CHAIN_LIFE} from './lightning-vfx.js';
import {RUNTIME_ASSET_PATHS} from '../asset-policy.js';
import {UR_SPECS,urSpec,urReady,formChange} from './ur-vfx.js';

export class Art {
  constructor(){this.images={};this.failed=[];this.ready=this.load();}
  async load(){await Promise.all(Object.entries(RUNTIME_ASSET_PATHS).map(([id,path])=>new Promise(resolve=>{
    const image=new Image();let finished=false;
    const done=(ok)=>{if(finished)return;finished=true;clearTimeout(timer);if(ok)this.images[id]=image;else this.failed.push(id);resolve();};
    const timer=setTimeout(()=>done(false),4500);image.onload=()=>done(image.naturalWidth>0);image.onerror=()=>done(false);
    image.src=window.__ASTRA_ASSETS__?.[id]||path;
  })));}
  url(id){return window.__ASTRA_ASSETS__?.[id]||ASSET_PATHS[id];}
  hero(ctx,id,x,y,size,{pose=0,direction='down',flip=false,alpha=1,angle=0,squash=1,form=null}={}){
    const base=HERO[id],h=form&&TRANSFORM_ART[form]?{...base,art:TRANSFORM_ART[form]}:base,img=this.images[h.art.atlas];ctx.save();ctx.globalAlpha*=alpha;ctx.translate(x,y);if(angle)ctx.rotate(angle);if(flip)ctx.scale(-1,1);
    if(squash!==1)ctx.scale(1/squash,squash);const k=h.art.scale||1,sz=size*k;
    if(img){const cell=img.naturalWidth/h.art.columns,index=h.art.directional?({down:0,up:1,left:2,right:3}[direction]??0):0;const column=index%h.art.columns,row=h.art.directional?Math.floor(index/h.art.columns):h.art.row;ctx.drawImage(img,column*cell,row*cell,cell,cell,-sz/2,-sz*h.art.foot,sz,sz);}
    else {ctx.fillStyle=h.color;ctx.beginPath();ctx.arc(0,-size*.52,size*.17,0,Math.PI*2);ctx.fill();ctx.beginPath();ctx.moveTo(0,-size*.42);ctx.lineTo(size*.22,0);ctx.lineTo(-size*.22,0);ctx.fill();star(ctx,0,-size*.23,size*.12,'#fff0c0');}
    ctx.restore();
  }
  creature(ctx,frame,x,y,size,flip=false){const img=this.images.creatures;if(!img)return false;const c=img.naturalWidth/4;ctx.save();ctx.translate(x,y);if(flip)ctx.scale(-1,1);ctx.drawImage(img,frame%4*c,Math.floor(frame/4)*c,c,c,-size/2,-size*.87,size,size);ctx.restore();return true;}
}
function rounded(ctx,x,y,w,h,r=6){ctx.beginPath();ctx.moveTo(x+r,y);ctx.arcTo(x+w,y,x+w,y+h,r);ctx.arcTo(x+w,y+h,x,y+h,r);ctx.arcTo(x,y+h,x,y,r);ctx.arcTo(x,y,x+w,y,r);ctx.closePath();}
function line(ctx,points,color,width){ctx.strokeStyle=color;ctx.lineWidth=width;ctx.lineCap='round';ctx.lineJoin='round';ctx.beginPath();points.forEach((p,i)=>i?ctx.lineTo(p[0],p[1]):ctx.moveTo(p[0],p[1]));ctx.stroke();}
// Drops spent entries (life run out) in place, keeping the order; the per-frame lists are pruned this way rather than copied.
function pruneSpent(list){let n=0;for(const item of list)if(item.life>0)list[n++]=item;list.length=n;}
// Telegraph colours per enemy pattern: fill (A is the alpha) and outline.
const TELEGRAPH_LOOK=Object.freeze({seal:['rgba(194,99,224,A)','#e3a2fb'],stun1:['rgba(194,99,224,A)','#e3a2fb'],storm:['rgba(141,204,250,A)','#ffe8aa'],judgement:['rgba(255,226,140,A)','#fff2c0'],thunder:['rgba(255,230,120,A)','#ffe27a'],shuffle:['rgba(255,150,110,A)','#ffb08a']});
// Stars are the most drawn shape, so the points are placed directly (the same positions translate + rotate gave) without
// save/restore. Only the fill colour outlives the call, and every caller sets its own colour before its next fill.
function star(ctx,x,y,r,color,rotation=0){const c=Math.cos(rotation),s=Math.sin(rotation);ctx.beginPath();for(let i=0;i<8;i++){const a=i*Math.PI/4-Math.PI/2,rad=i%2?r*.3:r,px=Math.cos(a)*rad,py=Math.sin(a)*rad,X=x+(px*c-py*s),Y=y+(px*s+py*c);i?ctx.lineTo(X,Y):ctx.moveTo(X,Y);}ctx.closePath();ctx.fillStyle=color;ctx.fill();}
function shadow(ctx,x,y,r,alpha=.28){ctx.fillStyle=`rgba(9,21,24,${alpha})`;ctx.beginPath();ctx.ellipse(x,y,r,r*.28,0,0,Math.PI*2);ctx.fill();}
function silenceSeal(ctx,x,y,state){
  ctx.save();ctx.translate(x,y);
  ctx.fillStyle='#474153';ctx.strokeStyle='#c6b9d4';ctx.lineWidth=1.3;ctx.lineJoin='round';
  ctx.beginPath();ctx.moveTo(-5,6);ctx.lineTo(-9,9);ctx.lineTo(-9,4);
  ctx.quadraticCurveTo(-13,-1,-8,-6);ctx.quadraticCurveTo(0,-11,8,-6);
  ctx.quadraticCurveTo(14,-1,8,5);ctx.quadraticCurveTo(4,8,-5,6);
  ctx.closePath();ctx.fill();ctx.stroke();
  line(ctx,[[-3,-4],[3,2]],'#dfd1ec',1.6);line(ctx,[[-3,2],[3,-4]],'#dfd1ec',1.6);
  if(state.kind==='experiment'){
    ctx.save();ctx.translate(9,6);ctx.rotate(.43);
    ctx.fillStyle='#92cb8b';rounded(ctx,-2.5,-4,5,9,2);ctx.fill();
    line(ctx,[[-3,-4],[3,-4]],'#c7eac0',1.2);ctx.restore();
  }else if(state.kind==='timed'){
    ctx.strokeStyle='#debcef';ctx.lineWidth=1.2;ctx.beginPath();
    ctx.arc(0,0,12,-Math.PI/2,-Math.PI/2+Math.PI*2*Math.min(1,state.remaining/state.total));ctx.stroke();
  }
  ctx.restore();
}

export class Renderer {
  constructor(canvas,art){this.canvas=canvas;this.ctx=canvas.getContext('2d',{alpha:false});this.art=art;this.fx=new CombatFX(this.ctx,art);this.effects=[];this.particles=[];this.floats=[];this.skills=[];this.entities=[];this.mergeable=[];this.boardSignature='';this.clock=0;this.shake=0;this.skill=null;this.skillSeq=0;this.selected=-1;this.hover=-1;this.drag=null;this.press=-1;this.reduced=false;this.background=null;this.bgReady=false;
    // Impact sync (pass 21): hits and kills of a sequenced ultimate wait for its on-screen impact; hitstop pauses the simulation only.
    this.pending=[];this.pendingOwners=new WeakMap();this.holds=[];this.releases=[];this.ghosts=[];this.flash=new Map();this.whites=new WeakMap();this.hold=true;this.hitstop=0;this.landed=null;
    // Pass 22: gold a sequence delivers on screen (the Queen's coins) and each unit's last drawn form (a transformation ending).
    this.goldHolds=[];this.goldPulse=false;this.forms=new Map();
    // An ultimate that moves enemies along the road (the Galaxy Whale's pull, the Time Ruler's rewind) shows the move as a slide:
    // until it ends, each moved enemy is drawn from its old road position toward the one the engine gave it.
    this.moves=new Map();this.setQuality('standard');}
  movedProgress(uid,progress){const m=this.moves?.get(uid);if(!m)return progress;const k=(this.clock-m.start)/m.dur;return k>=1?progress:k<=0?m.from:m.from+(progress-m.from)*m.ease(k);}
  setQuality(quality){this.fx.quality=quality;if(this.quality===quality)return;this.quality=quality;const q={high:{dpr:1.75,particles:240,impacts:80,effects:76},standard:{dpr:1.5,particles:180,impacts:64,effects:64},low:{dpr:1.25,particles:100,impacts:40,effects:44}}[quality];this.budget=q;this.fx.budget=q.impacts;this.resize();}
  resize(){const dpr=Math.min(window.devicePixelRatio||1,this.budget.dpr);this.canvas.width=Math.round(720*dpr);this.canvas.height=Math.round(780*dpr);this.dpr=dpr;}
  bursts(x,y,color,n=12,power=1){if(this.reduced)n=Math.min(5,n);n=Math.min(n,this.budget.particles-this.particles.length);for(let i=0;i<n;i++){const angle=Math.random()*Math.PI*2,speed=(35+Math.random()*130)*power;this.particles.push({x,y,vx:Math.cos(angle)*speed,vy:Math.sin(angle)*speed-40,life:.25+Math.random()*.45,total:.7,r:1.5+Math.random()*3,color,star:i%4===0});}}
  float(text,x,y,color='#fff2cb',size=24,crit=false){this.floats.push({text,x,y,color,size,crit,life:1.1,total:1.1});if(this.floats.length>20)this.floats.shift();}
  // A landed hit: sparks, the damage number and a brief white flash on the enemy. Held hits run this at their impact.
  applyHit(e){
    this.bursts(e.x,e.y-20,HERO[e.hero]?.color||'#fff1c9',e.big?9:4,.6);if(e.crit)this.bursts(e.x,e.y-22,'#ffd96b',e.big?7:3,.75);
    if(e.big&&this.floats.length<10)this.float(String(e.damage),e.x,e.y-30,e.crit?'#ffd45a':'#fff3d1',e.crit?(e.damage>300?30:23):e.damage>300?24:18,!!e.crit);
    // One flash per enemy at most every 0.2 s: under a full board of fire an enemy still reads as itself, not a white blob.
    const last=this.flash?.get(e.uid);if(this.flash&&(last===undefined||this.clock-last>.2))this.flash.set(e.uid,this.clock);this.landed?.(e);
  }
  applyKill(e){this.bursts(e.x,e.y-15,e.color||'#ebd8a5',e.boss?32:8,e.boss?1.5:.6);if(e.boss)this.shake=9;this.landed?.(e);}
  // Hits and kills from this frame's events: shown now, or held until the impact of the ultimate that caused them.
  flushPending(){
    const now=this.clock,holds=this.holds||[];
    for(const e of this.pending||[]){
      const owner=this.pendingOwners?.get(e),hold=holds.find(h=>h.at.get(e.uid)>now&&(owner!==undefined?h.skillUid===owner:e.type==='kill'||h.hero===e.hero));
      if(!hold){e.type==='hit'?this.applyHit(e):this.applyKill(e);continue;}
      const at=hold.released?now:hold.at.get(e.uid),skillUid=hold.skillUid;
      if(e.type==='kill'){const snap=this.fx.enemies.get(e.uid);this.ghosts.push({e,skillUid,enemy:snap?.enemy||{uid:e.uid,kind:e.kind,boss:e.boss,hp:0,maxHp:1},point:snap?.point||{x:e.x,y:e.y,angle:0},hp:hold.pre.get(e.uid)??snap?.hp??0,until:at});}
      else this.releases.push({at,e,skillUid});
    }
    if(this.pending)this.pending.length=0;
    if(this.releases?.length){const due=this.releases.filter(r=>r.at<=now);if(due.length){this.releases=this.releases.filter(r=>r.at>now);for(const {e} of due){const live=this.fx.enemies.get(e.uid);this.applyHit(live?{...e,x:live.point.x,y:live.point.y}:e);}}}
    if(this.ghosts?.length){const gone=this.ghosts.filter(g=>g.until<=now);if(gone.length){this.ghosts=this.ghosts.filter(g=>g.until>now);for(const g of gone){this.flash?.set(g.e.uid,now);this.applyKill({...g.e,x:g.point.x,y:g.point.y});}}}
    if(holds.length)this.holds=holds.filter(h=>!h.released&&[...h.at.values()].some(at=>at>now));
  }
  // Other allies' damage stays visible while the sequenced hits wait to land.
  heldHp(uid,liveHp){if(!this.holds?.length)return undefined;const pre=(this.holds||[]).filter(h=>!h.released&&h.at.get(uid)>this.clock&&h.pre.has(uid)).map(h=>h.pre.get(uid));if(!pre.length)return undefined;const held=(this.releases||[]).filter(r=>r.e.uid===uid&&r.at>this.clock).reduce((n,r)=>n+r.e.damage,0);return Math.min(...pre,liveHp+held);}
  // An evicted sequence cannot draw its impact: land all of its pending presentation on the next draw.
  releaseSkill(uid){for(const h of this.holds||[])if(h.skillUid===uid)h.released=true;for(const r of this.releases||[])if(r.skillUid===uid)r.at=this.clock;for(const g of this.ghosts||[])if(g.skillUid===uid)g.until=this.clock;this.releaseGold(uid);for(const [id,m] of this.moves||[])if(m.skillUid===uid)this.moves.delete(id);}
  // Gold still flying to the HUD (the HUD shows the total without it); when it lands the HUD gives one pulse.
  heldGold(){
    const now=this.clock;let held=0;for(const g of this.goldHolds||[])if(g.until>now)held+=g.amount;else if(!g.landed){g.landed=true;this.goldPulse=true;}
    if(this.goldHolds?.length)this.goldHolds=this.goldHolds.filter(g=>g.until>now);return held;
  }
  releaseGold(uid){const before=this.goldHolds.length;this.goldHolds=this.goldHolds.filter(g=>uid!==undefined&&g.skillUid!==uid);if(this.goldHolds.length<before)this.goldPulse=true;}
  watchGold(gold){if(this.lastGold!==undefined&&gold<this.lastGold){this.goldSpent=true;this.releaseGold();}this.lastGold=gold;}
  settleGold(){if(this.goldSpent)this.releaseGold();this.goldSpent=false;}
  displayGold(gold,prices=[]){this.watchGold(gold);let held=this.heldGold(),shown=Math.max(0,gold-held);if(held&&prices.some(cost=>cost>shown&&cost<=gold)){this.releaseGold();held=0;shown=Math.max(0,gold);}return shown;}
  takeGoldPulse(){const pulse=this.goldPulse;this.goldPulse=false;return pulse;}
  // White silhouette of an enemy frame, for the hit flash (cached per atlas cell).
  white(img,sx,sy,sw,sh){
    if(typeof document==='undefined')return null;const key=[sx,sy,sw,sh].join(':');let cells=this.whites?.get(img),c=cells?.get(key);if(c)return c;
    c=document.createElement('canvas');c.width=c.height=128;const g=c.getContext('2d');g.drawImage(img,sx,sy,sw,sh,0,0,128,128);g.globalCompositeOperation='source-in';g.fillStyle='#ffffff';g.fillRect(0,0,128,128);
    if(this.whites){if(!cells){cells=new Map();this.whites.set(img,cells);}cells.set(key,c);}return c;
  }
  event(e){
    this.fx.event(e);
    // Hits and kills are resolved at the next draw, after the whole batch: a cast emits its hits before its skill event.
    if(e.type==='hit'||e.type==='kill'){if(this.pending)this.pending.push(e);else e.type==='hit'?this.applyHit(e):this.applyKill(e);}
    if((e.type==='finisherImpact'||e.type==='finisherFizzle')&&e.kind==='royal'&&urReady(this.fx,e.hero)){const skill=[...this.skills].reverse().find(k=>k.hero===e.hero&&k.kind==='royal'&&k.ur);if(skill)UR_SPECS[e.hero].finisher(this.fx,skill,e);}
    if(e.type==='summon'){const p=cellPoint(e.index);this.effects.push({type:'summon',...p,color:HERO[e.hero].color,life:.65,total:.65});this.bursts(p.x,p.y,HERO[e.hero].color,12);}
    // Gift ribbon: the summon arrived as a 2-star wearing a ribbon (pink bow, sparkles, a short label).
    if(e.type==='ribbon'){const p=cellPoint(e.index);this.effects.push({type:'ribbon',...p,color:'#ff9ecf',life:1.1,total:1.1});this.bursts(p.x,p.y-34,'#ffc6e3',16,.9);this.float('리본 2성!',p.x,p.y-88,'#ffd3ec',22);}
    if(e.type==='merge'){const p=cellPoint(e.to);this.effects.push({type:'merge',...p,color:HERO[e.hero].color,life:1,total:1});this.bursts(p.x,p.y-25,'#ffe4a0',28,1.1);this.float(`${e.rank}성`,p.x,p.y-72,'#ffe5aa',31);if(e.refund)this.float(`+${e.refund} G`,p.x,p.y-35,'#ffe5aa');this.shake=3;}
    if(e.type==='dreamPhase')this.shake=e.phase===3?8:4;
    if(e.type==='skill'&&e.kind==='bigshow'){this.shake=Math.max(this.shake||0,16);this.float('자이언트킬!',360,330,'#ffe3b0',58);}
    if(e.type==='reduce')this.float('환원',e.x,e.y-58,'#ffd6a0',22);
    // Armageddon shakes when its black sun lands (companion-vfx.js), not when the engine resolves the blast.
    if(e.type==='deathhandBlast')this.float('데스핸드',Math.min(600,Math.max(120,e.x)),Math.max(140,e.y-250),'#e7b6ff',30);
    // The cut-in already names it; the quiet pass-3 sequence shows no label over her.
    if(e.type==='skill'&&e.kind==='venomplague'&&!urReady(this.fx,'venom'))this.float('플래이그',e.origin.x,e.origin.y-74,'#b8f08a',24);
    if(e.type==='ward')this.float('무효',e.x,e.y-52,e.hero==='gold_dragon'?'#ffe0a0':e.hero==='antropy'?'#e0d4ff':'#ffd3ec',20);
    if(e.type==='skill'&&e.kind==='lemonade')this.float('레몬 배리어 ♡',e.origin.x,e.origin.y-74,'#ffd3ec',24);
    if(e.type==='bombBlast'){this.shake=7;this.bursts(e.x,e.y,'#ff6a50',20,1.1);}
    if(e.type==='bombSet')this.bursts(e.x,e.y-8,'#ffd9c8',8,.6);
    if(e.type==='crushPhase'&&!urReady(this.fx,'behemoth')){this.shake=4;this.bursts(e.x,e.y,HERO.behemoth.color,8,.7);}
    if(e.type==='skill'){const life=e.kind==='dream'?2.9:e.kind==='bigshow'?2.4:e.kind==='inferno'?RAGNAROK_LIFE:1.6;this.skill={...e,uid:++this.skillSeq,life,total:life};
      // Sequenced ultimates (ur-vfx.js) set their own length and say when each target is struck on screen.
      const spec=e.kind==='dream'?null:urSpec(this.fx,this.skill);
      if(spec){const impacts=spec.plan(this.fx,this.skill);this.skill.life=this.skill.total=spec.life(this.skill);
        if(impacts&&this.hold&&this.holds){const pre=new Map();for(const uid of impacts.keys()){const at=this.fx.enemies.get(uid);if(at?.hp!==undefined)pre.set(uid,at.hp);}this.holds.push({skillUid:this.skill.uid,hero:e.hero,at:new Map([...impacts].map(([uid,t])=>[uid,this.clock+t])),pre});
          // A batch may contain several casts by the same hero; bind each hit before the next cast arrives.
          for(let i=0;i<(this.pending?.length||0);i++){const hit=this.pending[i],kill=this.pending[i+1];if(hit.type!=='hit'||hit.hero!==e.hero||!impacts.has(hit.uid)||this.pendingOwners?.has(hit))continue;this.pendingOwners?.set(hit,this.skill.uid);if(kill?.type==='kill'&&kill.uid===hit.uid&&!this.pendingOwners?.has(kill))this.pendingOwners?.set(kill,this.skill.uid);}}
        const gold=this.skill.ur?.gold;if(gold&&this.hold&&this.goldHolds)this.goldHolds.push({skillUid:this.skill.uid,amount:gold.amount,until:this.clock+gold.at});
        if(this.hold&&this.moves)for(const m of this.skill.ur?.moves||[])this.moves.set(m.uid,{skillUid:this.skill.uid,from:m.from,start:this.clock+(m.delay||0),dur:m.dur,ease:m.ease||(t=>t)});}
      this.skills.push(this.skill);if(this.skills.length>6){const i=this.skills.findIndex(k=>!k.ur),[old]=this.skills.splice(i<0?0:i,1);if(old.ur)this.releaseSkill(old.uid);}if(!spec&&!e.locked&&e.kind!=='ultimate_breath')this.shake=COMPANION_VISUALS[e.hero]?(e.hero==='underdog'?6:e.hero==='ash'?4:2):isUR(e.hero)?7:4;}
    if(e.type==='finisherImpact'){this.shake=3;if(e.kind==='mirror')this.float(`${HERO[e.hero]?.skill.name||'퍼펙트플랜'} ${Math.round(e.damage)}`,e.x,e.y-85,'#f0c9ff',22);}
    if(e.type==='income')this.float(`+${e.gold} G`,e.x,e.y-40,'#f2d596',17);
    if(e.type==='chain'){const life=e.hero==='lightning_sage'?LIGHTNING_CHAIN_LIFE:.24;this.effects.push({...e,life,total:life});}
    if(e.type==='leak'){this.shake=6;this.effects.push({type:'leak',x:76,y:142,color:'#ef8c80',life:.8,total:.8});}
    if(e.type==='seal')for(const i of e.cells){const p=cellPoint(i);this.effects.push({type:'seal',...p,color:'#d09bfd',life:.8,total:.8});}
    if(e.type==='interrupt')this.float('시전 저지',360,175,'#c8f4ee',30);
    if(e.type==='bell'){this.shake=Math.max(this.shake||0,e.boss?6:4);this.float('자정의 종',e.x,Math.max(132,e.y-78),'#ffe3f5',e.boss?26:22);this.bursts(e.x,e.y-18,'#ffd6ef',e.boss?26:16,1.2);}
    if(e.type==='curse'){this.float('저주',e.x,e.y-70,'#d8a8ff',26);this.bursts(e.x,e.y-20,'#b77bff',16,.8);}
    if(e.type==='shuffle'){this.float('투신의 난무!',360,390,'#ffb08a',30);this.shake=6;}
    if(e.type==='judgement'){this.shake=e.hit?9:4;this.bursts(e.x,e.y-10,'#fff2c0',e.hit?30:12,1.3);if(e.hit)this.float('천벌',e.x,e.y-70,'#fff2c0',28);}
    if(e.type==='bossCast'&&e.pattern==='thunder'){this.shake=10;this.float('천둥 기둥',360,390,'#ffe27a',32);}
    if(e.type==='upgrade')this.float('훈련 완료',360,390,'#f6dc9c',28);
    if(this.effects.length>this.budget.effects)this.effects.splice(0,this.effects.length-this.budget.effects);
  }
  makeBackground(chapter=0){
    const cv=document.createElement('canvas');cv.width=720;cv.height=780;const ctx=cv.getContext('2d');
    ctx.fillStyle='#253b47';ctx.fillRect(0,0,720,780);
    const realm=CHAPTERS[chapter]?.background,img=realm!==undefined?this.art.images['realms-expansion']:this.art.images.garden;
    if(img){if(realm!==undefined){const cell=img.naturalWidth/3;ctx.drawImage(img,realm*cell,0,cell,img.naturalHeight,0,0,720,780);}else ctx.drawImage(img,0,0,720,780);}
    const dawn=CHAPTERS[chapter]?.part===2;
    if(dawn){
      // The same world at first light: rose-gold sky wash from the top, a low sun glow, plum shadows.
      ctx.globalCompositeOperation='soft-light';const wash=ctx.createLinearGradient(0,0,0,780);wash.addColorStop(0,'#ff86aae6');wash.addColorStop(.5,'#ffb27acc');wash.addColorStop(1,'#a85a9ae6');ctx.fillStyle=wash;ctx.fillRect(0,0,720,780);
      ctx.globalCompositeOperation='screen';const sun=ctx.createRadialGradient(540,60,10,540,60,520);sun.addColorStop(0,'#ffd7a2aa');sun.addColorStop(.5,'#ffb48a44');sun.addColorStop(1,'#ffb48a00');ctx.fillStyle=sun;ctx.fillRect(0,0,720,780);
      ctx.globalCompositeOperation='source-over';
    }
    const dim=ctx.createLinearGradient(0,0,0,780);if(dawn){dim.addColorStop(0,'#2a1a3a44');dim.addColorStop(.5,'#2a1a2a12');dim.addColorStop(1,'#2a162c55');}else{dim.addColorStop(0,'#101c2e55');dim.addColorStop(.5,'#0d24321a');dim.addColorStop(1,'#0a202f66');}ctx.fillStyle=dim;ctx.fillRect(0,0,720,780);
    line(ctx,PATH,dawn?'#2c1c30a6':'#192d37a6',57);line(ctx,PATH,dawn?'#d2b7a070':'#afa89570',48);line(ctx,PATH,dawn?'#f0d4b230':'#cfc6a728',36);
    ctx.setLineDash([1,20]);line(ctx,PATH,'#f9df962e',2);ctx.setLineDash([]);
    // Neutral, identical inlaid tiles. No authored role or optimal-place markers.
    for(let i=0;i<25;i++){
      const p=cellPoint(i),x=p.x-42,y=p.y-42;
      rounded(ctx,x,y+3,84,84,6);ctx.fillStyle='#10273185';ctx.fill();
      rounded(ctx,x,y,84,82,6);ctx.fillStyle=dawn?((Math.floor(i/5)+i%5)%2?'#6a566a90':'#7d68788a'):((Math.floor(i/5)+i%5)%2?'#48616a90':'#5d72768a');ctx.fill();
      ctx.strokeStyle=dawn?'#e6cfd029':'#c7d6d029';ctx.lineWidth=1.5;ctx.stroke();
      line(ctx,[[x+9,y+2],[x+75,y+2]],'#e5e3c235',1);
      for(const [dx,dy] of [[-28,-28],[28,-28],[-28,28],[28,28]]){ctx.fillStyle='#d8dbca70';ctx.fillRect(p.x+dx-1,p.y+dy-1,2,2);}
      star(ctx,p.x,p.y,4,'#d0d9d24a');
    }
    this.background=cv;this.bgReady=!!img;this.bgChapter=chapter;
  }
  draw(s,dt){
    const ctx=this.ctx;this.clock+=dt;this.fx.s=s;this.flushPending?.();if(!this.background||this.bgChapter!==s.chapter||!this.bgReady&&this.art.images[CHAPTERS[s.chapter]?.background!==undefined?'realms-expansion':'garden'])this.makeBackground(s.chapter);
    ctx.setTransform(this.dpr,0,0,this.dpr,0,0);ctx.clearRect(0,0,720,780);ctx.save();
    if(this.shake>0&&!this.reduced){ctx.translate(Math.sin(this.clock*97)*this.shake,Math.cos(this.clock*83)*this.shake*.65);this.shake=Math.max(0,this.shake-dt*40);}else this.shake=0;
    ctx.drawImage(this.background,0,0);
    this.drawDecor(s);
    // 닫힌 중심: closed cells are dim, recessed tiles with a faint seal, drawn under everything that moves.
    for(const i of s.oathMods?.closed||[]){const p=cellPoint(i);ctx.save();rounded(ctx,p.x-41,p.y-41,82,82,8);ctx.fillStyle='rgba(6,9,26,.5)';ctx.fill();ctx.setLineDash([5,6]);ctx.strokeStyle='rgba(196,206,255,.2)';ctx.lineWidth=1.5;ctx.stroke();ctx.setLineDash([]);line(ctx,[[p.x-12,p.y-12],[p.x+12,p.y+12]],'rgba(196,206,255,.16)',2);line(ctx,[[p.x+12,p.y-12],[p.x-12,p.y+12]],'rgba(196,206,255,.16)',2);ctx.restore();}
    if(this.moves?.size)for(const [uid,m] of this.moves)if(this.clock-m.start>=m.dur)this.moves.delete(uid);
    this.fx.enemies.clear();for(const e of s.enemies)this.fx.enemies.set(e.uid,{enemy:e,point:pathPoint(this.movedProgress(e.uid,e.progress)),hp:e.hp});
    this.fx.reduced=this.reduced;this.fx.drawZones(s);for(const skill of this.skills)this.fx.drawSkillField(skill);this.fx.drawPersistent(s);this.fx.drawPersonalTraits(s);this.fx.drawAttackShapes();
    const field=this.skill?.life>0?this.skill.hero:'';if(this.canvas.dataset.skillField!==field)this.canvas.dataset.skillField=field;
    const signature=(s.goldCharge?.source||'')+':'+(s.victoriaCharge?.source||'')+'|'+s.board.map(u=>u?`${u.uid}:${u.hero}:${u.rank}`:'').join('|');if(signature!==this.boardSignature){this.boardSignature=signature;this.mergeable=s.board.flatMap((u,i)=>u&&s.board.some(b=>canMerge(u,b,s))?[i]:[]);}
    for(const i of this.mergeable){const p=cellPoint(i);ctx.fillStyle='#e2eac912';rounded(ctx,p.x-40,p.y-40,80,80,7);ctx.fill();for(const [dx,dy] of [[-1,-1],[1,1]])line(ctx,[[p.x+dx*27,p.y+dy*40],[p.x+dx*40,p.y+dy*40],[p.x+dx*40,p.y+dy*27]],'#ede4adbb',2.5);star(ctx,p.x+32,p.y-31,5,'#fff1b9',Math.PI/4);}
    if(this.selected>=0&&s.board[this.selected]){
      const a=s.board[this.selected];
      const at=cellPoint(this.selected);drawAttackRange(ctx,unitHero(s,a),at,a.aim,this.reduced?0:this.clock);
      for(let i=0;i<25;i++)if(i===this.selected||canMerge(a,s.board[i],s)){const p=cellPoint(i);rounded(ctx,p.x-42,p.y-42,84,82,8);ctx.strokeStyle=i===this.selected?'#fff1b9':'#baf6df';ctx.lineWidth=i===this.selected?3:4;ctx.stroke();if(i!==this.selected){ctx.fillStyle=`rgba(164,246,208,${.1+Math.sin(this.clock*5)*.035})`;ctx.fill();star(ctx,p.x,p.y-30,9,'#daffe4',Math.PI/4);}}
      const type=unitHero(s,a).trait.type;
      const recipients=type==='formation_command'&&!a.cursed?formationCells(this.selected):
        (['hasteAura','powerAura','harmonyAura','critAura'].includes(type)||type==='mad_aura'&&!a.cursed)?neighbors(this.selected):[];
      for(const j of recipients)if(s.board[j]){
        const b=cellPoint(j);line(ctx,[[at.x,at.y],[b.x,b.y]],HERO[a.hero].color+'aa',3);
      }
    }
    const dragged=this.drag?s.board.find(u=>u?.uid===this.drag.uid):null;
    if(dragged)for(let i=0;i<25;i++)if(s.board[i]&&s.board[i].uid!==dragged.uid&&canMerge(dragged,s.board[i],s)){const p=cellPoint(i);rounded(ctx,p.x-42,p.y-42,84,82,8);ctx.fillStyle=`rgba(164,246,208,${.16+Math.sin(this.clock*6)*.05})`;ctx.fill();ctx.strokeStyle='#baf6df';ctx.lineWidth=3;ctx.stroke();star(ctx,p.x,p.y-30,9,'#daffe4',Math.PI/4);}
    if(this.hover>=0&&this.drag){const p=cellPoint(this.hover);rounded(ctx,p.x-42,p.y-42,84,82,6);ctx.fillStyle='#ffe9a433';ctx.fill();}
    const tele=s.telegraph,look=TELEGRAPH_LOOK[tele?.pattern];
    if(look){const left=Math.max(0,tele.ends-s.time),urgent=left<1?18:9,a=(tele.pattern==='shuffle'?.08:.16)+Math.sin(this.clock*urgent)*.08;ctx.fillStyle=look[0].replace('A',a.toFixed(3));ctx.strokeStyle=look[1];ctx.lineWidth=tele.pattern==='judgement'?3.5:2;
      for(const i of tele.cells){const p=cellPoint(i);rounded(ctx,p.x-43,p.y-43,86,86,5);ctx.fill();if(tele.pattern!=='shuffle')ctx.stroke();}
      if(tele.pattern==='judgement'){const p=cellPoint(tele.cells[0]),g=ctx.createLinearGradient(0,0,0,p.y);g.addColorStop(0,'#fff2c000');g.addColorStop(1,`rgba(255,236,170,${.25+(1-left/(tele.total||2.6))*.35})`);ctx.fillStyle=g;ctx.fillRect(p.x-14-(1-left/(tele.total||2.6))*10,0,28+(1-left/(tele.total||2.6))*20,p.y);}}
    const entities=this.entities;entities.length=0;for(let i=0;i<25;i++)if(s.board[i])entities.push({kind:'hero',i,y:cellPoint(i).y+20});for(const e of s.enemies)if(!this.ghosts?.some(g=>g.e.uid===e.uid))entities.push({kind:'enemy',e,y:this.fx.point(e.uid).y});
    // Enemies already killed by a held ultimate stay on screen as they stood until the hit lands.
    for(const g of this.ghosts||[])entities.push({kind:'ghost',g,y:g.point.y});entities.sort((a,b)=>a.y-b.y);
    for(const ent of entities)ent.kind==='hero'?this.drawHero(s,ent.i):ent.kind==='ghost'?this.drawEnemy(ent.g.enemy,s.chapter,ent.g):this.drawEnemy(ent.e,s.chapter);
    // Hide only the held unit's badge; trait conditions still read the complete formation.
    this.fx.drawPersonalTraits(s,true,this.drag?.uid);
    this.fx.drawFinisherLocks(s);
    for(const shot of s.shots)this.drawShot(shot,s);
    this.fx.drawFinishers(s);
    for(const e of this.effects){e.life-=dt;this.drawEffect(e);}
    pruneSpent(this.effects);
    for(const p of this.particles){p.life-=dt;p.x+=p.vx*dt;p.y+=p.vy*dt;p.vy+=110*dt;ctx.globalAlpha=Math.max(0,p.life/p.total);if(p.star)star(ctx,p.x,p.y,p.r*1.7,p.color,this.clock*2);else{ctx.fillStyle=p.color;ctx.beginPath();ctx.arc(p.x,p.y,p.r,0,Math.PI*2);ctx.fill();}}ctx.globalAlpha=1;pruneSpent(this.particles);
    this.fx.draw(dt);
    this.fx.drawSkillOver?.(this.skills,s);
    // Effects whose impact comes after the cast (the Death Hand's grip) ask for their shake when it lands.
    if(this.fx.shake){this.shake=Math.max(this.shake||0,this.fx.shake);this.fx.shake=0;}
    if(this.fx.hitstop){this.hitstop=Math.max(this.hitstop||0,this.fx.hitstop);this.fx.hitstop=0;}
    for(const skill of this.skills)skill.life-=dt;pruneSpent(this.skills);this.skill=this.skills.at(-1)||null;
    if(this.drag){this.art.hero(ctx,this.drag.hero,this.drag.x,this.drag.y+35,145,{alpha:.9,form:this.drag.form});}
    this.fx.drawAuraFrame(s);
    // Numbers pop in (a quick overshoot, larger for critical hits) and then rise as before.
    for(const f of this.floats){f.life-=dt;f.y-=dt*31;const pop=1+(f.crit?.5:.28)*Math.pow(1-Math.min(1,(f.total-f.life)/.12),2);ctx.globalAlpha=Math.min(1,f.life*3);ctx.font=`700 ${Math.round(f.size*pop)}px Georgia,serif`;ctx.textAlign='center';ctx.lineWidth=4;ctx.strokeStyle='#172632';ctx.strokeText(f.text,f.x,f.y);ctx.fillStyle=f.color;ctx.fillText(f.text,f.x,f.y);}ctx.globalAlpha=1;pruneSpent(this.floats);
    if(s.phase==='intermission'){const text=`다음 웨이브까지 ${Math.max(1,Math.ceil(s.breakTime))}초`;ctx.textAlign='center';ctx.font='600 21px system-ui';ctx.lineJoin='round';ctx.lineWidth=4;ctx.strokeStyle='rgba(18,26,44,.6)';ctx.strokeText(text,360,737);ctx.fillStyle='#f4e5c0';ctx.fillText(text,360,737);}
    ctx.restore();
  }
  drawDecor(s){const ctx=this.ctx,t=this.clock,dawn=CHAPTERS[s.chapter]?.part===2;
    shadow(ctx,76,144,42,.35);if(!this.art.creature(ctx,15,76,156,112)){star(ctx,76,126,32,'#b597e5',t*.1);}
    if(!this.decorGlow){this.decorGlow=ctx.createRadialGradient(76,136,4,76,136,55);this.decorGlow.addColorStop(0,'#bcd0ff44');this.decorGlow.addColorStop(1,'#bcd0ff00');}ctx.fillStyle=this.decorGlow;ctx.fillRect(21,81,110,110);
    // A soft dark outline keeps the stage name readable on the bright and dawn gardens as well as the night one.
    ctx.textAlign='center';ctx.lineJoin='round';ctx.strokeStyle='rgba(18,26,44,.5)';ctx.lineWidth=4;ctx.font='600 18px system-ui';ctx.strokeText(CHAPTERS[s.chapter].name,360,85);ctx.fillStyle=dawn?'#ffe6d2':'#f0e3c5';ctx.fillText(CHAPTERS[s.chapter].name,360,85);ctx.lineWidth=3;ctx.strokeStyle='rgba(18,26,44,.35)';ctx.font='13px Georgia,serif';ctx.strokeText('✦  D R E A M W E A V E R  ✦',360,59);ctx.fillStyle=dawn?'#e8c4c8':'#b8d0d5';ctx.fillText('✦  D R E A M W E A V E R  ✦',360,59);
    for(let i=0;i<(dawn?14:9);i++){const x=(i*103+Math.sin(t*.2+i)*20)%720,y=(i*83-t*7+7800)%780;star(ctx,x,y,1.8+Math.sin(t+i),dawn?(i%2?'#ffd2b4b0':'#ffc4d6b0'):(i%2?'#c7dfc580':'#e5d7a380'),t*.2);}
  }
  drawHero(s,index){const ctx=this.ctx,u=s.board[index],p=cellPoint(index);if(this.drag?.uid===u.uid){shadow(ctx,p.x,p.y+24,20,.2);return;}
    // A sequenced ultimate moves its caster (body), or every unit it names (unitBody: each transforming magician). It may also
    // keep showing the old form until its reveal (body.form).
    let body=null;for(const skill of this.skills){if(!skill.ur)continue;const spec=urSpec(this.fx,skill);if(!spec)continue;const age=skill.total-skill.life;
      if(spec.unitBody){body=spec.unitBody(this.fx,skill,age,u)||body;continue;}
      if(spec.body&&skill.hero===u.hero&&skill.origin?.x===p.x&&skill.origin?.y===p.y)body=spec.body(this.fx,skill,age)||body;}
    const form=unitForm(s,u),was=this.forms?.get(u.uid);if(this.forms&&was!==form){this.forms.set(u.uid,form);if(was!==undefined)formChange(this.fx,u,p,was,form);}
    shadow(ctx,p.x,p.y+29,26,.28*(.4+.6*(body?.alpha??1)));
    if(u.hero==='cinderella'&&!u.cursed&&topCinderella(s)?.uid===u.uid)this.drawClock(s,u,p);
    const born=Math.min(1,(s.time-u.born)/.32),ease=1-Math.pow(1-born,3),idle=Math.sin(this.clock*2.5+u.uid)*1.6;
    const aim=u.aim??-Math.PI/2;
    let dx=body?.dx||0,dy=idle+(body?.dy||0),angle=body?.angle||0,squash=body?.squash||1;const pressed=this.press===index&&!this.drag;if(pressed)dy-=6;
    if(u.windup>0){dx+=-Math.cos(aim)*2.5;dy-=Math.sin(aim)*2.5;squash*=.96;}
    if(u.pose>0){const t=1-u.pose/.3,pulse=Math.sin(t*Math.PI);dx+=Math.cos(aim)*pulse*4;dy+=Math.sin(aim)*pulse*4;angle+=Math.cos(aim)*pulse*.025;squash*=1+pulse*.035;}
    const slam=u.hero==='underdog'&&this.skills.find(skill=>skill.hero===u.hero&&skill.origin?.x===p.x&&skill.origin?.y===p.y&&skill.total-skill.life<.24);
    if(slam&&!this.reduced){const t=(slam.total-slam.life)/.24,pulse=Math.sin(t*Math.PI);dy+=pulse*8;dx+=pulse*4;angle+=pulse*.12;}
    this.art.hero(ctx,u.hero,p.x+dx,p.y+31+dy+(1-ease)*15,126*(.8+.2*ease)*(pressed?1.05:1),{direction:body?.direction||u.facing||'down',alpha:(charging(s,u)?1:unitStunned(u)||u.cursed?.52:1)*(body?.alpha??1),angle,squash,form:body&&'form' in body?body.form:form});
    if(u.windup>0){star(ctx,p.x+Math.cos(aim)*14,p.y+5+Math.sin(aim)*10,4,HERO[u.hero].color,this.clock*3);}
    const start=p.x-(u.rank-1)*6;
    for(let i=0;i<u.rank;i++)star(ctx,start+i*12,p.y+36,4.8,u.rank>=4?'#fff3c7':'#efd295');
    if(u.cursed&&!charging(s,u)){ctx.save();ctx.globalAlpha=.85;ctx.strokeStyle='#b77bff';ctx.lineWidth=3;for(const k of [-1,1]){ctx.beginPath();ctx.moveTo(p.x-30,p.y-50+k*8);ctx.quadraticCurveTo(p.x,p.y-30+k*16,p.x+30,p.y-10+k*8);ctx.stroke();}ctx.fillStyle='rgba(60,20,90,.35)';rounded(ctx,p.x-40,p.y-40,80,80,8);ctx.fill();star(ctx,p.x,p.y-56,8,'#d8a8ff',this.clock);ctx.restore();}
    if(unitStunned(u)&&!charging(s,u)){ctx.strokeStyle='#c9a5ef';ctx.lineWidth=2;ctx.beginPath();ctx.arc(p.x,p.y-16,20,-Math.PI/2,-Math.PI/2+Math.PI*2*(u.waveStun?1:u.disabled/3.2));ctx.stroke();star(ctx,p.x,p.y-16,9,'#e2cbff');}
    const silence=silenceState(s,u,index);
    if(silence)silenceSeal(ctx,p.x+20+dx,p.y-87+dy,silence);
  }
  drawClock(s,u,p){
    const ctx=this.ctx,hour=u.clock||0,midnight=s.buffs.midnight>0,ready=hour>=(midnight?9:11),pulse=ready?.6+Math.sin(this.clock*10)*.4:1,cx=p.x,cy=p.y+28,rx=42,ry=16;
    ctx.save();ctx.fillStyle=midnight?'rgba(255,120,200,.16)':'rgba(255,200,235,.10)';ctx.beginPath();ctx.ellipse(cx,cy,rx,ry,0,0,Math.PI*2);ctx.fill();
    ctx.globalCompositeOperation='lighter';
    ctx.globalAlpha=midnight?.8:.55;ctx.strokeStyle=midnight?'#ff9ad8':'#ffd6ef';ctx.lineWidth=2;ctx.beginPath();ctx.ellipse(cx,cy,rx,ry,0,0,Math.PI*2);ctx.stroke();
    // Lit arc from twelve to the current hour.
    if(hour>0){ctx.globalAlpha=ready?pulse:.9;ctx.strokeStyle=ready?'#ffe9a8':midnight?'#ff9ad8':'#ffb3e2';ctx.lineWidth=3.5;ctx.beginPath();ctx.ellipse(cx,cy,rx,ry,0,-Math.PI/2,-Math.PI/2+hour*Math.PI/6);ctx.stroke();}
    for(let i=0;i<12;i++){const a=-Math.PI/2+i*Math.PI/6,x=cx+Math.cos(a)*rx,y=cy+Math.sin(a)*ry,lit=i>0&&i<=hour;
      if(i===0){ctx.globalAlpha=ready?pulse:.8;star(ctx,x,y-1,ready?7:5,ready?'#fff2b0':'#ffd6ef',this.clock*(ready?3:.5));continue;}
      ctx.globalAlpha=lit?(ready?pulse:1):.4;ctx.fillStyle=lit?(midnight?'#ffc2e8':ready?'#fff2c0':'#ffe3f5'):'#d9c8e6';ctx.beginPath();ctx.arc(x,y,lit?3.4:2.2,0,Math.PI*2);ctx.fill();}
    // Clock hand pointing at the current hour.
    const a=-Math.PI/2+hour*Math.PI/6;ctx.globalAlpha=.8;ctx.strokeStyle=midnight?'#ffb3e2':'#ffe3f5';ctx.lineWidth=2;ctx.beginPath();ctx.moveTo(cx,cy);ctx.lineTo(cx+Math.cos(a)*rx*.72,cy+Math.sin(a)*ry*.72);ctx.stroke();
    ctx.restore();
  }
  drawEnemy(e,chapter,ghost=null){const ctx=this.ctx,p=ghost?(this.moves?.has(e.uid)?pathPoint(this.movedProgress(e.uid,e.progress)):ghost.point):this.fx.point(e.uid),boss=e.boss?BOSSES[e.boss]:null,bob=ghost?0:Math.sin(this.clock*(e.kind==='runner'?15:8)+e.uid)*2;
    // Hit feel shared by every attack: a white flash for 0.12 s and a 2.5 px recoil back along the road.
    const lit=this.flash?.get(e.uid),k=lit===undefined?(ghost?.5:0):Math.max(0,1-(this.clock-lit)/.12),recoil=this.reduced?0:k*2.5,rx=-Math.cos(p.angle||0)*recoil,ry=-Math.sin(p.angle||0)*recoil;
    const size=boss?116:e.kind==='armor'?66:e.kind==='runner'?52:58;shadow(ctx,p.x,p.y+7,size*.31,.32);
    ctx.save();ctx.translate(rx,ry);
    let sprite=null;
    if(boss&&this.art.images[boss.atlas||'bosses']){const img=this.art.images[boss.atlas||'bosses'],c=img.naturalWidth/3;sprite={img,sx:boss.frame%3*c,sy:Math.floor(boss.frame/3)*c,c,x:p.x-size/2,y:p.y-size*(boss.atlas?480/512:.88)+bob,flip:false};ctx.drawImage(img,sprite.sx,sprite.sy,c,c,sprite.x,sprite.y,size,size);}
    else {const frames=chapter===0?{grunt:0,armor:3,runner:2,wisp:5}:chapter===1?{grunt:4,armor:3,runner:0,wisp:10}:chapter===2?{grunt:5,armor:7,runner:6,wisp:8}:{grunt:6,armor:7,runner:1,wisp:12},frame=frames[e.kind]||0,flip=p.angle>2||p.angle< -2;
      if(this.art.creature(ctx,frame,p.x,p.y+bob,size,flip)){const img=this.art.images.creatures,c=img.naturalWidth/4;sprite={img,sx:frame%4*c,sy:Math.floor(frame/4)*c,c,x:p.x-size/2,y:p.y+bob-size*.87,flip};}
      else{ctx.fillStyle='#d194ac';ctx.beginPath();ctx.arc(p.x,p.y-15,19,0,Math.PI*2);ctx.fill();}}
    if(sprite&&k>0){const w=this.white?.(sprite.img,sprite.sx,sprite.sy,sprite.c,sprite.c);if(w){ctx.globalAlpha=.5*k;ctx.globalCompositeOperation='lighter';if(sprite.flip){ctx.translate(sprite.x+size/2,0);ctx.scale(-1,1);ctx.translate(-(sprite.x+size/2),0);}ctx.drawImage(w,sprite.x,sprite.y,size,size);}}
    ctx.restore();
    this.fx.drawStatus(e,p,size);
    const hp=ghost?ghost.hp:this.heldHp?.(e.uid,e.hp)??e.hp;
    if(hp<e.maxHp||boss){const w=boss?83:34;rounded(ctx,p.x-w/2,p.y-size*.82-8,w,5,2);ctx.fillStyle='#15242ddd';ctx.fill();rounded(ctx,p.x-w/2,p.y-size*.82-8,Math.max(1,w*Math.max(0,hp)/e.maxHp),5,2);ctx.fillStyle=boss?'#f2bc83':'#b6d6aa';ctx.fill();}
    if(e.shield>0){ctx.fillStyle='#d5e5ff';ctx.fillRect(p.x-41,p.y-size*.82-12,82*Math.min(1,e.shield/e.maxHp),2);}
  }
  drawShot(shot,s){this.fx.drawShot(shot,s);}
  drawEffect(e){const ctx=this.ctx,t=1-e.life/e.total;ctx.save();ctx.globalAlpha=Math.max(0,1-t);
    if(e.type==='chain'){
      if(e.hero==='lightning_sage')drawLightningChain(ctx,e,{reduced:this.reduced,low:this.fx.quality==='low'});
      else if(e.hero==='night_rabbit'){ctx.strokeStyle=e.color;ctx.lineWidth=3;ctx.beginPath();ctx.moveTo(e.from.x,e.from.y-20);ctx.quadraticCurveTo((e.from.x+e.to.x)/2,(e.from.y+e.to.y)/2-52,e.to.x,e.to.y-20);ctx.stroke();}
      else if(e.hero==='storm_sage'){const dx=e.to.x-e.from.x,dy=e.to.y-e.from.y,len=Math.max(1,Math.hypot(dx,dy));line(ctx,Array.from({length:9},(_,i)=>{const f=i/8,w=Math.sin(f*Math.PI*3)*7;return [e.from.x+dx*f-dy/len*w,e.from.y-20+dy*f+dx/len*w];}),e.color,2.5);}
      else{line(ctx,[[e.from.x,e.from.y-20],[(e.from.x+e.to.x)/2+12,(e.from.y+e.to.y)/2-29],[e.to.x,e.to.y-20]],e.color,5);line(ctx,[[e.from.x,e.from.y-20],[e.to.x,e.to.y-20]],'#fff5d6',1);}
    }
    else if(e.type==='ribbon'){const s=Math.min(1,t*5)*(1.15-t*.15);ctx.translate(e.x,e.y-62-t*12);ctx.scale(s,s);ctx.fillStyle=e.color;ctx.strokeStyle='#fff3fa';ctx.lineWidth=2;
      for(const d of [-1,1]){ctx.beginPath();ctx.moveTo(0,0);ctx.bezierCurveTo(d*30,-24,d*36,14,0,0);ctx.fill();ctx.stroke();ctx.beginPath();ctx.moveTo(0,3);ctx.lineTo(d*15,28);ctx.lineTo(d*5,25);ctx.closePath();ctx.fill();}
      ctx.beginPath();ctx.arc(0,0,5.5,0,Math.PI*2);ctx.fillStyle='#fff3fa';ctx.fill();
      for(let i=0;i<5;i++){const a=i/5*Math.PI*2+t*4,r=34+t*22;star(ctx,Math.cos(a)*r,Math.sin(a)*r*.7,7*(1-t),'#ffe1f0',t*3);}}
    else{const r=(e.type==='merge'?20+t*90:e.type==='nova'?20+t*140:10+t*60);ctx.strokeStyle=e.color;ctx.lineWidth=(1-t)*(e.type==='nova'?10:4);ctx.beginPath();ctx.ellipse(e.x,e.y,r,r*(e.type==='summon'?.38:1),0,0,Math.PI*2);ctx.stroke();
      if(e.type==='merge'||e.type==='summon'){line(ctx,[[e.x,e.y-80*(1-t)],[e.x,e.y]],e.color+'88',10*(1-t));star(ctx,e.x,e.y-20,25*(1-t),e.color,t*Math.PI);}
    }ctx.restore();
  }
}
