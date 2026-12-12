import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';

// Both sets of measurements use the same rules but different targets and distances.
const rules = ['engine.js', 'arsenal.js', 'traits.js', 'danmaku.js', 'waves.js',
  'spells.js', 'spells-event.js', 'content.js', 'meta.js'];

export async function combatSources(...fixtures) {
  const entries = await Promise.all([...rules, ...fixtures].map(async file => {
    const code = await readFile(new URL('../' + file, import.meta.url), 'utf8');
    return [file, createHash('sha256').update(code.replace(/\r\n/g, '\n')).digest('hex')];
  }));
  return Object.fromEntries(entries);
}
export const labSources = () => combatSources('lab/measure.mjs', 'sim/dodge-bot.mjs');
