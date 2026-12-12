import assert from 'node:assert/strict';
import { chromium } from 'playwright';

const browser=await chromium.launch();
const settings='.header-tools [aria-label=설정]';
const errors=[];
async function game(path){
  const p=await browser.newPage({viewport:{width:360,height:640},isMobile:true,hasTouch:true,reducedMotion:'reduce'});
  p.setDefaultTimeout(5000);
  p.on('pageerror',e=>errors.push(e.message));
  await p.goto(new URL(path,import.meta.url).href);
  await p.waitForFunction(()=>Astra.ready);
  return p;
}
const summary=()=>[RPG.state.mode,RPG.state.enemyScale,RPG.state.deck,RPG.state.tickets,RPG.state.inventory];
try{
  const original=await game('../../card/dist/DREAMWEAVER.html');
  await original.evaluate(()=>{
    RPG.loadGlobalData();
    RPG.tempGameType='endless';
    RPG.initNewGame('origin');
    RPG.state.deck=['rumi','luna','jasmine'];
    RPG.state.inventory=[...RPG.state.deck,'zeke'];
    RPG.state.enemyScale=3;
    RPG.state.tickets=13;
    RPG.toMenu();
    RPG.saveGame(false);
    localStorage.setItem(Storage.keys.API_KEY,'excluded-by-test');
  });
  const expected=await original.evaluate(summary);
  const download=original.waitForEvent('download');
  await original.evaluate(()=>Astra.exportSave());
  const file=await (await download).path();
  const current=await game('../dist/DREAMWEAVER.html');
  await current.tap(settings);
  await current.setInputFiles('#astra-import',file);
  await Promise.all([current.waitForEvent('load'),current.tap('#confirm-yes')]);
  await current.waitForFunction(()=>Astra.ready);
  assert.equal(await current.evaluate(()=>localStorage.getItem(Storage.keys.API_KEY)),null);
  await current.tap('#btn-start-load');
  await current.waitForSelector('#screen-menu.active');
  assert.deepEqual(await current.evaluate(summary),expected);
  await current.tap('.mode-strip button');
  assert.equal(await current.locator('#info-content .route>div').count(),6);
  await current.tap('#modal-info .modal-content>button');
  await current.tap('#next-enemy-preview');
  assert.match(await current.locator('#info-content').innerText(),/물리 방어/);
  await current.tap('#modal-info .modal-content>button');
  // Validate the return trip using the unmodified card build.
  const next=current.waitForEvent('download');
  await current.evaluate(()=>Astra.exportSave());
  const json=await (await next).path();
  const {readFile}=await import('node:fs/promises');
  const payload=JSON.parse(await readFile(json,'utf8'));
  assert.equal(await original.evaluate(obj=>Astra.validateImport(obj)[Storage.keys.SAVE].tickets,payload),13);
  assert.deepEqual(errors,[]);
  console.log('PASS Card export, mobile import, roster and progress, route, enemy stats, reverse validation');
}finally{await browser.close();}
