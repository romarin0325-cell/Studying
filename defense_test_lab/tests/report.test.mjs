import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {findings} from '../src/verdicts.js';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
test('report conclusions are the generated findings of the committed evidence',async()=>{
  const report=await fs.readFile(path.join(root,'docs/BALANCE_REPORT.md'),'utf8');
  const evidence=JSON.parse(await fs.readFile(path.join(root,'docs/BALANCE_EVIDENCE.json'),'utf8'));
  assert.equal(evidence.source,'codex/defense-full-roster@125f36d');assert.equal(evidence.roster.total,58);
  const list=findings(evidence);assert.ok(list.length>0);
  for(const x of list)assert.ok(report.includes(`**${x.level} · ${x.title}** — ${x.body}`),x.title);
  assert.match(report,/실제 수치는 변경하지 않음/);
});
