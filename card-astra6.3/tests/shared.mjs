// Exercise Card's complete flow suite against this distribution. The detail
// sheet gained a pin button, and the empty party action now opens formation.
import {readFile,writeFile,unlink} from 'node:fs/promises';
import assert from 'node:assert/strict';

const source=await readFile(new URL('../../card/tests/flows.mjs',import.meta.url),'utf8');
const original="assert.equal(await page.locator('#astra-depart').isEnabled(),false);";
assert.ok(source.includes(original));
const script=source.replaceAll('#modal-card button','#modal-card .modal-content>button')
  .replace(original,"assert.match(await page.locator('#astra-depart').innerText(), /편성/);");
const temp=new URL('./local-shared-'+process.pid+'.mjs',import.meta.url);
await writeFile(temp,script,{flag:'wx'});
try { await import(temp.href); }
finally { await unlink(temp); }
