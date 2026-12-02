import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import vm from 'node:vm';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const html = await fs.readFile(path.join(root, 'dist/QUIZ.html'), 'utf8');
const scripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(x => x[1]);
const ctx = vm.createContext({ window: {}, setTimeout, clearTimeout, AbortController, console });
for (const script of scripts.slice(0, -1)) vm.runInContext(script, ctx);
vm.runInContext('QuizCore.buildBanks(QUIZ_DATA)', ctx);
const get = code => JSON.parse(vm.runInContext(`JSON.stringify(${code})`, ctx));

test('single HTML embeds the exact Card datasets and prompt constants', async () => {
  const source = vm.createContext({ window: {} });
  for (const file of ['vocab_data', 'collocation_data', 'grammar_data', 'listening_data', 'toeic', 'toeic_explanations', 'api']) {
    vm.runInContext(await fs.readFile(path.join(root, '../card/game', file + '.js'), 'utf8'), source);
  }
  const original = JSON.parse(vm.runInContext('JSON.stringify({vocab:VOCAB_DATA,collocations:COLLOCATION_DATA,grammar:GRAMMAR_DATA,listening:LISTENING_DATA,toeic:TOEIC_DATA,explanations:TOEIC_EXPLANATIONS,persona:LUMI_PERSONA,lectureFormat:LECTURE_FORMAT,toeicInstruction:TOEIC_LUMI_SYSTEM_INSTRUCTION})', source));
  assert.deepEqual(get('QUIZ_DATA'), original);
  assert.doesNotMatch(html, /<script\b[^>]*\bsrc=|<link\b[^>]*\b(?:href|rel)=/i);
  assert.doesNotMatch(html, /\{\{(?:STYLE|SCRIPTS)\}\}/);
  assert.equal(original.grammar.length, 35);
  assert.equal(original.toeic.length, 78);
  assert.equal(original.listening.length, 36);
  for (const bank of get('Object.values(QuizCore.banks)')) {
    assert.equal(new Set(bank.map(q => q.id)).size, bank.length);
    bank.forEach(q => assert.ok(q.options.includes(q.answer), q.id));
  }
});

test('one answer records once, wrong review clears only the solved question, resume survives JSON', () => {
  const result = get(`(() => {
    const state={records:{},daily:{},read:[],session:null};
    const s=QuizCore.makeSession('grammar',QuizCore.pool('grammar','1'),{count:2,random:false});
    state.session=s;
    const q=s.questions[0];
    QuizCore.recordAnswer(state,s,q.options.find(x=>x!==q.answer));
    QuizCore.recordAnswer(state,s,q.answer);
    const before={attempts:state.records[q.id].attempts,wrong:state.records[q.id].wrong};
    const restored=QuizCore.importState(JSON.parse(JSON.stringify({format:'dreamweaver-quiz',version:1,data:state})));
    const review=QuizCore.makeSession('review',[QuizCore.banks.grammar[0]],{random:false});
    QuizCore.recordAnswer(state,review,review.questions[0].answer);
    return {before,after:state.records[q.id],summary:QuizCore.summary(s),restored:restored.session.answers[q.id],valid:QuizCore.validSession(restored.session)};
  })()`);
  assert.deepEqual(result.before, { attempts: 1, wrong: true });
  assert.equal(result.after.wrong, false);
  assert.equal(result.after.attempts, 2);
  assert.equal(result.summary.answered, 1);
  assert.equal(result.valid, true);
  assert.equal(result.restored.correct, false);
});

test('listening letter order is preserved and part filtering excludes unrelated group numbers', () => {
  const result = get(`(() => {
    const questions=QuizCore.pool('listening','3');
    const session=QuizCore.makeSession('listening',questions);
    return {parts:[...new Set(questions.map(q=>q.part))],letters:QuizCore.makeSession('listening',[QuizCore.banks.listening[0]]).questions[0].options,valid:QuizCore.validSession(session)};
  })()`);
  assert.deepEqual(result.parts, ['3']);
  assert.deepEqual(result.letters, ['(A)', '(B)', '(C)']);
  assert.equal(result.valid, true);
});

