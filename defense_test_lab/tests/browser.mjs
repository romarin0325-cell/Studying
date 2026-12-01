import fs from 'node:fs/promises';
import http from 'node:http';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {chromium} from 'playwright';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),html=await fs.readFile(path.join(root,'dist/StarGardenFullRosterBalanceLab.html'));
const server=http.createServer((req,res)=>{res.writeHead(200,{'content-type':'text/html; charset=utf-8'});res.end(html);});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
let executablePath=process.env.CHROMIUM_PATH||null;
if(!executablePath){try{await fs.access(chromium.executablePath());}catch{executablePath='/usr/bin/chromium';}}
const errors=[],browser=await chromium.launch({headless:true,...(executablePath?{executablePath}:{})}),page=await browser.newPage({viewport:{width:390,height:844},deviceScaleFactor:2});
page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
try{
  await page.goto(`http://127.0.0.1:${server.address().port}`,{waitUntil:'load'});
  await page.waitForSelector('.card');
  const initial=await page.locator('.card').count();if(initial!==16)throw new Error(`Expected 16 expansion cards, got ${initial}`);
  await page.selectOption('#scenario','max');await page.selectOption('#rarity','UR');
  const ur=await page.locator('.card').count();if(ur!==4)throw new Error(`Expected 4 expansion UR cards, got ${ur}`);
  await page.fill('#search','빅토리아');if(await page.locator('.card').count()!==1)throw new Error('Search did not isolate Victoria');
  await page.locator('.card details').first().click();await page.waitForSelector('.peer');
  const overflow=await page.evaluate(()=>document.documentElement.scrollWidth>document.documentElement.clientWidth);if(overflow)throw new Error('Horizontal overflow at 390px');
  if(errors.length)throw new Error(errors.join('\n'));
  await fs.mkdir(path.join(root,'test-results'),{recursive:true});await page.screenshot({path:path.join(root,'test-results','mobile.png'),fullPage:true});
  console.log('Full-roster balance lab browser · 390×844 · filters, evidence details, overflow and console passed');
}finally{await browser.close();await new Promise(resolve=>server.close(resolve));}
