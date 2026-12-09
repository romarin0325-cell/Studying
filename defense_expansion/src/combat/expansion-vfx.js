// Authored raster signatures with code-native motion, trails and combat receipts
// for the sixteen card-game companions. These drawings only consume production
// attack / impact / skill events; they never decide combat state.
import {HERO} from '../content.js';
import {cellPoint,rankControl,special,VICTORIA_CHARGE} from './engine.js';
import {EXPANSION_IDS,EXPANSION_RARITIES,EXPANSION_RULES as RULES} from '../expansion-companions.js';
import {KIT,KIT2,KIT3,KIT4,kit,kit2,kit3,kit4,urReady,victoriaCharge} from './ur-vfx.js';

export const EXPANSION_VFX=Object.freeze({
  ancient_soul:Object.freeze({motif:'soulFlame',skill:'soulOrbit',primary:'#ffb35e',accent:'#8d67d8'}),
  victoria:Object.freeze({motif:'commandCrown',skill:'victoryStandard',primary:'#ffe08a',accent:'#f27b72'}),
  deep_lord:Object.freeze({motif:'abyssEye',skill:'abyssTide',primary:'#63e0dd',accent:'#31527f'}),
  sakura:Object.freeze({motif:'ofuda',skill:'blazingSeal',primary:'#ff9ab4',accent:'#ff5a48'}),
  dainichi_nyorai:Object.freeze({motif:'vajraLotus',skill:'sunMandala',primary:'#ffe58e',accent:'#e88f52'}),
  gumiho:Object.freeze({motif:'foxFire',skill:'nineTails',primary:'#8be8ff',accent:'#ff9a72'}),
  archangel:Object.freeze({motif:'angelFeather',skill:'sanctuaryWings',primary:'#fff1a8',accent:'#88cfff'}),
  sylphid:Object.freeze({motif:'windClaw',skill:'tempestClaws',primary:'#a8f06c',accent:'#5fd7c8'}),
  succubus:Object.freeze({motif:'dreamHeart',skill:'darkDream',primary:'#ff8ecb',accent:'#8b62c5'}),
  skull_dragon:Object.freeze({motif:'skullFlame',skill:'skullBreath',primary:'#b58aff',accent:'#633d82'}),
  mad_scientist:Object.freeze({motif:'madFlask',skill:'experiment',primary:'#69e2be',accent:'#ffda63'}),
  crystal_dancer:Object.freeze({motif:'crystalBlade',skill:'heartbreaker',primary:'#8ae9ff',accent:'#668ee8'}),
  blessing_tail:Object.freeze({motif:'starTail',skill:'starFoxTail',primary:'#ffe58c',accent:'#ffb7da'}),
  marshmallow:Object.freeze({motif:'sugarCloud',skill:'meltingHug',primary:'#ffb2da',accent:'#ffd57f'}),
  mimic:Object.freeze({motif:'chestKey',skill:'surpriseChest',primary:'#d49aff',accent:'#ffd35f'}),
  silent_librarian:Object.freeze({motif:'silentBook',skill:'silenceArchive',primary:'#9dc5d3',accent:'#665b91'}),
});

export const EXPANSION_FX_PROFILES=Object.freeze(Object.fromEntries(
  EXPANSION_IDS.map(id=>[id,Object.freeze({motion:'expansion-'+EXPANSION_VFX[id].motif,frame:0,offset:0})]),
));

export const EXPANSION_RASTER_VFX=Object.freeze(Object.fromEntries(
  Object.entries(EXPANSION_RARITIES).flatMap(([rarity,ids])=>ids.map((id,frame)=>[
    id,Object.freeze({atlas:'effects-card-expansion-'+rarity.toLowerCase(),attackFrame:frame,ultimateFrame:frame+4}),
  ])),
));

const clamp=t=>Math.max(0,Math.min(1,t));
const span=(t,a,b)=>clamp((t-a)/(b-a));
const ease=t=>1-(1-clamp(t))**3;
const fade=(t,start=.45)=>1-span(t,start,1);
const hash=(seed,i)=>{const n=Math.sin(seed*12.9898+i*78.233)*43758.5453;return n-Math.floor(n);};

function stroke(ctx,points,color,width=2,close=false){
  ctx.strokeStyle=color;ctx.lineWidth=width;ctx.lineCap='round';ctx.lineJoin='round';ctx.beginPath();
  points.forEach(([x,y],i)=>i?ctx.lineTo(x,y):ctx.moveTo(x,y));if(close)ctx.closePath();ctx.stroke();
}
function disk(ctx,x,y,r,color){ctx.fillStyle=color;ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fill();}
function ring(ctx,x,y,r,color,width=2,squash=1){ctx.strokeStyle=color;ctx.lineWidth=width;ctx.beginPath();ctx.ellipse(x,y,r,r*squash,0,0,Math.PI*2);ctx.stroke();}
function diamond(ctx,x,y,r,color,angle=0){ctx.save();ctx.translate(x,y);ctx.rotate(angle);ctx.fillStyle=color;ctx.beginPath();ctx.moveTo(r,0);ctx.lineTo(0,r*.52);ctx.lineTo(-r,0);ctx.lineTo(0,-r*.52);ctx.closePath();ctx.fill();ctx.restore();}
function star(ctx,x,y,r,color,points=5){ctx.save();ctx.translate(x,y);ctx.fillStyle=color;ctx.beginPath();for(let i=0;i<points*2;i++){const a=-Math.PI/2+i*Math.PI/points,n=i%2?r*.42:r;i?ctx.lineTo(Math.cos(a)*n,Math.sin(a)*n):ctx.moveTo(Math.cos(a)*n,Math.sin(a)*n);}ctx.closePath();ctx.fill();ctx.restore();}
function heart(ctx,x,y,r,color){ctx.fillStyle=color;ctx.beginPath();ctx.moveTo(x,y+r);ctx.bezierCurveTo(x-r*1.45,y,x-r*.85,y-r*1.05,x,y-r*.38);ctx.bezierCurveTo(x+r*.85,y-r*1.05,x+r*1.45,y,x,y+r);ctx.fill();}
function petal(ctx,x,y,r,color,angle=0){ctx.save();ctx.translate(x,y);ctx.rotate(angle);ctx.fillStyle=color;ctx.beginPath();ctx.moveTo(0,-r);ctx.bezierCurveTo(r*.7,-r*.28,r*.55,r*.7,0,r);ctx.bezierCurveTo(-r*.55,r*.7,-r*.7,-r*.28,0,-r);ctx.fill();ctx.restore();}
function page(ctx,x,y,w,h,color,angle=0){ctx.save();ctx.translate(x,y);ctx.rotate(angle);ctx.fillStyle=color;ctx.beginPath();ctx.roundRect(-w/2,-h/2,w,h,Math.max(1,w*.12));ctx.fill();ctx.restore();}

function rasterSignature(fx,id,ultimate,x,y,width,height=width,angle=0,alpha=1,blend='source-over'){
  const art=EXPANSION_RASTER_VFX[id];
  if(!art||!fx.art?.images?.[art.atlas]||alpha<=0)return false;
  fx.atlasStamp(art.atlas,ultimate?art.ultimateFrame:art.attackFrame,4,2,x,y,width,height,angle,alpha,blend);
  return true;
}