test('reverse vocabulary uses English choices and retains canonical source for explanation', () => {
  const result = get(`QuizCore.makeSession('vocab',QuizCore.banks.vocab.slice(0,20),{reverse:true})`);
  for (const q of result.questions) {
    assert.equal(q.answer, q.source.word);
    assert.equal(q.question, q.source.meaning);
    assert.equal(q.options.length, 4);
    assert.equal(new Set(q.options).size, 4);
    assert.ok(q.options.includes(q.source.trap_word));
  }
});

for (const kind of ['vocab', 'collocation', 'grammar']) test(`${kind} sequential batches continue across reloads and repeat full cycles`, () => {
  const result = get(`(() => {
    let state={records:{},daily:{},read:[],session:null,sequence:{}};
    const expected=QuizCore.banks.${kind}.map(q=>q.id);
    const batches=[];
    for(let pass=0;pass<2;pass++) {
      const ids=[];
      while(ids.length<expected.length) {
        const s=QuizCore.makeSequentialSession(state,'${kind}',{count:10});
        state.session=s;
        ids.push(...s.questions.map(q=>q.id));
        for(let i=0;i<s.questions.length;i++){s.index=i;QuizCore.recordAnswer(state,s,s.questions[i].answer);}
        state=QuizCore.importState(JSON.parse(JSON.stringify({format:'dreamweaver-quiz',version:1,data:state})));
      }
      batches.push(ids);
    }
    return {expected,batches};
  })()`);
  result.batches.forEach(ids => assert.deepEqual(ids, result.expected));
});

test('sequential checkpoints keep unfinished questions and separate scopes and vocabulary directions', () => {
  const result = get(`(() => {
    let state={records:{},daily:{},read:[],session:null};
    const s=QuizCore.makeSequentialSession(state,'grammar',{filter:'1',count:5});
    state.session=s;
    s.index=2;QuizCore.recordAnswer(state,s,s.questions[2].answer);
    const before=QuizCore.makeSequentialSession(state,'grammar',{filter:'1',count:5}).questions[0].id;
    s.index=0;QuizCore.recordAnswer(state,s,s.questions[0].answer);
    state=QuizCore.importState(JSON.parse(JSON.stringify({format:'dreamweaver-quiz',version:1,data:state})));
    const after=QuizCore.makeSequentialSession(state,'grammar',{filter:'1',count:5}).questions[0].id;
    const other=QuizCore.makeSequentialSession(state,'grammar',{filter:'2',count:5}).questions[0].id;
    const forward=QuizCore.makeSequentialSession(state,'vocab',{count:5});
    forward.questions.forEach((q,i)=>{forward.index=i;QuizCore.recordAnswer(state,forward,q.answer);});
    const reverse=QuizCore.makeSequentialSession(state,'vocab',{count:5,reverse:true});
    reverse.questions.forEach((q,i)=>{reverse.index=i;QuizCore.recordAnswer(state,reverse,q.answer);});
    return {before,after,other,first:forward.questions[0].id,reverseFirst:reverse.questions[0].id,next:QuizCore.makeSequentialSession(state,'vocab',{count:5}).questions[0].id,expectedNext:QuizCore.banks.vocab[5].id,metadata:state.session.sequence};
  })()`);
  assert.equal(result.before, 'grammar:1:0');
  assert.equal(result.after, 'grammar:1:1');
  assert.equal(result.other, 'grammar:2:0');
  assert.equal(result.first, result.reverseFirst);
  assert.equal(result.next, result.expectedNext);
  assert.equal(result.metadata.filter, '1');
});

