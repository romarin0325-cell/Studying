import { SCORES } from './music.js';
// Sound engine (rewritten 2026-12-11, Claude). Everything is synthesized with Web Audio:
// no files, no codecs. The score data in music.js was written by GPT (AI worker task 1)
// and checked by docs/ai-workers/tools/score-check.mjs; the instruments, mix and every
// sound effect here are Claude's. Owner note: the old music was "quiet and drained".
// The fix is a real band (kick, snare, hats, bass, lead, arpeggio, pad), a louder bus,
// and impacts that duck the music so hits and explosions land.
const SCALES = { minor: 1, dorian: 1, phrygian: 1, harmonic: 1, major: 1, mixolydian: 1, lydian: 1 };
const MUSIC = .58; // music bus level; effects sit on top of it at full level
// Sound has its own dice: the shared Math.random decides draws and rewards, so it is left alone.
let noiseSeed = 0x2f6e2b1;
const noiseRandom = () => { noiseSeed = (Math.imul(noiseSeed, 1664525) + 1013904223) >>> 0; return noiseSeed / 4294967296; };
const hz = n => 440 * 2 ** ((n - 69) / 12);
const clampStage = n => Math.max(0, Math.min(11, Number.isFinite(n) ? n : 0));
// Melody and bass strings become note events: [step, offset, lengthInSteps].
function parseLine(bars) {
  const tokens = bars.flatMap(bar => String(bar).trim().split(/\s+/)), notes = [];
  let open = null;
  tokens.forEach((token, step) => {
    if (/^-?\d+$/.test(token)) { open = [step, Number(token), 1]; notes.push(open); }
    else if (token === '-' && open) open[2]++;
    else open = null;
  });
  return notes;
}
function compile(section) {
  const byStep = Array.from({ length: 128 }, () => ({ lead: null, bass: null }));
  for (const [step, offset, length] of parseLine(section.melody || [])) byStep[step].lead = [offset, length];
  for (const [step, offset, length] of parseLine(section.bassline || [])) byStep[step].bass = [offset, length];
  const drums = {};
  for (const k of ['kick', 'snare', 'hat', 'open', 'crash']) drums[k] = (section.drums?.[k] || []).join('').padEnd(128, '.').slice(0, 128);
  return { ...section, scale: SCALES[section.scale] ? section.scale : 'minor', byStep, drums };
}
const COMPILED = new Map();
const sectionFor = (stage, boss) => {
  const key = `${clampStage(stage)}${boss ? 'b' : 's'}`;
  if (!COMPILED.has(key)) COMPILED.set(key, compile(SCORES[clampStage(stage)]?.[boss ? 'boss' : 'stage'] || SCORES[0].stage));
  return COMPILED.get(key);
};

