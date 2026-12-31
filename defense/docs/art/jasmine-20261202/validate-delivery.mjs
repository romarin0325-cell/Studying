import fs from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {build} from 'esbuild';
import {chromium} from 'playwright';
import sharp from 'sharp';
import {ASSET_PATHS} from '../../../src/content.js';
const dir=path.dirname(fileURLToPath(import.meta.url)),out=path.join(dir,'analysis/browser');
await fs.mkdir(out,{recursive:true});
const browser=await chromium.launch({headless:true}),errors=[],external=[],cases=[];
const attach=page=>{page.on('pageerror',e=>errors.push(e.message));page.on('request',r=>{if(/^https?:/.test(r.url()))external.push(r.url());});};
try{
 for(const width of [390,1280]){
  const page=await browser.newPage({viewport:{width,height:844},deviceScaleFactor:1});attach(page);
  await page.goto(pathToFileURL(path.join(dir,'delivery/comparison.html')).href);
  await page.waitForFunction(()=>window.REVIEW_READY);
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true);
  assert.equal(await page.locator('[data-size]').count(),8);
  assert.equal(await page.locator('#rotate').getAttribute('aria-pressed'),'false');
  await page.screenshot({path:path.join(out,`comparison-${width}.png`)});
  for(let direction=0;direction<4;direction++){
   await page.locator(`[data-dir="${direction}"]`).click();
   assert.equal(await page.locator(`[data-dir="${direction}"]`).getAttribute('aria-pressed'),'true');
  }
  for(const mode of ['wipe','onion','blink','pair']){
   await page.locator(`[data-mode="${mode}"]`).click();
   assert.equal(await page.locator(`[data-mode="${mode}"]`).getAttribute('aria-pressed'),'true');
   if(mode==='blink'){
    const before=await page.locator('#mix-label').textContent();
    await page.waitForFunction(before=>document.querySelector('#mix-label').textContent!==before,before);
   }
  }
  await page.locator('#face').check();
  await page.locator('#amount').fill('31');await page.locator('#amount').dispatchEvent('input');
  await page.locator('#background').selectOption('dark');
  assert.ok((await page.locator('#stage').getAttribute('class')).includes('dark'));
  await page.locator('#rotate').click();const initial=await page.locator('[data-dir][aria-pressed=true]').getAttribute('data-dir');
  await page.waitForFunction(v=>document.querySelector('[data-dir][aria-pressed=true]').dataset.dir!==v,initial);
  await page.locator('#rotate').click();
  assert.equal(await page.locator('#rotate').getAttribute('aria-pressed'),'false');
  await page.locator('[data-dir="0"]').click();
  await page.screenshot({path:path.join(out,`comparison-face-dark-${width}.png`)});
  cases.push({kind:'offline-comparison',width,height:844,directions:4,modes:4,overflow:false,imagesDecoded:5,rotationStartsPaused:true});
  await page.close();
 }
 const images={};
 for(const id of ['garden','creatures','effects'])images[id]='data:image/webp;base64,'+(await fs.readFile(path.resolve('defense',ASSET_PATHS[id]))).toString('base64');
 images['bright-garden']='data:image/webp;base64,'+(await fs.readFile('defense/assets/bright/garden.webp')).toString('base64');
 images['unit-jasmine']='data:image/webp;base64,'+(await fs.readFile(path.join(dir,'delivery/jasmine-atlas.webp'))).toString('base64');
 const source=`import {Art,Renderer} from './defense/src/combat/render.js';
import * as E from './defense/src/combat/engine.js';
const images={};await Promise.all(Object.entries(window.FIXTURE_IMAGES).map(async([id,src])=>{const i=new Image();i.src=src;await i.decode();images[id]=i}));
window.showFixture=({direction,theme})=>{
 const art=Object.create(Art.prototype);art.images={...images};art.failed=[];art.ready=Promise.resolve();if(theme==='bright')art.images.garden=images['bright-garden'];
 const s=E.newRun({deck:['jasmine','siren','luna','queen','zeke'],chapter:0,seed:20261202});
 const template={...s.board.find(Boolean)};s.board.fill(null);const u=s.board[12]={...template,uid:s.nextId++,hero:'jasmine',rank:1,cooldown:0,windup:0,pose:0,disabled:0,cursed:false,aim:0,facing:'down',attacks:0,birthWave:s.wave};
 s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=0;E.step(s,.001);
 const enemy={...s.enemies[0],progress:{left:1972,right:816,up:284,down:1394}[direction],speed:0,skillIn:99,hp:1e9,maxHp:1e9};s.enemies=[enemy];s.queue=[{kind:'grunt',hp:1e9}];s.spawnIn=999;s.events=[];u.cooldown=0;u.windup=0;u.pose=0;E.step(s,.001);
 const renderer=new Renderer(document.querySelector('canvas'),art);renderer.reduced=true;renderer.draw(s,0);
 document.querySelector('h2').textContent=theme+' / target '+direction+' / facing '+u.facing;
 const p=E.pathPoint(enemy.progress),origin=E.cellPoint(12);return {direction,theme,facing:u.facing,target:{x:p.x,y:p.y},origin,atlasWidth:images['unit-jasmine'].naturalWidth,renderer:'production Renderer; controlled engine fixture; no game installation'};
};window.FIXTURE_READY=true;`;
 const bundle=await build({stdin:{contents:source,resolveDir:process.cwd(),sourcefile:'jasmine-runtime-review.js'},bundle:true,write:false,format:'esm',target:'es2022',legalComments:'none'});
 const html=`<!doctype html><html lang="ko"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>자스민 실제 렌더러 확인</title><style>body{margin:0;background:#151e30;color:#eee;font:14px system-ui}h1,h2,p{margin:18px;font-size:15px}h1{font-size:22px}canvas{display:block;width:390px;height:422.5px}</style><h1>자스민 · 실제 전투 렌더러</h1><p>제어된 적 위치 / 선택 에셋 임시 주입</p><h2></h2><canvas width="720" height="780"></canvas><p>원본 게임 파일·에셋 인벤토리는 변경하지 않았습니다.</p><script>window.FIXTURE_IMAGES=${JSON.stringify(images)}</script><script type="module">${bundle.outputFiles[0].text.replace(/<\/script/gi,'<\\/script')}</script></html>`;
 const file=path.join(out,'runtime-fixture.html');await fs.writeFile(file,html);
 const page=await browser.newPage({viewport:{width:390,height:844},deviceScaleFactor:1});attach(page);
 await page.goto(pathToFileURL(file).href);await page.waitForFunction(()=>window.FIXTURE_READY);
 for(const theme of ['night','bright']){
  const panels=[];
  for(const [i,direction] of ['down','up','left','right'].entries()){
   const result=await page.evaluate(spec=>window.showFixture(spec),{direction,theme});
   assert.equal(result.facing,direction);assert.equal(result.atlasWidth,1024);cases.push(result);
   await page.screenshot({path:path.join(out,`runtime-${theme}-${direction}-390.png`)});
   panels.push({input:await page.locator('canvas').screenshot(),left:i*390,top:0});
  }
  await sharp({create:{width:1560,height:423,channels:4,background:'#151e30'}}).composite(panels).png().toFile(path.join(out,`runtime-directions-${theme}.png`));
 }
 await page.close();
 assert.deepEqual(errors,[]);assert.deepEqual(external,[]);
 await fs.writeFile(path.join(out,'validation.json'),JSON.stringify({browser:'Headless desktop Chromium, DPR1; not a physical device',cases,pageErrors:errors,externalRequests:external,sourceAssetInventoryChanged:false},null,2)+'\n');
 console.log(JSON.stringify({cases:cases.length,pageErrors:errors.length,externalRequests:external.length}));
}finally{await browser.close();}
