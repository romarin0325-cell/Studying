'use strict';

const QuizAI = (() => {
  const models = Object.freeze([
    { id: 'gemini-4-hydrogen', label: 'Gemini 4 Hydrogen' },
    { id: 'gemini-3.8-flash', label: 'Gemini 3.8 Flash' },
    { id: 'gemini-3.5-flash-lite', label: 'Gemini 3.5 Flash Lite' }
  ]);
  function payload(system, history, settings) {
    const thinking = ['LOW', 'MEDIUM', 'HIGH', 'XHIGH'].includes(settings.thinking) ? settings.thinking : 'HIGH';
    return {
      systemInstruction: { parts: [{ text: system }] },
      contents: history,
      generationConfig: { maxOutputTokens: 32768, thinkingConfig: { thinkingLevel: settings.model === 'gemini-4-hydrogen' ? thinking : thinking === 'XHIGH' ? 'HIGH' : thinking } }
    };
  }
  function contextFor(q, session) {
    if (q.kind === 'toeic') {
      const set = QUIZ_DATA.toeic.find(set => String(set.id) === q.group);
      const source = {
        setId: set.id, title: set.title, partLabel: set.type, passage: set.passage || '',
        explanationText: QUIZ_DATA.explanations[set.id] || '', questions: set.questions,
        shuffledOptions: set.questions.map((question, i) => session.questions.find(item => item.id === `toeic:${set.id}:${i}`)?.options || question.options),
        results: set.questions.flatMap((question, i) => {
          const result = session.answers[`toeic:${set.id}:${i}`];
          return result ? [{ id: question.id, userAnswer: result.selected || '건너뜀', isCorrect: result.correct }] : [];
        })
      };
      return { system: QUIZ_DATA.toeicInstruction, context: buildToeicContext(source) };
    }
    const result = session.answers[q.id];
    const common = `현재 문제: ${q.question}\n보기: ${q.options.join(' / ')}\n정답: ${q.answer}\n형아의 선택: ${result?.selected || '미응답'}\n`;
    if (q.kind === 'vocab' || q.kind === 'collocation') {
      return { system: cardTutoringPrompt({ ...q.source, wrongSelected: result && !result.correct ? result.selected : undefined }, q.kind), context: common };
    }
    const source = q.kind === 'grammar'
      ? QUIZ_DATA.grammar.find(x => String(x.id) === q.group)?.content || ''
      : JSON.stringify(QUIZ_DATA.listening[Number(q.group)]);
    return { system: QUIZ_DATA.persona + '\n현재 문제와 아래 원본 강의·해석을 우선 근거로 정답과 오답의 차이를 설명하세요. 없는 내용은 지어내지 마세요.', context: common + '\n[Card 원문]\n' + source };
  }
  async function request(key, system, history, settings, signal, timeoutMs = 120000) {
    if (!key.trim()) throw new Error('설정에서 Gemini API 키를 입력해 주세요.');
    if (!models.some(x => x.id === settings.model)) throw new Error('설정에서 지원하는 Gemini 모델을 선택해 주세요.');
    const controller = new AbortController();
    let timedOut = false;
    const cancel = () => controller.abort();
    if (signal?.aborted) controller.abort();
    else signal?.addEventListener('abort', cancel, { once: true });
    const timeout = setTimeout(() => { timedOut = true; controller.abort(); }, timeoutMs);
    try {
      const response = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(settings.model)}:generateContent`, {
        method: 'POST', headers: { 'Content-Type': 'application/json', 'x-goog-api-key': key.trim() },
        body: JSON.stringify(payload(system, history, settings)), signal: controller.signal
      });
      const result = await response.json().catch(() => ({}));
      if (!response.ok || result.error) {
        const status = result.error?.code || response.status;
        const advice = status === 429 ? '요청 한도나 사용량을 확인하고 잠시 뒤 다시 시도해 주세요.'
          : status === 401 || status === 403 ? 'API 키와 모델 사용 권한을 확인해 주세요.'
            : status === 404 ? '선택한 모델을 이 API 키로 사용할 수 있는지 확인해 주세요.' : 'API 키와 선택한 모델·추론 설정을 확인해 주세요.';
        throw new Error(`Gemini 요청 실패 (${status}). ${advice}`);
      }
      const candidate = result.candidates?.[0];
      const text = (candidate?.content?.parts || []).filter(part => !part.thought && typeof part.text === 'string').map(part => part.text).join('').trim();
      if (!text) throw new Error('Gemini가 설명을 반환하지 않았습니다. 잠시 뒤 다시 시도해 주세요.');
      if (candidate.finishReason && candidate.finishReason !== 'STOP') throw new Error(`Gemini 응답이 완료되지 않았습니다 (${candidate.finishReason}). 다시 시도해 주세요.`);
      return { text, content: { ...candidate.content, role: 'model' } };
    } catch (error) {
      if (timedOut) throw new Error('응답 시간이 초과되었습니다. 잠시 뒤 다시 시도해 주세요.');
      if (error.name === 'AbortError') throw error;
      if (error instanceof TypeError) throw new Error('Gemini에 연결할 수 없습니다. 인터넷 연결과 브라우저의 API 접근 허용 여부를 확인해 주세요.');
      throw error;
    } finally {
      clearTimeout(timeout);
      signal?.removeEventListener('abort', cancel);
    }
  }
  return { models, payload, contextFor, request };
})();
