import fs from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { build } from 'esbuild';

const root = fileURLToPath(new URL('../', import.meta.url));

export async function bundle(entry, options = {}) {
  const result = await build({
    absWorkingDir: root, entryPoints: [entry], bundle: true, format: 'iife',
    charset: 'utf8', write: false, ...options
  });
  return result.outputFiles[0].text.replaceAll('</script', '<\\/script');
}

export async function publish(name, text) {
  const file = new URL('../dist/' + name, import.meta.url);
  const normalize = value => value.replace(/\r\n/g, '\n');
  if (process.argv.includes('--check') || process.env.CI === 'true') {
    if (normalize(await fs.readFile(file, 'utf8')) !== normalize(text)) {
      throw new Error(name + ' is stale. Run npm run build --prefix shooter and commit the output.');
    }
  } else {
    await fs.writeFile(file, normalize(text));
  }
}
