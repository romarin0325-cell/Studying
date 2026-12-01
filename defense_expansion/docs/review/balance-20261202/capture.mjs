// Captures the expansion lab's motion studio (real renderer, real engine) for the patched companions.
// usage: node capture-lab-motion.mjs <lab.html> <outdir>
import {chromium} from 'playwright';
import fs from 'node:fs/promises';
import path from 'node:path';
import {pathToFileURL} from 'node:url';
const [lab,out]=process.argv.slice(2);
await fs.mkdir(out,{recursive:true});
const cases=[
  // id, mode, chips, frame times (seconds after the start; ultimates fire at 0.6 s)
  ['ancient_soul','normal',{},[1.6]],
  ['ancient_soul','skill',{},[1.0,1.6]],
  ['victoria','normal',{adjacentAlly:true},[0.8]],
  ['mad_scientist','normal',{adjacentAlly:true},[0.8]],
  ['sakura','normal',{},[3.6]],
  ['sakura','skill',{},[1.2,2.2]],
  ['gumiho','skill',{},[1.2,1.6,2.1]],
  ['archangel','normal',{},[1.4]],
  ['archangel','skill',{},[1.0,1.8]],
  ['succubus','normal',{},[3.9]],
  ['skull_dragon','skill',{},[1.2,2.6]],
  ['blessing_tail','normal',{},[1.4]],
  ['blessing_tail','skill',{},[1.0,1.6]],
  ['marshmallow','normal',{},[1.4]],
  ['mimic','skill',{},[1.0,1.6]],
  ['silent_librarian','skill',{},[1.0,1.6]],
];
const browser=await chromium.launch();
const page=await browser.newPage({viewport:{width:1100,height:900}});
await page.goto(pathToFileURL(path.resolve(lab)).href);
await page.waitForFunction(()=>document.getElementById('status')?.textContent.includes('형태'),null,{timeout:120000});
await page.click('nav button[data-view="motion"]');
await page.waitForSelector('#hero');
const manifest=[];
for(const [id,mode,chips,times] of cases){
  await page.evaluate(chips=>{document.getElementById('advanced').open=true;for(const key of ['adjacentAlly','victoriaCommand','madAura','mergeEvent'])document.getElementById(key).checked=!!chips[key];},chips);
  // Changing a chip re-renders the studio; select the hero afterwards.
  await page.evaluate(()=>document.getElementById('adjacentAlly').dispatchEvent(new Event('change')));
  await page.waitForSelector('#hero');
  const has=await page.evaluate(id=>[...document.getElementById('hero').options].some(o=>o.value===id),id);
  if(!has){console.log('missing',id);continue;}
  await page.evaluate(({id,mode})=>{const s=document.getElementById('hero');s.value=id;document.getElementById('speed').value='1';document.getElementById(mode==='skill'?'ultimate':'normal').click();},{id,mode});
  const start=Date.now();
  for(const t of times){
    const wait=t*1000-(Date.now()-start);if(wait>0)await page.waitForTimeout(wait);
    const file=`${id}-${mode}-${String(t).replace('.','_')}.jpg`;
    await page.locator('.arena-wrap').screenshot({path:path.join(out,file),type:'jpeg',quality:82});
    manifest.push({id,mode,t,file});
  }
}
await fs.writeFile(path.join(out,'manifest.json'),JSON.stringify(manifest,null,1));
await browser.close();
console.log('captured',manifest.length);