// One readable silhouette per companion. The same mark is used at projectile,
// hit receipt and ultimate scale, so the effect remains identifiable in motion.
function drawMotif(ctx,kind,x,y,r,angle,primary,accent,phase=0){
  if(!(r>0))return;ctx.save();ctx.translate(x,y);ctx.rotate(angle||0);
  switch(kind){
    case 'soulFlame':{
      ctx.fillStyle=primary;ctx.beginPath();ctx.moveTo(0,-r);ctx.bezierCurveTo(r*.9,-r*.2,r*.55,r*.8,0,r*.62);ctx.bezierCurveTo(-r*.75,r*.75,-r*.75,-r*.25,0,-r);ctx.fill();
      disk(ctx,0,r*.1,r*.24,accent);stroke(ctx,[[-r*.48,r*.55],[0,r*.18],[r*.48,r*.55]],'#fff3cf',Math.max(1,r*.1));break;
    }
    case 'commandCrown':{
      ctx.fillStyle=primary;ctx.beginPath();ctx.moveTo(-r,-r*.18);ctx.lineTo(-r*.66,r*.62);ctx.lineTo(r*.66,r*.62);ctx.lineTo(r,-r*.18);ctx.lineTo(r*.42,r*.12);ctx.lineTo(0,-r*.66);ctx.lineTo(-r*.42,r*.12);ctx.closePath();ctx.fill();
      stroke(ctx,[[-r*.95,r*.7],[r*.95,r*.7]],accent,Math.max(1,r*.11));diamond(ctx,0,-r*.05,r*.25,'#fff9db');break;
    }
    case 'abyssEye':{
      ctx.fillStyle=accent;ctx.beginPath();ctx.ellipse(0,0,r,r*.58,0,0,Math.PI*2);ctx.fill();ring(ctx,0,0,r*.82,primary,Math.max(1,r*.12),.48);disk(ctx,0,0,r*.25,'#d9ffff');disk(ctx,0,0,r*.11,'#13233f');
      for(const side of [-1,1])stroke(ctx,[[side*r*.75,r*.25],[side*r*1.08,r*.7],[side*r*.9,r]],primary,Math.max(1,r*.09));break;
    }
    case 'ofuda':{
      page(ctx,0,0,r*1.05,r*1.72,'#fff2dc',0);ctx.strokeStyle=accent;ctx.lineWidth=Math.max(1,r*.09);ctx.strokeRect(-r*.39,-r*.66,r*.78,r*1.32);stroke(ctx,[[0,-r*.48],[-r*.22,-r*.08],[r*.22,-r*.08],[0,r*.34]],accent,Math.max(1,r*.09));star(ctx,0,r*.25,r*.2,primary,4);break;
    }
    case 'vajraLotus':{
      for(let i=0;i<8;i++)petal(ctx,Math.cos(i*Math.PI/4)*r*.48,Math.sin(i*Math.PI/4)*r*.48,r*.52,i%2?primary:accent,i*Math.PI/4+Math.PI/2);
      ring(ctx,0,0,r*.42,'#fff9d1',Math.max(1,r*.1));diamond(ctx,0,0,r*.28,accent,phase);break;
    }
    case 'foxFire':{
      ctx.fillStyle=primary;ctx.beginPath();ctx.moveTo(0,-r);ctx.bezierCurveTo(r*.75,-r*.15,r*.5,r*.75,0,r*.72);ctx.bezierCurveTo(-r*.65,r*.65,-r*.65,-r*.15,0,-r);ctx.fill();
      ctx.fillStyle=accent;ctx.beginPath();ctx.moveTo(0,-r*.47);ctx.quadraticCurveTo(r*.3,r*.15,0,r*.43);ctx.quadraticCurveTo(-r*.3,r*.15,0,-r*.47);ctx.fill();for(const side of [-1,1])petal(ctx,side*r*.42,-r*.58,r*.28,primary,side*.4);break;
    }
    case 'angelFeather':{
      ctx.fillStyle=primary;ctx.beginPath();ctx.moveTo(-r*.12,r);ctx.bezierCurveTo(r*.9,r*.25,r*.95,-r*.7,r*.15,-r);ctx.bezierCurveTo(-r*.05,-r*.15,-r*.22,r*.55,-r*.12,r);ctx.fill();stroke(ctx,[[0,r*.78],[r*.2,-r*.72]],accent,Math.max(1,r*.09));ring(ctx,0,-r*.78,r*.46,'#fff8c7',Math.max(1,r*.11),.32);break;
    }
    case 'windClaw':{
      for(let i=-1;i<=1;i++){const y=i*r*.35;stroke(ctx,[[-r,y+r*.2],[0,y-r*.12],[r,y-r*.35]],i?primary:'#efffd9',Math.max(1,r*(.14-Math.abs(i)*.025)));}break;
    }
    case 'dreamHeart':{
      heart(ctx,0,0,r*.85,primary);heart(ctx,r*.22,-r*.08,r*.48,accent);star(ctx,-r*.42,-r*.42,r*.18,'#ffe6f6',4);ring(ctx,0,r*.26,r*.76,'#ffd4ef',Math.max(1,r*.09),.3);break;
    }
    case 'skullFlame':{
      ctx.fillStyle=accent;ctx.beginPath();ctx.arc(0,-r*.1,r*.72,Math.PI,0);ctx.lineTo(r*.5,r*.48);ctx.lineTo(r*.18,r*.78);ctx.lineTo(-r*.18,r*.78);ctx.lineTo(-r*.5,r*.48);ctx.closePath();ctx.fill();
      for(const side of [-1,1])disk(ctx,side*r*.27,-r*.08,r*.16,primary);stroke(ctx,[[-r*.28,r*.48],[0,r*.32],[r*.28,r*.48]],primary,Math.max(1,r*.1));for(const side of [-1,1])petal(ctx,side*r*.42,-r*.73,r*.35,primary,side*.45);break;
    }
    case 'madFlask':{
      ctx.fillStyle='#e9fff8';ctx.beginPath();ctx.moveTo(-r*.22,-r);ctx.lineTo(r*.22,-r);ctx.lineTo(r*.18,-r*.35);ctx.quadraticCurveTo(r*.95,r*.7,0,r*.83);ctx.quadraticCurveTo(-r*.95,r*.7,-r*.18,-r*.35);ctx.closePath();ctx.fill();
      ctx.fillStyle=primary;ctx.beginPath();ctx.moveTo(-r*.58,r*.18);ctx.quadraticCurveTo(0,r*.48,r*.58,r*.18);ctx.lineTo(r*.72,r*.58);ctx.quadraticCurveTo(0,r*.92,-r*.72,r*.58);ctx.closePath();ctx.fill();for(const q of [[-.32,.18],[.22,.42],[.05,.05]])disk(ctx,q[0]*r,q[1]*r,r*.1,accent);break;
    }
    case 'crystalBlade':{
      ctx.fillStyle=primary;ctx.beginPath();ctx.moveTo(r,0);ctx.lineTo(-r*.22,r*.28);ctx.lineTo(-r*.72,0);ctx.lineTo(-r*.22,-r*.28);ctx.closePath();ctx.fill();stroke(ctx,[[-r*.72,0],[r,0]],'#efffff',Math.max(1,r*.08));diamond(ctx,-r*.68,0,r*.25,accent,Math.PI/2);break;
    }
    case 'starTail':{
      star(ctx,-r*.3,-r*.18,r*.54,primary,5);ctx.strokeStyle=accent;ctx.lineWidth=Math.max(1,r*.25);ctx.lineCap='round';ctx.beginPath();ctx.arc(-r*.15,r*.25,r*.72,-.25,2.4);ctx.stroke();diamond(ctx,r*.64,r*.12,r*.2,'#fff8cf',phase);break;
    }
    case 'sugarCloud':{
      for(const q of [[-.45,.1],[0,-.25],[.45,.08],[-.1,.3]])disk(ctx,q[0]*r,q[1]*r,r*(q[1]<0?.53:.45),q[0]>0?accent:primary);stroke(ctx,[[-r*.7,r*.58],[r*.7,r*.58]],'#fff6ed',Math.max(1,r*.12));for(const side of [-1,1])disk(ctx,side*r*.24,r*.05,r*.07,'#713b66');break;
    }
    case 'chestKey':{
      ctx.fillStyle=accent;ctx.beginPath();ctx.roundRect(-r*.82,-r*.35,r*1.64,r*1.05,r*.16);ctx.fill();ctx.fillStyle=primary;ctx.beginPath();ctx.roundRect(-r*.84,-r*.72,r*1.68,r*.58,r*.22);ctx.fill();
      for(const side of [-1,1])ctx.fillRect(side*r*.52,-r*.15,r*.13,r*.5);disk(ctx,0,r*.05,r*.18,'#38214f');ctx.fillStyle='#fff4b4';for(let i=-2;i<=2;i++){ctx.beginPath();ctx.moveTo(i*r*.28-r*.1,-r*.15);ctx.lineTo(i*r*.28+r*.1,-r*.15);ctx.lineTo(i*r*.28,r*.07);ctx.closePath();ctx.fill();}break;
    }
    case 'silentBook':{
      ctx.fillStyle='#edf7f4';ctx.beginPath();ctx.moveTo(0,-r*.66);ctx.quadraticCurveTo(-r*.42,-r*.82,-r*.9,-r*.52);ctx.lineTo(-r*.72,r*.65);ctx.quadraticCurveTo(-r*.35,r*.45,0,r*.7);ctx.quadraticCurveTo(r*.35,r*.45,r*.72,r*.65);ctx.lineTo(r*.9,-r*.52);ctx.quadraticCurveTo(r*.42,-r*.82,0,-r*.66);ctx.fill();stroke(ctx,[[0,-r*.62],[0,r*.66]],accent,Math.max(1,r*.08));for(const side of [-1,1])for(let i=0;i<3;i++)stroke(ctx,[[side*r*.16,-r*.34+i*r*.26],[side*r*.66,-r*.25+i*r*.24]],primary,Math.max(1,r*.055));ring(ctx,0,r*.02,r*.25,accent,Math.max(1,r*.08));break;
    }
  }
  ctx.restore();
}

