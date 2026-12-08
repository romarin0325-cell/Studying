import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {execFileSync} from 'node:child_process';
import {chromium} from 'playwright';
import {createProfile as original,parseProfile,ProfileStore,SAVE_KEY,command} from '../defense/src/profile.js';
import {createProfile as publicProfile} from '../defense_public/src/profile.js';
import {createProfile as expansion} from '../defense_expansion/src/profile.js';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
execFileSync(process.execPath,['scripts/build-defense-migrator.mjs','--check'],{cwd:root,stdio:'inherit'});
const output=path.join(root,'defense/test-results');await fs.mkdir(output,{recursive:true});
const browser=await chromium.launch({headless:true});
const context=await browser.newContext({viewport:{width:390,height:844},acceptDownloads:true});
const page=await context.newPage(),errors=[],requests=[];
page.on('pageerror',e=>errors.push(e.message));page.on('request',r=>{if(/^https?:/.test(r.url()))requests.push(r.url());});
await context.setOffline(true);
const url=pathToFileURL(path.join(root,'defense/dist/StarGardenSaveMigrator.html')).href;
const NOW=Date.UTC(2026,11,8,12);
try{
  await page.goto(url);
  // Every compiled adapter: missing historical fields migrate, the input stays unchanged, and a second pass is identical.
  const fixtures=Object.fromEntries(Object.entries({original,public:publicProfile,expansion}).map(([id,create])=>{
    const p=create(NOW);delete p.schemaRevision;delete p.settings.cutin;delete p.pity;
    return [id,p];
  }));
  const checks=await page.evaluate(fixtures=>Object.entries(window.GARDEN_MIGRATORS).map(([id,adapter])=>{
    const [edition,mode]=id.split(':'),input=structuredClone(fixtures[edition]);
    if(mode==='solo')input.deck=input.deck.slice(0,1);
    if(mode==='unlocked'||mode==='preview')input.eventFlip=true;
    const before=JSON.stringify(input),result=adapter.convert(input),again=adapter.convert(result.profile);
    return {id,valid:result.profile.schemaRevision===1,stable:JSON.stringify(result)===JSON.stringify(again),immutable:JSON.stringify(input)===before};
  }),fixtures);
  assert.equal(checks.length,12);for(const c of checks)assert.ok(c.valid&&c.stable&&c.immutable,c.id);
  await page.locator('details summary').first().click();
  await page.locator('#raw').fill(JSON.stringify(fixtures.original));await page.locator('#paste').click();
  assert.match(await page.locator('#status').innerText(),/1개 중 1개 변환 완료/);
  await page.screenshot({path:path.join(output,'save-migrator-390x844.png'),fullPage:true});
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth>innerWidth),false);
  const downloaded=page.waitForEvent('download');await page.getByRole('link',{name:'변환 백업 저장',exact:true}).click();
  const file=await downloaded,downloadPath=await file.path(),raw=await fs.readFile(downloadPath,'utf8');
  const moved=parseProfile(raw);assert.ok(moved);assert.equal(moved.dreams,fixtures.original.dreams);
  const values=new Map([[SAVE_KEY,'original bytes']]),storage={getItem:k=>values.get(k)??null,setItem:(k,v)=>values.set(k,v)};
  const store=new ProfileStore(storage,NOW);assert.equal(store.import(raw).ok,true);assert.deepEqual(store.value,moved);
  // The actual file input uses the same conversion path as pasted JSON.
  await page.locator('#files').setInputFiles({name:'old.json',mimeType:'application/json',buffer:Buffer.from(JSON.stringify(fixtures.original))});
  await page.locator('#convert').click();assert.match(await page.locator('#status').innerText(),/1개 중 1개 변환 완료/);
  const running=original(NOW);assert.ok(command(running,'begin',{mode:'main',stage:1},NOW).ok);running.active.run='{}';
  await page.locator('#raw').fill(JSON.stringify(running));await page.locator('#paste').click();assert.equal(await page.locator('.warning').count(),1);
  // Rejected input has no successful download link and cannot replace a previous result.
  for(const input of ['{bad',JSON.stringify({...original(NOW),schemaRevision:99})]){
    await page.locator('#raw').fill(input);await page.locator('#paste').click();
    assert.equal(await page.locator('article a').count(),0);assert.match(await page.locator('#status').innerText(),/0개 변환 완료/);
  }
  // Same-origin storage is read-only and limited to the known game slots; API settings are never enumerated.
  await page.evaluate(({key,profile})=>{localStorage.setItem(key,JSON.stringify(profile));localStorage.setItem('unrelated-secret','do not read');window.__storageBefore=JSON.stringify({...localStorage});},{key:SAVE_KEY,profile:fixtures.original});
  await page.locator('details summary').nth(1).click();await page.locator('#storage').click();
  assert.match(await page.locator('#status').innerText(),/1개 중 1개 변환 완료/);
  assert.equal(await page.evaluate(()=>JSON.stringify({...localStorage})===window.__storageBefore),true);
  await page.setViewportSize({width:1280,height:900});await page.screenshot({path:path.join(output,'save-migrator-1280x900.png'),fullPage:true});
  assert.deepEqual(errors,[]);assert.deepEqual(requests,[]);
  console.log('Save migrator: 12 adapters, offline file/paste/storage, download → game import, mobile/desktop passed.');
}finally{await browser.close();}