export class AudioDirector {
  constructor() {
    this.enabled = true; this.music = true; this.context = null; this.master = null; this.timer = null;
    this.stage = 0; this.boss = false; this.voices = 0; this.step = 0; this.next = 0; this.section = null; this.sectionKey = '';
    this.last = {}; this.starPitch = 0; this.starReset = 0;
  }
  async start() {
    if (!this.context) {
      const Audio = globalThis.AudioContext || globalThis.webkitAudioContext; if (!Audio) return;
      this.init(new Audio());
    }
    try { await this.context.resume(); } catch { return; }
    if (!this.timer) { this.next = this.context.currentTime + .08; this.timer = setInterval(() => this.schedule(), 25); }
  }
  // Menu sounds: short and quiet. They may open the audio, but never start the music.
  async ui(name, tone = '') {
    if (!this.enabled) return;
    if (!this.context) { const Audio = globalThis.AudioContext || globalThis.webkitAudioContext; if (!Audio) return; this.init(new Audio()); }
    if (this.context.state !== 'running') try { await this.context.resume(); } catch { return; }
    if (!this.ready() || !this.throttle(`ui ${name}`, .03)) return;
    const t = this.context.currentTime + .005;
    if (name === 'tap') { this.osc('sine', 1320, t, .07, .07, { end: 1760 }); return; }
    if (name === 'back') { this.osc('sine', 1180, t, .08, .06, { end: 780 }); return; }
    if (name === 'go') { this.hiss(t, .28, .12, { freq: 700, end: 5200, q: 1.2, attack: .1 }); [784, 1175, 1568].forEach((f, i) => this.osc('triangle', f, t + i * .05, .22, .08)); return; }
    if (name === 'dress') { this.hiss(t, .22, .1, { type: 'highpass', freq: 3200, end: 7800, attack: .05 }); [1568, 2093, 2637].forEach((f, i) => this.osc('sine', f, t + .04 + i * .045, .2, .045)); return; }
    if (name === 'reveal') {
      const notes = { epic: [523, 659, 784, 1047, 1319, 1568], rare: [587, 740, 880, 1175, 1480] }[tone] || [659, 831, 988, 1319];
      this.hiss(t, .4, .14, { freq: 500, end: 6000, q: 1, attack: .25 });
      notes.forEach((f, i) => { this.osc('triangle', f, t + .16 + i * .055, .42, .08); this.osc('sine', f * 2, t + .18 + i * .055, .3, .03); });
    }
  }
  // Builds the mixer on any context; the review page passes an OfflineAudioContext.
  init(c) {
    {
      this.context = c;
      this.master = c.createGain(); this.master.gain.value = this.enabled ? .62 : 0;
      const comp = c.createDynamicsCompressor(); comp.threshold.value = -16; comp.knee.value = 8; comp.ratio.value = 4; comp.attack.value = .003; comp.release.value = .16;
      this.master.connect(comp); comp.connect(c.destination);
      this.musicBus = c.createGain(); this.musicBus.gain.value = MUSIC;
      this.musicFilter = c.createBiquadFilter(); this.musicFilter.type = 'lowpass'; this.musicFilter.frequency.value = 18000; this.musicFilter.Q.value = .5;
      this.musicBus.connect(this.musicFilter); this.musicFilter.connect(this.master);
      this.sfxBus = c.createGain(); this.sfxBus.gain.value = 1; this.sfxBus.connect(this.master);
      // Lead echo: a dotted-eighth style delay gives the melody size without reverb cost.
      this.delay = c.createDelay(1); this.delay.delayTime.value = .27; const fb = c.createGain(); fb.gain.value = .28; const tone = c.createBiquadFilter(); tone.type = 'lowpass'; tone.frequency.value = 2600;
      this.delay.connect(tone); tone.connect(fb); fb.connect(this.delay); this.delaySend = c.createGain(); this.delaySend.gain.value = .32; this.delaySend.connect(this.delay); tone.connect(this.musicBus);
      const length = c.sampleRate; this.noise = c.createBuffer(1, length, c.sampleRate); const data = this.noise.getChannelData(0); for (let i = 0; i < length; i++) data[i] = noiseRandom() * 2 - 1;
      const real = new Float32Array(32), imag = new Float32Array(32); for (let n = 1; n < 32; n++) imag[n] = 2 * Math.sin(Math.PI * n * .25) / (Math.PI * n);
      this.pulseWave = c.createPeriodicWave(real, imag);
    }
    return this;
  }
  setEnabled(value) { this.enabled = value; if (this.master) this.master.gain.setTargetAtTime(value ? .62 : 0, this.context.currentTime, .04); }
  pause() { clearInterval(this.timer); this.timer = null; this.context?.suspend().catch(() => {}); }
  // Time stop, freezes and big hits muffle the band so the moment is felt.
  // app.js reports frozen time every frame; events add short muffles of their own.
  setFrozen(on) { this.frozen = !!on; this.applyMuffle(); }
  muffle(seconds) { if (!this.context) return; this.muffleUntil = Math.max(this.muffleUntil || 0, this.context.currentTime + seconds); this.applyMuffle(); }
  applyMuffle() {
    if (!this.musicFilter) return; const on = this.frozen || this.context.currentTime < (this.muffleUntil || 0);
    if (this.muffled === on) return; this.muffled = on;
    this.musicFilter.frequency.setTargetAtTime(on ? 650 : 18000, this.context.currentTime, on ? .05 : .25);
  }
  duck(depth = .35, hold = .25) {
    if (!this.musicBus) return; const g = this.musicBus.gain, t = this.context.currentTime;
    g.cancelScheduledValues(t); g.setTargetAtTime(MUSIC * depth, t, .01); g.setTargetAtTime(MUSIC, t + hold, .18);
  }
  ready() { return this.context && this.enabled && this.context.state === 'running'; }
  throttle(key, seconds) { const t = this.context.currentTime; if (t - (this.last[key] ?? -9) < seconds) return false; this.last[key] = t; return true; }