test('reverse vocabulary wrong answers retain direction in result retry, notebook and backups', () => {
  const result = get(`(() => {
    const state={records:{},daily:{},read:[],session:null};
    const s=QuizCore.makeSession('vocab',QuizCore.banks.vocab.slice(0,1),{reverse:true});
    state.session=s;
    QuizCore.recordAnswer(state,s,s.questions[0].options.find(x=>x!==s.questions[0].answer));
    const retry=QuizCore.makeSession('review',s.questions);
    const restored=QuizCore.importState(JSON.parse(JSON.stringify({format:'dreamweaver-quiz',version:1,data:state})));
    const notebook=QuizCore.makeSession('review',[QuizCore.questionForReview(QuizCore.banks.vocab[0],restored.records[s.questions[0].id])]);
    delete state.records[s.questions[0].id].reverse;
    const legacy=QuizCore.importState(JSON.parse(JSON.stringify({format:'dreamweaver-quiz',version:1,data:state})));
    return {original:s.questions[0],retry:retry.questions[0],notebook:notebook.questions[0],record:restored.records[s.questions[0].id],legacy:legacy.records[s.questions[0].id]};
  })()`);
  for (const q of [result.retry, result.notebook]) {
    assert.equal(q.reverse, true);
    assert.equal(q.question, result.original.question);
    assert.equal(q.answer, result.original.answer);
    assert.ok(q.options.every(option => /^[a-z -]+$/i.test(option)));
  }
  assert.equal(result.record.reverse, true);
  assert.equal(result.legacy.reverse, true);
});

test('reverse vocabulary excludes every distractor with the target meaning', () => {
  const result = get(`(() => {
    const s=QuizCore.makeSession('vocab',QuizCore.banks.vocab,{reverse:true});
    const meanings=Object.fromEntries(QuizCore.banks.vocab.map(q=>[q.question,q.answer]));
    return {ambiguous:s.questions.flatMap(q=>q.options.filter(option=>option!==q.answer&&meanings[option]===q.question)),properly:s.questions.find(q=>q.answer==='properly')};
  })()`);
  assert.deepEqual(result.ambiguous, []);
  assert.equal(result.properly.options.includes('appropriately'), false);
});

test('damaged imports fail without replacing existing state', () => {
  assert.throws(() => get('QuizCore.importState({format:"cardRpgSave",version:1,data:{}})'));
  assert.throws(() => get('QuizCore.importState({format:"dreamweaver-quiz",version:1,data:{records:{"grammar:1:0":{attempts:-1}},daily:{}}})'));
  assert.throws(() => get('QuizCore.importState({format:"dreamweaver-quiz",version:1,data:{records:{},daily:{"2026-12-02":{correct:10,total:1}}}})'));
});

test('restoring a session reconstructs source-owned text and rejects changed choice sets', () => {
  const result = get(`(() => {
    const s=QuizCore.makeSession('grammar',QuizCore.banks.grammar.slice(0,1));
    s.questions[0].source={lecture_id:999};
    s.questions[0].passage='forged passage';
    const backup={format:'dreamweaver-quiz',version:1,data:{records:{},daily:{},read:['grammar:1','unknown','grammar:1'],session:s}};
    const good=QuizCore.importState(backup);
    s.questions[0].options[0]='forged choice';
    return {restored:good.session.questions[0],read:good.read,rejected:QuizCore.importState(backup).session===null};
  })()`);
  assert.equal(result.restored.source.lecture_id, 1);
  assert.equal(result.restored.passage, undefined);
  assert.deepEqual(result.read, ['grammar:1']);
  assert.equal(result.rejected, true);
});