export function drawExpansionEmblem(fx,id,x,y,size,angle=0,alpha=1){
  const spec=EXPANSION_VFX[id];if(!spec||alpha<=0)return false;
  if(rasterSignature(fx,id,true,x,y,size,size,angle,alpha))return true;
  const ctx=fx.ctx;
  ctx.save();ctx.globalAlpha*=alpha;drawMotif(ctx,spec.motif,x,y,size*.36,angle,spec.primary,spec.accent,fx.clock||0);ctx.restore();return true;
}

// Read directly from the saved charge, as the gold dragon does, so pause and
// resume keep the visual countdown aligned with the actual buff release.
export function drawVictoriaCharge(fx,s,foreground,hiddenUid=null){
  const charge=s.victoriaCharge;if(!charge||s.phase!=='combat'||charge.wave!==s.wave||charge.source===hiddenUid)return;
  const index=s.board.findIndex(u=>u?.uid===charge.source&&u.hero==='victoria');if(index<0)return;
  const ctx=fx.ctx,p=cellPoint(index),progress=clamp((s.time-charge.started)/VICTORIA_CHARGE),remaining=Math.max(0,charge.ends-s.time);
  // With the UR kit loaded her seal fills under her and gold gathers into the sceptre (ur-vfx.js); the progress arc and countdown stay.
  victoriaCharge(fx,p,s.board[index].facing||'down',progress,foreground);
  if(!foreground){ctx.save();ctx.strokeStyle='#ffe29a';ctx.lineWidth=3;ctx.beginPath();ctx.ellipse(p.x,p.y+30,31,10,0,-Math.PI/2,-Math.PI/2+Math.PI*2*progress);ctx.stroke();ctx.restore();return;}
  fx.glow('glow','#ffde93',p.x,p.y-88,95,.2+progress*.25);
  drawExpansionEmblem(fx,'victoria',p.x,p.y-88,42+progress*28,0,.85);
  ctx.save();ctx.font='700 15px system-ui';ctx.textAlign='center';ctx.lineWidth=4;ctx.strokeStyle='#172632';ctx.fillStyle='#fff0c7';const label=remaining.toFixed(1);ctx.strokeText(label,p.x+32,p.y+19);ctx.fillText(label,p.x+32,p.y+19);ctx.restore();
}

// Comet heads occupy the right-hand part of the authored attack cells.
function attackHead(fx,id,x,y,width,angle,alpha){
  const art=EXPANSION_RASTER_VFX[id],img=fx.art?.images?.[art.atlas];
  if(!img)return false;
  const ctx=fx.ctx,w=img.naturalWidth/4,h=img.naturalHeight/2,height=width*.68;
  ctx.save();ctx.globalAlpha*=alpha;ctx.translate(x,y);ctx.rotate(angle);
  ctx.drawImage(img,(art.attackFrame+.55)*w,.28*h,.45*w,.44*h,-width/2,-height/2,width,height);
  ctx.restore();return true;
}

export function drawExpansionShot(fx,shot,s,{x,y,angle,t}){
  const spec=EXPANSION_VFX[shot.hero];if(!spec)return false;
  const ctx=fx.ctx,rank=Math.min(5,shot.rank||1),beam=HERO[shot.hero].shape==='beam';
  if(beam&&rasterSignature(fx,shot.hero,false,x,y,110+2*rank,48,angle,.86))return true;
  if(!beam){
    const tail=17+rank*.65;
    ctx.save();ctx.globalAlpha*=.24;stroke(ctx,[[x-Math.cos(angle)*tail,y-Math.sin(angle)*tail],[x,y]],spec.primary,2);
    ctx.restore();
    if(attackHead(fx,shot.hero,x,y,41+3*rank,angle,.95))return true;
  }
  drawMotif(ctx,spec.motif,x,y,9+rank,angle,spec.primary,spec.accent,t*Math.PI);
  return true;
}

const BOARD_MIDDLE={x:360,y:405};
const RARITY_WEIGHT={C:.82,R:.9,SR:1,UR:1.12};
const AREA_RADIUS={
  succubus:RULES.succubus.radius,
  skull_dragon:RULES.skullDragon.radius,
  mad_scientist:RULES.madScientist.radius,
  marshmallow:RULES.marshmallow.radius,
};
const FIELD_HEROES=new Set(['dainichi_nyorai','archangel','blessing_tail','mimic','silent_librarian','ancient_soul','deep_lord']);
const pulse=(age,start,peak,end)=>span(age,start,peak)*(1-span(age,peak,end));
const along=(a,b,t)=>a+(b-a)*t;
const allyPoints=fx=>(fx.s?.board||[]).flatMap((u,index)=>u?[cellPoint(index)]:[]);
const NIGHT_GREEN='#b6ed65';

