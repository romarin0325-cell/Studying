// Captures deterministic attack/ultimate frames from the VFX harness and writes, per hero and mode,
// an animated WebP (real speed) and a contact strip (every Nth frame) for side-by-side review.
// usage: node capture-vfx.mjs <harness.html> <outdir> <ids|all|expansion> [attack,skill] [--band] [--full] [--spread] [--at=<path distance>] [--seconds=<n>] [--scenario=merge|gale]
import {chromium} from 'playwright';
import fs from 'node:fs';
import path from 'node:path';
import {pathToFileURL} from 'node:url';
import sharp from 'sharp';

const [,,harness,outdir,idArg='expansion',modeArg='attack,skill',...flags]=process.argv;
const band=flags.includes('--band'),full=flags.includes('--full'),spread=flags.includes('--spread');
const flag=name=>{const f=flags.find(x=>x.startsWith(name+'='));return f?Number(f.slice(name.length+1)):null;};
const at=flag('--at'),seconds=flag('--seconds'),scenario=(flags.find(f=>f.startsWith('--scenario='))||'').split('=')[1]||null;
const EXPANSION=['ancient_soul','victoria','deep_lord','sakura','dainichi_nyorai','gumiho','archangel','sylphid','succubus','skull_dragon','mad_scientist','crystal_dancer','blessing_tail','marshmallow','mimic','silent_librarian'];
fs.mkdirSync(outdir,{recursive:true});
const browser=await chromium.launch({headless:true,channel:'chrome'});
const page=await browser.newPage({viewport:{width:760,height:820},deviceScaleFactor:1});
const errors=[];page.on('pageerror',e=>errors.push(e.message));
await page.goto(pathToFileURL(path.resolve(harness)).href);
await page.waitForFunction(()=>document.title==='vfx-ready',null,{timeout:60000});
const all=await page.evaluate(()=>window.__vfx.ids);
const ids=idArg==='expansion'?EXPANSION:idArg==='all'?all:idArg.split(',');
const index=[];
for(const id of ids)for(const mode of modeArg.split(',')){
  const result=await page.evaluate(([id,mode,full,at,spread,seconds,scenario])=>window.__vfx.run(id,mode,{full,at,spread,scenario,...(seconds?{seconds}:{})}),[id,mode,full,at,spread,seconds,scenario]);
  const bufs=result.frames.map(u=>Buffer.from(u.split(',')[1],'base64'));
  const {w,h}=result.crop;
  // Optional cut-in band simulation: the DOM band covers the top of the arena while it is up.
  const bandRect=band&&result.cutin?{top:Math.round((result.cutin.rarity==='UR'?.05:.07)*780)-result.crop.y,height:Math.round((result.cutin.rarity==='UR'?.26:.22)*780)}:null;
  const withBand=await Promise.all(bufs.map(async(b,i)=>{
    const t=i/result.fps;if(!bandRect||t<result.cutin.from||t>result.cutin.until)return b;
    const top=Math.max(0,bandRect.top),height=Math.min(h-top,bandRect.height+Math.min(0,bandRect.top));if(height<=0)return b;
    const overlay=await sharp({create:{width:w,height,channels:4,background:{r:20,g:16,b:30,alpha:.88}}}).png().toBuffer();
    return sharp(b).composite([{input:overlay,left:0,top}]).png().toBuffer();
  }));
  const base=path.join(outdir,`${id}-${mode}`);
  await sharp(withBand,{join:{animated:true}}).webp({loop:0,delay:Array(withBand.length).fill(Math.round(1000/result.fps)),quality:80}).toFile(base+'.webp');
  const pick=withBand.filter((_,i)=>i%3===0).slice(0,mode==='skill'?24:16),cols=mode==='skill'?6:8,sw=Math.round(w*.5),sh=Math.round(h*.5);
  const tiles=await Promise.all(pick.map(b=>sharp(b).resize(sw,sh).png().toBuffer()));
  await sharp({create:{width:sw*cols,height:sh*Math.ceil(tiles.length/cols),channels:3,background:'#111'}})
    .composite(tiles.map((input,i)=>({input,left:(i%cols)*sw,top:Math.floor(i/cols)*sh}))).jpeg({quality:80}).toFile(base+'.jpg');
  index.push({id,mode,w,h,frames:bufs.length,cast:result.cast?.ok??null});
}
fs.writeFileSync(path.join(outdir,'index.json'),JSON.stringify(index,null,1));
console.log('captured',index.length,'errors',JSON.stringify(errors));
await browser.close();
