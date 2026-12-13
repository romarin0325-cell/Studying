// Phone-width capture of the screens a run passes through: lobby, recruit
// sheet, reward, battle, result and the daily expedition, at 320, 375 and 430px.
// Every capture is saved to test-results/screens (CI keeps it as an artifact);
// the run fails on horizontal overflow or a key control outside the screen.
import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const app=new URL('../dist/DREAMWEAVER.html',import.meta.url).href;
const out=new URL('../test-results/screens/',import.meta.url);
await mkdir(out,{recursive:true});
const sizes=[[320,568],[375,667],[430,932]];
const browser=await chromium.launch();
const page=await browser.newPage({isMobile:true,hasTouch:true,reducedMotion:'reduce',timezoneId:'Asia/Tokyo',viewport:{width:390,height:844}});
const errors=[],issues=[],notes=[];
page.on('pageerror',e=>errors.push(e.message));
page.setDefaultTimeout(5000);
const tap=selector=>page.locator(selector).first().tap();

// Each key control must be on screen; nothing may push the page sideways.
async function capture(name,controls){
  for(const [width,height] of sizes){
    await page.setViewportSize({width,height});
    await page.waitForTimeout(120);
    const found=await page.evaluate(controls=>{
      const bad=[],clipped=[];
      const root=document.documentElement;
      if(root.scrollWidth>innerWidth+1) bad.push('page scrolls sideways ('+root.scrollWidth+'px)');
      const screen=document.querySelector('.screen.active');
      if(screen&&screen.scrollWidth>screen.clientWidth+1&&getComputedStyle(screen).overflowX!=='hidden') bad.push('screen scrolls sideways');
      for(const selector of controls){
        const el=document.querySelector(selector);
        if(!el){bad.push(selector+' missing');continue;}
        const r=el.getBoundingClientRect();
        if(r.width<1||r.height<1) bad.push(selector+' has no size');
        else if(r.left<-1||r.right>innerWidth+1||r.top<-1||r.bottom>innerHeight+1) bad.push(selector+' outside the screen '+[r.left,r.top,r.right,r.bottom].map(Math.round));
      }
      // Clipped labels are reported for review, not failed: some are meant to fade.
      const scope=document.querySelector('.modal.active .modal-content')||screen||document.body;
      for(const el of scope.querySelectorAll('button,strong,b')){
        const r=el.getBoundingClientRect();
        if(r.width<1||!el.textContent.trim()) continue;
        const s=getComputedStyle(el);
        if(el.scrollWidth>el.clientWidth+2&&s.overflow!=='visible'&&s.textOverflow!=='ellipsis') clipped.push(el.textContent.trim().slice(0,24));
      }
      return {bad,clipped:[...new Set(clipped)].slice(0,6)};
    },controls);
    const file=name+'-'+width+'.png';
    await page.screenshot({path:fileURLToPath(new URL(file,out))});
    for(const b of found.bad) issues.push(file+': '+b);
    if(found.clipped.length) notes.push(file+' clipped text: '+found.clipped.join(' | '));
  }
  await page.setViewportSize({width:390,height:844});
}
async function battle(){
  for(let i=0;i<70;i++){
    await page.waitForFunction(()=>document.body.dataset.screen!=='battle'||RPG.battle.isFinished||RPG.battle.phase==='player-ready');
    const done=await page.evaluate(()=>{
      if(document.body.dataset.screen!=='battle'||RPG.battle.isFinished) return true;
      const skills=[...document.querySelectorAll('.skill-btn:enabled')];
      skills.sort((a,b)=>Number(b.dataset.estimate||0)-Number(a.dataset.estimate||0));
      skills[0].click();
      return false;
    });
    if(done) return;
  }
  throw Error('Battle did not resolve');
}
try{
  await page.clock.setFixedTime(new Date('2026-12-12T02:00Z'));
  await page.addInitScript(()=>{
    Math.random=()=>.19;
    const defer=window.setTimeout;
    window.setTimeout=(fn,t,...args)=>defer(fn,t>=300&&t<=1000?10:t,...args);
  });
  await page.goto(app);
  await page.waitForFunction(()=>Astra.ready);
  await capture('title',['#btn-start-load','#today']);
  await tap('#btn-start-load');
  await tap('#modal-type-select button');
  await tap('#btn-enter-mode');
  await page.waitForSelector('#screen-menu.active');
  await capture('lobby-empty',['#astra-depart','#recruit','#next-enemy-preview','.astra-nav']);
  await page.evaluate(()=>Stage.recruit(true));
  await page.waitForSelector('#recruit-sheet:not([hidden])');
  await capture('recruit',['#pack','#btn-normal-gacha','#btn-challenge-gacha','#recruit-sheet .close']);
  await page.evaluate(()=>Stage.recruit(false));
  await page.waitForSelector('#recruit-sheet',{state:'hidden'});
  await tap('#astra-depart');
  await page.waitForSelector('#gacha-result .card-item');
  await capture('reward',['#gacha-result .secondary']);
  await tap('#gacha-result .secondary');
  await page.waitForSelector('#screen-menu.active');
  await capture('lobby-party',['#astra-depart','#recruit','#astra-party','.astra-nav']);
  await tap('#astra-depart');
  await page.waitForSelector('.skill-btn[data-estimate]');
  await page.waitForTimeout(400);
  await capture('battle',['#battle-controls','#enemy-actor-box','#player-actor-box','#bt-turn']);
  await battle();
  await page.waitForSelector('#modal-info.active');
  await capture('result',['#modal-info .modal-content>button','#info-title']);
  await tap('#modal-info .modal-content>button');
  if(await page.isVisible('#modal-confirm')) await tap('#confirm-no');
  await page.waitForSelector('#screen-menu.active');
  await page.reload();
  await page.waitForFunction(()=>Astra.ready);
  await tap('#today');
  await page.waitForSelector('#modal-expedition.active');
  await capture('expedition',['#exp-body .primary','#exp-title']);
  await tap('#exp-body .primary');
  await page.waitForSelector('.skill-btn[data-estimate]');
  await page.waitForTimeout(400);
  await capture('expedition-battle',['#battle-controls','#enemy-actor-box','#player-actor-box']);
  await writeFile(new URL('report.json',out),JSON.stringify({issues,notes,errors},null,2));
  for(const n of notes) console.log('NOTE',n);
  assert.deepEqual(issues,[]);
  assert.deepEqual(errors,[]);
  console.log('PASS lobby, recruit, reward, battle, result and expedition fit 320, 375 and 430px');
} catch(e){
  await writeFile(new URL('report.json',out),JSON.stringify({issues,notes,errors,failure:String(e.stack||e)},null,2)).catch(()=>{});
  for(const i of issues) console.log('ISSUE',i);
  for(const n of notes) console.log('NOTE',n);
  throw e;
} finally {
  await browser.close();
}
