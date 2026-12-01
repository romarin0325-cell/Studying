import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
test('only the adapter crosses into the test game tree',async()=>{
  const files=[];async function walk(dir){for(const e of await fs.readdir(dir,{withFileTypes:true})){const p=path.join(dir,e.name);if(e.isDirectory())await walk(p);else if(/\.(?:js|mjs)$/.test(e.name))files.push(p);}}await walk(root);
  for(const file of files){const text=await fs.readFile(file,'utf8'),relative=path.relative(root,file).replaceAll('\\','/');if(relative==='src/test-game-adapter.js')continue;assert.doesNotMatch(text,/\.\.\/\.\.\/defense\//,relative+' bypasses adapter');}
});

test('outputs and storage names cannot collide with the release lab',async()=>{
  const files=['lab.html','scripts/build.mjs','src/app.js'];const text=(await Promise.all(files.map(f=>fs.readFile(path.join(root,f),'utf8')))).join('\n');
  assert.match(text,/StarGardenFullRosterBalanceLab/);assert.doesNotMatch(text,/defense\/dist\/StarGardenBalanceLab/);assert.doesNotMatch(text,/garden\.balance-drafts\.v1/);
});
