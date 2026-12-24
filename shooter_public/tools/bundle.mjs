// One script out of src/ and base/, made by esbuild like the other games in this repository.
import { fileURLToPath } from 'node:url';
const root = fileURLToPath(new URL('../', import.meta.url)); // names in the output follow this folder, wherever the build is started from

export async function bundle(entry, options = {}) {
  const { build } = await import('esbuild');
  const result = await build({ absWorkingDir: root, entryPoints: [entry], bundle: true, format: 'iife', charset: 'utf8', target: ['es2022'], write: false, legalComments: 'none', ...options });
  return result.outputFiles[0].text.replaceAll('</script', '<\\/script');
}