export function expansionAllyPoints(skill){
  if(skill?.hero==='victoria')return skill.allies||skill.targets||[];
  if(skill?.hero==='archangel')return skill.allies||[];
  return [];
}

// One short, local preparation beat, below the caster and without a screen pulse.
export function drawExpansionCast(fx,skill){
  const spec=EXPANSION_VFX[skill.hero],o=skill.origin,age=skill.total-skill.life;
  if(!spec||!o||age<0||age>=.46)return;
  const ctx=fx.ctx,rarity=HERO[skill.hero].rarity,weight=RARITY_WEIGHT[rarity],pop=ease(age/.14);
  const a=span(age,0,.08)*(1-span(age,.19,.46)),x=o.x,y=o.y-64;
  fx.glow('glow',spec.primary,x,o.y-12,95*weight*pop,a*.4);
  ctx.save();ctx.globalAlpha*=a*.68;ctx.strokeStyle=spec.primary;ctx.lineWidth=1.6;ctx.beginPath();
  ctx.ellipse(x,o.y+26,29*weight,8,0,.15,Math.PI*1.65);ctx.stroke();ctx.restore();
  if(rarity==='UR')kit(fx,KIT.flare,'holy',x+26,y-14,19,19,age*3,a*.8);
  const motif=(px,py,r,angle=0)=>{
    ctx.save();ctx.globalAlpha*=a;drawMotif(ctx,spec.motif,px,py,r,angle,spec.primary,spec.accent,age);ctx.restore();
  };
  switch(skill.hero){
    case 'ancient_soul':
      for(const side of [-1,1])kit3(fx,KIT3.flame,'moon',x+side*25,y-9-12*pop,26,47,side*.37,a);
      if(!fx.reduced)kit3(fx,KIT3.flame,'holy',x,y-25-9*pop,17,26,0,a*.7);
      break;
    case 'deep_lord':{
      const flip=Math.cos(pop*Math.PI);
      kit2(fx,KIT2.hourglass,'dream',x+24,y-8,40*Math.max(.16,Math.abs(flip)),42,age,a,'source-over',Math.sign(flip)||1);
      for(let i=0;i<(fx.reduced?1:3);i++)kit(fx,KIT.ring,'dream',x+13+i*11,y-12-i*5-18*pop,9+i*2,undefined,0,a*.8);
      break;
    }
    case 'dainichi_nyorai':
      kit4(fx,KIT4.blossom,'holy',x,y+5,52+44*pop,46+32*pop,0,a*.85);
      break;
    case 'gumiho':
      for(let i=0;i<9;i++){
        const turn=(i-4)*.24;
        kit3(fx,KIT3.flame,'comet',x+Math.sin(turn)*53*pop,y-13-Math.cos(turn)*19*pop,13,25,turn,a*.8);
      }
      break;
    case 'archangel':
      kit2(fx,KIT2.feather,'holy',x+29,y+5,26,43,.43,a);
      kit3(fx,KIT3.star,'holy',x+39,y-8,26,26,-age,a*pop);
      break;
    case 'sylphid':
      for(const side of [-1,1])kit(fx,KIT.crescent,'hero:sylphid',x+side*(14+pop*18),o.y+18,48,16,side*.25,a);
      break;
    case 'succubus':
      for(const side of [-1,1])kit2(fx,KIT2.wing,'midnight',x+side*(10+pop*15),y,36,31,side*.2,a*.86,'source-over',side);
      motif(x,y-13,11);
      break;
    case 'skull_dragon':
      for(let i=0;i<(fx.reduced?2:5);i++)kit3(fx,KIT3.flame,i%2?'toxic':'moon',x+28+(hash(x,i)-.5)*22*(1-pop),o.y-14-24*pop-i*3,13,26,(i-2)*.2,a);
      break;
    case 'mad_scientist':
      kit(fx,KIT.mist,'root',x+31,y+8-17*pop,45,40,-age,a,'source-over');
      motif(x+27,o.y-36,13,-.18);
      if(!fx.reduced)kit(fx,KIT.ring,'toxic',x+33,y+12-17*pop,10,undefined,0,a*.8);
      break;
    case 'crystal_dancer':
      kit(fx,KIT.ring,'ice',x,o.y+24,79,27,age*.6,a);
      for(const side of [-1,1])kit(fx,KIT.shard,'ice',x+side*32,o.y+19+side*8*Math.sin(age*15),19,26,side*.45,a);
      break;
    case 'blessing_tail':
      kit(fx,KIT.ring,'sugar',x,y-4,66,33,0,a*.68);
      kit3(fx,KIT3.star,'holy',x+29,y-8,22,22,age*2,a);break;
    case 'marshmallow':
      for(let i=0;i<(fx.reduced?2:3);i++)kit(fx,KIT.mist,i%2?'holy':'sugar',x-25+i*25,y+6-10*pop,39,34,i,a*.9,'source-over');
      break;
    case 'mimic':{
      const kick=Math.sin(Math.PI*span(age,.08,.34)),r=13,px=x+27,py=y+15;
      ctx.save();ctx.globalAlpha*=a;
      page(ctx,px,py+3,2*r,r,'#dba254');
      page(ctx,px-1,py-5-6*kick,2*r,8,'#c58fe8',-.57*kick);ctx.restore();
      kit2(fx,KIT2.coin,'gold',px+6+pop*10,py-12-kick*22,18,19,age*8,a,'source-over');
      break;
    }
    case 'silent_librarian':
      motif(x+25,y+9,15+3*pop);
      for(const side of [-1,1])kit4(fx,KIT4.talisman,'pale',x+25+side*(10+12*pop),y+2-21*pop,14,23,side*(.22+pop*.64),a*.85,'source-over');
      break;
    default: motif(x+24,y,15);
  }
}

function fieldEmblem(fx,skill,age,spec){
  const {x,y}=BOARD_MIDDLE,weight=RARITY_WEIGHT[HERO[skill.hero].rarity];
  const pop=ease(span(age,.06,.36)),a=span(age,.06,.25)*(1-span(age,.43,.98)),size=400*weight;
  fx.glow('rays',spec.primary,x,y,size*1.12*pop,a*.46,age*.55);
  drawExpansionEmblem(fx,skill.hero,x,y,size*(.76+.24*pop),.1*(pop-1),a*.78);
}

