import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
test('report records the two actionable comparisons and no tuning mutation',async()=>{
  const report=await fs.readFile(path.join(root,'docs/BALANCE_REPORT_2026-11-30.md'),'utf8');
  assert.match(report,/에인션트소울 평타/);assert.match(report,/마시멜로 평타/);assert.match(report,/실제 수치는 변경하지 않음/);
  const evidence=JSON.parse(await fs.readFile(path.join(root,'docs/BALANCE_EVIDENCE.json'),'utf8'));
  assert.equal(evidence.source,'codex/defense-full-roster@125f36d');assert.equal(evidence.roster.total,58);
});
