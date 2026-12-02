import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import os from 'node:os';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { chromium } from 'playwright';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const phone = process.env.QUIZ_PHONE === '1';
const shots = path.join(root, 'test-results', phone ? 'portrait' : 'desktop');
await fs.mkdir(shots, { recursive: true });
const browser = await chromium.launch({ headless: true, ...(process.env.CHROMIUM_PATH ? { executablePath: process.env.CHROMIUM_PATH } : {}) });
let page;
const inMemory = process.env.QUIZ_IN_MEMORY === '1';
const errors = [];
const network = [];
const audioRequests = [];
// Short original-file fixtures live beside the HTML in native file mode. The
// memory harness serves the same filenames relative to an emulated HTML folder.
const wav = Buffer.alloc(44 + 1600);
wav.write('RIFF', 0); wav.writeUInt32LE(wav.length - 8, 4); wav.write('WAVEfmt ', 8); wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(1, 22); wav.writeUInt32LE(8000, 24); wav.writeUInt32LE(16000, 28); wav.writeUInt16LE(2, 32); wav.writeUInt16LE(16, 34); wav.write('data', 36); wav.writeUInt32LE(1600, 40);
const audioNames = ['DAY05_02_1번.mp3', 'DAY10_02_1-2번.mp3'];
const fixtureDir = inMemory ? null : await fs.mkdtemp(path.join(os.tmpdir(), 'dreamweaver-quiz-'));
if (fixtureDir) {
  await fs.copyFile(path.join(root, 'dist/QUIZ.html'), path.join(fixtureDir, 'QUIZ.html'));
  await Promise.all(audioNames.map(name => fs.writeFile(path.join(fixtureDir, name), wav)));
}
async function loadPage(persist = false) {
  let values = {};
  let hash = '';
  let viewport = phone ? { width: 390, height: 844 } : { width: 1440, height: 1000 };
  if (page && inMemory) {
    viewport = page.viewportSize();
    if (persist) {
      values = await page.evaluate(() => localStorage.snapshot());
      hash = await page.evaluate(() => location.hash);
    }
    await page.close();
  }
  if (!page || inMemory) {
    page = await browser.newPage({ viewport, reducedMotion: 'reduce', isMobile: phone, hasTouch: phone });
    page.on('pageerror', error => errors.push(error.message));
    page.on('request', request => { if (/^https?:/.test(request.url())) network.push(request.url()); });
    if (inMemory) await page.route('https://quiz.test/study/*.mp3', async intercepted => {
      audioRequests.push(intercepted.request().url());
      const name = decodeURIComponent(new URL(intercepted.request().url()).pathname.split('/').at(-1));
      await intercepted.fulfill({ status: audioNames.includes(name) ? 200 : 404, contentType: 'audio/wav', body: audioNames.includes(name) ? wav : '' });
    });
  }
  if (inMemory) {
    // Managed Chrome denies file navigation. This alternate harness exercises the
    // HTML's real DOM and media without any navigation or preview server. Its
    // explicit storage double does NOT claim to verify native file-origin storage.
    await page.evaluate(({ values, hash }) => {
      Object.defineProperty(window, 'localStorage', { value: {
        getItem: key => values[key] ?? null,
        setItem: (key, value) => { values[key] = String(value); },
        removeItem: key => { delete values[key]; },
        clear: () => { values = {}; },
        snapshot: () => ({ ...values })
      } });
      if (hash) location.hash = hash;
    }, { values, hash });
    const html = await fs.readFile(path.join(root, 'dist/QUIZ.html'), 'utf8');
    await page.setContent(html.replace('<head>', '<head><base href="https://quiz.test/study/">'));
  } else if (persist) await page.reload();
  else await page.goto(pathToFileURL(path.join(fixtureDir, 'QUIZ.html')).href);
}
const action = name => page.locator(`[data-action="${name}"]`);
const route = async name => { await page.evaluate(name => App.go(name), name); await page.waitForFunction(name => App.route === name, name); };
const noOverflow = async () => assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), true);
const picker = () => page.locator('#select-picker');
const pick = async (id, value) => {
  const select = page.locator(`#${id}`);
  const index = await select.evaluate((node, value) => Array.from(node.options).findIndex(option => option.value === value), value);
  assert.notEqual(index, -1, `${id} offers ${value}`);
  const trigger = page.locator(`#${id}-picker`);
  if (phone) await trigger.tap(); else await trigger.click();
  const choice = picker().locator('.picker-choice').nth(index);
  if (phone) await choice.tap(); else await choice.click();
  await picker().waitFor({ state: 'hidden' });
  assert.equal(await select.inputValue(), value);
};
const answer = async correct => {
  const index = await page.evaluate(correct => { const q = App.currentQuestion(); return q.options.findIndex(x => correct ? x === q.answer : x !== q.answer); }, correct);
  await action('select-answer').nth(index).click();
  await action('check-answer').click();
};
try {
  await loadPage();
  await page.evaluate(() => { localStorage.clear(); });
  await loadPage(true);
  await page.locator('.practice-grid').waitFor();
  await noOverflow();
  assert.equal(await page.locator('.practice-card').count(), 5);
  await page.screenshot({ path: path.join(shots, 'home-desktop.png'), fullPage: true });
  assert.deepEqual(network, [], 'Offline home must not request remote code, fonts or assets');

  const fullscreen = page.locator('#quiz-fullscreen');
  assert.equal(await fullscreen.isVisible(), true);
  if (phone) await fullscreen.tap(); else await fullscreen.click();
  await page.waitForFunction(() => document.fullscreenElement === document.documentElement);
  assert.equal(await fullscreen.getAttribute('aria-pressed'), 'true');
  assert.equal(await fullscreen.getAttribute('aria-label'), '전체 화면 종료');
  await noOverflow();
  await page.screenshot({ path: path.join(shots, 'fullscreen-home.png') });
  if (phone) await fullscreen.tap(); else await fullscreen.click();
  await page.waitForFunction(() => !document.fullscreenElement);
  assert.equal(await fullscreen.getAttribute('aria-pressed'), 'false');
  if (phone) await fullscreen.tap(); else await fullscreen.click();
  await page.waitForFunction(() => !!document.fullscreenElement);
  await page.evaluate(() => document.exitFullscreen());
  await page.waitForFunction(() => document.getElementById('quiz-fullscreen').getAttribute('aria-pressed') === 'false');
  if (!phone) {
    // Exercise the optional navigationUI fallback using the real browser API.
    await page.evaluate(() => {
      const native = document.documentElement.requestFullscreen;
      document.documentElement.requestFullscreen = function (options) {
        if (options) return Promise.reject(new TypeError('options unsupported'));
        return native.call(this);
      };
    });
    await fullscreen.click();
    await page.waitForFunction(() => !!document.fullscreenElement);
    await fullscreen.click();
    await page.waitForFunction(() => !document.fullscreenElement);
    await page.evaluate(() => { delete document.documentElement.requestFullscreen; });
    const prefixed = await page.evaluate(() => typeof document.documentElement.webkitRequestFullscreen === 'function');
    if (prefixed) {
      await page.evaluate(() => { document.documentElement.requestFullscreen = undefined; });
      await fullscreen.click();
      await page.waitForFunction(() => !!document.fullscreenElement);
      await fullscreen.click();
      await page.waitForFunction(() => !document.fullscreenElement);
      await page.evaluate(() => { delete document.documentElement.requestFullscreen; });
    }
    await page.evaluate(() => {
      document.documentElement.requestFullscreen = undefined;
      document.documentElement.webkitRequestFullscreen = undefined;
      document.dispatchEvent(new Event('fullscreenchange'));
    });
    assert.equal(await fullscreen.isVisible(), false, 'Unsupported controls reserve no toolbar space');
    await page.evaluate(() => {
      delete document.documentElement.requestFullscreen;
      delete document.documentElement.webkitRequestFullscreen;
      document.dispatchEvent(new Event('fullscreenchange'));
    });
    assert.equal(await fullscreen.isVisible(), true);
  }

  await route('grammar');
  await pick('practice-filter', '1');
  await action('set-count').filter({ hasText: '5문제' }).click();
  await action('set-order').filter({ hasText: '순서대로' }).click();
  await action('start-practice').click();
  await page.waitForFunction(() => App.route === 'session');
  await answer(false);
  await action('related-lecture').click();
  assert.ok((await page.locator('#reader-body').innerText()).includes('Be동사'));
  await action('close-reader').first().click();
  await action('next-question').click();
  const snapshot = await page.evaluate(() => ({ id: App.state.session.id, total: Object.keys(App.state.records).length }));
  await loadPage(true);
  await page.waitForFunction(() => App.route === 'session');
  assert.equal(await page.evaluate(() => App.state.session.id), snapshot.id);
  await answer(true);
  await page.screenshot({ path: path.join(shots, 'grammar-desktop.png'), fullPage: true });
  await action('previous-question').click();
  assert.equal(await page.evaluate(() => Object.keys(App.state.records).length), snapshot.total + 1);
  await action('next-question').click();
  await action('next-question').click();
  for (let i = 0; i < 3; i++) { await answer(true); await action('next-question').click(); }
  await page.waitForFunction(() => App.route === 'result');
  assert.equal(await page.evaluate(() => App.state.session.complete), true);
  await action('retry-session-wrong').click();
  await page.waitForFunction(() => App.route === 'session');
  assert.equal(await page.evaluate(() => App.state.session.questions.length), 1);
  await answer(true);
  await action('next-question').click();
  await page.waitForFunction(() => App.route === 'result');
  await route('review');
  assert.ok((await page.locator('#content').innerText()).includes('오답이 없습니다.'));

  for (const kind of ['vocab', 'collocation', 'grammar']) {
    await route(kind);
    await action('set-count').filter({ hasText: '10문제' }).click();
    await action('set-order').filter({ hasText: '순서대로' }).click();
    await action('start-practice').click();
    await page.waitForFunction(() => App.route === 'session');
    const expected = await page.evaluate(kind => {
      const first = QuizCore.banks[kind].findIndex(q => q.id === App.currentQuestion().id);
      return QuizCore.banks[kind].slice(first + 10, first + 20).map(q => q.id);
    }, kind);
    for (let i = 0; i < 10; i++) { await answer(true); await action('next-question').click(); }
    await page.waitForFunction(() => App.route === 'result');
    await loadPage(true);
    await route(kind);
    await action('set-order').filter({ hasText: '순서대로' }).click();
    await action('start-practice').click();
    await page.waitForFunction(() => App.route === 'session');
    assert.deepEqual(await page.evaluate(() => App.state.session.questions.map(q => q.id)), expected, `${kind} resumes the next ten questions after reload`);
  }

  await route('vocab');
  await action('set-count').filter({ hasText: '5문제' }).click();
  await action('set-direction').filter({ hasText: '뜻 → 단어' }).click();
  await action('start-practice').click();
  await page.waitForFunction(() => App.route === 'session');
  assert.equal(await page.evaluate(() => App.currentQuestion().reverse), true);
  await answer(false);
  await action('ask-lumi').click();
  assert.ok((await page.locator('#chat-error').innerText()).includes('API 키'));
  assert.equal(await page.locator('#chat-cancel').isVisible(), false);
  assert.equal((await page.locator('#chat').innerText()).includes('없이 사용할 수'), false);
  await action('close-chat').click();
  for (let i = 1; i < 5; i++) { await action('next-question').click(); await answer(true); }
  await action('next-question').click();
  await page.waitForFunction(() => App.route === 'result');
  await action('retry-session-wrong').click();
  await page.waitForFunction(() => App.route === 'session');
  assert.equal(await page.evaluate(() => App.currentQuestion().reverse), true, 'Result retry keeps 뜻→단어');
  await answer(false);
  await action('next-question').click();
  await route('review');
  await action('practice-one-wrong').click();
  await page.waitForFunction(() => App.route === 'session');
  await loadPage(true);
  assert.equal(await page.evaluate(() => App.currentQuestion().reverse), true, 'Single notebook retry survives reload');
  await answer(false);
  await action('next-question').click();
  await route('review');
  await action('retry-all-wrong').click();
  await page.waitForFunction(() => App.route === 'session');
  assert.equal(await page.evaluate(() => App.currentQuestion().reverse), true, 'Whole notebook retry keeps 뜻→단어');
  await answer(false);

  await route('settings');
  assert.equal(await page.locator('#ai-model').inputValue(), 'gemini-4-hydrogen');
  assert.equal(await page.locator('#ai-thinking').inputValue(), 'HIGH');
  await page.locator('#api-key').fill('test-only-key');
  await page.locator('#remember-key').check();
  await page.locator('#settings-form [type="submit"]').click();
  const downloadPromise = page.waitForEvent('download');
  await action('export-record').click();
  const download = await downloadPromise;
  const exportedPath = path.join(shots, 'record.json');
  await download.saveAs(exportedPath);
  const exported = await fs.readFile(exportedPath, 'utf8');
  assert.equal(exported.includes('test-only-key'), false);
  assert.equal(JSON.parse(exported).data.session.questions.length, 1);
  assert.equal(JSON.parse(exported).data.session.questions[0].reverse, true);

  // Actual browser fetch is intercepted: no live key or paid API call is needed.
  const requests = [];
  await page.route('https://generativelanguage.googleapis.com/**', async intercepted => {
    requests.push({ url: intercepted.request().url(), body: intercepted.request().postDataJSON(), headers: intercepted.request().headers() });
    await intercepted.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify({ candidates: [{ finishReason: 'STOP', content: { parts: [{ thought: true, text: 'hidden-thought' }, { text: '형아, 정답의 단서를 함께 볼까?', thoughtSignature: 'keep-this-signature' }] } }] }) });
  });
  await route('session');
  await action('ask-lumi').click();
  await action('explain-ai').click();
  await page.getByText('형아, 정답의 단서를 함께 볼까?', { exact: true }).waitFor();
  assert.equal((await page.locator('#chat-messages').innerText()).includes('hidden-thought'), false);
  assert.equal(requests[0].body.generationConfig.thinkingConfig.thinkingLevel, 'HIGH');
  assert.ok(requests[0].url.includes('gemini-4-hydrogen'));
  assert.equal(requests[0].headers['x-goog-api-key'], 'test-only-key');
  await page.locator('#chat-input').fill('다른 예문도 알려줘');
  await page.locator('#chat-send').click();
  await page.waitForFunction(() => !document.getElementById('chat-send').disabled);
  assert.ok(requests[1].body.contents.some(turn => turn.parts.some(part => part.thoughtSignature === 'keep-this-signature')));
  let releaseResponse;
  const delayedResponse = new Promise(resolve => { releaseResponse = resolve; });
  await page.route('https://generativelanguage.googleapis.com/**', async intercepted => {
    await delayedResponse;
    await intercepted.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify({ candidates: [{ content: { parts: [{ text: '지연 응답' }] } }] }) }).catch(() => {});
  }, { times: 1 });
  await page.locator('#chat-input').fill('응답 중지 확인');
  const pendingRequest = page.waitForRequest('https://generativelanguage.googleapis.com/**');
  await page.locator('#chat-send').click();
  await pendingRequest;
  await action('cancel-ai').click();
  await page.waitForFunction(() => !document.getElementById('chat-send').disabled);
  releaseResponse();
  assert.equal(await page.locator('#chat-input').inputValue(), '응답 중지 확인');
  assert.ok((await page.locator('#chat-error').innerText()).includes('중지'));
  await action('close-chat').click();

  page.on('dialog', dialog => dialog.accept());
  await route('toeic');
  await page.locator('#practice-set-picker').click();
  assert.equal(await picker().locator('.picker-choice').count(), 79);
  assert.equal(await picker().locator('.picker-choice').evaluateAll(choices => choices.every(el => el.scrollHeight <= el.clientHeight + 1)), true, 'Long set names wrap inside their own rows');
  await page.keyboard.press('End');
  assert.equal(await page.locator(':focus').textContent(), await picker().locator('.picker-choice').last().textContent());
  assert.ok(await picker().locator('.picker-options').evaluate(el => el.scrollTop > 0));
  await page.keyboard.press('Home');
  assert.equal(await page.locator(':focus').getAttribute('aria-pressed'), 'true');
  await page.keyboard.press('Escape');
  await picker().waitFor({ state: 'hidden' });
  assert.equal(await page.locator(':focus').getAttribute('id'), 'practice-set-picker');
  assert.equal(await page.locator('#practice-set').inputValue(), 'all');
  await pick('practice-filter', 'part7');
  await pick('practice-set', '2');
  await action('start-practice').click();
  await page.waitForFunction(() => App.route === 'session');
  assert.ok((await page.locator('.passage-panel').innerText()).includes('RIVERSIDE TOWER'));
  await answer(false);
  await action('toeic-explanation').click();
  assert.ok((await page.locator('#reader-body').innerText()).includes('파트 7'));
  await action('close-reader').first().click();
  await page.screenshot({ path: path.join(shots, 'toeic-desktop.png'), fullPage: true });
  await action('ask-lumi').click();
  await action('explain-ai').click();
  await page.waitForFunction(() => !document.getElementById('chat-send').disabled);
  assert.ok(requests.at(-1).body.contents[0].parts[0].text.includes('RIVERSIDE TOWER'));
  await action('close-chat').click();

  await route('listening');
  await pick('practice-filter', '2');
  await pick('practice-set', '0');
  await action('start-practice').click();
  await page.waitForFunction(() => App.route === 'session');
  assert.equal(await action('select-answer').first().isDisabled(), false, 'Like Card, answers do not require a media-ready gate');
  assert.equal(await page.locator('.audio-mount audio').getAttribute('src'), 'DAY05_02_1번.mp3');
  assert.equal(await page.locator('[data-action="pick-audio"],[data-action="pick-folder"]').count(), 0);
  await page.waitForFunction(() => document.querySelector('.audio-mount audio').readyState >= 1);
  if (inMemory) assert.ok(audioRequests.some(url => decodeURIComponent(url) === 'https://quiz.test/study/DAY05_02_1번.mp3'));
  await answer(true);
  await action('next-question').click();
  await page.waitForFunction(() => App.route === 'result');

  await route('listening');
  await pick('practice-filter', '3');
  await pick('practice-set', '28');
  await action('start-practice').click();
  await page.waitForFunction(() => App.route === 'session');
  await action('assist-listening').click();
  assert.ok((await page.locator('.passage-panel').innerText()).includes('Donna'));
  await answer(true);
  await action('listening-explanation').click();
  assert.ok((await page.locator('#reader-body').innerText()).includes('지문 해석'));
  await pick('reader-audio-rate', '1.25');
  assert.equal(await page.locator('#reader audio').evaluate(audio => audio.playbackRate), 1.25);
  await action('close-reader').first().click();
  assert.equal(await page.locator('#content .audio-mount audio').count(), 1, 'Audio player returns to the question after closing the explanation');
  assert.equal(await page.locator('#audio-rate-picker').textContent(), '1.25×');
  await pick('audio-rate', '1');

  await page.setViewportSize({ width: 390, height: 844 });
  await noOverflow();
  await page.evaluate(() => { document.activeElement.blur(); window.scrollTo(0, 0); });
  await page.screenshot({ path: path.join(shots, 'listening-mobile.png'), fullPage: true });
  await route('home');
  await noOverflow();
  await page.evaluate(() => { document.getElementById('toast').classList.remove('visible'); });
  await page.screenshot({ path: path.join(shots, 'home-mobile.png'), fullPage: true });
  await route('grammar-lecture');
  await page.locator('#lecture-search').fill('현재완료');
  assert.equal(await page.locator('.lecture-card').count(), 1);
  await page.locator('.lecture-card').click();
  await action('mark-read').click();
  assert.ok(await page.locator('.read-mark').count());
  await route('listening-lecture');
  assert.equal(await page.locator('.lecture-card').count(), 36);
  await route('collocation');
  await action('start-practice').click();
  await page.waitForFunction(() => App.route === 'session');
  await answer(false);
  assert.ok((await page.locator('.feedback').innerText()).includes(await page.evaluate(() => App.currentQuestion().source.meaning)));
  const controls = await page.evaluate(() => ({ next: document.querySelector('.session-actions .primary').getBoundingClientRect().bottom, nav: document.querySelector('.mobile-nav').getBoundingClientRect().top }));
  assert.ok(controls.next <= controls.nav, 'Next action remains above the mobile navigation after grading');
  await page.screenshot({ path: path.join(shots, 'collocation-mobile.png'), fullPage: true });
  await route('settings');
  await noOverflow();
  await pick('ai-thinking', 'XHIGH');
  await pick('ai-model', 'gemini-3.8-flash');
  assert.equal(await page.locator('#ai-thinking-picker').textContent(), 'High · 기본');
  await pick('ai-model', 'gemini-4-hydrogen');
  await route('review');
  await pick('review-filter', 'grammar');
  await pick('review-filter', 'all');
  await route('settings');
  await pick('font-size', 'large');
  await noOverflow();
  await pick('font-size', 'normal');
  await page.screenshot({ path: path.join(shots, 'settings-mobile.png'), fullPage: true });
  await action('forget-key').click();
  assert.equal(await page.evaluate(() => localStorage.getItem('dreamweaver.quiz.api-key.v1')), null);
  await loadPage(true);
  assert.equal(await page.locator('#api-key').inputValue(), '');
  if (phone) {
    page.on('dialog', dialog => dialog.accept());
    await page.locator('#api-key').fill('portrait-test-key');
    await page.locator('#settings-form [type="submit"]').click();
    await page.route('https://generativelanguage.googleapis.com/**', intercepted => intercepted.fulfill({
      status: 200, contentType: 'application/json', body: JSON.stringify({ candidates: [{ finishReason: 'STOP', content: { parts: [{ text: Array.from({ length: 40 }, (_, i) => `문장 ${i + 1}: 정답의 근거와 보기의 차이를 설명합니다.`).join('\n\n') }] } }] })
    }));
    const fitDialog = async id => {
      await page.waitForFunction(() => Math.abs(parseFloat(document.documentElement.style.getPropertyValue('--quiz-viewport-height')) - window.visualViewport.height) < 1);
      const box = await page.locator(id).boundingBox();
      assert.ok(box.y >= 0 && box.y + box.height <= page.viewportSize().height + 1, `${id} fits the portrait viewport: ${JSON.stringify(box)}`);
    };
    for (const width of [360, 390, 430]) {
      await page.setViewportSize({ width, height: 844 });
      await route('home');
      await noOverflow();
      await page.screenshot({ path: path.join(shots, `portrait-${width}-home.png`) });
      for (const kind of ['vocab', 'collocation', 'grammar', 'listening', 'toeic']) {
        await page.locator('.mobile-nav [data-route="practice"]').tap();
        await page.waitForFunction(() => App.route === 'practice');
        await page.locator(`.practice-card[data-route="${kind}"]`).tap();
        await noOverflow();
        if (kind === 'toeic') {
          await pick('practice-filter', 'part7');
          await pick('practice-set', '2');
        }
        await action('start-practice').tap();
        await page.waitForFunction(() => App.route === 'session');
        await answer(true);
        await noOverflow();
        const positions = await page.evaluate(() => ({ next: document.querySelector('.session-actions .primary').getBoundingClientRect().bottom, nav: document.querySelector('.mobile-nav').getBoundingClientRect().top }));
        assert.ok(positions.next <= positions.nav, `${kind} next button stays above navigation at ${width}px`);
        if (kind === 'grammar') {
          await action('related-lecture').tap();
          await fitDialog('#reader');
          await action('close-reader').first().tap();
        }
        if (kind === 'listening') {
          await action('listening-explanation').tap();
          await fitDialog('#reader');
          await action('close-reader').first().tap();
        }
      }
      await page.screenshot({ path: path.join(shots, `portrait-${width}-toeic.png`) });
      const learningState = await page.evaluate(() => JSON.stringify({ id: App.state.session.id, index: App.state.session.index, answers: App.state.session.answers }));
      await page.locator('#quiz-fullscreen').tap();
      await page.waitForFunction(() => !!document.fullscreenElement);
      await action('ask-lumi').tap();
      await page.locator('#chat-input').fill('정답 근거를 설명해 줘');
      await page.locator('#chat-send').tap();
      await page.waitForFunction(() => !document.getElementById('chat-send').disabled);
      for (const height of [280, 320, 420]) {
        const offsetTop = 120;
        // A software keyboard can resize only VisualViewport while the layout
        // viewport and media queries still report 844px. Keep that distinction.
        await page.evaluate(({ height, offsetTop }) => {
          const viewport = window.visualViewport;
          for (const [name, value] of Object.entries({ height, offsetTop, scale: 1 })) Object.defineProperty(viewport, name, { configurable: true, value });
          viewport.dispatchEvent(new Event('resize'));
          viewport.dispatchEvent(new Event('scroll'));
        }, { height, offsetTop });
        await page.locator('#chat-input').fill('첫 번째 보기의 뜻은 무엇인가요?\n다른 예문도 알려주세요.');
        const bounds = await page.evaluate(() => {
          const rect = id => { const r = document.getElementById(id).getBoundingClientRect(); return { top: r.top, bottom: r.bottom }; };
          const log = document.getElementById('chat-messages');
          return { layout: innerHeight, input: rect('chat-input'), send: rect('chat-send'), close: document.querySelector('#chat [data-action="close-chat"]').getBoundingClientRect().bottom, logBottom: log.getBoundingClientRect().bottom, scrolls: log.scrollHeight > log.clientHeight };
        });
        assert.equal(bounds.layout, 844, 'Keyboard test must leave the layout viewport unchanged');
        assert.ok(bounds.input.top >= offsetTop && bounds.send.bottom <= offsetTop + height, `Composer stays inside the visible viewport at ${width}×${height}`);
        assert.ok(bounds.logBottom <= bounds.input.top && bounds.close <= offsetTop + height, 'Messages, composer and close control do not overlap');
        assert.equal(bounds.scrolls, true, 'Long answers scroll inside the message log');
        if (height === 280) await page.screenshot({ path: path.join(shots, `portrait-${width}-keyboard-visual-only.png`) });
      }
      await page.evaluate(() => {
        const viewport = window.visualViewport;
        Object.defineProperty(viewport, 'scale', { configurable: true, value: 1.5 });
        viewport.dispatchEvent(new Event('resize'));
      });
      assert.equal(await page.evaluate(() => document.documentElement.style.getPropertyValue('--quiz-viewport-height')), '', 'Pinch zoom must not trigger keyboard layout resizing');
      await page.evaluate(() => {
        const viewport = window.visualViewport;
        for (const name of ['height', 'offsetTop', 'scale']) delete viewport[name];
        viewport.dispatchEvent(new Event('resize'));
      });
      await page.setViewportSize({ width, height: 500 });
      await fitDialog('#chat');
      await page.locator('#chat-input').fill('보기의 차이를 알려줘');
      const inputBox = await page.locator('#chat-input').boundingBox();
      const sendBox = await page.locator('#chat-send').boundingBox();
      assert.ok(inputBox.y >= 0 && sendBox.y + sendBox.height <= 500, 'Question form remains usable with a reduced keyboard viewport');
      await page.screenshot({ path: path.join(shots, `portrait-${width}-question-compact.png`) });
      await action('close-chat').tap();
      await page.setViewportSize({ width, height: 844 });
      await page.locator('#quiz-fullscreen').tap();
      await page.waitForFunction(() => !document.fullscreenElement);
      assert.equal(await page.evaluate(() => JSON.stringify({ id: App.state.session.id, index: App.state.session.index, answers: App.state.session.answers })), learningState, 'Fullscreen and keyboard changes preserve the active question and answers');
      for (const name of ['grammar-lecture', 'listening-lecture', 'review', 'records', 'settings']) { await route(name); await noOverflow(); }
    }
  }
  assert.deepEqual(errors, []);
  console.log(`QUIZ browser: ${inMemory ? 'in-memory HTML with a storage double (native file navigation/storage not verified)' : 'offline file'}, fullscreen enter/exit/external exit, all 7 study menus, sequential continuation, reverse review, key settings, export, Gemini context/signatures, same-folder audio, ${phone ? 'portrait touch at 360/390/430px, visual-only keyboard at 280/320/420px, 500px resized viewport' : 'desktop and mobile layout'} passed.`);
} finally { await browser.close(); if (fixtureDir) await fs.rm(fixtureDir, { recursive: true, force: true }); }
