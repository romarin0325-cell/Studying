import fs from 'node:fs/promises';
import http from 'node:http';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {chromium} from 'playwright';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),html=await fs.readFile(path.join(root,'dist/StarGardenFullRosterBalanceLab.html'));
const server=http.createServer((req,res)=>{res.writeHead(200,{'content-type':'text/html; charset=utf-8'});res.end(html);});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
// CHROMIUM_PATH, then Playwright's own build, then a system Chromium (CI), then the installed Chrome channel.
const exists=async file=>fs.access(file).then(()=>true,()=>false);
const launch=process.env.CHROMIUM_PATH?{executablePath:process.env.CHROMIUM_PATH}:await exists(chromium.executablePath())?{}:await exists('/usr/bin/chromium')?{executablePath:'/usr/bin/chromium'}:{channel:'chrome'};
const errors=[],browser=await chromium.launch({headless:true,...launch}),page=await browser.newPage({viewport:{width:390,height:844},deviceScaleFactor:2});
page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
const expect=(ok,message)=>{if(!ok)throw new Error(message);};
const count=()=>page.locator('.card').count(),cardText=id=>page.locator(`.card[data-id="${id}"]`).innerText();
try{
  await page.goto(`http://127.0.0.1:${server.address().port}`,{waitUntil:'load'});
  await page.waitForSelector('.card');
  expect(await count()===16,`Expected 16 expansion cards, got ${await count()}`);
  expect(await page.locator('.finding[data-level="위험"]').count()>0,'No danger finding rendered');

  // The full-roster view must render original heroes (it threw before comparisons existed for them).
  await page.uncheck('#newOnly');expect(await count()===58,`Expected 58 cards with the full roster, got ${await count()}`);
  expect((await cardText('jasmine')).includes('하위호환'),'Jasmine card does not show the Ancient Soul verdict');
  expect((await cardText('jasmine')).includes('조건 모델 없음'),'Original hero card lacks the no-condition note');
  await page.check('#newOnly');

  // Support numbers must follow the selected state.
  const victoria={};for(const key of ['off','representative','max']){await page.selectOption('#scenario',key);victoria[key]=await cardText('victoria');}
  expect(!victoria.off.includes('배치 +'),'Victoria off state still shows a placement bonus');
  expect(victoria.representative.includes('3명')&&victoria.max.includes('4명'),'Victoria beneficiaries do not follow the state');
  await page.selectOption('#scenario','max');
  expect((await cardText('mimic')).includes('+10G'),'Mimic max state does not show measured kill gold');
  expect((await cardText('crystal_dancer')).includes('반격 1회'),'Crystal Dancer max state does not show the measured riposte');

  await page.selectOption('#rarity','UR');expect(await count()===4,`Expected 4 expansion UR cards, got ${await count()}`);
  await page.fill('#search','빅토리아');expect(await count()===1,'Search did not isolate Victoria');
  await page.locator('.card details').first().click();await page.waitForSelector('.peer');
  await page.fill('#search','');await page.selectOption('#rarity','');await page.check('#risky');
  expect(await count()>0&&await count()<16,'Review-only filter did not narrow the cards');
  const overflow=await page.evaluate(()=>document.documentElement.scrollWidth>document.documentElement.clientWidth);expect(!overflow,'Horizontal overflow at 390px');
  expect(!errors.length,errors.join('\n'));
  await page.uncheck('#risky');await page.selectOption('#scenario','representative');await page.evaluate(()=>window.scrollTo(0,0));
  await fs.mkdir(path.join(root,'test-results'),{recursive:true});await page.screenshot({path:path.join(root,'test-results','mobile.png'),fullPage:false});
  console.log('Full-roster balance lab browser · 390×844 · full roster, state switching, measured events, filters, overflow and console passed');
}finally{await browser.close();await new Promise(resolve=>server.close(resolve));}
