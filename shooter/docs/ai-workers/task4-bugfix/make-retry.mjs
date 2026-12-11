// Builds a retry prompt: the original prompt, the model's own answer, and what the grader saw.
import fs from 'node:fs';
const [prompt, answer, note, out] = process.argv.slice(2);
const said = fs.readFileSync(answer, 'utf8').trim();
fs.writeFileSync(out, `${fs.readFileSync(prompt, 'utf8')}\n\n## 다시 시킴\n\n${said ? `네가 앞서 낸 답은 아래와 같다.\n\n${said}\n\n` : ''}${fs.readFileSync(note, 'utf8').trim()}\n\n위의 **원래 코드**(발췌)를 기준으로 교체 블록을 처음부터 다시 모두 낸다. 출력 형식은 그대로다.\n`);