function fieldMotion(fx,skill,age){
  const {x,y}=BOARD_MIDDLE,ctx=fx.ctx,a=pulse(age,.13,.43,1.24);
  switch(skill.hero){
    case 'dainichi_nyorai':{
      kit2(fx,KIT2.circle,'holy',x,y,340,280,age*.54,a*.52);
      if(skill.consumed?.length){
        const travel=ease(span(age,.06,.5));
        for(const p of allyPoints(fx)){
          const px=along(p.x,x,travel),py=along(p.y+25,y,travel)-Math.sin(travel*Math.PI)*31;
          kit(fx,KIT.flare,'holy',px,py,18,25,age,1-span(age,.41,.64));
        }
      }
      const roll=ease(span(age,.16,.92));
      kit(fx,KIT.ring,'holy',x,y,220+680*roll,130+500*roll,0,.65*pulse(age,.16,.31,.94));
      break;
    }
    case 'archangel':
      for(const p of expansionAllyPoints(skill)){
        kit(fx,KIT.ring,'holy',p.x,p.y+26,73,26,0,a*.72);
        for(const side of [-1,1])kit2(fx,KIT2.feather,'holy',p.x+side*(25+age*8),p.y+16-age*52,19,28,side*.55,a);
      }
      break;
    case 'mimic':{
      const pop=ease(span(age,.17,.64)),out=1-span(age,.54,1.35);
      for(let i=0;i<(fx.reduced?5:12);i++){
        const angle=i*Math.PI*2/12,r=(80+hash(x,i)*115)*pop;
        kit2(fx,KIT2.coin,'gold',x+Math.cos(angle)*r,y+Math.sin(angle)*r*.55-55*Math.sin(pop*Math.PI),23,18,angle+age*6,a,'source-over');
      }
      if(Number.isInteger(skill.gold)&&skill.gold>0){
        ctx.save();ctx.globalAlpha*=out*span(age,.16,.33);ctx.font='bold 24px sans-serif';ctx.textAlign='center';
        ctx.lineWidth=4;ctx.strokeStyle='#493126';ctx.fillStyle='#fff0a4';
        const label='+'+skill.gold+'G',py=y+124-pop*30;ctx.strokeText(label,x,py);ctx.fillText(label,x,py);ctx.restore();
      }
      break;
    }
    case 'silent_librarian':{
      // The archive hits every enemy at once, so quiet ripples spread from the book across the whole field at one steady speed
      // (the field is squashed to the road's perspective) and each enemy flinches the moment a ripple front reaches it.
      const REACH=620,SQUASH=.72,rings=fx.reduced?1:3;
      for(let i=0;i<rings;i++){
        const start=.1+i*.1,front=span(age,start,start+.78),late=span(age,start+.52,start+.86);
        if(front<=0||late>=1)continue;
        const r=REACH*front,ring=span(age,start,start+.1)*(1-late)*(1-.22*i);
        kit(fx,KIT.ring,'pale',x,y,2*r,2*r*SQUASH,0,ring*.8);
        if(i===0)kit(fx,KIT.mist,'pale',x,y,2*r*.96,2*r*SQUASH*.96,0,ring*.22);
      }
      for(const p of skill.targets||[]){
        if(!Number.isFinite(p?.x)||!Number.isFinite(p?.y))continue;
        const reach=.1+.78*Math.min(1,Math.hypot(p.x-x,(p.y-y)/SQUASH)/REACH);
        const flinch=pulse(age,reach-.02,reach+.06,reach+.34);
        if(flinch>0)kit(fx,KIT.ring,'pale',p.x,p.y+12,34+28*flinch,16+12*flinch,0,flinch*.7);
      }
      break;
    }
  }
}

// The engine emits the exact cluster anchor and radius. The fallback uses the
// same densest-target rule on the points, which arrive in road order.
function blastCentre(skill,radius){
  if(skill.blast)return skill.blast;
  const points=skill.targets||[];
  let centre=skill.origin||BOARD_MIDDLE,best=0;
  for(const p of points){
    const n=points.filter(q=>Math.hypot(q.x-p.x,q.y-p.y)<=radius).length;
    if(n>=best){best=n;centre=p;}
  }
  return centre;
}

function areaEdge(fx,x,y,radius,color,ramp,alpha){
  kit(fx,KIT.ring,ramp,x,y,2.14*radius,2.14*radius,0,alpha*.52);
  const ctx=fx.ctx;ctx.save();ctx.globalAlpha*=alpha*.76;
  ring(ctx,x,y,radius,color,1.45);ctx.restore();
}

