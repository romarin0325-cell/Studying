import assert from 'node:assert/strict';
import { chromium } from 'playwright';

const app=new URL('../dist/DREAMWEAVER.html',import.meta.url).href;
const browser=await chromium.launch();
const page=await browser.newPage({isMobile:true,hasTouch:true,reducedMotion:'reduce',timezoneId:'Asia/Seoul'});
const errors=[];
page.on('pageerror',e=>{errors.push(e.message);console.error(e.stack.slice(0,450));});
page.setDefaultTimeout(4000);
const tap=selector=>page.locator(selector).first().tap();
async function check(selector) {
  const result=await page.locator(selector).evaluate(el=>{
    const rect=el.getBoundingClientRect();
    const stage=el.closest('.screen');
    return [rect.width>0,rect.left>=-1,rect.right<=innerWidth+1,rect.bottom<=innerHeight+1,stage.scrollWidth<=stage.clientWidth+1||getComputedStyle(stage).overflowX==='hidden'];
  });
  assert.ok(result.every(Boolean),selector+' '+result);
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
const today=()=>page.evaluate(()=>JSON.parse(localStorage.getItem('dw63.daily.v1')));
const run=()=>page.evaluate(()=>localStorage.getItem(Storage.keys.SAVE));
try{
  await page.clock.setFixedTime(new Date('2026-12-12T02:00Z'));
  await page.addInitScript(()=>{
    // A repeatable run. Shorten only the pauses between actions.
    Math.random=()=>.19;
    const defer=window.setTimeout;
    window.setTimeout=(fn,t,...args)=>defer(fn,t>=300&&t<=1000?10:t,...args);
  });
  await page.goto(app);
  await page.waitForFunction(()=>Astra.ready);
  for(const [width,height] of [[320,568],[360,640],[430,932],[390,844]]){
    await page.setViewportSize({width,height});
    await check('#btn-start-load');
    await check('#btn-title-music');
  }
  // Simulate selecting a local 3:5 PNG without shipping a character asset.
  await page.evaluate(async()=>{
    const canvas=document.createElement('canvas');
    canvas.width=60;canvas.height=100;
    const png=await new Promise(resolve=>canvas.toBlob(resolve));
    Astra.selectPortraitFiles([new File([png],'루미.png',{type:'image/png'})]);
  });
  await page.waitForFunction(()=>document.querySelector('#cover-deck .cover-card:nth-of-type(2) img').naturalWidth===60);
  await tap('#btn-start-load');
  await tap('#modal-type-select button');
  await tap('#btn-enter-mode');
  const tickets=await page.evaluate(()=>RPG.state.tickets);
  await tap('#astra-depart');
  assert.equal(await page.locator('#gacha-result .card-item').count(),3);
  await tap('#gacha-result .secondary');
  assert.equal(await page.evaluate(()=>RPG.state.tickets),tickets-3);
  const deck=await page.evaluate(()=>RPG.state.deck);
  assert.equal(deck.filter(Boolean).length,3);
  await tap('[data-nav=deck]');
  await tap('#slot-0');
  await tap('#deck-hint');
  await tap('#modal-card .modal-content>button');
  await tap('#deck-card-list [data-card-id="'+deck[0]+'"]');
  assert.equal(await page.evaluate(()=>RPG.state.deck[0]),null);
  await tap('#undo');
  assert.deepEqual(await page.evaluate(()=>RPG.state.deck),deck);
  await tap('.deck-confirm button');
  for(const [width,height] of [[320,568],[360,640],[430,932],[390,844]]){
    await page.setViewportSize({width,height});
    await check('#astra-depart');
  }
  await tap('#quick-save');
  await page.reload();
  await tap('#btn-start-load');
  await page.waitForSelector('#screen-menu.active');
  assert.deepEqual(await page.evaluate(()=>RPG.state.deck),deck);
  await tap('#astra-depart');
  await page.waitForSelector('.skill-btn[data-estimate]');
  for(const [width,height] of [[320,568],[360,640],[430,932],[390,844]]){
    await page.setViewportSize({width,height});
    await check('#battle-controls');
  }
  const forecast=await page.evaluate(()=>{
    const previous=Math.random;
    Math.random=()=>{throw Error('Preview consumed a roll');};
    const before=JSON.stringify(RPG.battle);
    RPG.setupControls(RPG.battle.players[0]);
    Math.random=previous;
    return before===JSON.stringify(RPG.battle);
  });
  assert.ok(forecast);
  const point=await page.locator('.skill-btn').first().boundingBox();
  await page.mouse.move(point.x+15,point.y+15);
  await page.mouse.down();
  await page.waitForSelector('#projection');
  await page.mouse.up();
  await page.waitForSelector('#projection',{state:'hidden'});
  assert.equal(await page.evaluate(()=>RPG.battle.turn),1);
  assert.equal(await page.evaluate(()=>RPG.battle.phase),'player-ready');
  await tap('#pace');
  assert.equal(await page.evaluate(()=>Combat.delay()),250);
  await battle();
  await page.waitForSelector('#modal-info.active');
  assert.equal(await page.locator('#modal-info').getAttribute('data-outcome'),'win');
  console.log('Regular battle',await page.locator('#info-title').innerText(),deck);
  await tap('#modal-info .modal-content>button');
  if(await page.isVisible('#modal-confirm'))await tap('#confirm-no');
  await page.waitForSelector('#screen-menu.active');
  await tap('#quick-save');
  const saved=await run();
  assert.ok(saved);
  await page.reload();
  await tap('#today');
  for(let i=1;i<=6;i++){
    await tap('#exp-body .primary');
    if(i===1){
      await tap('#team');
      await tap('#info-content .route button');
      assert.equal(await page.evaluate(()=>RPG.battle.players[0].id),'zeke');
      assert.equal(await page.evaluate(()=>RPG.battle.turn),1);
      assert.equal(await page.locator('.swap-label').count(),0);
    }
    await battle();
    await page.waitForSelector('#modal-expedition.active');
    const result=await today();
    console.log('Daily',i,result.turns,result.perks);
    assert.equal(result.wins,i);
    assert.equal(await run(),saved);
    if(i===6){assert.equal(result.best,result.turns);break;}
    if(i===1){await page.reload();await tap('#today');}
    assert.equal(await page.locator('.gift').count(),3);
    await tap('.gift');
  }
  await tap('#modal-expedition .modal-content>button');
  await tap('#btn-start-load');
  await page.waitForSelector('#screen-menu.active');
  assert.equal(await run(),saved);
  assert.deepEqual(errors,[]);
  console.log('PASS portrait, gacha, formation, battle previews, save/reload, daily choices and save isolation');
} catch(e){
  console.log((await page.locator('body').innerText()).slice(-550));
  throw e;
} finally {await browser.close();}
