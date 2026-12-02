import fs from 'node:fs/promises';
import path from 'node:path';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';

const root = path.dirname(fileURLToPath(import.meta.url));
const card = path.resolve(root, '../card/game');
const files = ['vocab_data.js', 'collocation_data.js', 'grammar_data.js', 'listening_data.js', 'toeic.js', 'toeic_explanations.js', 'api.js'];
const context = vm.createContext({ window: {} });
const hashes = {};
let api;
for (const file of files) {
  const source = await fs.readFile(path.join(card, file), 'utf8');
  hashes[file] = createHash('sha256').update(source).digest('hex');
  vm.runInContext(source, context, { filename: file });
  if (file === 'api.js') api = source;
}
const data = vm.runInContext('JSON.stringify({vocab:VOCAB_DATA,collocations:COLLOCATION_DATA,grammar:GRAMMAR_DATA,listening:LISTENING_DATA,toeic:TOEIC_DATA,explanations:TOEIC_EXPLANATIONS,persona:LUMI_PERSONA,lectureFormat:LECTURE_FORMAT,toeicInstruction:TOEIC_LUMI_SYSTEM_INSTRUCTION})', context);
// Keep Card's tutoring target rules and TOEIC context construction verbatim.
// Only the game-only random roleplay event is omitted from the study app.
const targetStart = api.indexOf('        let targetInfo = "";');
const targetEnd = api.indexOf('        // 2. [핵심]', targetStart);
if (targetStart < 0 || targetEnd < 0) throw new Error('Card tutoring prompt contract changed.');
const shared = `function cardTutoringPrompt(targetData,type) {\n${api.slice(targetStart, targetEnd)}\nreturn QUIZ_DATA.persona+'\\n\\n'+QUIZ_DATA.lectureFormat+'\\n\\n'+targetInfo;\n}\n`
  + ['truncateContextText', 'getQuestionChoices', 'buildToeicQuestionBlock', 'buildToeicContext'].map(name => vm.runInContext(`${name}.toString()`, context)).join('\n');
const read = file => fs.readFile(path.join(root, file), 'utf8');
const js = code => `<script>${code.replace(/<\/script/gi, '<\\/script')}</script>`;
let html = await read('src/index.html');
const css = await read('src/style.css');
const [awaitedCore, awaitedAPI, awaitedApp] = await Promise.all(['src/core.js', 'src/api.js', 'src/app.js'].map(read));
html = html.replace('{{STYLE}}', () => `<style>${css}</style>`);
html = html.replace('{{SCRIPTS}}', () => js(`const QUIZ_DATA=${data.replace(/</g, '\\u003c')};\nconst QUIZ_SOURCE_HASHES=${JSON.stringify(hashes)};`)
  + js(shared) + js(awaitedCore) + js(awaitedAPI) + js(awaitedApp));
if (/\{\{[A-Z_]+\}\}/.test(html)) throw new Error('Unresolved quiz build placeholder.');
await fs.mkdir(path.join(root, 'dist'), { recursive: true });
await fs.writeFile(path.join(root, 'dist/QUIZ.html'), html);
console.log(`QUIZ: ${(Buffer.byteLength(html) / 1024).toFixed(0)} KiB → quiz/dist/QUIZ.html`);
