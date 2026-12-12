import assert from 'node:assert/strict';
import {chromium} from 'playwright';

const browser=await chromium.launch();
const page=await browser.newPage({viewport:{width:360,height:640},reducedMotion:'reduce'});
const errors=[];
page.on('pageerror',e=>errors.push(e.message));
try{
  await page.goto(new URL('../dist/DREAMWEAVER.html',import.meta.url).href);
  await page.waitForFunction(()=>Astra.ready);
  const result=await page.evaluate(()=>{
    RPG.loadGlobalData(); RPG.tempGameType='endless';RPG.initNewGame('origin');
    const cards=GameUtils.getAllCards();const failures=[];const long=[];const missing=[];let checks=0;
    for(const card of cards){
      RPG.state.deck=[card.id,'rumi','zeke']; RPG.startBattleInit();
      const b=RPG.battle;
      const p=b.players[0];
      const original=Math.random;
      try{
        Math.random=()=>{throw new Error('consumed random')};
        const before=JSON.stringify(b);
        RPG.setupControls(p);
        ++checks;
        if(JSON.stringify(b)!==before) failures.push('mutation '+card.id);
        for(const tag of document.querySelectorAll('.skill-btn')){
          if(tag.scrollHeight>tag.clientHeight+1||tag.scrollWidth>tag.clientWidth+1) long.push([card.name,tag.textContent.slice(0,20),tag.scrollHeight,tag.clientHeight]);
        }
      }catch(e){failures.push([card.id,e.message])}finally{Math.random=original;}
    }
    RPG.global.hiddenStudyReady=true;
    const seen=new Set();
    for(const type of ['challenge','endless']){
      RPG.tempGameType=type;RPG.openModeSelect();
      for(const btn of document.querySelectorAll('#mode-list button')){
        btn.click();seen.add(RPG.selectedModeId);
        if(!btn.querySelector('img').dataset.astraSource)missing.push(btn.id);
      }
    }
    return {checks,failures,long:long.slice(0,10),length:long.length,missing,seen:[...seen]};
  });
  assert.deepEqual(result.failures,[]);
  assert.deepEqual(result.long,[]);
  assert.deepEqual(result.missing,[]);
  assert.equal(result.seen.length,16);
  assert.deepEqual(errors,[]);
  console.log('PASS',result.checks,'cards, preview integrity, skill layout, 16 mode entries');
}finally{await browser.close();}