const AREA_LAND={succubus:.19,skull_dragon:.44,mad_scientist:.35,marshmallow:.34};
// On the top road the lower edge previews the real footprint during the
// cut-in, then the burst lands at the same anchor once the band clears.
const areaDelay=(centre,hero)=>centre.y<254?1.11-AREA_LAND[hero]:0;
function areaMotion(fx,skill,age,spec){
  const radius=skill.radius||AREA_RADIUS[skill.hero],c=blastCentre(skill,radius),o=skill.origin||c;
  const {x,y}=c,land=AREA_LAND[skill.hero],delay=areaDelay(c,skill.hero);
  if(delay)areaEdge(fx,x,y,radius,spec.primary,'hero:'+skill.hero,pulse(age,.12,.33,1.1)*.56);
  age-=delay;
  const k=ease(span(age,land,land+.3)),end=delay?land+.46:1.57;
  const a=span(age,land,land+.13)*(1-span(age,end-.24,end));
  switch(skill.hero){
    case 'skull_dragon':{
      const mouth={x:o.x,y:o.y-63},charge=pulse(age,.04,.27,.63),jaw=span(age,.15,.29);
      const aim=Math.atan2(y-mouth.y,x-mouth.x),len=Math.hypot(x-mouth.x,y-mouth.y);
      // Split the painted skull at its jaw hinge and animate the lower half.
      if(charge>0){
        const ctx=fx.ctx;
        ctx.save();ctx.beginPath();ctx.rect(mouth.x-66,mouth.y-66,132,74);ctx.clip();
        drawExpansionEmblem(fx,skill.hero,mouth.x,mouth.y,121,0,charge*.91);ctx.restore();
        ctx.save();ctx.beginPath();ctx.rect(mouth.x-65,mouth.y+8+8*jaw,130,60);ctx.clip();
        drawExpansionEmblem(fx,skill.hero,mouth.x+2*jaw,mouth.y+11*jaw,121,.064*jaw,charge*.92);ctx.restore();
      }
      const travel=ease(span(age,.15,land)),stream=pulse(age,.14,.32,.64),reach=len*travel;
      const endX=mouth.x+Math.cos(aim)*reach,endY=mouth.y+Math.sin(aim)*reach;
      kit3(fx,KIT3.breath,'moon',(mouth.x+endX)/2,(mouth.y+endY)/2,reach+25,52+travel*97,aim,stream*.9);
      kit3(fx,KIT3.breath,'toxic',(mouth.x+endX)/2,(mouth.y+endY)/2,reach+12,38+travel*61,aim,stream*.64);
      kit(fx,KIT.mist,'lily',x,y,radius*1.68*k,radius*1.55*k,0,a*.45,'source-over');
      areaEdge(fx,x,y,radius,'#ddc7ff','moon',a);
      for(let i=0;i<(fx.reduced?4:11);i++){
        const angle=i*2.4,r=radius*(.28+hash(x,i)*.6)*k,px=x+Math.cos(angle)*r,py=y+Math.sin(angle)*r;
        const burst=pulse(age,land+i*.012,land+.18+i*.012,1.18);
        kit3(fx,KIT3.flame,i%2?'moon':'toxic',px,py-28,64,82,Math.sin(angle)*.23,.85*burst);
        kit(fx,KIT.shard,'dust',px+Math.cos(angle)*18*k,py-32-38*k,19,32,angle+age*3,burst,'source-over');
      }
      break;
    }
    case 'mad_scientist':{
      if(age<land){
        const flight=span(age,.09,land),px=along(o.x+23,x,flight),py=along(o.y-44,y,flight)-65*Math.sin(flight*Math.PI);
        const ctx=fx.ctx;ctx.save();ctx.globalAlpha*=span(age,.08,.15);
        drawMotif(ctx,spec.motif,px,py,21,flight*5,'#8cc851','#bcb3e3');ctx.restore();
      }
      kit(fx,KIT.mist,'lily',x,y,radius*2*k,radius*1.95*k,0,a*.88,'source-over');
      kit(fx,KIT.mist,'root',x-22,y+21,radius*1.8*k,radius*1.28*k,age*.38,a*.66,'source-over');
      areaEdge(fx,x,y,radius,NIGHT_GREEN,'toxic',a);
      kit(fx,KIT.shatter,'glass',x,y,146*k,112*k,.2,pulse(age,land,land+.07,.7));
      for(let i=0;i<(fx.reduced?4:12);i++){
        const r=radius*(.17+.66*hash(y,i))*k,angle=i*2.4,drift=(age*.95+hash(x,i))%1;
        const px=x+Math.cos(angle+drift*.5)*r,py=y+Math.sin(angle)*r-drift*27;
        kit(fx,KIT.ring,'toxic',px,py,12+22*drift,undefined,0,a*(1-drift));
        if(i%3===0)kit3(fx,KIT3.cracks,'toxic',px,py-8,52,39,i+age,a*Math.sin(drift*Math.PI)**5);
      }
      break;
    }
    case 'succubus':{
      kit(fx,KIT.mist,'midnight',x,y,radius*2*k,radius*1.92*k,0,a*.66,'source-over');
      areaEdge(fx,x,y,radius,'#f4b5e8','sakura',a);
      for(let i=0;i<(fx.reduced?4:10);i++){
        const angle=i*2.4-age*2.4,r=radius*(.35+.45*hash(y,i))*k,px=x+Math.cos(angle)*r,py=y+Math.sin(angle)*r;
        const ctx=fx.ctx;ctx.save();ctx.globalAlpha*=a*.72;heart(ctx,px,py,7+5*hash(x,i),'#ffabd5');ctx.restore();
        if(i%2===0)for(const side of [-1,1])kit2(fx,KIT2.wing,'shadow',px+side*10,py-19,24,22,side*Math.sin(age*22+i)*.5,a*.83,'source-over',side);
      }
      break;
    }
    case 'marshmallow':{
      const fall=ease(span(age,.12,land)),squish=pulse(age,land,land+.15,.81);
      const h=130-73*squish,py=y-(1-fall)*97;
      kit(fx,KIT.mist,'sugar',x,py,120+176*squish,h,0,.85*pulse(age,.09,.34,1.15),'source-over');
      for(let i=-1;i<=1;i++)kit(fx,KIT.mist,i?'sugar':'holy',x+i*(37+58*squish),py-12+i*6,102+48*squish,h*.82,i*.25,a*.67,'source-over');
      kit(fx,KIT.ring,'sugar',x,y,radius*2.09,radius*2.09,0,a*.89,'source-over');
      areaEdge(fx,x,y,radius,'#ffcfdf','holy',a);
      break;
    }
  }
  // The painted emblem lands on the pack with the real radius, like the base cast's area ultimates.
  const pop=ease(span(age,land,land+.24)),size=radius*1.55*RARITY_WEIGHT[HERO[skill.hero].rarity]*(skill.hero==='skull_dragon'?.86:1);
  if(a>0){
    fx.glow('rays',spec.primary,x,y-16,size*1.18*pop,a*.42,age*.4);
    drawExpansionEmblem(fx,skill.hero,x,y-18,size*(.72+.28*pop),(1-pop)*-.3,a*.9);
  }
}

function linkPiece(fx,draw,frame,ramp,a,b,height,alpha,blend='lighter'){
  draw(fx,frame,ramp,(a.x+b.x)/2,(a.y+b.y)/2,Math.hypot(b.x-a.x,b.y-a.y)+25,height,Math.atan2(b.y-a.y,b.x-a.x),alpha,blend);
}

const CHAIN_START=.14,CHAIN_STEP=.08;
function chainMotion(fx,skill,age){
  const targets=skill.targets||[];
  for(const [i,p] of targets.entries()){
    const start=CHAIN_START+i*CHAIN_STEP,z=age-start;if(z<=0||z>=.43)continue;
    const last=targets[i-1]||skill.origin||p,q={x:last.x,y:last.y-16};
    const move=ease(z/CHAIN_STEP),a=pulse(z,0,.065,.43);
    const end={x:along(q.x,p.x,move),y:along(q.y,p.y-16,move)};
    linkPiece(fx,kit,KIT.blade,'ice',q,end,40,.92*a);
    linkPiece(fx,kit,KIT.crescent,'prism',q,end,64,.6*a);
    // Crystal links along the ribbon so the strike reads as a chain, not a line.
    const n=fx.reduced?2:Math.max(3,Math.round(Math.hypot(end.x-q.x,end.y-q.y)/46));
    for(let j=1;j<=n;j++){
      const t=j/(n+1);
      kit(fx,KIT.shard,'ice',along(q.x,end.x,t),along(q.y,end.y,t)-4,22,34,Math.atan2(end.y-q.y,end.x-q.x)+(j%2?.6:-.6),a);
    }
    // The heart crystal blooms on each target as the chain reaches it.
    const bloom=pulse(z,CHAIN_STEP*.8,CHAIN_STEP*1.4,.43);
    if(bloom>0)drawExpansionEmblem(fx,skill.hero,p.x,p.y-22,96*(.7+.3*bloom),0,bloom*.95);
  }
}

function windClaws(fx,skill,age){
  const boosted=fx.expansionBoostedGale?.has(skill.targets);
  const n=(fx.reduced?3:4)+(boosted?1:0),ramp=boosted?'holy':'hero:sylphid';
  for(let i=0;i<n;i++){
    const start=.09+i*.056,k=span(age,start,start+.21);if(k<=0||k>=1)continue;
    const side=i%2?-1:1,x=side>0?along(-120,840,k):along(840,-120,k),y=306+i*81;
    kit(fx,KIT.crescent,ramp,x,y,420,86,side*.15+(side<0?Math.PI:0),Math.sin(Math.PI*k));
    kit(fx,KIT.blade,boosted?'holy':'dream',x-side*9,y+10,330,34,side*.15,Math.sin(Math.PI*k)*.85);
  }
  // A short cut skims the road segment at the top as well as the slashes below the band.
  kit(fx,KIT.crescent,ramp,360,160,740,34,0,pulse(age,.08,.18,.37)*.62);
}

