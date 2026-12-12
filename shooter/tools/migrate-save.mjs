// node tools/migrate-save.mjs backup.json converted.json
import { readFile, writeFile } from 'node:fs/promises';
import { convertSave } from '../save.js';

const [, , input, output] = process.argv;
if (!input || !output) throw new Error('Usage: node tools/migrate-save.mjs backup.json converted.json');
const save = convertSave(JSON.parse(await readFile(input, 'utf8')));
await writeFile(output, JSON.stringify(save, null, 2) + '\n', { flag: 'wx', mode: 0o600 });
