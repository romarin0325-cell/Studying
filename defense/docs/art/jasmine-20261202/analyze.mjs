// Supplemental measurements, not a second approval pipeline. Run from repository root.
import sharp from 'sharp';
import fs from 'node:fs/promises';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {faceRegionScore} from '../../../scripts/art/check-facing.mjs';
const dir=path.dirname(fileURLToPath(import.meta.url));
const work=path.join(dir,'runs/04-coherent-turnaround/work/r1-3fc23c7e-2aae0f10');
const read=async p=>JSON.parse(await fs.readFile(p,'utf8'));
const digest=async p=>createHash('sha256').update(await fs.readFile(p)).digest('hex');
const packing=await read(path.join(work,'packing.json'));
const inputs=[
 ['before-png','기존 보존 PNG','defense/assets/cast-v2/jasmine.png',path.join(dir,'analysis/baseline-audit.json')],
 ['before','기존 게임 WebP','defense/assets/cast-v2/jasmine.webp',path.join(dir,'analysis/baseline-installed-webp-audit.json')],
 ['after','선택 04',path.join(work,'atlas.png'),path.join(work,'audit-report.json')],
 ['siren','세이렌','defense/assets/cast-selected-20261108/siren.png',path.join(dir,'analysis/siren-audit.json')],
 ['luna','루나','defense/assets/cast-selected-20261108/luna.png',path.join(dir,'analysis/luna-audit.json')],
 ['queen','여왕','defense/assets/cast-v2/queen.png',path.join(dir,'analysis/queen-audit.json')],
];
const round=n=>Math.round(n*10000)/10000;
const median=v=>[...v].sort((a,b)=>a-b)[Math.floor(v.length/2)];
const rows=[];
for(const [id,label,file,auditFile] of inputs){
 const audit=(await read(auditFile)).files[0],box=audit.directions.front.face.chosen;
 const data=await sharp(file).extract({left:0,top:0,width:512,height:512}).ensureAlpha().raw().toBuffer();
 const visibleSkin={},skinBottom=id==='after'?281:id.startsWith('before')?283:box.box[3];
 for(const threshold of [6,12,18]){
  let area=0;const mask=Buffer.alloc(512*512*4);
  for(let y=box.box[1];y<Math.min(box.box[3],skinBottom);y++)for(let x=box.box[0];x<box.box[2];x++){
   const i=(y*512+x)*4,[r,g,b,a]=data.subarray(i,i+4);
   if(a>=192&&r>185&&g>140&&b>100&&r>=g&&g>=b&&r-b>threshold&&r-b<85){area+=a/255;mask.set([240,93,74,255],i);}
  }
  visibleSkin[threshold]=round(area);
  if(threshold===12&&['before','after'].includes(id)){
   const overlay=await sharp(data,{raw:{width:512,height:512,channels:4}}).composite([{input:mask,raw:{width:512,height:512,channels:4},blend:'over'}]).png().toBuffer();
   await sharp(overlay).extract({left:150,top:165,width:210,height:150}).resize(630,450,{kernel:'nearest'}).flatten({background:'#eee8dc'}).png().toFile(path.join(dir,'analysis',id+'-skin-mask.png'));
  }
 }
 rows.push({id,label,file,sha256:await digest(file),faceBox:box.box,faceWidth:box.width,faceHeight:box.height,faceBoxArea:box.width*box.height,visibleWarmSkinArea:visibleSkin,skinBottomExclusive:skinBottom,sideFaceHeight:audit.derived.face_height,sideBottomDifference:audit.derived.face_bottom_diff_vs_front,faceMirror:audit.mirror.face,headMirror:audit.mirror.head,ccip:audit.ccip,rawWarnings:audit.review_reasons});
}
// A deliberately narrow contour diagnostic: bottom-facing white hem, ten fixed
// vertical transects. This is darkness-equivalent width on white, NOT true stroke
// width. Pose, slope, antialiasing and material affect it; retain every sample.
const hem=[];
for(const item of inputs.filter(i=>['before','after'].includes(i[0]))){
 const [id,,file]=item,data=await sharp(file).ensureAlpha().raw().toBuffer();
 const samples=[];
 for(let x=180;x<230;x+=5){
  let y=495;while(y>430&&data[(y*1024+x)*4+3]<128)y--;
  let ink=0;const profile=[];
  for(let d=-2;d<=3;d++){const i=((y-d)*1024+x)*4;const L=.2126*data[i]+.7152*data[i+1]+.0722*data[i+2];const weight=(1-L/255)*data[i+3]/255;ink+=weight;profile.push({offset:d,luminance:round(L),alpha:data[i+3]});}
  samples.push({x,y,blackEquivalentWidth:round(ink),profile});
 }
 hem.push({id,medianBlackEquivalentWidth:round(median(samples.map(s=>s.blackEquivalentWidth))),samples});
}
// Same skin/centroid and alpha-mirror formulas as check-facing.mjs, evaluated on
// an explicit candidate path without changing the installed inventory.
const skin=(r,g,b)=>r>190&&g>130&&b>100&&r-b>28&&r-b<110&&r>=g&&g>=b-12;
const facing=[];
for(const [id,,file] of inputs.filter(i=>['before','after'].includes(i[0]))){
 const cells=await Promise.all([2,3].map(n=>sharp(file).extract({left:n%2*512,top:512,width:512,height:512}).ensureAlpha().raw().toBuffer()));
 const scores=cells.map(data=>{
  let top=512,bottom=0,sx=0,sn=0,hx=0,hn=0;
  for(let y=0;y<512;y++)for(let x=0;x<512;x++)if(data[(y*512+x)*4+3]>40){top=Math.min(top,y);bottom=Math.max(bottom,y);}
  const limit=top+Math.round((bottom-top)*.5);
  for(let y=top;y<limit;y++)for(let x=0;x<512;x++){const i=(y*512+x)*4;if(data[i+3]<40)continue;hx+=x;hn++;if(skin(data[i],data[i+1],data[i+2])){sx+=x;sn++;}}
  return sn>60?round(sx/sn-hx/hn):null;
 });
 let same=0,mirror=0,total=0;const [L,R]=cells;
 for(let y=0;y<512;y+=2)for(let x=0;x<512;x+=2){const a=L[(y*512+x)*4+3]>40,b=R[(y*512+x)*4+3]>40,c=R[(y*512+(511-x))*4+3]>40;if(a||b){total++;if(a===b)same++;if(a===c)mirror++;}}
 const anatomical=id==='after'?cells.map((d,i)=>round(faceRegionScore(d,packing.views[i+2].skullEllipse))):null;
 facing.push({id,wholeTopSkinCentroid:scores,anatomicalCheekCentroid:anatomical,sameAlpha:round(same/total),mirrorAlpha:round(mirror/total),outward:scores[0]<-1.5&&scores[1]>1.5,mirrorCloser:mirror>=same});
}
const before=rows.find(r=>r.id==='before'),after=rows.find(r=>r.id==='after');
const report={
 meaning:'Separate detector proxies, visible warm skin, manually inferred anatomy, and local line samples. None alone proves artistic quality.',
 frame:'512×512 cells; no independent per-face resize; current feminine-medium peers.',
 detectorRows:rows,
 changes:{faceWidthPercent:round((after.faceWidth/before.faceWidth-1)*100),faceHeightPercent:round((after.faceHeight/before.faceHeight-1)*100),faceBoxAreaPercent:round((after.faceBoxArea/before.faceBoxArea-1)*100),skinAreaPercent:Object.fromEntries([6,12,18].map(t=>[t,round((after.visibleWarmSkinArea[t]/before.visibleWarmSkinArea[t]-1)*100)]))},
 manualAnatomy:packing.views.map(v=>({direction:v.direction,skullWidth:v.skullEllipse[2],skullHeight:v.skullEllipse[3],chin:v.marks.chin,eyes:[v.marks.eyeLeft,v.marks.eyeRight].filter(Boolean),shoulders:v.marks.shoulders,hips:v.marks.hips,sole:v.marks.sole,headsTall:round(1+v.headBody),torsoInHeads:round(v.torso),legsInHeads:round(v.legs)})),
 uncertainty:'Manual skull ±8 px, hidden rear skull ±14 px, visible features ±2 px, hidden joints ±10 px, sole anchor ±3 px. Detector boxes include padding/bangs; warm-skin area excludes eyes/shadows and changes with color. Jasmine skin is cut above manually observed chin y=283 before /281 after to exclude neck, ±2 px uncertainty; peer skin is diagnostic only, not anatomically matched.',
 contour:{method:'Median of ten x=180..225 step5 hem transects; alpha128 lower edge; six vertical samples (-2..3) integrated alpha*(1-sRGB luminance/255). Diagnostic only; not slope-corrected or global stroke width.',rows:hem},
 facing:{source:'defense/scripts/art/check-facing.mjs',sourceSha256:await digest('defense/scripts/art/check-facing.mjs'),rows:facing},
 packaging:{commonScale:packing.commonScale,clippedPixels:packing.views.reduce((n,v)=>n+v.clipped,0),visibleLosslessWebpChanges:packing.visibleWebpChanges,perDirectionScale:packing.perDirectionScale,nonRigidWarp:packing.nonRigidWarp}
};
await fs.writeFile(path.join(dir,'analysis/measurements.json'),JSON.stringify(report,null,2)+'\n');
console.log(JSON.stringify({changes:report.changes,hem:hem.map(({id,medianBlackEquivalentWidth})=>({id,medianBlackEquivalentWidth})),facing,faceRows:rows.map(({id,faceWidth,faceHeight})=>({id,faceWidth,faceHeight}))},null,2));
