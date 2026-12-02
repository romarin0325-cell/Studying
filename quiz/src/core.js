'use strict';

const QuizCore = (() => {
  const defaults = Object.freeze({ model: 'gemini-4-hydrogen', thinking: 'HIGH', rememberKey: false, fontSize: 'normal' });
  const labels = Object.freeze({ vocab: '단어 퀴즈', collocation: '숙어 퀴즈', grammar: '문법 퀴즈', listening: '리스닝', toeic: 'TOEIC 문제' });
  function shuffle(items, random = Math.random) {
    const out = [...items];
    for (let i = out.length - 1; i > 0; i--) {
      const j = Math.floor(random() * (i + 1));
      [out[i], out[j]] = [out[j], out[i]];
    }
    return out;
  }
  const banks = {};
  function buildBanks(data) {
    const words = [...new Map(data.vocab.map(word => [word.word, word])).values()];
    banks.vocab = words.map((v, index) => {
      const others = shuffle(words.filter(x => x.word !== v.word && x.word !== v.trap_word && x.meaning !== v.meaning && x.meaning !== v.trap_meaning));
      const options = [...new Set([v.meaning, v.trap_meaning, ...others.map(x => x.meaning)])].slice(0, 4);
      return { id: `vocab:${v.word}`, kind: 'vocab', question: v.word, options, answer: v.meaning, title: v.word, source: v, order: index };
    });
    banks.collocation = data.collocations.flatMap(item => (item.quizzes || [item]).map((q, i) => ({
      id: `collocation:${item.id}:${i}`, kind: 'collocation', question: q.question, options: q.options, answer: q.answer,
      desc: q.translation || '', title: item.expression, group: String(item.id), source: { ...item, ...q, selectedQuiz: q }
    })));
    banks.grammar = data.grammar.flatMap(lecture => lecture.quizzes.map((q, i) => ({
      id: `grammar:${lecture.id}:${i}`, kind: 'grammar', question: q.question, options: q.options, answer: q.answer,
      desc: (q.desc || '').replace(/\s*\(.*?\)/g, '').trim(), title: lecture.title, group: String(lecture.id), source: q
    })));
    banks.toeic = data.toeic.flatMap(set => set.questions.map((q, i) => ({
      id: `toeic:${set.id}:${i}`, kind: 'toeic', question: q.question, options: q.options, answer: q.answer,
      title: set.title, group: String(set.id), part: set.type, passage: set.passage || '', source: q
    })));
    banks.listening = data.listening.flatMap((set, si) => set.questions.map((q, qi) => ({
      id: `listening:${si}:${qi}`, kind: 'listening', question: q.questionText || '질문을 듣고 가장 적절한 응답을 고르세요.',
      options: q.options || ['(A)', '(B)', '(C)'], answer: (q.options || ['(A)', '(B)', '(C)'])[q.answer],
      title: set.setTitle, group: String(si), part: String(set.part), audioFile: set.audioFile, source: q,
      passage: set.passage || '', questionKo: q.questionTextKo || ''
    })));
    return banks;
  }
  function pool(kind, filter = 'all') {
    return (banks[kind] || []).filter(q => filter === 'all' || (kind === 'grammar' || kind === 'collocation' ? q.group === filter : q.part === filter));
  }
  const sequenceKey = (kind, filter, reverse) => `${kind}|${filter}|${kind === 'vocab' && reverse ? 'reverse' : 'forward'}`;
  function sequentialPool(state, kind, filter = 'all', reverse = false) {
    const questions = pool(kind, filter);
    const key = sequenceKey(kind, filter, reverse);
    let index = questions.findIndex(q => q.id === state.sequence?.[key]);
    // Old records have no cursor. Start with the first unattempted question in
    // the requested direction, then use a durable cursor for subsequent cycles.
    if (index < 0) index = questions.findIndex(q => !state.records[q.id] || kind === 'vocab' && !!state.records[q.id].reverse !== !!reverse);
    if (index < 0) index = 0;
    return { questions: questions.slice(index), key, filter, reverse: kind === 'vocab' && !!reverse };
  }
  function makeSequentialSession(state, kind, options = {}) {
    const scope = sequentialPool(state, kind, options.filter || 'all', options.reverse);
    const session = makeSession(kind, scope.questions, { ...options, random: false });
    session.sequence = { key: scope.key, filter: scope.filter, reverse: scope.reverse };
    return session;
  }
  function questionForReview(q, record) {
    return q.kind === 'vocab' && record?.reverse ? { ...q, reverse: true, question: q.source.meaning, answer: q.source.word } : q;
  }
  function makeSession(kind, questions, options = {}) {
    let selected = options.random === false ? [...questions] : shuffle(questions);
    if (options.count && options.count !== 'all') selected = selected.slice(0, Number(options.count));
    if (!selected.length) throw new Error('선택한 범위에 문제가 없습니다.');
    return {
      id: `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`, kind, title: options.title || labels[kind] || '오답 복습',
      startedAt: Date.now(), index: 0, complete: false,
      questions: selected.map(q => {
        if (q.kind === 'vocab' && (options.reverse ?? q.reverse)) {
          const { word, meaning, trap_word, trap_meaning } = q.source;
          const candidates = shuffle(banks.vocab.filter(x => x.question !== word && x.question !== trap_word && x.answer !== meaning));
          const distractors = [...new Set([...(trap_meaning !== meaning ? [trap_word] : []), ...candidates.map(x => x.question)])].slice(0, 3);
          return { ...q, question: meaning, answer: word, options: shuffle([word, ...distractors]), reverse: true };
        }
        if (q.kind === 'vocab' && q.reverse) q = banks.vocab.find(item => item.id === q.id);
        // Listening option letters are part of the recording and must never move.
        return { ...q, options: q.kind === 'listening' ? [...q.options] : shuffle(q.options) };
      }), answers: {}
    };
  }
  function recordAnswer(state, session, selected, now = Date.now()) {
    const q = session.questions[session.index];
    if (Object.hasOwn(session.answers, q.id)) return null;
    if (selected !== null && !q.options.includes(selected)) throw new Error('올바른 보기를 선택해 주세요.');
    const result = { selected, correct: selected === q.answer, at: now };
    session.answers[q.id] = result;
    const previous = state.records[q.id] || { attempts: 0, correctCount: 0 };
    state.records[q.id] = { attempts: previous.attempts + 1, correctCount: previous.correctCount + Number(result.correct), lastAt: now, selected, wrong: !result.correct, reverse: q.kind === 'vocab' && q.reverse === true };
    if (session.sequence) {
      const scope = pool(session.kind, session.sequence.filter);
      const remaining = session.questions.find(item => !Object.hasOwn(session.answers, item.id));
      const lastIndex = scope.findIndex(item => item.id === session.questions.at(-1).id);
      state.sequence ||= {};
      state.sequence[session.sequence.key] = remaining ? remaining.id : scope[(lastIndex + 1) % scope.length].id;
    }
    const day = new Date(now).toLocaleDateString('en-CA');
    const daily = state.daily[day] || { total: 0, correct: 0 };
    daily.total++;
    daily.correct += Number(result.correct);
    state.daily[day] = daily;
    return result;
  }
  function summary(session) {
    const results = Object.values(session.answers);
    return { total: session.questions.length, answered: results.length, correct: results.filter(x => x.correct).length, wrong: results.filter(x => !x.correct).length };
  }
  const all = () => Object.values(banks).flat();
  function validSession(session) {
    if (!session || !Array.isArray(session.questions) || !session.questions.length || session.questions.length > 3000) return false;
    const known = new Map(all().map(q => [q.id, q]));
    if (new Set(session.questions.map(q => q.id)).size !== session.questions.length) return false;
    const meanings = new Set(banks.vocab.map(q => q.answer));
    const words = new Set(banks.vocab.map(q => q.question));
    if (!session.questions.every(q => {
      const source = known.get(q.id);
      if (!source || !Array.isArray(q.options) || q.options.length !== 4 && q.options.length !== 3) return false;
      if (q.reverse && source.kind !== 'vocab') return false;
      if (new Set(q.options).size !== q.options.length) return false;
      if (source.kind === 'vocab') {
        if (!q.options.every(option => (q.reverse ? words : meanings).has(option))) return false;
      } else if (q.options.length !== source.options.length || !q.options.every(option => source.options.includes(option))) return false;
      if (source.kind === 'listening' && q.options.some((option, i) => option !== source.options[i])) return false;
      return q.question === (q.reverse ? source.answer : source.question) && q.answer === (q.reverse ? source.question : source.answer) && q.options.includes(q.answer) && q.kind === source.kind;
    })) return false;
    if (!Number.isInteger(session.index) || session.index < 0 || session.index >= session.questions.length || !session.answers || typeof session.answers !== 'object') return false;
    return Object.entries(session.answers).every(([id, answer]) => {
      const q = session.questions.find(q => q.id === id);
      return q && answer && (answer.selected === null || q.options.includes(answer.selected)) && answer.correct === (answer.selected === q.answer);
    });
  }
  function importState(value) {
    if (!value || value.format !== 'dreamweaver-quiz' || value.version !== 1 || !value.data || typeof value.data !== 'object') throw new Error('지원하는 QUIZ 기록 파일이 아닙니다.');
    const source = value.data;
    if (!source.records || typeof source.records !== 'object' || Array.isArray(source.records) || !source.daily || typeof source.daily !== 'object') throw new Error('기록 파일의 형식이 올바르지 않습니다.');
    const ids = new Set(all().map(q => q.id));
    const records = {};
    for (const [id, r] of Object.entries(source.records)) {
      if (!ids.has(id)) continue;
      if (!r || !Number.isSafeInteger(r.attempts) || r.attempts < 1 || !Number.isSafeInteger(r.correctCount) || r.correctCount < 0 || r.correctCount > r.attempts || typeof r.wrong !== 'boolean' || !Number.isFinite(r.lastAt)) throw new Error('문제 기록이 손상되었습니다.');
      const previousQuestion = source.session?.questions?.find(q => q.id === id);
      const previousAnswer = source.session?.answers?.[id];
      const reverse = typeof r.reverse === 'boolean' ? r.reverse : !!(previousQuestion?.reverse && previousAnswer?.at === r.lastAt);
      records[id] = { attempts: r.attempts, correctCount: r.correctCount, wrong: r.wrong, selected: typeof r.selected === 'string' ? r.selected : null, lastAt: r.lastAt, reverse: id.startsWith('vocab:') && reverse };
    }
    const daily = {};
    for (const [day, d] of Object.entries(source.daily)) {
      if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || !d || !Number.isSafeInteger(d.total) || !Number.isSafeInteger(d.correct) || d.correct < 0 || d.total < d.correct) throw new Error('날짜별 기록이 손상되었습니다.');
      daily[day] = { total: d.total, correct: d.correct };
    }
    const known = new Map(all().map(q => [q.id, q]));
    // Restore source-owned passages, explanations and references from Card,
    // keeping only the user's order, choices and progress from the backup.
    const session = validSession(source.session) ? {
      id: typeof source.session.id === 'string' ? source.session.id.slice(0, 100) : String(Date.now()),
      kind: Object.hasOwn(labels, source.session.kind) ? source.session.kind : 'review',
      title: String(source.session.title || '문제 풀기').slice(0, 300),
      startedAt: Number.isFinite(source.session.startedAt) ? source.session.startedAt : Date.now(),
      index: source.session.index,
      complete: source.session.complete === true && Object.keys(source.session.answers).length === source.session.questions.length,
      finishedAt: Number.isFinite(source.session.finishedAt) ? source.session.finishedAt : undefined,
      questions: source.session.questions.map(q => {
        const canonical = known.get(q.id);
        return { ...canonical, options: [...q.options], ...(q.reverse ? { reverse: true, question: canonical.answer, answer: canonical.question } : {}) };
      }),
      answers: Object.fromEntries(Object.entries(source.session.answers).map(([id, a]) => [id, { selected: a.selected, correct: a.correct, at: Number.isFinite(a.at) ? a.at : Date.now() }]))
    } : null;
    const sequence = {};
    if (source.sequence && typeof source.sequence === 'object' && !Array.isArray(source.sequence)) {
      for (const [key, id] of Object.entries(source.sequence)) {
        const [kind, filter, direction] = key.split('|');
        if (!['vocab', 'collocation', 'grammar'].includes(kind) || key !== sequenceKey(kind, filter, direction === 'reverse')) continue;
        if (pool(kind, filter).some(q => q.id === id)) sequence[key] = id;
      }
    }
    if (session && source.session.sequence) {
      const { key, filter, reverse } = source.session.sequence;
      const scope = pool(session.kind, filter);
      const start = scope.findIndex(q => q.id === session.questions[0].id);
      if (['vocab', 'collocation', 'grammar'].includes(session.kind) && typeof filter === 'string' && key === sequenceKey(session.kind, filter, reverse)
        && start >= 0 && session.questions.every((q, i) => scope[start + i]?.id === q.id && !!q.reverse === !!reverse)) {
        session.sequence = { key, filter, reverse: !!reverse };
      }
    }
    const readIds = new Set([...QUIZ_DATA.grammar.map(x => `grammar:${x.id}`), ...QUIZ_DATA.listening.map((_, i) => `listening:${i}`)]);
    return { records, daily, read: Array.isArray(source.read) ? [...new Set(source.read.filter(x => readIds.has(x)))] : [], session, sequence };
  }
  return { defaults, labels, shuffle, banks, buildBanks, pool, sequentialPool, makeSequentialSession, questionForReview, makeSession, recordAnswer, summary, all, validSession, importState };
})();
