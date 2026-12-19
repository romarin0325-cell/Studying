// Ways a run or a menu could get stuck, found by the 2026-12-20 review: each one is played
// through in the offline build the way a player would meet it.
import { instrument } from './helpers.mjs';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import { chromium } from 'playwright';

const root = new URL('../', import.meta.url), folder = new URL('artifacts/', root), file = new URL('recovery-offline.html', folder);
await fs.mkdir(folder, { recursive: true });
await fs.writeFile(file, instrument(await fs.readFile(new URL('dist/AstralBloom.html', root), 'utf8'),
  'globalThis.__run={get game(){return game},get paused(){return paused},get menus(){return menus},get art(){return art},profile,saved};'));
const browser = await chromium.launch(), checks = [];
async function open(setup, options = {}) {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 }, ...options }), errors = [];
  page.on('pageerror', e => errors.push(e.message)); await page.goto(file.href); await page.waitForFunction(() => globalThis.astralDiagnostics?.ready);
  await page.evaluate(setup); return { page, errors, click: s => page.locator(s).click(), focused: () => page.evaluate(() => document.activeElement?.id || document.activeElement?.dataset?.artifact || document.activeElement?.className || 'body') };
}
const wave = page => page.waitForFunction(() => __run.game?.phase === 'wave', null, { timeout: 20000 });
try {
  { // Relics that raise the power before the first frame.
    const { page, errors, click } = await open(() => { __run.saved.tutorial = true; __run.profile.owned = ['resurgence', 'miracle']; __run.profile.equipped = ['resurgence', 'miracle']; });
    await click('#dungeons'); await click('#challenge-mode'); await click('#challenge-done'); await click('#launch'); await wave(page);
    assert.deepEqual(await page.evaluate(() => [__run.game.challenge, __run.game.power]), [true, 5]);

    // The next dungeon's pictures fail once after a skipped quiz, then once after a chosen relic.
    const fail = () => page.evaluate(() => { const load = __run.art.ensureStage; __run.art.ensureStage = async () => { __run.art.ensureStage = load; throw new Error('offline'); }; });
    const toQuiz = async () => { await page.evaluate(() => { const g = __run.game; g.player.invincible = 999; g.room = 2; g.phase = 'quiz'; g.emit('quiz', { kind: 'grammar' }); }); };
    await fail(); await toQuiz(); await click('#quiz-decline'); await page.locator('#load-retry').waitFor();
    assert.equal(await page.evaluate(() => __run.game.stageIndex), 0); await click('#load-retry'); await wave(page);
    assert.equal(await page.evaluate(() => __run.game.stageIndex), 1); assert.equal(await page.locator('#modal').isHidden(), true);
    await page.evaluate(() => { const { menus } = __run; menus.quiz = (kind, title, done) => done(true); });
    await fail(); await toQuiz(); await click('#quiz-accept'); await page.locator('[data-challenge-artifact]').first().click(); await page.locator('#load-retry').waitFor();
    await click('#load-retry'); await wave(page);
    assert.deepEqual(await page.evaluate(() => [__run.game.stageIndex, __run.game.artifacts.size]), [2, 3]);
    assert.deepEqual(errors, []); checks.push('A challenge starts with power relics, and a failed picture load can be tried again without losing the run'); await page.close();
  }
  { // Restarting a random run draws a new guardian; Escape must not go back to the old fight.
    const { page, errors, click } = await open(() => { __run.saved.tutorial = true; });
    await click('#random-hero'); await click('#launch'); await click('#random-launch'); await wave(page);
    const hero = await page.evaluate(() => __run.game.heroIndex);
    await page.keyboard.press('Escape'); assert.equal(await page.locator('#resume').count(), 1);
    await page.keyboard.press('Escape'); assert.equal(await page.evaluate(() => __run.paused), false, 'Escape in the pause menu resumes');
    await page.keyboard.press('Escape'); await click('#restart'); await page.locator('#random-launch').waitFor(); await page.keyboard.press('Escape');
    assert.equal(await page.locator('#random-launch').count(), 1); assert.deepEqual(await page.evaluate(() => [__run.paused, __run.game.heroIndex]), [true, hero]);
    await click('#random-launch'); await page.waitForFunction(() => !__run.paused && __run.game.phase === 'wave', null, { timeout: 20000 });
    assert.deepEqual(errors, []); checks.push('Escape resumes only from the pause menu, never from the new random guardian'); await page.close();
  }
  { // A save that remembers only the ids of old mistakes, and the keyboard's place in the menus.
    const { page, errors, click, focused } = await open(() => { __run.profile.learning.mistakes = [{ id: 'vocab:1' }]; __run.profile.owned = ['dream', 'mask']; __run.profile.equipped = ['dream']; });
    await click('#library'); await click('[data-tab="mistakes"]'); assert.equal(await page.locator('#practice').isDisabled(), true);
    await page.evaluate(() => { __run.profile.learning.mistakes = [{ id: 'vocab:1' }, { id: 'vocab:2', kind: 'vocab', prompt: 'second', answer: '둘째', options: ['둘째', '셋째'] }]; __run.menus.library('mistakes'); });
    await click('#practice'); assert.equal(await page.locator('.quiz-prompt').innerText(), 'second'); await click('[data-answer="0"]'); await click('#quiz-continue'); await page.evaluate(() => __run.menus.closeModal());
    await click('#shop'); await page.keyboard.press('Escape'); assert.equal(await focused(), 'shop', 'a closed menu gives the focus back');
    await page.locator('[data-hero]').nth(2).focus(); await page.evaluate(() => { __run.profile.unlocks = Object.fromEntries([0, 1, 2, 3, 4, 6].map(i => [i, new Date().toLocaleDateString('sv')])); }); await page.locator('[data-weapon="1"]').focus(); await page.keyboard.press('Enter');
    assert.match(await focused(), /weapon-card/, 'choosing a weapon keeps the focus on it');
    await click('#equipment'); await page.locator('[data-slot="dream"]').focus(); await page.keyboard.press('Enter'); assert.equal(await focused(), 'dream', 'an emptied slot hands the focus to its relic');
    assert.deepEqual(errors, []); checks.push('Old mistakes without a question are skipped, and the keyboard focus never falls off the page'); await page.close();
  }
  { // Reduced motion shows the phase card for its whole time.
    const { page, errors, click } = await open(() => { __run.saved.tutorial = true; }, { reducedMotion: 'reduce' });
    await click('#launch'); if (await page.locator('#quiz-decline').count()) { await click('#quiz-decline'); await page.evaluate(() => { const d = new Date().toLocaleDateString('sv'); __run.profile.unlocks = Object.fromEntries([0, 1, 2, 3, 4, 6].map(i => [i, d])); }); await click('#launch'); }
    await wave(page); await page.evaluate(() => { const g = __run.game; g.startStage(0, 2); g.player.invincible = 999; g.spawnBoss(); g.phase = 'boss'; g.boss.y = 160; g.declareCard(0); });
    await page.waitForTimeout(700); const card = await page.locator('#spell-banner').evaluate(el => ({ shown: el.classList.contains('visible'), opacity: getComputedStyle(el).opacity }));
    assert.deepEqual(card, { shown: true, opacity: '1' }); assert.deepEqual(errors, []); checks.push('Reduced motion keeps the phase card readable'); await page.close();
  }
  { // The dark fairy throws the Night Rabbit's stars for every guardian.
    const { page, errors } = await open(() => {});
    await page.evaluate(() => __run.art.ensureGameplay({ stage: 0, hero: 0, challenge: false }));
    assert.ok(await page.evaluate(() => __run.art.dreamFx[1]?.naturalWidth > 0)); assert.deepEqual(errors, []); checks.push('The dark fairy\'s star is loaded for every guardian'); await page.close();
  }
  console.log(JSON.stringify({ checks }, null, 2));
} finally { await browser.close(); }
