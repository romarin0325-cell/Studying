// Builds the four prompts: shared head + spec + quoted code from the commit the bugs were in.
// Both models get exactly the same text. Usage: node make-prompts.mjs <folder with the old sources> <out folder>
import fs from 'node:fs';
import path from 'node:path';
const [src, out] = process.argv.slice(2), here = new URL('./', import.meta.url);
const lines = f => fs.readFileSync(path.join(src, f), 'utf8').replace(/\r/g, '').split('\n');
const quote = (file, ...ranges) => `### ${file}\n\`\`\`js\n${ranges.map(([a, b]) => lines(file).slice(a - 1, b).join('\n')).join('\n\n// …(생략)…\n\n')}\n\`\`\`\n`;
const head = fs.readFileSync(new URL('head.md', here), 'utf8');
const code = {
  1: () => quote('engine.js', [184, 186], [393, 462], [542, 549], [567, 592]),
  2: () => quote('engine.js', [207, 238], [245, 255], [277, 290], [412, 450], [686, 715], [746, 765]) + quote('arsenal.js', [36, 47], [105, 112], [337, 357]),
  3: () => quote('render.js', [104, 132], [207, 246], [612, 614]) + quote('app.js', [21, 31], [236, 266], [316, 317], [348, 348], [353, 353]),
  4: () => quote('engine.js', [276, 290], [698, 715], [746, 765]) + quote('arsenal.js', [36, 47], [105, 112], [328, 357])
};
fs.mkdirSync(out, { recursive: true });
for (const n of [1, 2, 3, 4]) {
  const text = `${head}\n${fs.readFileSync(new URL(`spec${n}.md`, here), 'utf8')}\n## 지금 코드 (발췌)\n\n${code[n]()}`;
  fs.writeFileSync(path.join(out, `task${n}.md`), text); console.log(n, text.length);
}
