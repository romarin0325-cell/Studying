import assert from 'node:assert/strict';
import path from 'node:path';
import {pathToFileURL} from 'node:url';
import {chromium} from 'playwright';

const browser=await chromium.launch({headless:true}).catch(()=>chromium.launch({headless:true,channel:'chrome'}));
const errors=[];
async function checkCutIn(page){
  await page.locator('#skill').scrollIntoViewIfNeeded();
  const before=await page.evaluate(()=>Object.fromEntries(['#canvas','.controls'].map(selector=>{
    const r=document.querySelector(selector).getBoundingClientRect();
    return [selector,{x:r.x+scrollX,y:r.y+scrollY,width:r.width,height:r.height}];
  })));
  await page.locator('#skill').click();
  await page.waitForFunction(()=>document.querySelector('#status')?.textContent==='필살기 시전 중');
  await page.waitForTimeout(500);
  assert.equal(await page.locator('.cutin').count(),1);
  const geometry=await page.evaluate(()=>{
    const rect=selector=>{const r=document.querySelector(selector).getBoundingClientRect();return {left:r.left+scrollX,top:r.top+scrollY,right:r.right+scrollX,bottom:r.bottom+scrollY,width:r.width,height:r.height};};
    return {canvas:rect('#canvas'),controls:rect('.controls'),stage:rect('.cutin-stage'),band:rect('.cutin-band'),name:rect('.cutin-band b')};
  });
  for(const [selector,rect] of [['#canvas',geometry.canvas],['.controls',geometry.controls]]){
    assert.deepEqual({x:rect.left,y:rect.top,width:rect.width,height:rect.height},before[selector],`${selector} moved during cast`);
  }
  const {canvas,stage,band,name}=geometry;
  const clipped={left:Math.max(stage.left,band.left),top:Math.max(stage.top,band.top),right:Math.min(stage.right,band.right),bottom:Math.min(stage.bottom,band.bottom)};
  assert.ok(clipped.left<clipped.right&&clipped.top<clipped.bottom,'band must be visible inside its stage');
  assert.ok(clipped.right<=canvas.left||clipped.left>=canvas.right||clipped.bottom<=canvas.top||clipped.top>=canvas.bottom,'band overlaps canvas');
  assert.ok(name.left>=stage.left&&name.right<=stage.right&&name.top>=stage.top&&name.bottom<=stage.bottom,'skill name is clipped by stage');
}
try{
  const page=await browser.newPage({viewport:{width:1280,height:900}});
  page.on('pageerror',error=>errors.push(error.message));
  await page.goto(pathToFileURL(path.resolve('defense_expansion/dist/StarGardenExpansionCompanionGuide.html')).href);
  await page.waitForFunction(()=>document.querySelector('#status')?.textContent.includes('일반 공격 재생'));
  assert.equal(await page.locator('[data-hero]').count(),61);
  assert.match(await page.locator('#count').innerText(),/동료 58명 · 변신 3형태/);
  await page.locator('#search').fill('사쿠라');
  assert.equal(await page.locator('[data-hero]').count(),1);
  await page.locator('[data-hero="sakura"]').click();
  assert.match(await page.locator('#detail').innerText(),/폭염부/);
  await checkCutIn(page);
  await page.screenshot({path:'defense_expansion/test-results/companion-guide.png',fullPage:true});
  await page.locator('[data-hero="sakura"]').click();
  await page.evaluate(()=>{
    window.maxCutIns=0;let count=0;
    const bands=node=>node.nodeType===1?Number(node.matches('.cutin'))+node.querySelectorAll('.cutin').length:0;
    window.cutInObserver=new MutationObserver(records=>{for(const record of records){for(const node of record.removedNodes)count-=bands(node);for(const node of record.addedNodes){count+=bands(node);window.maxCutIns=Math.max(window.maxCutIns,count);}}});
    window.cutInObserver.observe(document.querySelector('#detail'),{childList:true,subtree:true});
  });
  await page.locator('#skill').click();
  await page.locator('#skill').click();
  await page.waitForSelector('.cutin');
  assert.equal(await page.locator('.cutin').count(),1);
  await page.locator('#search').fill('');
  await page.locator('[data-hero="night_rabbit"]').click();
  assert.equal(await page.locator('.cutin').count(),0);
  assert.ok(await page.evaluate(()=>{window.cutInObserver.disconnect();return window.maxCutIns<=1;}),'multiple cut-in bands appeared');
  assert.doesNotMatch(await page.locator('#detail').innerText(),/도탄/);
  assert.match(await page.locator('#detail').innerText(),/연쇄/);
  for(const [id,expected] of [['succubus','받는 피해 +15%'],['mad_scientist','받는 피해 +15%'],['silent_librarian','받는 피해 +20%']]){
    await page.locator(`[data-hero="${id}"]`).click();
    assert.match(await page.locator('#detail').innerText(),new RegExp(expected.replace('+','\\+')));
  }
  await page.locator('[data-hero="miracle_wing"]').click();
  await page.locator('#skill').click();
  await page.waitForFunction(()=>document.querySelector('#status')?.textContent.includes('시전할 수 없습니다'));
  assert.deepEqual(errors,[]);
  await page.setViewportSize({width:390,height:844});
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true,'mobile page overflows horizontally');
  await page.locator('#search').fill('사쿠라');
  await page.locator('[data-hero="sakura"]').click();
  await checkCutIn(page);
  console.log('PASS: 58 companions, 3 forms, search, real attack and skill, form condition, mobile layout; no page errors');
}finally{await browser.close();}