test('Hydrogen uses HIGH without legacy thinkingBudget; request keeps key out of URL and thought out of visible text', async () => {
  const requests = [];
  ctx.fetch = async (url, options) => {
    requests.push({ url, options });
    return { ok: true, json: async () => ({ candidates: [{ finishReason: 'STOP', content: { parts: [{ thought: true, text: 'private reasoning' }, { text: '루미의 설명', thoughtSignature: 'signature' }] } }] }) };
  };
  const result = await vm.runInContext('QuizAI.request("test-secret-key","system",[{role:"user",parts:[{text:"question"}]}],QuizCore.defaults)', ctx);
  assert.equal(result.text, '루미의 설명');
  assert.equal(result.content.parts[1].thoughtSignature, 'signature');
  assert.match(requests[0].url, /gemini-4-hydrogen:generateContent$/);
  assert.equal(requests[0].url.includes('test-secret'), false);
  assert.equal(requests[0].options.headers['x-goog-api-key'], 'test-secret-key');
  const body = JSON.parse(requests[0].options.body);
  assert.deepEqual(body.generationConfig.thinkingConfig, { thinkingLevel: 'HIGH' });
  assert.equal('thinkingBudget' in body.generationConfig.thinkingConfig, false);
  assert.equal('temperature' in body.generationConfig, false);
  assert.equal(body.systemInstruction.parts[0].text, 'system');
});

test('Gemini errors, empty output, cancellation and deadline stay recoverable', async () => {
  ctx.fetch = async () => ({ ok: false, status: 429, json: async () => ({ error: { code: 429, message: 'secret' } }) });
  await assert.rejects(vm.runInContext('QuizAI.request("key","",[],QuizCore.defaults)', ctx), /429/);
  ctx.fetch = async () => ({ ok: true, json: async () => ({ candidates: [] }) });
  await assert.rejects(vm.runInContext('QuizAI.request("key","",[],QuizCore.defaults)', ctx), /반환하지/);
  ctx.fetch = async (_url, { signal }) => new Promise((_resolve, reject) => {
    if (signal.aborted) return reject(Object.assign(new Error('aborted'), { name: 'AbortError' }));
    signal.addEventListener('abort', () => reject(Object.assign(new Error('aborted'), { name: 'AbortError' })));
  });
  await assert.rejects(vm.runInContext('QuizAI.request("key","",[],QuizCore.defaults,undefined,5)', ctx), /초과/);
  await assert.rejects(vm.runInContext('(() => { const c=new AbortController();c.abort();return QuizAI.request("key","",[],QuizCore.defaults,c.signal); })()', ctx), /aborted/);
});

test('TOEIC chat contains original passage, all choices, explanation and actual selected answer', () => {
  const result = get(`(() => {
    const questions=QuizCore.banks.toeic.filter(q=>q.group==='2');
    const s=QuizCore.makeSession('toeic',questions,{random:false});
    s.answers[s.questions[0].id]={selected:s.questions[0].options[0],correct:s.questions[0].options[0]===s.questions[0].answer};
    return {context:QuizAI.contextFor(s.questions[0],s),set:QUIZ_DATA.toeic[1],selected:s.questions[0].options[0]};
  })()`);
  assert.ok(result.context.context.includes(result.set.passage));
  assert.ok(result.context.context.includes(result.selected));
  for (const question of result.set.questions) {
    assert.ok(result.context.context.includes(question.question));
    question.options.forEach(option => assert.ok(result.context.context.includes(option)));
  }
  assert.equal(result.context.system, get('QUIZ_DATA.toeicInstruction'));
});

test('TOEIC AI context numbers choices exactly as displayed, including partial review sessions', () => {
  const result = get(`(() => {
    const s=QuizCore.makeSession('toeic',QuizCore.banks.toeic.filter(q=>q.group==='1'),{random:false});
    s.questions.forEach(q=>{const original=QUIZ_DATA.toeic[0].questions.find(x=>x.id===q.source.id);q.options=[...original.options].reverse();});
    const full=QuizAI.contextFor(s.questions[0],s).context;
    const partial={...s,questions:[s.questions[1]]};
    return {full,partial:QuizAI.contextFor(s.questions[1],partial).context,questions:s.questions};
  })()`);
  result.questions.forEach(q => q.options.forEach((option, i) => assert.ok(result.full.includes(`${i + 1}. ${option}`))));
  result.questions[1].options.forEach((option, i) => assert.ok(result.partial.includes(`${i + 1}. ${option}`)));
});
