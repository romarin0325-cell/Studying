// Real-screen captures for the ultimate-text review (2026-12-05): the same saved battle opened in the base ref's build
// and in the current build, holding ultimate buttons; plus the companion sheet and the sortie sheet footers.
//   node defense/scripts/capture-ultimate-text.mjs [--base origin/main]
// Writes defense/test-results/ultimate-text-review/shots/*.png and shots.json, which review-ultimate-text.mjs embeds.
import fs from 'node:fs/promises';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {chromium} from 'playwright';
import {createProfile,command,SAVE_KEY} from '../src/profile.js';
import {HEROES} from '../src/content.js';
import {createBattle} from '../src/battle.js';
import * as E from '../src/combat/engine.js';
import {eventWindow} from '../src/preview/season.js';

const game=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),root=path.dirname(game);
const arg=(name,fallback)=>{const i=process.argv.indexOf(name);return i>0?process.argv[i+1]:fallback;};
const base=arg('--base','origin/main'),dir=path.join(game,'test-results/ultimate-text-review'),shots=path.join(dir,'shots');
await fs.mkdir(shots,{recursive:true});
const oldHtml=path.join(dir,'StarGardenDefense-base.html');
await fs.writeFile(oldHtml,execFileSync('git',['show',`${base}:defense/dist/StarGardenDefense.html`],{cwd:root,maxBuffer:128*1024*1024}));
const builds={old:pathToFileURL(oldHtml).href,now:pathToFileURL(path.join(game,'dist/StarGardenDefense.html')).href};
const NOW=Date.now();
const veteran=p=>({...p,ftue:{legacy:true,done:[],seen:[],skipped:false},beginner:null,firstTen:true,eventSeen:eventWindow(Math.max(NOW,p.clockAt)).id});
function owned(){const p=createProfile(NOW);p.settings.auto=false;p.cleared=60;for(const h of HEROES)p.heroes[h.id].owned=true;return p;}
// A saved stage battle: the deck on the board at rank 3, a boss and two enemies near the core.
function battle(deck,{wave=3}={}){
  const p=owned();p.deck=[...deck];if(!command(p,'begin',{mode:'main',stage:1},NOW).ok)throw new Error('begin failed');
  const s=createBattle(p),template={...s.board.find(Boolean)};s.board.fill(null);s.wave=wave;s.gold=200;
  deck.forEach((hero,i)=>{s.board[[6,8,12,16,18][i]]={...template,uid:s.nextId++,hero,rank:3,birthWave:wave,priority:E.targetingLocked(hero)?'random':'first',cooldown:99};});
  s.queue=[{kind:'boss',hp:1e8},{kind:'grunt',hp:1e7},{kind:'grunt',hp:1e7}];
  for(let i=0;i<3;i++){s.spawnIn=0;E.step(s,.05);}
  s.enemies.forEach((e,i)=>Object.assign(e,{progress:E.PATH_LENGTH*(.62+i*.05),speed:0,skillIn:99}));s.gauge=120;s.waveTime=20;
  p.active.run=E.serialize(s);if(!E.restore(p.active.run))throw new Error('invalid fixture');return p;
}
const browser=await chromium.launch({headless:true}).catch(()=>chromium.launch({headless:true,channel:'chrome'}));
async function open(url,profile,{width=390,height=844}={}){
  const context=await browser.newContext({viewport:{width,height},hasTouch:true,deviceScaleFactor:2}),page=await context.newPage();
  await page.route('**/*',r=>/^https?:/.test(r.request().url())?r.abort():r.continue());
  await page.route(url,r=>r.fulfill({contentType:'text/html',body:'<!doctype html><title>fixture</title>'}),{times:1});
  await page.goto(url);await page.evaluate(({key,profile})=>localStorage.setItem(key,JSON.stringify(profile)),{key:SAVE_KEY,profile:veteran(profile)});
  await page.goto(url);await page.locator('.scene-partner').waitFor();await page.evaluate(()=>document.fonts.ready);
  return {context,page};
}
const list=[];
async function hold(page,hero){
  const button=page.locator(`[data-skill="${hero}"]`),box=await button.boundingBox();
  await page.mouse.move(box.x+box.width/2,box.y+box.height/2);await page.mouse.down();await page.locator('#skill-tip').waitFor();
  const tip=await page.locator('#skill-tip').boundingBox();return {tip,release:()=>page.mouse.up()};
}
const groups=[['frost_witch','galaxy_whale','mushroom_king','phantom','storm_sage'],['jasmine','gold_dragon','guardian','behemoth','cure_master']];
for(const [size,label] of [[{width:390,height:844},'390'],[{width:360,height:740},'360']]){
  for(const deck of groups){
    for(const version of ['old','now']){
      if(label==='360'&&version==='old')continue;
      const {context,page}=await open(builds[version],battle(deck),size);
      await page.locator('[data-action="resume"]').click();await page.locator('#arena').waitFor();await page.waitForTimeout(400);
      if(!(await page.locator('#pause-button').getAttribute('data-state')||'').includes('play'))await page.locator('#pause-button').click();
      for(const hero of deck){
        if(label==='360'&&!['frost_witch','galaxy_whale','jasmine','gold_dragon'].includes(hero))continue;
        const {tip,release}=await hold(page,hero),file=`tip-${hero}-${version}-${label}.png`;
        const top=Math.max(0,Math.floor(tip.y-16)),view=page.viewportSize();await page.screenshot({path:path.join(shots,file),clip:{x:0,y:top,width:view.width,height:view.height-top}});
        list.push({kind:'tip',hero,version,size:label,file,tipTop:Math.round(tip.y),tipBottom:Math.round(tip.y+tip.height)});await release();await page.waitForTimeout(80);
      }
      await context.close();
    }
  }
}
// Footers: the companion sheet (편성 · 파트너로) and the sortie sheet (편성 · 출격).
for(const version of ['old','now']){
  const p=owned();const {context,page}=await open(builds[version],p);
  await page.locator('[data-nav="collection"]').click();await page.locator('[data-hero="frost_witch"]').first().click();await page.locator('#sheet[data-kind="hero"]').waitFor();
  await page.screenshot({path:path.join(shots,`hero-sheet-${version}.png`)});list.push({kind:'hero-sheet',version,file:`hero-sheet-${version}.png`});
  await page.keyboard.press('Escape');await page.locator('#overlay').waitFor({state:'hidden'}).catch(()=>{});
  await page.locator('.nav-item[data-nav="home"]').click();await page.locator('[data-action="prepare"]').first().click();await page.locator('#sheet[data-kind="prepare"]').waitFor();
  await page.screenshot({path:path.join(shots,`prepare-sheet-${version}.png`)});list.push({kind:'prepare-sheet',version,file:`prepare-sheet-${version}.png`});
  await context.close();
}
await browser.close();
await fs.writeFile(path.join(dir,'shots.json'),JSON.stringify(list,null,2));
console.log(`${list.length} shots -> ${path.relative(root,shots)}`);
for(const s of list.filter(s=>s.kind==='tip'&&s.version==='now'))if(s.tipTop<8)console.log(`WARN ${s.file}: tip top ${s.tipTop}px`);
