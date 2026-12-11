// Asks one model for one answer. Usage: node ask.mjs <deepseek|gpt> <prompt file> <answer file>
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const [who, prompt, answer] = process.argv.slice(2), infron = process.env.INFRON_TOOL, t0 = Date.now(), log = { who };
if (who === 'deepseek') {
  const r = spawnSync(process.execPath, [infron, 'chat', '--file', prompt, '--reasoning', process.env.LEVEL || 'high', '--max-tokens', '32000', '--json'], { encoding: 'utf8', timeout: 660000, maxBuffer: 1e8, windowsHide: true });
  log.status = r.status; log.note = (r.stderr || '').trim().slice(-400);
  try { const j = JSON.parse(r.stdout); fs.writeFileSync(answer, j.text || ''); Object.assign(log, { finish: j.finish, usage: j.usage, cost: j.cost, model: j.modelServed }); } catch { fs.writeFileSync(answer, ''); log.error = (r.stdout + r.stderr).slice(-600); }
} else {
  const empty = fs.mkdtempSync(path.join(os.tmpdir(), 'codex-empty-'));
  const r = spawnSync('codex', ['exec', '--skip-git-repo-check', '--sandbox', 'read-only', '-C', `"${empty}"`, '-o', `"${path.resolve(answer)}"`, '-'], { input: fs.readFileSync(prompt, 'utf8'), encoding: 'utf8', shell: true, timeout: 900000, maxBuffer: 1e8, windowsHide: true });
  const all = `${r.stdout || ''}${r.stderr || ''}`; fs.writeFileSync(`${answer}.log`, all);
  Object.assign(log, { status: r.status, model: /^model: (.*)$/m.exec(all)?.[1]?.trim(), reasoning: /^reasoning effort: (.*)$/m.exec(all)?.[1]?.trim(), commands: (all.match(/^exec$/gm) || []).length, tokens: /tokens used\s*\n?\s*([\d,]+)/.exec(all)?.[1] });
  if (r.status !== 0) log.error = all.slice(-600);
}
log.seconds = Math.round((Date.now() - t0) / 1000);
fs.writeFileSync(`${answer}.json`, JSON.stringify(log, null, 1)); console.log(path.basename(answer), JSON.stringify(log));