export function drawExpansionSkill(fx,skill){
  const spec=EXPANSION_VFX[skill?.hero];if(!spec)return false;
  const age=skill.total-skill.life;if(age<0||skill.life<=0)return true;
  drawExpansionCast(fx,skill);
  if(FIELD_HEROES.has(skill.hero)){fieldEmblem(fx,skill,age,spec);fieldMotion(fx,skill,age);}
  else if(AREA_RADIUS[skill.hero])areaMotion(fx,skill,age,spec);
  else if(skill.hero==='sylphid'){fieldEmblem(fx,skill,age,spec);windClaws(fx,skill,age);}
  else if(skill.hero==='crystal_dancer')chainMotion(fx,skill,age);
  else if(skill.hero==='sakura'){
    const c=blastCentre(skill,skill.radius||RULES.sakura.skillRadius),a=pulse(age,.26,.46,1.24);
    areaEdge(fx,c.x,c.y,skill.radius||RULES.sakura.skillRadius,spec.accent,'sakuraFire',a);
    drawExpansionEmblem(fx,skill.hero,c.x,c.y-22,126,0,a);
  }else if(skill.hero==='victoria'){
    const a=pulse(age,.16,.4,1.38);
    for(const p of expansionAllyPoints(skill))kit2(fx,KIT2.crown,'gold',p.x+23,p.y-44,35,29,0,a,'source-over');
  }
  return true;
}

function stunStars(fx,x,y,age,alpha){
  for(let i=0;i<(fx.reduced?2:3);i++){
    const turn=age*8+i*Math.PI*2/3;
    kit3(fx,KIT3.star,'holy',x+Math.cos(turn)*18,y+Math.sin(turn)*4,14,14,turn,alpha);
  }
}

// Draw every receipt from the cast, without spending the ordinary impact
// queue's capped budget. Reduced motion cuts decoration, never target coverage.
export function drawExpansionSkillOver(fx,skill){
  const spec=EXPANSION_VFX[skill.hero];if(!spec||skill.hero==='gumiho'||skill.hero==='victoria')return;
  const age=skill.total-skill.life,radius=skill.radius||AREA_RADIUS[skill.hero];
  const land=radius&&AREA_LAND[skill.hero]?AREA_LAND[skill.hero]+areaDelay(blastCentre(skill,radius),skill.hero):undefined;
  for(const [i,target] of (skill.targets||[]).entries()){
    const start=skill.hero==='crystal_dancer'?CHAIN_START+(i+1)*CHAIN_STEP:land??(.14+i%5*.012);
    const z=age-start;if(z<=0||z>=.47)continue;
    const p=fx.point(target.uid,target),x=p.x,y=p.y-17,a=1-span(z,.08,.43);
    const pop=ease(span(z,0,.14));
    fx.glow('glow',spec.primary,x,y,44+10*pop,a*.52);
    switch(skill.hero){
      case 'dainichi_nyorai':
        kit(fx,KIT.ring,'holy',x,p.y+3,36+33*pop,19+10*pop,0,a);
        kit4(fx,KIT4.blossom,'gold',x,y-12,42,41,age,a*.88);break;
      case 'archangel':
        kit2(fx,KIT2.feather,'holy',x-13,y-38+40*pop,33,47,.5,a);
        if(!fx.reduced)kit2(fx,KIT2.feather,'frost',x+10,y-39+35*pop,25,37,-.58,a*.8);
        break;
      case 'blessing_tail':
        kit3(fx,KIT3.star,'holy',x,y-29+30*pop,target.marked?69:40,undefined,z*3,a);
        kit3(fx,KIT3.bell,'sugar',x+13,y-37+31*pop,26,29,-z,a*.82);break;
      case 'mimic':{
        const flight=ease(span(z,0,.11));
        kit2(fx,KIT2.coin,'gold',along(360,x,flight),along(405,y,flight)-32*Math.sin(flight*Math.PI),30,26,z*9,a,'source-over');
        kit(fx,KIT.flare,'gold',x,y,40,30,0,a*pop);break;
      }
      case 'silent_librarian':{
        const flight=ease(span(z,0,.16));
        kit4(fx,KIT4.talisman,'pale',along(360,x+16,flight),along(405,y,flight)-39*Math.sin(flight*Math.PI),25,35,along(-1,.24,flight),a,'source-over');
        kit(fx,KIT.ring,'pale',x,p.y+3,36+25*pop,17,0,a*.64);break;
      }
      case 'sylphid':{
        const ramp=fx.expansionBoostedGale?.has(skill.targets)?'holy':'hero:sylphid';
        for(const side of [-1,1])kit(fx,KIT.blade,ramp,x,y,68,28,side*.65,a);
        break;
      }
      case 'crystal_dancer':{
        kit(fx,KIT.blade,'ice',x,y,78,39,-.65,a);
        if(target.controlled){
          const ctx=fx.ctx;ctx.save();ctx.globalAlpha*=a*.77;heart(ctx,x,y-6,12+11*pop,'#eecbff');ctx.restore();
          kit(fx,KIT.shatter,'prism',x,y,57+32*pop,undefined,z*2,a);
        }
        break;
      }
      case 'skull_dragon': kit3(fx,KIT3.flame,'moon',x,y-13,56,84,0,a*.86);break;
      case 'mad_scientist': kit(fx,KIT.ring,'toxic',x,p.y,38+22*pop,29,0,a);break;
      case 'succubus':
        kit(fx,KIT.flare,'sakura',x,y,39,undefined,0,a);
        if(target.slowed)stunStars(fx,x,y-26,z,a);
        break;
      case 'marshmallow': kit(fx,KIT.mist,'sugar',x,p.y+2,60,28,0,a*.74);break;
      default: kit(fx,KIT.flare,'hero:'+skill.hero,x,y,45,undefined,0,a);
    }
  }
}

const FOX_BAND_Y=262,FOX_BAND_HOLD=1;
const galeState=new WeakMap();

export function syncExpansionVfx(fx,s){
  galeState.set(fx,{state:s,until:s.time+(s.buffs?.gale||0)});
}

export function expansionSkillEvents(fx,e){
  if(e.type!=='skill'||!EXPANSION_VFX[e.hero])return false;
  if(urReady(fx,e.hero))return true;
  if(e.hero==='gumiho'){
    const shots=e.foxShots||[],start=shots.some(p=>p.y<FOX_BAND_Y)?FOX_BAND_HOLD:.15;
    for(const [i,p] of shots.entries()){
      const delay=start+i*.1,life=delay+.62;
      fx.add({...p,type:'foxShot',hero:e.hero,delay,life,total:life});
    }
  }else if(e.hero==='sylphid'){
    const gale=galeState.get(fx);
    if(gale?.beforeSkill&&e.targets)(fx.expansionBoostedGale??=new WeakSet()).add(e.targets);
    if(gale)gale.beforeSkill=false;
  }else if(e.hero==='silent_librarian'){
    const life=RULES.silentLibrarian.stun*rankControl(e.rank||1)*(fx.s?special(fx.s,e.hero):1);
    fx.add({type:'archivePages',hero:e.hero,targets:e.targets||[],life,total:life});
  }
  for(const p of e.freed||[])fx.add({...p,type:'expansionSupport',hero:e.hero,freed:true,life:.88,total:.88});
  return true;
}