  // ------------------------------------------------------------ voices
  osc(type, freq, at, dur, gain, { end = null, out = this.sfxBus, attack = .004, detune = 0, filter = null, q = 1, filterEnd = null, curve = 'exp' } = {}) {
    if (this.voices > 90) return null;
    const c = this.context, o = c.createOscillator(), v = c.createGain();
    if (type === 'pulse') o.setPeriodicWave(this.pulseWave); else o.type = type;
    o.frequency.setValueAtTime(freq, at); if (end) o.frequency.exponentialRampToValueAtTime(Math.max(20, end), at + dur);
    if (detune) o.detune.value = detune;
    v.gain.setValueAtTime(.0001, at); v.gain.exponentialRampToValueAtTime(gain, at + attack);
    if (curve === 'hold') { v.gain.setValueAtTime(gain, at + dur * .7); v.gain.exponentialRampToValueAtTime(.0001, at + dur); }
    else v.gain.exponentialRampToValueAtTime(.0001, at + dur);
    let head = o;
    if (filter) { const f = c.createBiquadFilter(); f.type = 'lowpass'; f.frequency.setValueAtTime(filter, at); f.Q.value = q; if (filterEnd) f.frequency.exponentialRampToValueAtTime(filterEnd, at + dur); o.connect(f); head = f; }
    head.connect(v); v.connect(out); this.voices++;
    o.start(at); o.stop(at + dur + .03); o.onended = () => { this.voices--; o.disconnect(); if (head !== o) head.disconnect(); v.disconnect(); };
    return v;
  }
  hiss(at, dur, gain, { type = 'bandpass', freq = 2000, end = null, q = .8, out = this.sfxBus, attack = .002 } = {}) {
    if (this.voices > 90) return;
    const c = this.context, s = c.createBufferSource(), f = c.createBiquadFilter(), v = c.createGain();
    s.buffer = this.noise; s.loop = true; f.type = type; f.frequency.setValueAtTime(freq, at); f.Q.value = q; if (end) f.frequency.exponentialRampToValueAtTime(end, at + dur);
    v.gain.setValueAtTime(.0001, at); v.gain.exponentialRampToValueAtTime(gain, at + attack); v.gain.exponentialRampToValueAtTime(.0001, at + dur);
    s.connect(f); f.connect(v); v.connect(out); this.voices++;
    s.start(at, noiseRandom() * .5); s.stop(at + dur + .03); s.onended = () => { this.voices--; s.disconnect(); f.disconnect(); v.disconnect(); };
  }

  // ------------------------------------------------------------ band
  kick(at, accent) { const g = accent ? 1 : .82, m = this.musicBus; this.osc('sine', 160, at, .32, g * .95, { end: 42, out: m, attack: .002 }); this.hiss(at, .018, g * .35, { type: 'highpass', freq: 2200, out: m }); }
  snare(at, accent) { const g = accent ? 1 : .7, m = this.musicBus; this.hiss(at, .17, g * .5, { freq: 1900, q: .6, out: m }); this.hiss(at, .09, g * .25, { type: 'highpass', freq: 5000, out: m }); this.osc('triangle', 210, at, .09, g * .3, { end: 150, out: m }); }
  hat(at, accent, open) { this.hiss(at, open ? .24 : accent ? .05 : .032, (open ? .15 : accent ? .17 : .1), { type: 'highpass', freq: open ? 6500 : 7800, q: .7, out: this.musicBus }); }
  crash(at) { this.hiss(at, 1.4, .26, { type: 'highpass', freq: 4200, q: .5, out: this.musicBus }); this.hiss(at, .9, .12, { freq: 3000, q: .4, out: this.musicBus }); }
  bass(at, midi, dur, wave) {
    const type = wave === 'square' ? 'square' : wave === 'triangle' ? 'triangle' : 'sawtooth', f = hz(midi), len = Math.max(.08, dur * .95);
    this.osc(type, f, at, len, .3, { out: this.musicBus, filter: 1600, filterEnd: 380, q: 4, curve: 'hold' });
    this.osc('sine', f, at, len, .26, { out: this.musicBus, curve: 'hold' });
  }
  lead(at, midi, dur, wave) {
    const type = wave === 'saw' ? 'sawtooth' : wave === 'pulse' ? 'pulse' : wave === 'triangle' ? 'triangle' : 'square', f = hz(midi), len = Math.max(.07, dur * .96);
    const gain = type === 'triangle' ? .2 : .085;
    for (const d of type === 'triangle' ? [0] : [-7, 7]) {
      const v = this.osc(type, f, at, len, gain, { out: this.musicBus, filter: 5200, q: .7, curve: 'hold', detune: d });
      if (v) v.connect(this.delaySend);
    }
  }
  arp(at, midi, dur) { this.osc('square', hz(midi), at, dur * .8, .03, { out: this.musicBus, filter: 3400, filterEnd: 900 }); }
  pad(at, notes, dur) { for (const n of notes) this.osc('sawtooth', hz(n), at, dur, .022, { out: this.musicBus, filter: 1100, attack: .25, curve: 'hold', detune: (n % 3 - 1) * 6 }); }

