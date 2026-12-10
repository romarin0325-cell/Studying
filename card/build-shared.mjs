import fs from 'node:fs/promises';
import path from 'node:path';

export const inline = code => `<script>${code.replace(/<\/script/gi, '<\\/script')}</script>`;

export async function readCardScripts(source, game) {
  const scripts = [...source.matchAll(/<script>([\s\S]*?)<\/script>/g)];
  if (scripts.length !== 2 || !scripts[0][1].includes('var scripts = [') || !scripts[1][1].includes('const RPG =')) {
    throw new Error('Card controller contract changed; review the shared loader.');
  }
  // Use the same ordered manifest as the original UI, including future datasets.
  const dependencies = [...scripts[0][1].matchAll(/\{\s*src:\s*'([^']+)'/g)].map(match => match[1]);
  if (!dependencies.length || dependencies.some(file => path.basename(file) !== file || !file.endsWith('.js'))) {
    throw new Error('Invalid shared game dependency list.');
  }
  const code = await Promise.all(dependencies.map(name => fs.readFile(path.join(game, name), 'utf8')));
  return { loader: scripts[0][0], controller: scripts[1][1], bundled: code.map(inline).join('\n'), count: dependencies.length };
}