export function expansionEvent(fx,e){
  if(e.type==='mergeStatus')for(const p of e.targets)fx.add({...p,hero:e.hero,type:'expansionReceipt',life:.72,total:.72});
  else if(e.type==='sunBless')fx.add({...e,type:'expansionSunBless',hero:'marshmallow',life:.96,total:.96});
  else if(e.type==='silence')fx.add({...e,type:'expansionSilence',life:.34,total:.34});
  else if(e.type==='gale'){
    // The gale refresh is emitted immediately before the skill that caused it.
    const last=galeState.get(fx);
    galeState.set(fx,{state:fx.s,until:e.time+e.seconds,beforeSkill:e.reason==='skill'&&last?.state===fx.s&&last?.until>e.time+1e-9});
    fx.add({...e,type:'expansionGale',hero:'sylphid',life:.6,total:.6});
  }else if(e.type==='crystalRiposte'){
    const target=fx.enemies.get(e.target)?.point||{x:e.x,y:e.y-90};
    fx.add({type:'expansionRiposte',hero:'crystal_dancer',from:{x:e.x,y:e.y},x:target.x,y:target.y,life:.62,total:.62});
  }else if(e.type==='merge'&&EXPANSION_VFX[e.hero])fx.add({type:'expansionMerge',hero:e.hero,...cellPoint(e.to),life:.55,total:.55});
}

export function drawExpansionImpact(fx,e,t,clarity=1){
  const ctx=fx.ctx,k=ease(t),a=fade(t,.2)*clarity;
  if(e.type==='expansionSilence'){
    ctx.save();ctx.globalAlpha*=a*.73;ring(ctx,e.x+20,e.y-87,10+k*14,'#c1b2d9',1.6);ctx.restore();return true;
  }
  const spec=EXPANSION_VFX[e.hero];if(!spec)return false;
  if(e.type==='foxShot'){
    const age=e.total-e.life-e.delay;if(age<0)return true;
    const rise=ease(span(age,0,.18)),out=1-span(age,.3,.62),{x,y}=e;
    kit(fx,KIT.ring,'comet',x,y,62,62,0,out*.64);
    ctx.save();ctx.globalAlpha*=out*.61;ring(ctx,x,y,e.radius||RULES.gumiho.radius,'#b8edff',1.25);ctx.restore();
    kit3(fx,KIT3.flame,'comet',x,y-72*rise,72+16*rise,160*rise,.12,out);
    kit3(fx,KIT3.flame,'frost',x-3,y-50*rise,44,110*rise,-.14,out);
    kit(fx,KIT.crescent,'ice',x+12*rise,y-46*rise,41,56,-.78-age*3,out*.71);
    if(!fx.reduced)kit(fx,KIT.flare,'pale',x,y-85*rise,24,26,age,out*.72);
    return true;
  }
  if(e.type==='expansionSunBless'){
    const burst=pulse(t,0,.19,.85),travel=ease(span(t,.06,.58));
    fx.glow('rays','#ffd896',e.x,e.y-18,194*k,burst*.66,t);
    kit3(fx,KIT3.sun,'holy',e.x,e.y-17,87,75,t*.7,burst);
    for(const p of allyPoints(fx)){
      const x=along(e.x,p.x+22,travel),y=along(e.y-17,p.y-54,travel)-Math.sin(travel*Math.PI)*44;
      if(travel<1)linkPiece(fx,kit,KIT.blade,'holy',{x:e.x,y:e.y-17},{x,y},17,burst*.42);
      kit3(fx,KIT3.star,'sugar',x,y,23,25,t*2,a*.91);
      if(!fx.reduced)kit(fx,KIT.flare,'holy',x-11,y+6,15,undefined,0,a*.69);
    }
    return true;
  }
  if(e.type==='expansionGale'){
    for(let i=0;i<(fx.reduced?2:5);i++){
      const travel=span(t,i*.075,.83+i*.035),y=306+i*84;
      kit(fx,KIT.crescent,'dream',along(-141,861,travel),y,377,35,-.18,Math.sin(travel*Math.PI)*.62);
    }
    for(const p of allyPoints(fx))kit(fx,KIT.crescent,'hero:sylphid',p.x+19,p.y+19-30*k,56,30,t*4,a*.79);
    return true;
  }
  if(e.type==='archivePages'){
    if(t<.14)return true;
    for(const target of e.targets){
      const live=fx.enemies.get(target.uid);
      if(live?.hp<=0||!live)continue;
      const stun=live.enemy.statusEffects?.find(status=>status.owner==='silent_librarian'&&status.type==='stun');
      if(!stun)continue;
      const remaining=stun.until-(fx.s?.time??0);
      kit4(fx,KIT4.talisman,'pale',live.point.x+17,live.point.y-39,22,30,.24+Math.sin(t*9)*.12,span(remaining,0,.18)*.93,'source-over');
    }
    return true;
  }
  if(e.type==='impact'){
    const alpha=a*.51;
    if(!attackHead(fx,e.hero,e.x,e.y-18,29+8*k,e.angle||0,alpha)){
      ctx.save();ctx.globalAlpha*=alpha;drawMotif(ctx,spec.motif,e.x,e.y-18,11+4*k,e.angle||0,spec.primary,spec.accent,t);ctx.restore();
    }
    return true;
  }
  if(e.type==='expansionReceipt'){
    ctx.save();ctx.globalAlpha*=a;ring(ctx,e.x,e.y+5,8+k*32,spec.primary,1.8*(1-t)+.6,.34);ctx.restore();
    if(!attackHead(fx,e.hero,e.x,e.y-18,45,e.angle||0,a)){
      ctx.save();ctx.globalAlpha*=a;drawMotif(ctx,spec.motif,e.x,e.y-18,22,e.angle||0,spec.primary,spec.accent,t);ctx.restore();
    }
    return true;
  }

  if(e.type==='expansionSupport'){
    ctx.save();ctx.globalAlpha*=a*.75;drawMotif(ctx,spec.motif,e.x+22,e.y-27-t*18,e.freed?25:16,e.angle||0,spec.primary,spec.accent,t);ring(ctx,e.x,e.y+22,16+k*18,spec.primary,1.4,e.freed?.65:.32);ctx.restore();return true;
  }
  if(e.type==='expansionRiposte'){
    const from=e.from||e;ctx.save();ctx.globalAlpha*=a;for(const side of [-1,1])stroke(ctx,[[from.x,from.y-18],[e.x+side*10,e.y-18]],side<0?spec.primary:spec.accent,4*(1-t)+1);drawMotif(ctx,'crystalBlade',e.x,e.y-18,26,t*.5,spec.primary,spec.accent,t);ctx.restore();return true;
  }
  if(e.type==='expansionMerge'){
    ctx.save();ctx.globalAlpha*=a*.85;for(let i=0;i<6;i++){const q=i*Math.PI/3+t;diamond(ctx,e.x+Math.cos(q)*(16+k*35),e.y-18+Math.sin(q)*(8+k*18),5,i%2?spec.primary:spec.accent,q);}drawMotif(ctx,spec.motif,e.x,e.y-18,24+k*8,0,spec.primary,spec.accent,t);ctx.restore();return true;
  }
  if(e.type==='ward'&&['archangel','victoria'].includes(e.hero)){
    ctx.save();ctx.globalAlpha*=a;ring(ctx,e.x,e.y-6,18+k*30,spec.primary,3*(1-t)+1);
    if(e.hero==='archangel')for(const side of [-1,1])drawMotif(ctx,'angelFeather',e.x+side*(16+k*17),e.y-12,13,side*.55,spec.primary,spec.accent,t);
    else drawMotif(ctx,'commandCrown',e.x,e.y-20-k*8,18,0,spec.primary,spec.accent,t);
    ctx.restore();return true;
  }
  return false;
}