  schedule() {
    if (!this.context || this.context.state !== 'running') return;
    const c = this.context; this.applyMuffle();
    if (this.next < c.currentTime - .3) this.next = c.currentTime + .02;
    this.fill(c.currentTime + .14);
  }
  fill(until) {
    while (this.next < until) {
      const key = `${clampStage(this.stage)}${this.boss ? 'b' : 's'}`;
      // Switch songs on a bar line so the change lands on a downbeat with a crash.
      if (key !== this.sectionKey && (this.step % 16 === 0 || !this.section)) { this.section = sectionFor(this.stage, this.boss); this.sectionKey = key; this.step = 0; this.fresh = true; }
      const s = this.section, sixteenth = 60 / s.bpm / 4, i = this.step % 128, at = this.next, bar = Math.floor(i / 16), slot = i % 16;
      if (this.music && this.enabled) {
        const d = s.drums, hit = (k, fn) => { const ch = d[k][i]; if (ch !== '.') fn(ch === 'o'); };
        hit('kick', a => this.kick(at, a)); hit('snare', a => this.snare(at, a));
        if (d.open[i] !== '.') this.hat(at, true, true); else hit('hat', a => this.hat(at, a, false));
        if (d.crash[i] !== '.' || this.fresh) this.crash(at);
        const e = s.byStep[i];
        if (e.bass) this.bass(at, s.root + e.bass[0], e.bass[1] * sixteenth, s.bass?.wave);
        if (e.lead) this.lead(at, s.root + e.lead[0] + (s.lead?.octave ?? 12), e.lead[1] * sixteenth, s.lead?.wave);
        const chord = s.chords[bar] || [0, 3, 7];
        if (s.arp !== false) { const k = slot % 4, n = k === 3 ? chord[1] + 12 : chord[k % chord.length]; this.arp(at, s.root + 12 + n, sixteenth); }
        if (slot === 0) this.pad(at, chord.map(n => s.root + n), sixteenth * 16);
      }
      this.fresh = false; this.step++; this.next += sixteenth;
    }
  }

