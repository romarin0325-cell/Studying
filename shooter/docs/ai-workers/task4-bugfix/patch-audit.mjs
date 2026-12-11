// Usage: node patch-audit.mjs <box>. One old test hands a star worth 10 to a run whose time is already up and expects 0. The spec of task 2 says the opposite, so that line is replaced.
import fs from 'node:fs';
const f=`${process.argv[2]}/tests/audit.test.mjs`;
let s=fs.readFileSync(f,'utf8').replace(/\r\n/g,'\n');
const a="  const gain = () => { const before = g.score; g.brush(); g.cancels = [{ x: p.x, y: p.y, vx: 0, vy: 0, age: 1, value: 10, color: '#fff' }]; g.updatePickups(DT); return g.score - before; };\n";
const b="  const collect = () => { for (const s of g.cancels) Object.assign(s, { x: p.x, y: p.y, age: 1 }); g.updatePickups(DT); };\n  const gain = () => { const before = g.score; g.brush(); g.bullets = [{ x: 100, y: 100, color: '#fff' }]; cutBullets(g, 100, 100, 20); collect(); return g.score - before; };\n";
if(s.split(a).length!==2)throw new Error('x'); s=s.replace(a,()=>b).replace("import { startCard, waitForCard } from './helpers.mjs';","import { cutBullets } from '../arsenal.js';\nimport { startCard, waitForCard } from './helpers.mjs';"); fs.writeFileSync(f,s);
