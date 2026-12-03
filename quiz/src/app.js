'use strict';

const App = (() => {
  QuizCore.buildBanks(QUIZ_DATA);
  const $ = id => document.getElementById(id);
  const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
  const rich = text => esc(text).replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>');
  const DATA_KEY = 'dreamweaver.quiz.v1';
  const SETTINGS_KEY = 'dreamweaver.quiz.settings.v1';
  const API_KEY = 'dreamweaver.quiz.api-key.v1';
  const icons = { home: '⌂', vocab: 'Aa', collocation: '∞', grammar: '▤', listening: '♬', toeic: '✧', 'grammar-lecture': '▤', 'listening-lecture': '♬', review: '↺', records: '▥', settings: '☷' };
  const descriptions = { vocab: '단어 → 뜻 / 뜻 → 단어', collocation: '숙어·연어 빈칸 문제', grammar: '강의별 빈칸 문제', listening: 'Part 2 · 3 · 4', toeic: 'Part 5 · 6 · 7' };
  let storageWarning = false;
  const stored = key => { try { return JSON.parse(localStorage.getItem(key)); } catch { return null; } };
  let state = { records: {}, daily: {}, read: [], session: null, sequence: {} };
  const saved = stored(DATA_KEY);
  if (saved) { try { state = QuizCore.importState({ format: 'dreamweaver-quiz', version: 1, data: saved }); } catch { storageWarning = true; } }
  const rawSettings = stored(SETTINGS_KEY) || {};
  let settings = { ...QuizCore.defaults, ...rawSettings };
  delete settings.audioPath;
  if (!QuizAI.models.some(x => x.id === settings.model)) settings.model = QuizCore.defaults.model;
  if (!['LOW', 'MEDIUM', 'HIGH', 'XHIGH'].includes(settings.thinking)) settings.thinking = 'HIGH';
  let apiKey = settings.rememberKey ? stored(API_KEY) || '' : '';
  if (typeof apiKey !== 'string') apiKey = '';
  const setup = { count: '10', filter: 'all', set: 'all', random: true, reverse: false };
  let route = '';
  let selected = null;
  let search = '';
  let reviewFilter = 'all';
  let reviewQuery = '';
  let readerInfo = null;
  let readerFocus = null;
  let audioEl = null;
  let audioName = '';
  const assisted = new Set();
  let audioRate = 1;
  let toastTimer;
  let requestController = null;
  let activeChat = null;
  let chatFocus = null;
  let fullscreenPending = false;
  const chats = new Map();
  const picker = $('select-picker');
  const pickerOptions = $('select-picker-options');
  let pickerSelect = null;

  function syncPicker(select) {
    const trigger = $(`${select.id}-picker`);
    if (!trigger) return;
    const value = select.selectedOptions[0]?.label || '';
    trigger.firstElementChild.textContent = value;
    if (!trigger.hasAttribute('aria-labelledby')) trigger.setAttribute('aria-label', `${select.getAttribute('aria-label')} · ${value}`);
  }
  function installPickers(scope) {
    for (const select of scope.querySelectorAll('select')) {
      const label = select.labels[0];
      const title = label?.textContent || select.getAttribute('aria-label');
      const trigger = document.createElement('button');
      trigger.type = 'button';
      trigger.id = `${select.id}-picker`;
      trigger.className = 'picker-trigger';
      trigger.setAttribute('aria-haspopup', 'dialog');
      trigger.setAttribute('aria-controls', picker.id);
      trigger.setAttribute('aria-expanded', 'false');
      trigger.append(document.createElement('span'));
      if (label) {
        label.id = `${select.id}-label`;
        label.htmlFor = trigger.id;
        trigger.firstElementChild.id = `${select.id}-value`;
        trigger.setAttribute('aria-labelledby', `${label.id} ${trigger.firstElementChild.id}`);
      }
      select.insertAdjacentElement('afterend', trigger);
      select.hidden = true;
      syncPicker(select);
      trigger.addEventListener('click', () => openPicker(select, trigger, title));
    }
  }
  function openPicker(select, trigger, title) {
    pickerSelect = select;
    $('select-picker-title').textContent = title;
    const choices = Array.from(select.options, option => {
      const choice = document.createElement('button');
      choice.type = 'button';
      choice.className = 'picker-choice';
      choice.textContent = option.label;
      choice.disabled = option.disabled;
      choice.setAttribute('aria-pressed', String(option.selected));
      choice.addEventListener('click', () => closePicker(option.value));
      return choice;
    });
    pickerOptions.replaceChildren(...choices);
    const active = choices.find(choice => !choice.disabled && choice.getAttribute('aria-pressed') === 'true');
    const first = active || choices.find(choice => !choice.disabled);
    for (const choice of choices) choice.tabIndex = choice === first ? 0 : -1;
    trigger.setAttribute('aria-expanded', 'true');
    picker.showModal();
    pickerOptions.scrollTop = 0;
    if (first) focusPickerChoice(first);
  }
  function focusPickerChoice(choice) {
    const previous = pickerOptions.querySelector('[tabindex="0"]');
    if (previous) previous.tabIndex = -1;
    choice.tabIndex = 0;
    choice.focus({ preventScroll: true });
    choice.scrollIntoView({ block: 'nearest' });
  }
  function closePicker(value) {
    const select = pickerSelect;
    if (!select) return;
    pickerSelect = null;
    $(`${select.id}-picker`)?.setAttribute('aria-expanded', 'false');
    picker.close();
    if (select.isConnected && value !== undefined && value !== select.value) {
      select.value = value;
      select.dispatchEvent(new Event('change', { bubbles: true }));
    }
    $(`${select.id}-picker`)?.focus({ preventScroll: true });
  }

  $('select-picker-close').addEventListener('click', () => closePicker());
  picker.addEventListener('cancel', event => { event.preventDefault(); closePicker(); });
  picker.addEventListener('click', event => {
    if (event.target !== picker) return;
    const bounds = picker.getBoundingClientRect();
    if (event.clientX < bounds.left || event.clientX > bounds.right || event.clientY < bounds.top || event.clientY > bounds.bottom) closePicker();
  });
  pickerOptions.addEventListener('keydown', event => {
    if (!['ArrowDown', 'ArrowUp', 'Home', 'End'].includes(event.key)) return;
    const choices = [...pickerOptions.querySelectorAll('button:not(:disabled)')];
    const index = choices.indexOf(document.activeElement);
    if (index < 0) return;
    event.preventDefault();
    let next = index;
    if (event.key === 'Home') next = 0;
    if (event.key === 'End') next = choices.length - 1;
    if (event.key === 'ArrowDown') next = (index + 1) % choices.length;
    if (event.key === 'ArrowUp') next = (index + choices.length - 1) % choices.length;
    focusPickerChoice(choices[next]);
  });

  function toast(message) {
    $('toast').textContent = message;
    $('toast').classList.add('visible');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => $('toast').classList.remove('visible'), 4200);
  }
  function write(key, value) {
    try { localStorage.setItem(key, JSON.stringify(value)); return true; }
    catch { toast('브라우저에 기록을 저장할 수 없습니다. 설정에서 기록 파일을 내보내 주세요.'); return false; }
  }
  const fullscreenElement = () => document.fullscreenElement || document.webkitFullscreenElement;
  function syncFullscreen() {
    const button = $('quiz-fullscreen');
    const root = document.documentElement;
    const active = !!fullscreenElement();
    const supported = typeof root.requestFullscreen === 'function' && document.fullscreenEnabled !== false
      || typeof root.webkitRequestFullscreen === 'function' && document.webkitFullscreenEnabled !== false;
    button.hidden = !supported && !active;
    button.disabled = fullscreenPending;
    const label = active ? '전체 화면 종료' : '전체 화면';
    button.setAttribute('aria-pressed', String(active));
    button.setAttribute('aria-label', label);
    button.title = label;
    button.querySelector('path').setAttribute('d', active
      ? 'M3 9h6V3m6 0v6h6M3 15h6v6m6 0v-6h6'
      : 'M9 3H3v6m12-6h6v6M3 15v6h6m6 0h6v-6');
  }
  async function toggleFullscreen() {
    if (fullscreenPending) return;
    fullscreenPending = true;
    syncFullscreen();
    try {
      if (fullscreenElement()) {
        const exit = document.exitFullscreen || document.webkitExitFullscreen;
        await exit.call(document);
      } else {
        const root = document.documentElement;
        if (typeof root.requestFullscreen === 'function' && document.fullscreenEnabled !== false) {
          try { await root.requestFullscreen({ navigationUI: 'hide' }); }
          catch { await root.requestFullscreen(); }
        } else if (typeof root.webkitRequestFullscreen === 'function' && document.webkitFullscreenEnabled !== false) {
          await root.webkitRequestFullscreen();
        }
      }
    } catch {
      toast('전체 화면으로 전환하지 못했어요. 다시 시도해 주세요.');
    } finally {
      fullscreenPending = false;
      syncFullscreen();
      updateViewport();
    }
  }
  const save = () => write(DATA_KEY, state);
  const wrongQuestions = () => QuizCore.all().filter(q => state.records[q.id]?.wrong).map(q => QuizCore.questionForReview(q, state.records[q.id]));
  const today = () => state.daily[new Date().toLocaleDateString('en-CA')] || { total: 0, correct: 0 };
  const button = (action, text, cls = 'secondary', attrs = '') => `<button class="${cls}" data-action="${action}" ${attrs}>${text}</button>`;
  const heading = (title, note, eyebrow = '', actions = '') => `<div class="page-heading"><div><h1>${title}</h1>${note ? `<p>${note}</p>` : ''}</div>${actions}</div>`;
  const empty = (title, note, action = '') => `<div class="empty"><span class="empty-symbol">✧</span><h2>${title}</h2><p>${note}</p>${action}</div>`;
  const routeButton = (r, text, cls = 'quiet') => `<button class="${cls}" data-route="${r}">${text}</button>`;
  const counts = kind => kind === 'listening' ? `${QUIZ_DATA.listening.length}세트 · ${QuizCore.banks.listening.length}문항` : kind === 'toeic' ? `${QUIZ_DATA.toeic.length}세트 · ${QuizCore.banks.toeic.length}문항` : kind === 'vocab' ? `${QuizCore.banks.vocab.length}개 단어` : kind === 'grammar' ? `${QUIZ_DATA.grammar.length}개 강의 · ${QuizCore.banks.grammar.length}문항` : `${QUIZ_DATA.collocations.length}개 표현 · ${QuizCore.banks.collocation.length}문항`;
  function go(next) {
    if (location.hash.slice(1) === next) render();
    else location.hash = next;
  }
  function navigation() {
    const nav = (key, label, extra = '') => `<button class="nav-link" data-route="${key}" ${route === key || route === 'session' && state.session?.kind === key ? 'aria-current="page"' : ''}><span>${icons[key]}</span><span>${label}</span>${extra}</button>`;
    $('navigation').innerHTML = nav('home', '배움의 기록실') + '<span class="nav-label">문제 풀기</span>'
      + Object.entries(QuizCore.labels).map(([key, label]) => nav(key, label)).join('')
      + '<span class="nav-label">강의와 기록</span>' + nav('grammar-lecture', '문법 강의') + nav('listening-lecture', '듣기 강의')
      + nav('review', '오답 노트', `<span class="badge">${wrongQuestions().length}</span>`) + nav('records', '학습 기록')
      + '<span class="nav-label">환경</span>' + nav('settings', '설정');
    document.querySelectorAll('.mobile-nav [data-route]').forEach(btn => {
      const key = btn.dataset.route;
      const current = key === route || key === 'practice' && (Object.hasOwn(QuizCore.labels, route) || route === 'session' || route === 'result') || key === 'grammar-lecture' && route === 'listening-lecture' || key === 'review' && route === 'records';
      if (current) btn.setAttribute('aria-current', 'page'); else btn.removeAttribute('aria-current');
    });
  }
  function practiceCards() {
    return `<div class="practice-grid">${Object.entries(QuizCore.labels).map(([kind, label]) => `<button class="practice-card ${kind}" data-route="${kind}"><span class="card-symbol">${icons[kind]}</span><h3>${label}</h3><p>${descriptions[kind]}</p><span class="card-meta">${counts(kind)}</span></button>`).join('')}</div>`;
  }
  function home(practiceOnly = false) {
    const t = today();
    const s = state.session;
    return heading(practiceOnly ? '문제 풀기' : '배움의 기록실', '')
      + (s && !s.complete ? `<div class="resume"><div><strong>${esc(s.title)}</strong><p>${QuizCore.summary(s).answered} / ${s.questions.length}문항 완료</p></div>${routeButton('session', '이어서 풀기', 'secondary')}</div>` : '')
      + (!practiceOnly ? `<div class="button-row home-actions">${button('quick-start', '문법 10문제 풀기', 'primary')}${routeButton('review', '오답 복습', 'secondary')}</div><div class="stats-row"><div class="stat"><span>오늘 푼 문제</span><strong>${t.total}<small>문항</small></strong></div><div class="stat"><span>오늘의 정답률</span><strong>${t.total ? Math.round(t.correct / t.total * 100) : '—'}<small>%</small></strong></div><div class="stat"><span>다시 볼 오답</span><strong>${wrongQuestions().length}<small>문항</small></strong></div></div><div class="section-title"><h2>문제 풀기</h2></div>` : '')
      + practiceCards()
      + `<div class="section-title"><h2>강의와 기록</h2></div><div class="button-row">${routeButton('grammar-lecture', '문법 강의', 'secondary')}${routeButton('listening-lecture', '듣기 강의', 'secondary')}${routeButton('records', '학습 기록', 'secondary')}</div>`;
  }
  function filteredSets(kind) {
    return kind === 'toeic' ? QUIZ_DATA.toeic.filter(set => setup.filter === 'all' || set.type === setup.filter)
      .map(set => ({ value: String(set.id), title: set.title, questions: set.questions }))
      : QUIZ_DATA.listening.map((set, i) => ({ ...set, value: String(i), title: set.setTitle })).filter(set => setup.filter === 'all' || String(set.part) === setup.filter);
  }
  function setupView(kind) {
    const setMode = ['toeic', 'listening'].includes(kind);
    const filterOptions = kind === 'grammar' ? QUIZ_DATA.grammar.map(x => [String(x.id), `${x.id}강 · ${x.title}`])
      : kind === 'toeic' ? [['part5', 'Part 5 · 단문 공란'], ['part6', 'Part 6 · 장문 공란'], ['part7', 'Part 7 · 독해']]
        : kind === 'listening' ? [['2', 'Part 2 · 질의응답'], ['3', 'Part 3 · 대화'], ['4', 'Part 4 · 담화']] : [];
    const pool = QuizCore.pool(kind, setup.filter);
    const remaining = !setMode && !setup.random ? QuizCore.sequentialPool(state, kind, setup.filter, setup.reverse).questions : pool;
    const filtered = setMode ? filteredSets(kind) : [];
    const records = Object.entries(state.records).filter(([id]) => id.startsWith(kind + ':'));
    return heading(QuizCore.labels[kind], descriptions[kind], 'CHOOSE YOUR PRACTICE', routeButton('home', '기록실', 'quiet'))
      + `<div class="setup-layout"><section class="panel"><h2>연습 준비</h2>${filterOptions.length ? `<div class="field"><label for="practice-filter">학습 범위</label><select id="practice-filter"><option value="all">전체 ${kind === 'grammar' ? '문법 강의' : '파트'}</option>${filterOptions.map(([value, text]) => `<option value="${value}" ${setup.filter === value ? 'selected' : ''}>${esc(text)}</option>`).join('')}</select></div>` : ''}
      ${setMode ? `<div class="field"><label for="practice-set">문제 세트</label><select id="practice-set"><option value="all">${setup.random ? '미학습 세트 우선 · 랜덤 선택' : '미학습 세트 우선 · 순서대로'}</option>${filtered.map(s => `<option value="${s.value}" ${setup.set === s.value ? 'selected' : ''}>${esc(s.title)}${/\d+\s*문항/.test(s.title) ? '' : ` · ${s.questions.length}문항`}</option>`).join('')}</select></div>`
        : `<div class="field"><span class="field-label">한 번에 풀 문제</span><div class="segmented" role="group" aria-label="문항 수">${['5', '10', '20', '50', 'all'].map(count => button('set-count', count === 'all' ? '전체' : `${count}문제`, '', `data-value="${count}" aria-pressed="${setup.count === count}"`)).join('')}</div></div>`}
      <div class="field"><span class="field-label">출제 순서</span><div class="segmented" role="group" aria-label="출제 순서">${button('set-order', '랜덤', '', `data-value="random" aria-pressed="${setup.random}"`)}${button('set-order', '순서대로', '', `data-value="ordered" aria-pressed="${!setup.random}"`)}</div></div>
      ${kind === 'vocab' ? `<div class="field"><span class="field-label">문제 방향</span><div class="segmented" role="group" aria-label="문제 방향">${button('set-direction', '단어 → 뜻', '', `data-value="forward" aria-pressed="${!setup.reverse}"`)}${button('set-direction', '뜻 → 단어', '', `data-value="reverse" aria-pressed="${setup.reverse}"`)}</div></div>` : ''}
      <p class="setup-note">${kind === 'listening' ? '음원 MP3를 HTML과 같은 폴더에 두세요.' : !setup.random && !setMode ? '이전 풀이의 다음 문제부터 시작합니다.' : ''}</p>
      <div class="setup-total"><span>선택한 범위${!setMode && !setup.random ? ` · 이번 회차 남은 ${remaining.length}문항` : ''}</span><strong>${setMode ? `${filtered.length}세트` : `${pool.length}문항`}</strong></div>${button('start-practice', setMode ? '선택한 세트 풀기' : `${setup.count === 'all' ? remaining.length : Math.min(Number(setup.count), remaining.length)}문제 시작하기`, 'primary full')}</section>
      <aside class="panel tip-panel"><h2>학습 기록</h2><div class="mini-stat"><span>풀어 본 문제</span><b>${records.length}문항</b></div><div class="mini-stat"><span>남아 있는 오답</span><b>${records.filter(([, r]) => r.wrong).length}문항</b></div>${kind === 'grammar' ? routeButton('grammar-lecture', '문법 강의 살펴보기') : kind === 'listening' ? routeButton('listening-lecture', '듣기 강의 살펴보기') : ''}</aside></div>`;
  }
  function startPractice() {
    const kind = route;
    let questions;
    if (kind === 'toeic' || kind === 'listening') {
      const sets = filteredSets(kind);
      let set = sets.find(x => x.value === setup.set);
      if (!set) {
        const unfinished = sets.filter(s => QuizCore.banks[kind].filter(q => q.group === s.value).some(q => !state.records[q.id]));
        const choices = unfinished.length ? unfinished : sets;
        set = setup.random ? QuizCore.shuffle(choices)[0] : choices[0];
      }
      questions = QuizCore.banks[kind].filter(q => q.group === set.value);
      launch(kind, questions, { random: false, title: set.title });
    } else launch(kind, QuizCore.pool(kind, setup.filter), { count: setup.count, random: setup.random, reverse: kind === 'vocab' && setup.reverse, sequential: !setup.random, filter: setup.filter });
  }
  function launch(kind, questions, options = {}) {
    if (state.session && !state.session.complete && Object.keys(state.session.answers).length && !confirm('풀던 연습 대신 새 연습을 시작할까요? 지금까지 채점한 학습·오답 기록은 유지됩니다.')) return;
    state.session = options.sequential ? QuizCore.makeSequentialSession(state, kind, options) : QuizCore.makeSession(kind, questions, options);
    selected = null;
    save();
    go('session');
  }
  function lectureView() {
    const listening = route === 'listening-lecture';
    const all = listening ? QUIZ_DATA.listening.map((x, i) => ({ ...x, id: i, title: x.setTitle, subtitle: `Part ${x.part} · ${x.passage ? '스크립트 · 해석 · 문제' : '원본 음원 학습'}`, searchText: x.passage || '' }))
      : QUIZ_DATA.grammar.map(x => ({ ...x, subtitle: `${x.quizzes.length}개 연결 문제`, searchText: x.title }));
    const items = all.filter(x => (x.title + ' ' + x.searchText).toLowerCase().includes(search.toLowerCase()));
    return heading(listening ? '듣기 강의' : '문법 강의', '', 'THE CLASSROOM')
      + `<div class="library-tabs">${['grammar-lecture', 'listening-lecture'].map(r => `<button data-route="${r}" ${route === r ? 'aria-current="page"' : ''}>${r === 'grammar-lecture' ? '문법 강의' : '듣기 강의'}</button>`).join('')}</div><div class="toolbar"><input id="lecture-search" type="search" value="${esc(search)}" placeholder="${listening ? '세트 이름 또는 스크립트 검색' : '강의 제목이나 문법 개념 검색'}" aria-label="강의 검색"><small>${items.length}개 강의</small></div>`
      + (items.length ? `<div class="lecture-grid">${items.map(x => `<button class="lecture-card" data-action="read-lecture" data-id="${x.id}" data-kind="${listening ? 'listening' : 'grammar'}"><span class="lecture-number">${String(x.id + (listening ? 1 : 0)).padStart(2, '0')}</span><span><strong>${esc(x.title)}</strong><small>${esc(x.subtitle)}</small></span>${state.read.includes(`${listening ? 'listening' : 'grammar'}:${x.id}`) ? '<span class="read-mark">읽음 ✓</span>' : ''}</button>`).join('')}</div>` : empty('검색 결과가 없어요.', '다른 단어나 강의 제목으로 찾아보세요.'));
  }
  function listeningExplanation(set) {
    return (set.passage ? `<section class="reader-section"><h3>English Script</h3><div class="prose">${esc(set.passage)}</div></section><section class="reader-section"><h3>지문 해석</h3><div class="prose translation">${esc(set.passageKo)}</div></section>` : '')
      + set.questions.map((q, i) => `<div class="reader-q"><p>${i + 1}. ${esc(q.questionText || '질문을 듣고 가장 적절한 응답을 고르세요.')}</p>${q.questionTextKo ? `<p class="muted">${esc(q.questionTextKo)}</p>` : ''}${(q.options || []).map((opt, oi) => `<p class="${oi === q.answer ? 'answer-key' : 'muted'}">${String.fromCharCode(65 + oi)}. ${esc(opt)}${q.optionsKo?.[oi] ? `<br><small>${esc(q.optionsKo[oi])}</small>` : ''}${oi === q.answer ? ' ✓ 정답' : ''}</p>`).join('')}${!q.options ? `<p class="answer-key">정답: (${String.fromCharCode(65 + q.answer)})</p>` : ''}</div>`).join('');
  }
  function openReader(kind, id) {
    readerFocus = document.activeElement;
    readerInfo = { kind, id };
    if (kind === 'grammar') {
      const l = QUIZ_DATA.grammar.find(x => String(x.id) === String(id));
      $('reader-title').textContent = `${l.id}강. ${l.title}`;
      $('reader-body').innerHTML = `<div class="prose">${rich(l.content)}</div>`;
    } else if (kind === 'listening') {
      const set = QUIZ_DATA.listening[Number(id)];
      $('reader-title').textContent = `${set.setTitle} · Part ${set.part}`;
      $('reader-body').innerHTML = audioMarkup({ audioFile: set.audioFile, group: String(id) }, true) + listeningExplanation(set);
    } else {
      const set = QUIZ_DATA.toeic.find(x => String(x.id) === String(id));
      $('reader-title').textContent = set.title;
      $('reader-body').innerHTML = `<div class="prose">${rich(QUIZ_DATA.explanations[set.id] || '해설 데이터가 없습니다.')}</div>`;
    }
    $('reader-actions').innerHTML = kind === 'toeic' ? button('close-reader', '닫기', 'secondary')
      : button('mark-read', '읽음 표시', 'secondary') + button('practice-lecture', '연결된 문제 풀기', 'primary');
    installPickers($('reader-body'));
    $('reader').showModal();
    $('reader').scrollTop = 0;
    if (kind === 'listening') mountAudio(QUIZ_DATA.listening[Number(id)].audioFile, $('reader-body'));
  }
  function currentQuestion() { return state.session?.questions[state.session.index]; }
  function audioMarkup(q, inReader = false) {
    const rateId = inReader ? 'reader-audio-rate' : 'audio-rate';
    return `<div class="audio-panel"><div class="audio-heading"><span>♬ 원본 음원</span><span>${esc(q.audioFile)}</span></div><div class="audio-mount"></div><p class="audio-status" role="status"></p><div class="audio-links"><label for="${rateId}">재생 속도</label><select id="${rateId}" class="audio-rate">${[.75, 1, 1.25, 1.5].map(n => `<option value="${n}" ${audioRate === n ? 'selected' : ''}>${n}×</option>`).join('')}</select></div>${!inReader && QUIZ_DATA.listening[Number(q.group)]?.passage ? button('assist-listening', '스크립트로 연습하기', 'quiet small-btn') : ''}</div>`;
  }
  function mountAudio(filename, parent = $('content')) {
    const mount = parent.querySelector('.audio-mount');
    if (!mount) return;
    if (!audioEl || audioName !== filename) {
      audioEl?.pause();
      audioEl = new Audio(filename);
      audioName = filename;
      audioEl.controls = true;
      audioEl.preload = 'metadata';
      audioEl.setAttribute('aria-label', filename + ' 재생');
      audioEl.playbackRate = audioRate;
      const element = audioEl;
      audioEl.addEventListener('loadedmetadata', () => { if (audioEl === element) audioStatus(''); });
      audioEl.addEventListener('error', () => { if (audioEl === element) audioStatus('음원을 열 수 없습니다. HTML과 같은 폴더에 원본 MP3가 있는지, 파일명이 일치하는지 확인해 주세요.'); });
    }
    mount.appendChild(audioEl);
    if (audioEl.readyState >= 1) audioStatus('');
  }
  function audioStatus(text) { document.querySelectorAll('.audio-status').forEach(el => { el.textContent = text; }); }
  function sessionView() {
    const s = state.session;
    if (!s) return home();
    const q = currentQuestion();
    const answer = s.answers[q.id];
    const summary = QuizCore.summary(s);
    const showPassage = q.kind === 'toeic' && q.passage || q.kind === 'listening' && assisted.has(q.id) && q.passage;
    const feedback = answer ? `<div class="feedback ${answer.correct ? '' : 'wrong'}" role="status"><h3>${answer.correct ? '✓ 정답' : answer.selected === null ? '↺ 건너뜀' : '오답'}</h3><p>정답: <strong>${esc(q.answer)}</strong></p>${q.kind === 'vocab' ? `<p class="muted">${esc(q.source.word)} · ${esc(q.source.meaning)}<br>헷갈리는 단어: ${esc(q.source.trap_word)} · ${esc(q.source.trap_meaning)}</p>` : q.kind === 'collocation' ? `<p>${esc(q.title)} · ${esc(q.source.meaning)}</p>${q.desc ? `<p class="muted">${esc(q.desc)}</p>` : ''}` : q.kind === 'listening' && q.questionKo ? `<p class="muted">${esc(q.questionKo)}</p>` : ''}<div class="button-row">${q.kind === 'grammar' ? button('related-lecture', '관련 문법 강의', 'secondary small-btn') : q.kind === 'toeic' ? button('toeic-explanation', 'Card 원본 해설', 'secondary small-btn') : q.kind === 'listening' ? button('listening-explanation', '스크립트·해석', 'secondary small-btn') : ''}${button('ask-lumi', q.kind === 'toeic' ? '루미에게 질문' : '루미 해설·질문', 'secondary small-btn')}</div></div>` : '';
    return `<div class="session-top"><div><h1>${esc(QuizCore.labels[q.kind])}</h1></div><span class="session-count">${s.index + 1} / ${s.questions.length}</span>${routeButton('home', s.complete ? '기록실' : '저장하고 나가기', 'quiet')}</div><div class="progress" aria-label="채점 진행률 ${Math.round(summary.answered / summary.total * 100)}%"><span style="width:${summary.answered / summary.total * 100}%"></span></div>
      <div class="question-layout ${showPassage ? 'has-passage' : ''}">${showPassage ? `<details class="passage-panel" open><summary>${q.kind === 'toeic' ? '지문 · 문제와 함께 읽기' : '스크립트 연습'}</summary><div class="prose">${esc(q.passage)}</div></details>` : ''}<section class="question-panel panel">${q.kind === 'listening' ? audioMarkup(q) : ''}<div class="question-meta"><span class="badge">${q.kind === 'toeic' ? q.part.replace('part', 'PART ') : q.kind === 'listening' ? `PART ${q.part}` : q.kind === 'vocab' ? (q.reverse ? '뜻 → 단어' : '단어 → 뜻') : q.kind === 'grammar' ? `${q.source.lecture_id}강` : '문장 빈칸'}</span><span>${esc(q.kind === 'vocab' ? '가장 알맞은 ' + (q.reverse ? '단어' : '뜻') + '을 고르세요.' : q.kind === 'collocation' ? '빈칸에 알맞은 표현을 고르세요.' : q.title)}</span></div>
      ${assisted.has(q.id) ? '<p class="settings-note">스크립트를 보며 연습 중입니다.</p>' : ''}<h2 class="question-text ${q.kind === 'vocab' && !q.reverse ? 'word' : ''}">${esc(q.question)}</h2>${q.kind === 'grammar' && q.desc ? `<p class="question-desc">${esc(q.desc)}</p>` : ''}
      <div class="options" role="group" aria-label="정답 선택">${q.options.map((opt, i) => `<button class="option ${answer ? opt === q.answer ? 'correct' : opt === answer.selected ? 'incorrect' : '' : selected === opt ? 'selected' : ''}" data-action="select-answer" data-index="${i}" aria-pressed="${answer ? answer.selected === opt : selected === opt}" ${answer ? 'disabled' : ''}><span>${String.fromCharCode(65 + i)}</span><span>${esc(opt)}</span>${answer ? opt === q.answer ? '<em>정답 ✓</em>' : opt === answer.selected ? '<em>내 선택</em>' : '' : ''}</button>`).join('')}</div>${feedback}
      <div class="session-actions">${answer ? button('previous-question', '이전 문제', 'quiet', s.index === 0 ? 'disabled' : '') : button('skip-question', '건너뛰기', 'quiet')}${answer ? button('next-question', summary.answered === summary.total && s.index === summary.total - 1 ? '결과 보기' : s.index === summary.total - 1 ? '남은 문제 풀기' : '다음 문제', 'primary') : button('check-answer', '정답 확인', 'primary', `id="check-answer" ${selected === null ? 'disabled' : ''}`)}</div><p class="keyboard-hint">숫자 1–4로 선택 · Enter로 정답 확인 / 다음 문제</p></section></div>
      <div class="question-map" aria-label="문제 이동">${s.questions.map((item, i) => `<button data-action="jump-question" data-index="${i}" aria-label="${i + 1}번 ${s.answers[item.id] ? s.answers[item.id].correct ? '정답' : '오답' : '미응답'}" class="${s.answers[item.id] ? s.answers[item.id].correct ? 'done' : 'wrong' : ''}" ${i === s.index ? 'aria-current="step"' : ''}>${i + 1}</button>`).join('')}</div>`;
  }
  function chooseAnswer(index) {
    const q = currentQuestion();
    if (!q || state.session.answers[q.id] || !q.options[index]) return;
    selected = q.options[index];
    document.querySelectorAll('#content .option').forEach((btn, i) => {
      btn.classList.toggle('selected', i === index);
      btn.setAttribute('aria-pressed', String(i === index));
    });
    if ($('check-answer')) $('check-answer').disabled = false;
  }
  function grade(skip = false) {
    const q = currentQuestion();
    if (!q || state.session.answers[q.id] || !skip && selected === null) return;
    QuizCore.recordAnswer(state, state.session, skip ? null : selected);
    save();
    render(false);
    const next = $('content').querySelector('.session-actions .primary');
    next?.focus({ preventScroll: true });
    next?.scrollIntoView({ block: 'nearest' });
  }
  function jump(index) {
    if (index < 0 || index >= state.session.questions.length) return;
    state.session.index = index;
    selected = null;
    save();
    render();
  }
  function nextQuestion() {
    const s = state.session;
    if (!s.answers[currentQuestion().id]) return;
    if (s.index + 1 < s.questions.length) jump(s.index + 1);
    else if (QuizCore.summary(s).answered < s.questions.length) jump(s.questions.findIndex(q => !s.answers[q.id]));
    else finish();
  }
  function finish() {
    if (QuizCore.summary(state.session).answered !== state.session.questions.length) return;
    state.session.complete = true;
    state.session.finishedAt ||= Date.now();
    save();
    go('result');
  }
  function resultView() {
    const s = state.session;
    if (!s) return home();
    const sum = QuizCore.summary(s);
    return heading('풀이 결과', esc(s.title), 'PRACTICE COMPLETE', routeButton('home', '기록실', 'quiet'))
      + `<div class="panel result-hero"><div class="score-ring" style="--score:${sum.correct / sum.total * 100}%"><div>${Math.round(sum.correct / sum.total * 100)}<small>정답률 %</small></div></div><div><p>총 ${sum.total}문제 중 ${sum.correct}문제 정답 · ${sum.wrong}문제 오답</p><div class="button-row">${sum.wrong ? button('retry-session-wrong', '이번 오답 다시 풀기', 'primary') : button('new-practice', '새 연습 시작', 'primary')}${routeButton('review', '오답 노트', 'secondary')}</div></div></div><div class="section-title"><h2>문제별 풀이 기록</h2></div>${s.questions.map((q, i) => resultRow(q, s.answers[q.id], 'review-answer', i)).join('')}`;
  }
  function resultRow(q, result, action, index) {
    return `<div class="result-row ${result?.correct ? '' : 'is-wrong'}"><span>${result?.correct ? '✓' : '↺'}</span><div class="row-copy"><small>${esc(QuizCore.labels[q.kind])} · ${esc(q.title)}</small><h3>${esc(q.question)}</h3><p>내 선택: ${esc(result?.selected || '건너뜀')} · 정답: ${esc(q.answer)}</p></div>${button(action, '확인', 'secondary small-btn', `data-index="${index}" data-id="${esc(q.id)}"`)}</div>`;
  }
  function reviewView() {
    const all = wrongQuestions();
    const questions = all.filter(q => (reviewFilter === 'all' || q.kind === reviewFilter) && (q.question + ' ' + q.title).toLowerCase().includes(reviewQuery.toLowerCase()));
    return heading('오답 노트', '', 'MAKE IT YOURS', routeButton('records', '학습 기록', 'quiet'))
      + `<div class="toolbar"><select id="review-filter" aria-label="오답 유형"><option value="all">모든 유형 · ${all.length}문제</option>${Object.entries(QuizCore.labels).map(([k, v]) => `<option value="${k}" ${reviewFilter === k ? 'selected' : ''}>${v} · ${all.filter(q => q.kind === k).length}문제</option>`).join('')}</select><input id="review-search" type="search" value="${esc(reviewQuery)}" placeholder="오답 검색" aria-label="오답 검색">${button('retry-all-wrong', `${questions.length}문제 다시 풀기`, 'primary small-btn', !questions.length ? 'disabled' : '')}</div>`
      + (questions.length ? questions.map((q, i) => resultRow(q, { selected: state.records[q.id].selected, correct: false }, 'practice-one-wrong', i)).join('') : empty(all.length ? '조건에 맞는 오답이 없어요.' : '오답이 없습니다.', all.length ? '유형이나 검색어를 바꿔 보세요.' : '', routeButton('practice', '문제 풀기', 'primary')));
  }
  function recordsView() {
    const records = Object.values(state.records);
    const total = records.reduce((sum, r) => sum + r.attempts, 0);
    const correct = records.reduce((sum, r) => sum + r.correctCount, 0);
    const days = Object.entries(state.daily).sort(([a], [b]) => b.localeCompare(a));
    return heading('학습 기록', '', 'YOUR LEARNING JOURNEY')
      + `<div class="stats-row"><div class="stat"><span>누적 풀이</span><strong>${total}<small>문항</small></strong></div><div class="stat"><span>누적 정답률</span><strong>${total ? Math.round(correct / total * 100) : '—'}<small>%</small></strong></div><div class="stat"><span>학습한 날</span><strong>${days.length}<small>일</small></strong></div></div><div class="section-title"><h2>영역별 기록</h2><span>읽은 강의 ${state.read.length}개</span></div><div class="records-grid">${Object.entries(QuizCore.labels).map(([kind, label]) => {
        const rows = Object.entries(state.records).filter(([id]) => id.startsWith(kind + ':')).map(([, r]) => r);
        return `<div class="panel record-card"><h3>${icons[kind]} ${label}</h3><p><span>${rows.length}개 문제 학습</span><b>오답 ${rows.filter(r => r.wrong).length}개</b></p></div>`;
      }).join('')}</div><div class="section-title"><h2>날짜별 학습</h2></div>${days.length ? `<table class="history-table"><thead><tr><th>날짜</th><th>푼 문제</th><th>정답</th><th>정답률</th></tr></thead><tbody>${days.slice(0, 60).map(([day, d]) => `<tr><td>${esc(day)}</td><td>${d.total}</td><td>${d.correct}</td><td>${d.total ? Math.round(d.correct / d.total * 100) : 0}%</td></tr>`).join('')}</tbody></table>` : empty('학습 기록이 없습니다.', '', routeButton('practice', '문제 풀기', 'primary'))}`;
  }
  function settingsView() {
    return heading('설정과 기록', '', 'YOUR STUDY SPACE')
      + `<div class="settings-layout"><div><section class="panel"><h2>루미 · Gemini API</h2><form id="settings-form"><div class="field"><label for="api-key">Gemini API 키</label><div class="key-row"><input id="api-key" type="password" value="${esc(apiKey)}" placeholder="API 키를 입력하세요" autocomplete="off" spellcheck="false"><button type="button" class="icon-btn" data-action="toggle-key" aria-label="API 키 표시" aria-pressed="false">보기</button></div></div><label class="check-label"><input id="remember-key" type="checkbox" ${settings.rememberKey ? 'checked' : ''}>이 브라우저에 API 키 기억하기</label><div class="inline-fields"><div class="field"><label for="ai-model">모델</label><select id="ai-model">${QuizAI.models.map(m => `<option value="${m.id}" ${settings.model === m.id ? 'selected' : ''}>${m.label}${m.id === QuizCore.defaults.model ? ' · 기본' : ''}</option>`).join('')}</select></div><div class="field"><label for="ai-thinking">추론 강도</label><select id="ai-thinking">${[['LOW', 'Low'], ['MEDIUM', 'Medium'], ['HIGH', 'High · 기본'], ['XHIGH', 'Extra high · Hydrogen']].map(([value, label]) => `<option value="${value}" ${settings.thinking === value ? 'selected' : ''}>${label}</option>`).join('')}</select></div></div><p class="settings-state">${apiKey ? 'API 키가 입력되어 있어요.' : 'Gemini API 키를 입력해 주세요.'}</p><div class="button-row"><button type="submit" class="primary">설정 저장</button>${button('forget-key', 'API 키 지우기', 'quiet')}</div><p class="settings-note">기억하기를 끄면 현재 실행 중에만 키를 보관합니다.</p></form></section>
      <section class="panel"><h2>듣기 음원</h2><p class="settings-note">음원 MP3를 HTML과 같은 폴더에 두세요.</p></section>
      <section class="panel"><h2>기록 보관</h2><div class="button-row">${button('export-record', '기록 내보내기', 'secondary')}${button('import-record', '기록 가져오기', 'secondary')}</div><p class="settings-note">가져오면 현재 학습 기록을 교체합니다. API 키는 포함하지 않습니다.</p></section></div>
      <aside><section class="panel"><h2>읽기 편하게</h2><div class="field"><label for="font-size">본문 글자 크기</label><select id="font-size"><option value="normal" ${settings.fontSize === 'normal' ? 'selected' : ''}>기본</option><option value="large" ${settings.fontSize === 'large' ? 'selected' : ''}>크게</option></select></div></section></aside></div>`;
  }
  function render(scroll = true) {
    const previousRoute = route;
    const previousKind = route;
    route = location.hash.slice(1) || 'home';
    const allowed = ['home', 'practice', 'grammar-lecture', 'listening-lecture', 'review', 'records', 'settings', 'session', 'result', ...Object.keys(QuizCore.labels)];
    if (!allowed.includes(route) || ['session', 'result'].includes(route) && !state.session) { route = 'home'; history.replaceState(null, '', '#home'); }
    if (route === 'result' && !state.session.complete) { route = 'session'; history.replaceState(null, '', '#session'); }
    if (previousRoute !== route) {
      clearTimeout(toastTimer);
      $('toast').classList.remove('visible');
      if (route !== 'session') audioEl?.pause();
      selected = null;
      if (Object.hasOwn(QuizCore.labels, route) && previousKind !== route) { setup.filter = 'all'; setup.set = 'all'; }
      if (['grammar-lecture', 'listening-lecture'].includes(route)) search = '';
    }
    document.body.classList.toggle('large-text', settings.fontSize === 'large');
    document.documentElement.style.fontSize = settings.fontSize === 'large' ? '112.5%' : '';
    const views = { home: () => home(), practice: () => home(true), 'grammar-lecture': lectureView, 'listening-lecture': lectureView, session: sessionView, result: resultView, review: reviewView, records: recordsView, settings: settingsView };
    if ($('content').contains(pickerSelect)) closePicker();
    $('content').innerHTML = views[route] ? views[route]() : setupView(route);
    installPickers($('content'));
    navigation();
    if (route === 'session' && currentQuestion()?.kind === 'listening') mountAudio(currentQuestion().audioFile);
    document.title = `${route === 'home' ? '배움의 기록실' : QuizCore.labels[route] || ({ session: '문제 풀기', result: '풀이 결과', review: '오답 노트', records: '학습 기록', settings: '설정', 'grammar-lecture': '문법 강의', 'listening-lecture': '듣기 강의', practice: '문제 풀기' })[route]} · DREAMWEAVER QUIZ`;
    if (scroll) { window.scrollTo(0, 0); $('content').focus({ preventScroll: true }); }
  }
  function exportRecord() {
    const json = JSON.stringify({ format: 'dreamweaver-quiz', version: 1, exportedAt: new Date().toISOString(), data: state }, null, 2);
    const url = URL.createObjectURL(new Blob([json], { type: 'application/json' }));
    const a = document.createElement('a');
    a.href = url;
    a.download = `DREAMWEAVER-QUIZ-${new Date().toISOString().slice(0, 10)}.json`;
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
    toast('학습 기록을 파일로 내보냈습니다.');
  }
  function openChat() {
    const q = currentQuestion();
    if (!q || !state.session.answers[q.id]) return;
    chatFocus = document.activeElement;
    const id = `${state.session.id}:${q.kind === 'toeic' ? 'toeic:' + q.group : q.id}`;
    if (!chats.has(id)) chats.set(id, { history: [], messages: [], draft: '' });
    activeChat = chats.get(id);
    Object.assign(activeChat, QuizAI.contextFor(q, state.session));
    $('chat-context').textContent = `${QuizCore.labels[q.kind]} · ${q.title}`;
    $('chat-error').textContent = apiKey ? '' : 'AI 질문을 사용하려면 설정에서 Gemini API 키를 입력해 주세요.';
    $('chat-input').value = activeChat.draft;
    updateViewport();
    $('chat').showModal();
    renderChat();
    $('chat-input').focus({ preventScroll: true });
  }
  function renderChat() {
    $('chat-messages').innerHTML = activeChat.messages.length ? activeChat.messages.map(m => `<div class="chat-message ${m.role === 'user' ? 'user' : ''}"><small>${m.role === 'user' ? '나의 질문' : '대현자 루미'}</small><p>${rich(m.text)}</p></div>`).join('') : `<div class="button-row">${apiKey ? button('explain-ai', '정답 근거 설명', 'secondary small-btn') : button('chat-settings', 'API 설정', 'secondary small-btn')}</div>`;
    if (requestController) $('chat-messages').innerHTML += '<p class="chat-welcome" role="status">루미가 설명을 준비하고 있어요…</p>';
    $('chat-send').disabled = !!requestController || !apiKey;
    $('chat-input').disabled = !!requestController;
    $('chat-cancel').hidden = !requestController;
    $('chat-messages').scrollTop = $('chat-messages').scrollHeight;
  }
  async function sendChat(message) {
    if (!activeChat || requestController || !message.trim()) return;
    const chat = activeChat;
    const text = message.trim();
    const controller = new AbortController();
    requestController = controller;
    const needsContext = chat.history.length === 0 || chat.sentContext !== chat.context;
    const turn = { role: 'user', parts: [{ text: (needsContext ? chat.context + '\n\n[형아의 질문]\n' : '') + text }] };
    chat.messages.push({ role: 'user', text });
    $('chat-error').textContent = '';
    $('chat-input').value = '';
    renderChat();
    try {
      const result = await QuizAI.request(apiKey, chat.system, [...chat.history, turn], settings, controller.signal);
      if (controller.signal.aborted) throw new DOMException('응답 중지', 'AbortError');
      chat.history.push(turn, result.content);
      chat.sentContext = chat.context;
      chat.messages.push({ role: 'model', text: result.text });
      chat.draft = '';
    } catch (error) {
      chat.messages.pop();
      chat.draft = text;
      if (activeChat === chat && $('chat').open) {
        $('chat-input').value = text;
        if (error.name !== 'AbortError') $('chat-error').textContent = error.message;
        else $('chat-error').textContent = '응답을 중지했습니다. 질문을 다시 보낼 수 있어요.';
      }
    } finally {
      if (requestController === controller) requestController = null;
      if ($('chat').open) { renderChat(); $('chat-input').focus({ preventScroll: true }); }
    }
  }
  function closeChat() { activeChat.draft = $('chat-input').value; requestController?.abort(); $('chat').close(); chatFocus?.focus({ preventScroll: true }); }
  function closeReader() {
    $('reader').close();
    if (readerInfo?.kind === 'listening') {
      audioEl?.pause();
      if (route === 'session' && currentQuestion()?.kind === 'listening') mountAudio(currentQuestion().audioFile);
    }
    readerFocus?.focus();
  }
  const actions = {
    'toggle-fullscreen': toggleFullscreen,
    'quick-start': () => launch('grammar', QuizCore.banks.grammar, { count: 10 }),
    'set-count': el => { setup.count = el.dataset.value; render(false); },
    'set-order': el => { setup.random = el.dataset.value === 'random'; render(false); },
    'set-direction': el => { setup.reverse = el.dataset.value === 'reverse'; render(false); },
    'start-practice': startPractice,
    'select-answer': el => chooseAnswer(Number(el.dataset.index)),
    'check-answer': () => grade(), 'skip-question': () => grade(true),
    'next-question': nextQuestion, 'previous-question': () => jump(state.session.index - 1),
    'jump-question': el => jump(Number(el.dataset.index)),
    'related-lecture': () => openReader('grammar', currentQuestion().group),
    'toeic-explanation': () => openReader('toeic', currentQuestion().group),
    'listening-explanation': () => openReader('listening', currentQuestion().group),
    'read-lecture': el => openReader(el.dataset.kind, el.dataset.id),
    'close-reader': closeReader,
    'mark-read': () => { const id = `${readerInfo.kind}:${readerInfo.id}`; if (!state.read.includes(id)) state.read.push(id); save(); toast('읽은 강의로 기록했어요.'); closeReader(); render(false); },
    'practice-lecture': () => { const { kind, id } = readerInfo; closeReader(); launch(kind, QuizCore.banks[kind].filter(q => q.group === String(id)), { random: false, title: kind === 'grammar' ? QUIZ_DATA.grammar.find(x => String(x.id) === String(id)).title : QUIZ_DATA.listening[Number(id)].setTitle }); },
    'retry-session-wrong': () => { const s = state.session; launch('review', s.questions.filter(q => s.answers[q.id] && !s.answers[q.id].correct), { title: '이번 연습 오답 복습', random: false }); },
    'new-practice': () => go(Object.hasOwn(QuizCore.labels, state.session.kind) ? state.session.kind : 'practice'),
    'review-answer': el => { state.session.index = Number(el.dataset.index); save(); go('session'); },
    'practice-one-wrong': el => launch('review', [wrongQuestions().find(q => q.id === el.dataset.id)], { title: '오답 한 문제 복습' }),
    'retry-all-wrong': () => launch('review', wrongQuestions().filter(q => (reviewFilter === 'all' || q.kind === reviewFilter) && (q.question + ' ' + q.title).toLowerCase().includes(reviewQuery.toLowerCase())), { title: '오답 노트 복습', random: false }),
    'assist-listening': () => { const q = currentQuestion(); assisted.add(q.id); render(false); },
    'toggle-key': el => { const show = $('api-key').type === 'password'; $('api-key').type = show ? 'text' : 'password'; el.textContent = show ? '숨김' : '보기'; el.setAttribute('aria-pressed', String(show)); el.setAttribute('aria-label', show ? 'API 키 숨기기' : 'API 키 표시'); },
    'forget-key': () => { apiKey = ''; try { localStorage.removeItem(API_KEY); } catch {} settings.rememberKey = false; write(SETTINGS_KEY, settings); render(false); toast('API 키를 지웠습니다.'); },
    'export-record': exportRecord, 'import-record': () => $('import-record').click(),
    'ask-lumi': openChat, 'close-chat': closeChat,
    'chat-settings': () => { closeChat(); go('settings'); },
    'explain-ai': () => sendChat('왜 이 답이 정답인지, 내가 고른 보기와 어떻게 다른지 설명해 줘.'),
    'cancel-ai': () => requestController?.abort()
  };
  document.addEventListener('click', event => {
    const el = event.target.closest('[data-route],[data-action]');
    if (!el || el.disabled) return;
    if (el.dataset.route) go(el.dataset.route);
    else { try { actions[el.dataset.action]?.(el); } catch (error) { toast(error.message); } }
  });
  document.addEventListener('change', event => {
    const el = event.target;
    if (el instanceof HTMLSelectElement) syncPicker(el);
    if (el.id === 'practice-filter') { setup.filter = el.value; setup.set = 'all'; render(false); }
    if (el.id === 'practice-set') { setup.set = el.value; }
    if (el.id === 'review-filter') { reviewFilter = el.value; render(false); }
    if (el.id === 'font-size') { settings.fontSize = el.value; write(SETTINGS_KEY, settings); document.body.classList.toggle('large-text', el.value === 'large'); document.documentElement.style.fontSize = el.value === 'large' ? '112.5%' : ''; }
    if (el.classList.contains('audio-rate')) {
      audioRate = Number(el.value);
      if (audioEl) audioEl.playbackRate = audioRate;
      for (const select of document.querySelectorAll('select.audio-rate')) {
        select.value = el.value;
        syncPicker(select);
      }
    }
    if (el.id === 'ai-model' && el.value !== 'gemini-4-hydrogen' && $('ai-thinking').value === 'XHIGH') {
      $('ai-thinking').value = 'HIGH';
      syncPicker($('ai-thinking'));
    }
    if (el.id === 'import-record') importRecord(el.files[0]);
  });
  document.addEventListener('input', event => {
    if (event.target.id === 'lecture-search' || event.target.id === 'review-search') {
      const id = event.target.id;
      const value = event.target.value;
      if (id === 'lecture-search') search = value; else reviewQuery = value;
      const pos = event.target.selectionStart;
      render(false);
      $(id).focus();
      if ($(id).type !== 'search') $(id).setSelectionRange(pos, pos);
    }
  });
  document.addEventListener('submit', event => {
    if (!['settings-form', 'chat-form'].includes(event.target.id)) return;
    event.preventDefault();
    if (event.target.id === 'settings-form') {
      apiKey = $('api-key').value.trim();
      settings.model = $('ai-model').value;
      settings.thinking = $('ai-thinking').value;
      if (settings.model !== 'gemini-4-hydrogen' && settings.thinking === 'XHIGH') settings.thinking = 'HIGH';
      settings.rememberKey = $('remember-key').checked;
      write(SETTINGS_KEY, settings);
      if (settings.rememberKey && apiKey) write(API_KEY, apiKey); else { try { localStorage.removeItem(API_KEY); } catch {} }
      render(false); toast('API 설정을 저장했어요.');
    }
    if (event.target.id === 'chat-form') sendChat($('chat-input').value);
  });
  async function importRecord(file) {
    if (!file) return;
    try {
      if (file.size > 10 * 1024 * 1024) throw new Error('기록 파일이 너무 큽니다. 10MB 이하 파일을 선택해 주세요.');
      const next = QuizCore.importState(JSON.parse(await file.text()));
      if (!confirm('이 파일의 학습 기록으로 현재 QUIZ 기록을 교체할까요? API 설정은 유지됩니다.')) return;
      state = next;
      save();
      render(false);
      toast('학습 기록을 가져왔어요.');
    } catch (error) { toast(`기록을 가져오지 못했습니다. ${error.message}`); }
    $('import-record').value = '';
  }
  document.addEventListener('keydown', event => {
    if (route !== 'session' || document.querySelector('dialog[open]') || /INPUT|TEXTAREA|SELECT/.test(event.target.tagName) || event.ctrlKey || event.metaKey || event.altKey || event.repeat) return;
    if (/^[1-4]$/.test(event.key)) { event.preventDefault(); chooseAnswer(Number(event.key) - 1); }
    if (event.key === 'Enter' && (!event.target.closest('button,summary,a') || event.target.closest('.option'))) { event.preventDefault(); if (state.session.answers[currentQuestion().id]) nextQuestion(); else grade(); }
  });
  $('chat').addEventListener('cancel', event => { event.preventDefault(); closeChat(); });
  $('reader').addEventListener('cancel', event => { event.preventDefault(); closeReader(); });
  window.addEventListener('hashchange', () => render());
  for (const name of ['fullscreenchange', 'webkitfullscreenchange']) {
    document.addEventListener(name, () => { syncFullscreen(); updateViewport(); });
  }
  function updateViewport() {
    const viewport = window.visualViewport;
    if (viewport && viewport.scale !== 1) {
      document.documentElement.style.removeProperty('--quiz-viewport-height');
      document.documentElement.style.removeProperty('--quiz-viewport-top');
      document.documentElement.classList.remove('chat-compact');
      return;
    }
    document.documentElement.style.setProperty('--quiz-viewport-height', `${viewport?.height || window.innerHeight}px`);
    document.documentElement.style.setProperty('--quiz-viewport-top', `${viewport?.offsetTop || 0}px`);
    document.documentElement.classList.toggle('chat-compact', (viewport?.height || window.innerHeight) < 540);
  }
  window.addEventListener('resize', updateViewport);
  window.visualViewport?.addEventListener('resize', updateViewport);
  window.visualViewport?.addEventListener('scroll', updateViewport);
  window.addEventListener('pagehide', () => { save(); requestController?.abort(); audioEl?.pause(); });
  updateViewport();
  syncFullscreen();
  render();
  if (storageWarning) toast('이전 기록을 읽지 못했습니다. 보관한 기록 파일을 설정에서 가져올 수 있어요.');
  return { get state() { return state; }, get settings() { return settings; }, get route() { return route; }, go, render, launch, currentQuestion, exportRecord };
})();