  // ------------------------------------------------------------ effects
  // Every gameplay event has a sound. Rapid ones are throttled and pitch-varied so a
  // dense fight stays readable instead of turning into a single hiss.
  event(event) {
    if (!this.ready()) return;
    const t = this.context.currentTime, type = event.type, rnd = () => .94 + noiseRandom() * .12;
    switch (type) {
      case 'shot': {
        const heavy = event.heavy || ['lance', 'nightfall', 'darkglass'].includes(event.weapon);
        if (!this.throttle('shot', heavy ? .09 : .075)) return;
        if (heavy) { this.osc('sine', 190, t, .14, .2, { end: 60 }); this.hiss(t, .08, .14, { freq: 900, end: 300 }); }
        else if (event.weapon === 'laser') this.osc('sawtooth', 330 * rnd(), t, .06, .07, { filter: 1800 });
        else { this.osc('square', 1250 * rnd(), t, .045, .075, { end: 640, filter: 4200 }); this.hiss(t, .025, .12, { type: 'highpass', freq: 5000 }); }
        return;
      }
      case 'hit':
        if (!this.throttle('hit', .05)) return;
        if (event.heavy) { this.osc('sine', 240, t, .1, .4, { end: 90 }); this.hiss(t, .06, .5, { freq: 1500 }); }
        else { this.hiss(t, .04, .5, { freq: 3200 * rnd(), q: 1.1 }); this.osc('square', 2300 * rnd(), t, .03, .08, { end: 1500, filter: 6000 }); }
        return;
      case 'bossHit':
        if (!this.throttle('bossHit', .06)) return;
        this.hiss(t, .035, .38, { freq: 4200 * rnd(), q: 1.5 }); this.osc('triangle', 1700 * rnd(), t, .04, .1, { end: 1100 });
        return;
      case 'kill': {
        if (event.boss) return this.bigBoom(t, 1.7);
        const big = event.elite || event.miniboss, size = big ? 1 : .55;
        this.hiss(t, .32 * size + .08, .42 * size + .1, { type: 'lowpass', freq: 3800, end: 260, q: .7 });
        this.osc('sine', 260 * rnd(), t, .2 * size + .06, .3, { end: 48 });
        this.osc('square', 520 * rnd(), t, .05, .05, { end: 200, filter: 2500 });
        if (big) { this.duck(.5, .12); this.osc('sine', 90, t, .5, .35, { end: 32 }); }
        return;
      }
      case 'enemyShot':
        if (!this.throttle('enemyShot', .085)) return;
        this.osc('triangle', 620 * rnd(), t, .06, .1, { end: 1050 }); this.hiss(t, .035, .12, { freq: 2600 });
        return;
      case 'graze':
        if (!this.throttle('graze', .045)) return;
        this.osc('sine', 2900 * rnd(), t, .045, .1); this.hiss(t, .03, .16, { type: 'highpass', freq: 7000 });
        return;
      case 'cancel': {
        const n = Math.min(6, 2 + Math.floor((event.count || 1) / 8));
        for (let i = 0; i < n; i++) this.osc('sine', 1568 * 2 ** ((i * 4 + noiseRandom() * 2) / 12), t + i * .035, .16, .045);
        this.hiss(t, .25, .07, { type: 'highpass', freq: 6000 });
        return;
      }
      case 'starCollect': {
        if (!this.throttle('star', .05)) return;
        if (t > this.starReset) this.starPitch = 0; this.starReset = t + .5; this.starPitch = Math.min(14, this.starPitch + 1);
        this.osc('sine', 1046 * 2 ** ([0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28, 31, 33][this.starPitch] / 12), t, .1, .1);
        return;
      }
      case 'pickup':
        if (event.item === 'power') { this.osc('square', 880, t, .05, .05, { filter: 3000 }); this.osc('square', 1320, t + .05, .08, .05, { filter: 3000 }); }
        else [1046, 1568, 2093].forEach((f, i) => this.osc('sine', f, t + i * .05, .2, .06));
        return;
      case 'powerup': case 'heal': case 'revived':
        [523, 659, 784, 1046, 1318].forEach((f, i) => { this.osc('square', f, t + i * .055, .16, .05, { filter: 3800 }); this.osc('sine', f * 2, t + i * .055, .2, .03); });
        return;
      case 'hurt':
        this.duck(.12, .5); this.muffle(.5);
        this.hiss(t, .45, .55, { type: 'lowpass', freq: 2400, end: 200, q: .9 }); this.osc('sawtooth', 240, t, .5, .3, { end: 45, filter: 1400 }); this.osc('sine', 70, t, .6, .4, { end: 30 });
        return;
      case 'barrier': [880, 1320, 1760].forEach((f, i) => this.osc('sine', f, t + i * .06, .28, .06)); return;
      case 'barrierBreak': this.hiss(t, .3, .3, { type: 'highpass', freq: 3000 }); [2600, 1900, 3300].forEach((f, i) => this.osc('triangle', f, t + i * .02, .2, .07, { end: f * .6 })); return;
      case 'bomb':
        this.duck(.25, 1.1);
        this.hiss(t, .7, .38, { freq: 300, end: 5000, q: 1.2, attack: .3 });
        this.osc('sine', 110, t, 1.6, .45, { end: 28 });
        [0, 4, 7, 12].forEach(n => this.osc('sawtooth', hz(62 + n), t + .05, 1.1, .05, { filter: 2600, filterEnd: 500, curve: 'hold' }));
        return;
      case 'warning':
        for (let k = 0; k < 6; k++) this.osc('square', k % 2 ? 660 : 880, t + k * .42, .38, .07, { filter: 2400, curve: 'hold' });
        this.osc('sawtooth', 55, t, 2.6, .12, { filter: 300, attack: .4, curve: 'hold' });
        return;
      case 'sentinel': for (let k = 0; k < 3; k++) this.osc('square', k % 2 ? 660 : 880, t + k * .3, .26, .06, { filter: 2400, curve: 'hold' }); this.crash(t); return;
      case 'bossStart': case 'stage': this.crash(t); this.osc('sine', 80, t, .9, .4, { end: 35 }); return;
      case 'spellDeclare':
        this.duck(.4, .6);
        this.hiss(t, .65, .3, { freq: 400, end: 4200, q: 1.5, attack: .5 });
        [0, 7, 12, 16].forEach((n, i) => this.osc('sine', hz(76 + n), t + .55 + i * .02, 1.1, .07));
        this.osc('sine', 70, t + .6, .8, .5, { end: 30 }); this.hiss(t + .6, .5, .2, { type: 'lowpass', freq: 1200, end: 200 });
        return;
      case 'spellBreak':
        for (let i = 0; i < 9; i++) { const at = t + noiseRandom() * .2; this.osc('triangle', 2200 + noiseRandom() * 2600, at, .12 + noiseRandom() * .15, .05, { end: 900 }); }
        this.hiss(t, .45, .3, { type: 'highpass', freq: 4200 });
        if (event.bonus > 0) [784, 988, 1175, 1568].forEach((f, i) => this.osc('square', f, t + .25 + i * .08, .25, .055, { filter: 4000 }));
        return;
      case 'bonusFailed': [622, 466].forEach((f, i) => this.osc('triangle', f, t + i * .14, .22, .06)); return;
      case 'laserFire': this.duck(.6, .3); this.osc('sawtooth', 110, t, .55, .16, { filter: 3000, filterEnd: 400 }); this.osc('sawtooth', 221, t, .5, .1, { filter: 2400, filterEnd: 500 }); this.hiss(t, .4, .22, { freq: 1600, end: 500 }); return;
      case 'charge': if (this.throttle('charge', .2)) this.osc('sine', 300, t, .75, .07, { end: 1900, attack: .3 }); return;
      case 'hazardFire': {
        if (!this.throttle('hazard', .07)) return;
        const style = event.style;
        if (style === 'crack' || style === 'slam') { this.duck(.5, .15); this.osc('sine', 95, t, .45, .5, { end: 32 }); this.hiss(t, .5, .32, { type: 'lowpass', freq: 900, end: 150 }); }
        else if (style === 'beam' || style === 'pillar') { this.osc('sawtooth', 160, t, .45, .12, { filter: 2400, filterEnd: 400 }); this.hiss(t, .4, .18, { freq: 2000, end: 600 }); }
        else { this.osc('sine', 140, t, .3, .35, { end: 45 }); this.hiss(t, .3, .25, { type: 'lowpass', freq: 2600, end: 300 }); }
        return;
      }
      case 'danger': for (let k = 0; k < 3; k++) this.osc('square', 1180, t + k * .16, .1, .05, { filter: 3000 }); return;
      case 'curseBurst': this.osc('triangle', 1400, t, .25, .07, { end: 2400 }); this.hiss(t, .2, .12, { type: 'highpass', freq: 4000 }); return;
      case 'chime': if (this.throttle('chime', .08)) this.osc('sine', 1760 * rnd(), t, .35, .05); return;
      case 'ward': this.osc('sine', 880, t, .3, .05, { end: 1320 }); return;
      case 'zone': this.osc('triangle', 520, t, .3, .05, { end: 780 }); return;
      case 'bounce': if (this.throttle('bounce', .06)) this.osc('square', 1500 * rnd(), t, .04, .03, { end: 2200, filter: 4000 }); return;
      case 'roomClear': [659, 784, 988].forEach((f, i) => this.osc('square', f, t + i * .07, .2, .05, { filter: 3600 })); return;
      case 'sentinelDefeated': this.bigBoom(t, 1.1); return;
      case 'bossDefeated': this.bigBoom(t, 2.2); [523, 659, 784, 1046].forEach((f, i) => this.osc('square', f, t + 1 + i * .12, .5, .06, { filter: 4000 })); return;
      case 'victory': [523, 659, 784, 1046, 1318, 1568].forEach((f, i) => this.osc('square', f, t + i * .1, .5, .055, { filter: 4000 })); return;
      case 'defeat': [392, 349, 311, 233].forEach((f, i) => this.osc('triangle', f, t + i * .22, .5, .08)); return;
      case 'sfx': return this.named(event, t, rnd);
    }
  }
  bigBoom(t, size) {
    this.duck(.15, .5 * size);
    this.osc('sine', 120, t, .9 * size, .6, { end: 26 });
    this.hiss(t, .9 * size, .6, { type: 'lowpass', freq: 5000, end: 120, q: .6 });
    this.hiss(t + .05, 1.2 * size, .2, { type: 'highpass', freq: 3000 });
    for (let k = 1; k < Math.round(size * 3); k++) { const at = t + k * .16 + noiseRandom() * .08; this.osc('sine', 90 + noiseRandom() * 60, at, .4, .3, { end: 35 }); this.hiss(at, .35, .25, { type: 'lowpass', freq: 2600, end: 220 }); }
  }
  // Named one-shots used by hero bombs, weapons and spell cards (g.sfx(name)).
  named(event, t, rnd) {
    switch (event.name) {
      case 'boom':
        if (event.big) return this.bigBoom(t, 1);
        if (event.small) { if (this.throttle('smallBoom', .05)) { this.osc('sine', 180, t, .2, .28, { end: 50 }); this.hiss(t, .2, .2, { type: 'lowpass', freq: 2600, end: 300 }); } return; }
        this.duck(.4, .2); this.osc('sine', 130, t, .45, .45, { end: 36 }); this.hiss(t, .45, .38, { type: 'lowpass', freq: 3800, end: 200 }); return;
      case 'charge': if (this.throttle('charge', .2)) this.osc('sine', 300, t, .75, .07, { end: 1900, attack: .3 }); return;
      case 'chime': if (this.throttle('chime', .07)) { this.osc('sine', 1568 * rnd(), t, .5, .06); this.osc('sine', 2349 * rnd(), t, .35, .03); } return;
      case 'echo': [1, .6, .36].forEach((g, i) => this.osc('triangle', 990, t + i * .14, .2, .06 * g)); return;
      case 'flare': this.hiss(t, .35, .25, { freq: 800, end: 4800, attack: .05 }); this.osc('sine', 600, t, .35, .08, { end: 1800 }); return;
      case 'lock': this.osc('square', 1600, t, .05, .05, { filter: 4000 }); this.osc('square', 1600, t + .08, .05, .05, { filter: 4000 }); return;
      case 'lullaby': [1046, 880, 784, 659, 784, 880].forEach((f, i) => this.osc('sine', f, t + i * .2, .5, .06)); this.muffle(2.6); return;
      case 'pop': if (this.throttle('pop', .05)) this.osc('sine', 700 * rnd(), t, .08, .1, { end: 1400 }); return;
      case 'roar': this.duck(.3, .6); this.osc('sawtooth', 70, t, .9, .2, { filter: 700, filterEnd: 200 }); this.hiss(t, .8, .3, { type: 'lowpass', freq: 900, end: 200 }); return;
      case 'slash': if (this.throttle('slash', .04)) { // the third, heavy cut is lower and longer than the two before it
        const heavy = event.heavy !== false; this.hiss(t, heavy ? .2 : .09, heavy ? .3 : .17, { freq: (heavy ? 2300 : 3600) * rnd(), end: heavy ? 700 : 1700, q: 1.8 }); this.osc('sawtooth', heavy ? 760 : 1250, t, heavy ? .1 : .05, heavy ? .06 : .03, { end: heavy ? 220 : 600, filter: 3000 });
      } return;
      case 'tick': if (this.throttle('tick', .03)) this.osc('square', 2400 * rnd(), t, .025, .04, { filter: 5000 }); return;
      case 'whoosh': if (this.throttle('whoosh', .08)) this.hiss(t, .35, .22, { freq: 500, end: 3200, q: 1, attack: .12 }); return;
      case 'zap': this.osc('sawtooth', 1400, t, .12, .08, { end: 200, filter: 4000 }); this.hiss(t, .1, .12, { type: 'highpass', freq: 3000 }); return;
    }
  }
}
