import { clamp, EVENT_DUNGEONS } from './content.js';
import { createArtUrls } from './art-manifest.js';
import { TAU, BULLET_KINDS, laserSegment, laserHitWidth } from './danmaku.js';
import { traitMeter } from './traits.js';
import { MELEE, meleeReach, meleeTarget } from './arsenal.js';
// Renderer (rewritten 2026-12-11, Claude). Draw order is chosen for readability first:
// world → spell field → danger telegraphs → enemies → player shots → effects → player →
// lasers → enemy bullets (always on top) → text and screen overlays.
const UNDER = new Set(['rewind','pillar','blanket','phoenix','midnightclock','eclipse','constellation','infinity','detonation','ward']);
const BEHIND = new Set(['blanket']); // even the enemies are drawn over these
// Where the painted crescent sits in its picture: the centre of its outer edge and its two radii.
const SLASH_ART = { x: .495, y: .61, rx: .421, ry: .381, half: 1.87 };
// The baked blade's picture in shares of her reach, measured from the point it turns around.
const FAN_BOX = { left: -.86, top: -1.2, w: 1.72, h: .98 };
const HAND_COLORS = { flying: '#bcd8ff', frozen: '#f6c2f2', released: '#ffffff' };
const SPECIAL_MARKS = ['', 'Ⅲ', '', '✿', '↔', '◇'];
// Head landmarks exclude horns, ears, trailing hair and halos. Larger bodies stay larger.
export const BOSS_PRESENTATION = [
  {size:164,offsetY:0},{size:164,offsetY:0},{size:164,offsetY:0},
  {size:164,offsetY:0},{size:164,offsetY:0},{size:184,offsetY:0},
  {size:190,offsetY:3},{size:156,offsetY:1},{size:218,offsetY:17},
  {size:190,offsetY:13},{size:246,offsetY:44},{size:200,offsetY:11}
];
// Spell-card fields. A declared card darkens the world and paints its own scene
// behind the bullets, so each card reads as a picture and not just a timer.
const BACKDROPS = {
  prism: { image: 'prism', tint: '#8fe9ff', tint2: '#c79bff', base: '#081026', spin: .05, size: 900 },
  rose: { image: 'petals', tint: '#ff8fc4', tint2: '#ffd1e6', base: '#1d0816', spin: -.12, size: 1100 },
  glass: { image: 'prism', tint: '#ffd1ec', base: '#140a1d', spin: .03, size: 1000, extra: 'shards' },
  garden: { image: 'petals', tint: '#ffd27a', tint2: '#9ff0b0', base: '#0a180f', spin: .09, size: 1100 },
  sea: { image: 'nebula', tint: '#3fa8ff', base: '#03122a', spin: .02, size: 1200, extra: 'sea' },
  abyss: { image: 'nebula', tint: '#b06bff', tint2: '#5d7bff', base: '#0a0418', spin: .025, size: 1300, extra: 'stars' },
  dawn: { image: 'godrays', tint: '#ffe7a8', base: '#171006', spin: .03, size: 1100, extra: 'horizon' },
  candy: { image: 'petals', tint: '#ffb3e1', tint2: '#9fe8ff', base: '#1c0b1d', spin: .15, size: 1000 },
  gold: { image: 'godrays', tint: '#ffd36b', base: '#181003', spin: .04, size: 1100, extra: 'glints' },
  ember: { image: 'godrays', tint: '#ff7a3d', base: '#1a0604', spin: -.03, size: 1100, extra: 'embers' },
  earth: { image: 'nebula', tint: '#c98d4e', base: '#130c05', spin: .01, size: 1200, extra: 'cracks' },
  clock: { image: 'clockwork', tint: '#bcd8ff', base: '#060a1b', spin: .04, size: 760, extra: 'clock' },
  stars: { image: 'nebula', tint: '#9fb6ff', tint2: '#e0b8ff', base: '#04061a', spin: .015, size: 1300, extra: 'stars' }
};
const FX_INDEX = {
  explosion: ['combatFx', 0], hitspark: ['combatFx', 1], shockwave: ['combatFx', 2], stardust: ['combatFx', 3],
  spellcircle: ['spellFx', 0], dangersigil: ['spellFx', 1], godrays: ['spellFx', 2], beam: ['spellFx', 3],
  prism: ['spellBackdrops', 0], petals: ['spellBackdrops', 1], nebula: ['spellBackdrops', 2], clockwork: ['spellBackdrops', 3],
  slash: ['lunaFx', 0], streak: ['lunaFx', 1], moon: ['lunaFx', 2], shatter: ['lunaFx', 3],
  knife: ['heroFx', 0], sunflare: ['heroFx', 1], shadowburst: ['heroFx', 2], eclipse: ['heroFx', 3],
  dreamfield: ['nightFx', 0], moonrabbit: ['nightFx', 1], quilt: ['nightFx', 2], dreamburst: ['nightFx', 3],
  dreamseed: ['dreamFx', 0], lullstar: ['dreamFx', 1], sleepmoon: ['dreamFx', 2], sleepmark: ['dreamFx', 3]
};
// Luna's pictures, each at the one size it is kept at, and the violet-black laid under them:
// light alone turns plain white over a pale enemy, so every cut brings its own shadow.
const LUNA_ART = { slash: 512, streak: 512, moon: 128, shatter: 256, knife: 128, shadowburst: 256, eclipse: 512 };
// The Night Rabbit's pictures and the one size each is kept at.
const NIGHT_ART = { dreamfield: 512, moonrabbit: 512, quilt: 512, dreamburst: 512, dreamseed: 128, lullstar: 128, sleepmoon: 256, sleepmark: 64 };
const LUNA_SHADE = '#1a0838', LUNA_SHADOW = '#8d2bff', SHADED = ['slash', 'streak', 'shatter'], SWEEPS = 8, OPENED = 3;
const FONT = '"Astral Sans","Noto Sans KR",sans-serif'; // the same typeface as the menus, embedded by the build
const ease = q => 1 - Math.pow(1 - clamp(q, 0, 1), 3);
const hash = n => { const x = Math.sin(n * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); };
// Parsed once per colour: these run for several things every frame.
const RGB = new Map(), WHITE = [255, 255, 255];
function rgb(color) {
  if (typeof color !== 'string' || color[0] !== '#') return WHITE;
  let out = RGB.get(color); if (out) return out;
  let h = color.slice(1); if (h.length === 3 || h.length === 4) h = h.slice(0, 3).split('').map(x => x + x).join('');
  const n = parseInt(h.slice(0, 6), 16); out = Number.isFinite(n) ? [n >> 16 & 255, n >> 8 & 255, n & 255] : WHITE;
  RGB.set(color, out); return out;
}
const rgba = (color, a) => { const [r, g, b] = rgb(color); return `rgba(${r},${g},${b},${a})`; };
// All lightened colours use white and one of four fixed blend amounts.
const highlights = new Map();
function lighten(color, amount) {
  let palette = highlights.get(amount);
  if (!palette) highlights.set(amount, palette = new Map());
  if (!palette.has(color)) {
    const parts = rgb(color).map(v => Math.round(v + (255 - v) * amount));
    palette.set(color, 'rgb(' + parts.join(',') + ')');
  }
  return palette.get(color);
}
const warm = color => { const [r, g, b] = rgb(color); return r > 200 && b < r - 40 && g > 90; };
function star(c, x, y, r, points = 4, rotation = 0, inner = .38) {
  c.beginPath();
  for (let i = 0; i < points * 2; i++) { const a = i * Math.PI / points + rotation - Math.PI / 2, d = i % 2 ? r * inner : r; const px = x + Math.cos(a) * d, py = y + Math.sin(a) * d; if (!i) c.moveTo(px, py); else c.lineTo(px, py); }
  c.closePath();
}
const canvas = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; };
const ART_KEYS = ['heroes', 'bosses', 'enemies', 'worlds', 'companions', 'secrets', 'sentinels', 'relics', 'tides', 'astea', 'bloomFx', 'costumes', 'combatFx', 'spellFx', 'spellBackdrops', 'lunaFx', 'heroFx', 'nightFx', 'dreamFx'];

export async function loadArt() {
  const urls = createArtUrls(globalThis.ASTRAL_ASSET_ROOT || 'dist/assets');
  const result = { ...urls };
  for (const key of ART_KEYS) result[key] = Array(urls[key].length);
  const pending = new Map();
  const imageFor = url => {
    if (!pending.has(url)) pending.set(url, new Promise((resolve, reject) => {
      const image = new Image(); image.decoding = 'async';
      image.onload = () => { assign(url, image); resolve(); };
      image.onerror = () => { pending.delete(url); reject(new Error('그림을 불러올 수 없어요.')); };
      image.src = url;
    }));
    return pending.get(url);
  };
  const assign = (url, image) => {
    for (const key of ART_KEYS) urls[key].forEach((value, index) => { if (value === url) result[key][index] = image; });
    if (urls.dark === url) result.dark = image;
    if (urls.sigil === url) result.sigil = image;
    if (urls.darkFairy === url) result.darkFairy = image;
    if (urls.holyFlame === url) result.holyFlame = image;
  };
  const loadQueued = async paths => {
    const queue = [...new Set(paths.filter(Boolean))]; let cursor = 0;
    const worker = async () => { while (cursor < queue.length) { const url = queue[cursor++]; await imageFor(url); } };
    await Promise.all(Array.from({ length: Math.min(3, queue.length) }, worker));
  };
  result.ensureStage = async stage => {
    const event = EVENT_DUNGEONS.find(dungeon => dungeon.id === stage);
    const enemyIndex = event?.specialType ?? stage;
    await loadQueued([urls.worlds[stage], urls.bosses[stage], urls.enemies[enemyIndex], urls.sentinels[enemyIndex]]);
  };
  result.ensureGameplay = async ({ stage, hero, challenge, costumeIndex = -1 }) => {
    await loadQueued([urls.heroes[hero], urls.heroes[1], urls.costumes[costumeIndex], urls.dark, urls.sigil, urls.companions[3], urls.darkFairy, urls.dreamFx[1], urls.holyFlame, ...urls.bloomFx, ...urls.combatFx, ...urls.spellFx, ...urls.spellBackdrops,
      ...(hero === 0 ? [urls.heroFx[1]] : hero === 1 ? [...urls.lunaFx, urls.heroFx[0], urls.heroFx[2], urls.heroFx[3]] : hero === 6 ? [...urls.nightFx, ...urls.dreamFx] : [])]);
    await result.ensureStage(stage);
    if (challenge) void result.ensureStage(stage + 1).catch(() => {}); // retry on entry
  };
  // A transparent cached effect keeps the hitbox readable without per-frame filters.
  const barrier = canvas(192, 192), bc = barrier.getContext('2d');
  const glow = bc.createRadialGradient(96, 96, 58, 96, 96, 88); glow.addColorStop(0, '#79eaff00'); glow.addColorStop(.75, '#79eaff22'); glow.addColorStop(1, '#79eaff00'); bc.fillStyle = glow; bc.fillRect(0, 0, 192, 192);
  bc.strokeStyle = '#a8f5ff'; bc.lineWidth = 2; bc.beginPath(); bc.arc(96, 96, 77, 0, TAU); bc.stroke();
  bc.strokeStyle = '#6ddcfb66'; bc.lineWidth = 1; bc.beginPath(); bc.arc(96, 96, 71, 0, TAU); bc.stroke();
  for (let i = 0; i < 6; i++) { const a = i * TAU / 6; bc.fillStyle = '#d9ffff'; star(bc, 96 + Math.cos(a) * 77, 96 + Math.sin(a) * 77, 6, 4, a); bc.fill(); }
  result.barrier = barrier;
  return result;
}

export class Renderer {
  // The renderer's fields come in three kinds. LIVE is what drawing changes from frame to frame
  // (fades, cut-ins, trails, shake offset); prewarm puts these back. CACHE holds finished
  // pictures that only ever grow by name, colour and size. SETUP is the canvas and its scale.
  // A test checks every field is in exactly one list, so a new field cannot slip past prewarm.
  static LIVE = ['spellFade', 'spellKey', 'spellBaked', 'trail', 'trailClock', 'reachGlow', 'cutin', 'declareCut', 'breakFx', 'hurt', 'warnBanner', 'lightTrails', 'ox', 'oy', 'slowFrames'];
  static CACHE = ['glows', 'bulletSprites', 'crops', 'fxBoxes', 'strip', 'tints', 'silhouettes', 'hatches', 'stillWorld', 'warmed', 'faults'];
  static SETUP = ['canvas', 'c', 'art', 'width', 'height', 'quality', 'scaleX', 'scaleY', 'motes', 'streaks'];
  constructor(element, art) {
    this.canvas = element; this.c = element.getContext('2d', { alpha: false }); this.art = art;
    this.width = 450; this.height = 900; this.quality = 1; this.slowFrames = 0;
    this.glows = new Map(); this.bulletSprites = new Map(); this.crops = new WeakMap(); this.fxBoxes = new Map(); this.warmed = new Set(); this.strip = null; this.ox = 0; this.oy = 0; this.tints = new Map(); this.silhouettes = new WeakMap(); this.hatches = new Map(); this.stillWorld = null;
    this.spellFade = 0; this.spellKey = null; this.trail = []; this.trailClock = 0; this.cutin = null; this.declareCut = null; this.hurt = 0; this.warnBanner = 0; this.breakFx = null; this.lightTrails = [[], []];
    this.motes = Array.from({ length: 40 }, (_, i) => ({ x: hash(i) * 450, y: hash(i + 50) * 1100, r: .6 + hash(i + 9) * 1.6, speed: 14 + hash(i + 3) * 30 }));
    this.streaks = Array.from({ length: 22 }, (_, i) => ({ x: hash(i + 200) * 450, y: hash(i + 300) * 1300, len: 50 + hash(i + 400) * 120, speed: 700 + hash(i + 500) * 900, w: .6 + hash(i + 600) * 1.3 }));
    this.faults = new Map();
    this.resize();
  }
  resize() {
    const box = this.canvas.getBoundingClientRect();
    this.height = clamp(450 * box.height / Math.max(1, box.width), 650, 1100);
    const ratio = Math.min(globalThis.devicePixelRatio || 1, this.quality ? 1.75 : 1);
    const w = Math.round(box.width * ratio), h = Math.round(box.height * ratio);
    if (this.canvas.width !== w) this.canvas.width = w;
    if (this.canvas.height !== h) this.canvas.height = h;
    this.scaleX = this.canvas.width / 450; this.scaleY = this.canvas.height / this.height;
  }
  // Called for every game event (app.js passes the event object too).
  feedback(type, event = {}) {
    if (type === 'hurt') this.hurt = 1;
    if (type === 'bomb') this.cutin = { t: 0, kind: event.holyflame ? 'holy' : event.corona ? 'corona' : 'hero' };
    if (type === 'spellDeclare') this.declareCut = { t: 0 };
    if (type === 'warning') this.warnBanner = 3;
    if (type === 'spellBreak') this.breakFx = { t: 0, bonus: event.bonus || 0, failed: !!event.failed, timeout: !!event.timeout };
    if (type === 'stage') { this.spellFade = 0; this.trail.length = 0; }
  }
  // The first bomb of a run draws pictures nothing has drawn yet: the hero's cut-in at full
  // size, tinted effect art, trimmed copies. Making them then froze that frame on phones. So
  // while the loading screen is still up, a throwaway game of the same setup fires one bomb and
  // it is drawn here until the bomb has finished. Every field in Renderer.LIVE (what drawing
  // changes from frame to frame) is copied deeply first and put back afterwards, so nothing of
  // the throwaway game reaches the real one; only the picture caches keep what was built. The
  // same setup is warmed once (key), since its pictures are cached by then.
  prewarm(makeGame, key = null) {
    if (key !== null && this.warmed.has(key)) return 0;
    const live = structuredClone(Object.fromEntries(Renderer.LIVE.map(name => [name, this[name]]))), faults = [...this.faults];
    let drawn = 0;
    try {
      // Copying the canvas out makes the browser really paint each warm-up frame instead of
      // dropping it unseen, so pictures are decoded and scaled now. No pixels are read back.
      const flush = Object.assign(document.createElement('canvas'), { width: 1, height: 1 }).getContext('2d');
      const g = makeGame(event => { if (event.type === 'bomb') this.feedback('bomb', event); });
      // Sparse warm-up frames can miss a hand's short flight before it freezes.
      if (g.weapon === 'stillhand') for (const color of Object.values(HAND_COLORS)) this.glow(color);
      if (g.weapon === 'laser') { this.beamArt('halo'); this.beamArt('core'); this.art2d('sunflare', 256); }
      if (g.heroIndex === 1) for (const name of Object.keys(LUNA_ART)) { this.art2d(name, LUNA_ART[name]); if (SHADED.includes(name)) this.art2d(name, 256, LUNA_SHADE); }
      if (g.heroIndex === 6) { for (const name of Object.keys(NIGHT_ART)) this.art2d(name, NIGHT_ART[name]); this.sleeper(); }
      if (g.weapon === 'melee') { this.edgeArt(); for (const look of ['thin', 'thin-shade', 'full', 'full-shade', 'full-shadow']) for (let i = 0; i <= SWEEPS; i++) this.blade(look, i); }
      const busy = () => g.bombTime > 0 || this.cutin || g.timers.some(timer => timer.bomb);
      // Into the first wave for a few seconds, so the bomb has enemies and bullets to hit.
      for (let i = 0, wave = 0; i < 600 && wave < 240; i++) { g.player.invincible = 9; g.update(1 / 60); if (g.phase !== 'intro') wave++; }
      g.bombs = Math.max(1, g.bombs); g.player.invincible = 9;
      // Up to eight seconds of the bomb, then one more second for its last bursts to fade.
      if (g.bomb()) for (let i = 0, after = 0; i < 480 && after < 60; i++) {
        g.player.invincible = 9; g.update(1 / 60); if (!busy()) after++;
        if (i % 30 === 0) { this.render(g, .25); flush.drawImage(this.canvas, 0, 0, 1, 1); drawn++; }
      }
    } catch { /* a warm-up that fails only means the first bomb pays the cost, as before */ }
    Object.assign(this, live); this.faults.clear(); for (const [name, error] of faults) this.faults.set(name, error);
    if (key !== null && drawn) {
      // The key includes viewport height and loadout. Keep recent retries bounded.
      if (this.warmed.size >= 64) this.warmed.delete(this.warmed.values().next().value);
      this.warmed.add(key);
    }
    return drawn;
  }
  observeFrame(dt) {
    this.slowFrames = dt > .026 ? this.slowFrames + 1 : Math.max(0, this.slowFrames - .3);
    if (this.slowFrames > 75 && this.quality) { this.quality = 0; this.resize(); }
  }

  // ------------------------------------------------------------ cached sprites
  glow(color) {
    if (this.glows.has(color)) return this.glows.get(color);
    const im = canvas(64, 64), c = im.getContext('2d'), g = c.createRadialGradient(32, 32, 1, 32, 32, 32);
    g.addColorStop(0, '#ffffff'); g.addColorStop(.14, rgba(color, 1)); g.addColorStop(.38, rgba(color, .5)); g.addColorStop(1, rgba(color, 0));
    c.fillStyle = g; c.fillRect(0, 0, 64, 64); this.glows.set(color, im); return im;
  }
  glowAt(color, x, y, size, alpha = 1) { if (alpha <= 0) return; const c = this.c; c.globalAlpha = alpha; c.drawImage(this.glow(color), x - size / 2, y - size / 2, size, size); c.globalAlpha = 1; }
  fxImage(name) { const entry = FX_INDEX[name]; return entry ? this.art[entry[0]]?.[entry[1]] || null : null; }
  // GPT effect art recoloured: greyscale, multiplied by the colour, hot centre kept.
  tint(name, color, size = 256) {
    const image = this.fxImage(name); if (!image) return null;
    let byName = this.tints.get(name); if (!byName) this.tints.set(name, byName = new Map());
    let bySize = byName.get(color); if (!bySize) byName.set(color, bySize = new Map());
    let out = bySize.get(size); if (out) return out;
    out = canvas(size, size); const c = out.getContext('2d');
    c.drawImage(image, 0, 0, size, size);
    c.globalCompositeOperation = 'saturation'; c.fillStyle = '#808080'; c.fillRect(0, 0, size, size);
    const grey = canvas(size, size); grey.getContext('2d').drawImage(out, 0, 0);
    c.globalCompositeOperation = 'multiply'; c.fillStyle = color; c.fillRect(0, 0, size, size);
    c.globalCompositeOperation = 'lighter'; c.globalAlpha = .32; c.drawImage(grey, 0, 0);
    bySize.set(size, out); return out;
  }
  // Attack art kept in its own colours at one size, or filled with one colour as a shade.
  art2d(name, size, shade = null) {
    const image = this.fxImage(name); if (!image) return null;
    let byName = this.tints.get(name); if (!byName) this.tints.set(name, byName = new Map());
    const key = shade || 'own'; let bySize = byName.get(key); if (!bySize) byName.set(key, bySize = new Map());
    let out = bySize.get(size); if (out) return out;
    out = canvas(size, size); const c = out.getContext('2d'); c.imageSmoothingQuality = 'high';
    for (let i = shade ? 3 : 1; i > 0; i--) c.drawImage(image, 0, 0, size, size); // a shade is laid thick, so it holds on white
    if (shade) { c.globalCompositeOperation = 'source-atop'; c.fillStyle = shade; c.fillRect(0, 0, size, size); }
    bySize.set(size, out); return out;
  }
  // One cut of the Assassin's blade, baked once for each look and step. The slash picture is a half
  // moon; here it is bent onto her fan slice by slice, so its rim is exactly her reach. It is thin
  // where the cut begins and swells towards where it ends: a stroke, not a dome. The blade runs
  // ahead until OPENED, then the trail follows it out. 'thin' is a quick cut, 'full' the heavy
  // one; '-shade' and '-shadow' are one flat colour.
  blade(look, step) {
    if (!this.fxImage('slash')) return null;
    let byName = this.tints.get('blade'); if (!byName) this.tints.set('blade', byName = new Map());
    const key = `${look} ${step}`; if (byName.has(key)) return byName.get(key).get(0);
    const [shape, flat] = look.split('-'), R = flat === 'shade' ? 120 : 230, N = 56, slice = MELEE.half * 2 / N, bend = SLASH_ART.half / MELEE.half, deep = shape === 'thin' ? .95 : 1.55, soft = .2;
    const lead = (step + 1) / (OPENED + 1) * (1 + soft), tail = Math.max(0, step - OPENED) / (SWEEPS - OPENED + 1) * (1 + soft) - soft;
    const out = canvas(Math.ceil(FAN_BOX.w * R), Math.ceil(FAN_BOX.h * R)), c = out.getContext('2d'), art = this.art2d('slash', 512), w = R / SLASH_ART.rx, h = R / SLASH_ART.ry, half = Math.tan(slice / 2);
    const box = [1, 1, -1, -1], cover = (x, y) => { box[0] = Math.min(box[0], x); box[1] = Math.min(box[1], y); box[2] = Math.max(box[2], x); box[3] = Math.max(box[3], y); };
    c.globalCompositeOperation = 'lighter'; // neighbouring slices add up to one seamless picture
    for (let i = 0; i < N; i++) {
      const at = (i + .5) / N, seen = clamp((lead - at) / soft, 0, 1) * clamp((at - tail) / soft, 0, 1), a = (at * 2 - 1) * MELEE.half; if (!seen) continue;
      const belly = Math.pow(at / .7, .95) * Math.pow((1 - at) / .3, .41), thick = deep * (.1 + .9 * belly), inner = R * Math.max(0, 1 - thick * .8); // short of the far side of the half moon
      for (const r of [inner / R, 1.2]) cover(Math.sin(a) * r, -Math.cos(a) * r);
      for (const alpha of flat ? [1] : [1, .8, .5 * belly]) {
        c.save(); c.translate(-FAN_BOX.left * R, -FAN_BOX.top * R); c.rotate(a); c.beginPath(); for (const [x, y] of [[-1, inner], [-1, R * 1.2], [1, R * 1.2], [1, inner]]) c.lineTo(x * half * y, -y); c.clip();
        c.translate(0, -R); c.scale(1 / bend, thick); c.translate(0, R); c.rotate(-a * bend); c.globalAlpha = seen * alpha;
        c.drawImage(art, -w * SLASH_ART.x, -h * SLASH_ART.y, w, h); c.restore();
      }
    }
    if (flat) { c.globalAlpha = 1; c.globalCompositeOperation = 'source-atop'; c.fillStyle = flat === 'shade' ? LUNA_SHADE : LUNA_SHADOW; c.fillRect(0, 0, out.width, out.height); }
    // Keep only the part this step covers: the empty rest would cost fill time on every cut.
    const x0 = Math.floor((Math.max(box[0] - .03, FAN_BOX.left) - FAN_BOX.left) * R), y0 = Math.floor((Math.max(box[1], FAN_BOX.top) - FAN_BOX.top) * R);
    const x1 = Math.min(out.width, Math.ceil((box[2] + .03 - FAN_BOX.left) * R)), y1 = Math.min(out.height, Math.ceil((box[3] + .02 - FAN_BOX.top) * R));
    const cut = canvas(Math.max(1, x1 - x0), Math.max(1, y1 - y0)); cut.getContext('2d').drawImage(out, -x0, -y0);
    cut.box = { left: FAN_BOX.left + x0 / R, top: FAN_BOX.top + y0 / R, w: cut.width / R, h: cut.height / R };
    byName.set(key, new Map([[0, cut]])); return cut;
  }
  // Her moon shadow: herself, steeped in violet but still with a face and a dress.
  moonShadow(image) {
    if (!image || typeof image !== 'object') return null;
    let byName = this.tints.get('moonshadow'); if (!byName) this.tints.set('moonshadow', byName = new Map());
    if (byName.has(image)) return byName.get(image).get(0);
    const out = canvas(256, 256), c = out.getContext('2d'); c.drawImage(image, 0, 0, 256, 256);
    c.globalCompositeOperation = 'source-atop'; c.fillStyle = 'rgba(84,24,190,.68)'; c.fillRect(0, 0, 256, 256);
    byName.set(image, new Map([[0, out]])); return out;
  }
  // Draws something baked for FAN_BOX with its rim on this radius around the origin.
  fanArt(r, image, alpha) {
    if (!image || alpha <= 0) return;
    const box = image.box || FAN_BOX; this.c.globalAlpha = Math.min(1, alpha); this.c.drawImage(image, box.left * r, box.top * r, box.w * r, box.h * r);
  }
  // One of the Night Rabbit's pictures centred on the current origin. They are solid paintings
  // (dark parts see-through), so they keep their colour over a bright world; `light` adds shine.
  nightArt(name, w, h, alpha = 1, light = 0) {
    const image = this.art2d(name, NIGHT_ART[name]); if (!image || alpha <= 0) return;
    const c = this.c; c.globalCompositeOperation = 'source-over'; c.globalAlpha = Math.min(1, alpha); c.drawImage(image, -w / 2, -h / 2, w, h);
    if (light > 0) { c.globalCompositeOperation = 'lighter'; c.globalAlpha = Math.min(1, alpha * light); c.drawImage(image, -w / 2, -h / 2, w, h); }
  }
  // The rabbit asleep on its moon with the beams behind it, baked into one picture: two layers
  // this large would each cost as much as the whole quilt. The beams are painted on black, so
  // their brightness becomes their opacity.
  sleeper() {
    let byName = this.tints.get('sleeper'); if (byName) return byName.get('own').get(736);
    const rabbit = this.art2d('moonrabbit', 512), rays = this.tint('godrays', '#b27dff', 512); if (!rabbit || !rays) return rabbit;
    const out = canvas(736, 736), c = out.getContext('2d'), soft = canvas(256, 256), s = soft.getContext('2d', { willReadFrequently: true });
    try {
      s.drawImage(rays, 0, 0, 256, 256); const image = s.getImageData(0, 0, 256, 256), px = image.data;
      for (let i = 0; i < px.length; i += 4) { const top = Math.max(px[i], px[i + 1], px[i + 2]); if (top) for (let k = 0; k < 3; k++) px[i + k] = px[i + k] * 255 / top; px[i + 3] = px[i + 3] * top / 255; }
      s.putImageData(image, 0, 0); c.globalAlpha = .6; c.drawImage(soft, 0, 0, 736, 736); c.globalAlpha = 1;
    } catch {} // without pixel access the rabbit sleeps without beams
    c.drawImage(rabbit, 112, 112); this.tints.set('sleeper', new Map([['own', new Map([[736, out]])]])); return out;
  }
  // How far the blade will reach: three short marks on the rim of her fan, one ahead and one at
  // each end. They come up only while an enemy is close but not yet within it.
  edgeArt() {
    let byName = this.tints.get('edge'); if (byName) return byName.get('own').get(0); this.tints.set('edge', byName = new Map());
    const R = 340, out = canvas(Math.ceil(FAN_BOX.w * R), Math.ceil(FAN_BOX.h * R)), c = out.getContext('2d'); c.translate(-FAN_BOX.left * R, -FAN_BOX.top * R); c.lineCap = 'round';
    for (const [width, alpha, color] of [[12, .14, '#a96bff'], [6, .3, '#c7a4ff'], [2.6, 1, '#f3ebff']]) {
      c.globalAlpha = alpha; c.strokeStyle = color; c.lineWidth = width;
      for (const [a, arm] of [[-MELEE.half + .1, .1], [0, .07], [MELEE.half - .1, .1]]) { c.beginPath(); c.arc(0, 0, R - 2, a - arm - Math.PI / 2, a + arm - Math.PI / 2); c.stroke(); }
    }
    byName.set('own', new Map([[0, out]])); return out;
  }
  drawReach(g, dt) {
    const p = g.player, R = meleeReach(g); let near = 0;
    for (const e of g.enemies) if (e.hp > 0 && e.y < p.y) near = Math.max(near, clamp(1.15 - (Math.hypot(e.x - p.x, e.y - p.y - MELEE.back) - e.r - R) / 130, 0, 1));
    if (g.enemies.some(e => meleeTarget(g, e))) near = 0; // the cuts themselves show it now
    this.reachGlow = (this.reachGlow || 0) + (near - (this.reachGlow || 0)) * Math.min(1, dt * 12); if (this.reachGlow < .02) return;
    const c = this.c; c.save(); c.translate(p.x, p.y + MELEE.back); c.globalCompositeOperation = 'lighter'; this.fanArt(R, this.edgeArt(), this.reachGlow * .8); c.restore();
  }
  // One of Luna's pictures centred on the current origin: its shade first, then its light.
  lunaArt(name, w, h, alpha, shade = 0) {
    if (alpha <= 0) return;
    const c = this.c, dark = shade > 0 && this.art2d(name, 256, LUNA_SHADE), light = this.art2d(name, LUNA_ART[name]);
    if (dark) { c.globalCompositeOperation = 'source-over'; c.globalAlpha = Math.min(1, alpha * shade); c.drawImage(dark, -w / 2, -h / 2, w, h); }
    c.globalCompositeOperation = 'lighter'; c.globalAlpha = Math.min(1, alpha);
    if (light) this.fxDraw(name, light, -w / 2, -h / 2, w, h); else this.glowAt('#c7a4ff', 0, 0, Math.min(w, h), alpha * .5);
  }
  // The streak picture stretched from one point to another. Its light fills 90% of the
  // picture's width and about an eighth of its height, so width is the light's own thickness.
  lunaStreak(x1, y1, x2, y2, width, alpha, shade = .6) {
    const c = this.c, length = Math.hypot(x2 - x1, y2 - y1); if (length < 2 || width <= 0) return;
    c.save(); c.translate((x1 + x2) / 2, (y1 + y2) / 2); c.rotate(Math.atan2(y2 - y1, x2 - x1));
    // Only the lit band across the middle fifth is drawn; the empty rest would cost fill time.
    const w = length / .9, h = width * 1.6, band = (image, a) => { if (!image) return; const n = image.width; c.globalAlpha = Math.min(1, a); c.drawImage(image, 0, n * .4, n, n * .2, -w / 2, -h / 2, w, h); };
    if (alpha > 0) { if (shade) { c.globalCompositeOperation = 'source-over'; band(this.art2d('streak', 256, LUNA_SHADE), alpha * shade); } c.globalCompositeOperation = 'lighter'; band(this.art2d('streak', 512), alpha); }
    c.restore();
  }
  // The effect art is painted on black and only ever drawn with 'lighter', where black adds
  // nothing. So the black margin can be left out of the draw: same picture, less to fill.
  // The bounds are measured once per picture (as a share of its size) and padded generously.
  fxBox(name) {
    if (this.fxBoxes.has(name)) return this.fxBoxes.get(name);
    let box = null; const image = this.fxImage(name);
    if (image) try {
      const w = image.naturalWidth || image.width, h = image.naturalHeight || image.height, m = canvas(w, h).getContext('2d', { willReadFrequently: true });
      m.drawImage(image, 0, 0); const px = m.getImageData(0, 0, w, h).data;
      let x0 = w, y0 = h, x1 = -1, y1 = -1;
      for (let y = 0, i = 0; y < h; y++) for (let x = 0; x < w; x++, i += 4) if (px[i] | px[i + 1] | px[i + 2]) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
      if (x1 >= 0) box = [x0 / w, y0 / h, (x1 + 1) / w, (y1 + 1) / h];
    } catch { box = null; } // unreadable (e.g. opened from file://): draw the whole picture
    this.fxBoxes.set(name, box); return box;
  }
  // A copy of a recoloured picture without its black margin. Edges are kept on a 16-pixel grid
  // so the smaller copies the browser makes for shrunk drawing (mipmaps) average the same pixels.
  // Only canvases: a decoded <img> is scaled by its own, sharper path, which a copy would lose.
  trimmed(name, image) {
    let k = this.crops.get(image); if (k !== undefined) return k;
    const box = this.fxBox(name), w = image.width, h = image.height, pad = 6, grid = 16;
    k = null;
    if (box && typeof image.getContext === 'function' && w % grid === 0 && h % grid === 0) {
      const x0 = Math.max(0, Math.floor((box[0] * w - pad) / grid) * grid), y0 = Math.max(0, Math.floor((box[1] * h - pad) / grid) * grid);
      const x1 = Math.min(w, Math.ceil((box[2] * w + pad) / grid) * grid), y1 = Math.min(h, Math.ceil((box[3] * h + pad) / grid) * grid);
      if ((x1 - x0) * (y1 - y0) < w * h * .85) {
        const im = canvas(x1 - x0, y1 - y0); im.getContext('2d').drawImage(image, -x0, -y0);
        k = { image: im, x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
      }
    }
    this.crops.set(image, k); return k;
  }
  // drawImage(image, x, y, w, h) for effect art under 'lighter'.
  fxDraw(name, image, x, y, w, h) {
    const c = this.c, k = c.globalCompositeOperation === 'lighter' ? this.trimmed(name, image) : null;
    if (!k) { c.drawImage(image, x, y, w, h); return; }
    const fx = w / image.width, fy = h / image.height;
    c.drawImage(k.image, x + k.x * fx, y + k.y * fy, k.w * fx, k.h * fy);
  }
  // Moves the origin to (x, y) and turns it, like save/translate/rotate, without the save.
  // Only for the shaken world layer; place() back to 0,0 (no angle) when done.
  place(x, y, angle = 0) {
    const a = this.scaleX, d = this.scaleY, e = this.ox + a * x, f = this.oy + d * y;
    if (!angle) { this.c.setTransform(a, 0, 0, d, e, f); return; }
    const cs = Math.cos(angle), sn = Math.sin(angle); this.c.setTransform(a * cs, d * sn, -a * sn, d * cs, e, f);
  }
  silhouette(image, color = '#ffffff') {
    if (!image || typeof image !== 'object') return null;
    let map = this.silhouettes.get(image); if (!map) { map = new Map(); this.silhouettes.set(image, map); }
    if (map.has(color)) return map.get(color);
    const w = Math.min(256, image.naturalWidth || image.width || 256), h = Math.min(256, image.naturalHeight || image.height || 256);
    const out = canvas(w, h), c = out.getContext('2d');
    c.drawImage(image, 0, 0, w, h); c.globalCompositeOperation = 'source-atop'; c.fillStyle = color; c.fillRect(0, 0, w, h);
    map.set(color, out); return out;
  }
  hatch(color) {
    let p = this.hatches.get(color); if (p) return p;
    const im = canvas(18, 18), c = im.getContext('2d'); c.strokeStyle = color; c.lineWidth = 4.5;
    c.beginPath(); for (const o of [-18, 0, 18]) { c.moveTo(o - 2, 20); c.lineTo(o + 20, -2); } c.stroke();
    p = this.c.createPattern(im, 'repeat'); this.hatches.set(color, p); return p;
  }
  sprite(image, x, y, size, angle = 0, squash = 1, opacity = 1) {
    if (!image || opacity <= 0) return;
    const c = this.c; c.save(); c.translate(x, y); if (angle) c.rotate(angle); c.globalAlpha = opacity;
    c.drawImage(image, -size / 2, -size * squash / 2, size, size * squash); c.restore();
  }
  // Touhou-style bullets: soft halo, a dark rim for bright backgrounds, coloured body, white core.
  bulletSprite(kind, color) {
    let byKind = this.bulletSprites.get(kind); if (!byKind) this.bulletSprites.set(kind, byKind = new Map());
    let cached = byKind.get(color); if (cached) return cached;
    const spec = BULLET_KINDS[kind] || BULLET_KINDS.orb, size = spec.size, box = Math.ceil(size * 1.7), im = canvas(box * 2, box * 2), c = im.getContext('2d');
    c.scale(2, 2); c.translate(box / 2, box / 2);
    const light = lighten(color, .55), dark = 'rgba(10,6,24,.72)', s = size / 2;
    const halo = c.createRadialGradient(0, 0, 0, 0, 0, box / 2); halo.addColorStop(0, rgba(color, .6)); halo.addColorStop(.45, rgba(color, .22)); halo.addColorStop(1, rgba(color, 0));
    c.fillStyle = halo; c.save(); if (spec.long) c.scale(1, .55); c.beginPath(); c.arc(0, 0, box / 2, 0, TAU); c.fill(); c.restore();
    const body = shape => { c.lineJoin = 'round'; shape(); c.strokeStyle = dark; c.lineWidth = 2.4; c.stroke(); c.fillStyle = color; c.fill(); };
    switch (kind) {
      case 'rice': body(() => { c.beginPath(); c.ellipse(0, 0, s, s * .42, 0, 0, TAU); }); c.fillStyle = light; c.beginPath(); c.ellipse(0, 0, s * .64, s * .23, 0, 0, TAU); c.fill(); c.fillStyle = '#fff'; c.beginPath(); c.ellipse(0, 0, s * .4, s * .14, 0, 0, TAU); c.fill(); break;
      case 'knife': body(() => { c.beginPath(); c.moveTo(s, 0); c.lineTo(-s * .25, -s * .3); c.lineTo(-s * .5, -s * .12); c.lineTo(-s, -s * .12); c.lineTo(-s, s * .12); c.lineTo(-s * .5, s * .12); c.lineTo(-s * .25, s * .3); c.closePath(); }); c.fillStyle = '#fff'; c.beginPath(); c.moveTo(s * .85, 0); c.lineTo(-s * .3, -s * .12); c.lineTo(-s * .3, s * .12); c.closePath(); c.fill(); break;
      case 'needle': body(() => { c.beginPath(); c.ellipse(0, 0, s, s * .2, 0, 0, TAU); }); c.fillStyle = '#fff'; c.beginPath(); c.ellipse(0, 0, s * .75, s * .09, 0, 0, TAU); c.fill(); break;
      case 'petal': body(() => { c.beginPath(); c.moveTo(s, 0); c.quadraticCurveTo(0, -s * .62, -s, 0); c.quadraticCurveTo(0, s * .62, s, 0); }); c.fillStyle = light; c.beginPath(); c.ellipse(0, 0, s * .52, s * .17, 0, 0, TAU); c.fill(); break;
      case 'crystal': body(() => { c.beginPath(); c.moveTo(s, 0); c.lineTo(0, -s * .36); c.lineTo(-s, 0); c.lineTo(0, s * .36); c.closePath(); }); c.fillStyle = '#fff'; c.beginPath(); c.moveTo(s * .6, 0); c.lineTo(0, -s * .14); c.lineTo(-s * .6, 0); c.lineTo(0, s * .14); c.closePath(); c.fill(); break;
      case 'flame': body(() => { c.beginPath(); c.moveTo(s, 0); c.bezierCurveTo(s * .4, -s * .55, -s * .6, -s * .4, -s, 0); c.bezierCurveTo(-s * .6, s * .4, s * .4, s * .55, s, 0); }); c.fillStyle = light; c.beginPath(); c.ellipse(s * .25, 0, s * .45, s * .2, 0, 0, TAU); c.fill(); c.fillStyle = '#fff'; c.beginPath(); c.ellipse(s * .35, 0, s * .25, s * .11, 0, 0, TAU); c.fill(); break;
      case 'sword': body(() => { c.beginPath(); c.moveTo(s, 0); c.lineTo(-s * .55, -s * .11); c.lineTo(-s * .6, -s * .24); c.lineTo(-s * .7, -s * .24); c.lineTo(-s * .7, -s * .06); c.lineTo(-s, -s * .06); c.lineTo(-s, s * .06); c.lineTo(-s * .7, s * .06); c.lineTo(-s * .7, s * .24); c.lineTo(-s * .6, s * .24); c.lineTo(-s * .55, s * .11); c.closePath(); }); c.fillStyle = '#fff'; c.beginPath(); c.moveTo(s * .9, 0); c.lineTo(-s * .5, -s * .045); c.lineTo(-s * .5, s * .045); c.closePath(); c.fill(); break;
      case 'star': body(() => star(c, 0, 0, s, 5, 0, .45)); c.fillStyle = '#fff'; star(c, 0, 0, s * .45, 5, 0, .45); c.fill(); break;
      case 'heart': body(() => { c.beginPath(); c.moveTo(0, s * .8); c.bezierCurveTo(-s * 1.3, -s * .05, -s * .45, -s * 1.05, 0, -s * .35); c.bezierCurveTo(s * .45, -s * 1.05, s * 1.3, -s * .05, 0, s * .8); }); c.fillStyle = '#fff'; c.beginPath(); c.arc(-s * .28, -s * .22, s * .22, 0, TAU); c.fill(); break;
      case 'coin': body(() => { c.beginPath(); c.arc(0, 0, s * .82, 0, TAU); }); c.strokeStyle = light; c.lineWidth = 1.4; c.beginPath(); c.arc(0, 0, s * .56, 0, TAU); c.stroke(); c.fillStyle = '#fff'; star(c, 0, 0, s * .36, 4); c.fill(); break;
      case 'bubble': c.beginPath(); c.arc(0, 0, s * .8, 0, TAU); c.strokeStyle = dark; c.lineWidth = 3.5; c.stroke(); c.fillStyle = rgba(color, .35); c.fill(); c.strokeStyle = color; c.lineWidth = 2; c.stroke(); c.fillStyle = 'rgba(255,255,255,.55)'; c.beginPath(); c.arc(0, 0, s * .32, 0, TAU); c.fill(); c.fillStyle = '#fff'; c.beginPath(); c.arc(-s * .32, -s * .32, s * .18, 0, TAU); c.fill(); break;
      default: {
        const rr = kind === 'small' ? s * .9 : s * .8;
        body(() => { c.beginPath(); c.arc(0, 0, rr, 0, TAU); });
        const g = c.createRadialGradient(-rr * .15, -rr * .15, 0, 0, 0, rr); g.addColorStop(0, '#ffffff'); g.addColorStop(.42, '#ffffff'); g.addColorStop(.64, light); g.addColorStop(1, rgba(color, 0));
        c.fillStyle = g; c.beginPath(); c.arc(0, 0, rr * .94, 0, TAU); c.fill();
        if (kind === 'big' || kind === 'giant') { c.strokeStyle = light; c.lineWidth = kind === 'giant' ? 3 : 2; c.beginPath(); c.arc(0, 0, rr * 1.1, 0, TAU); c.stroke(); }
      }
    }
    cached = { image: im, box }; byKind.set(color, cached); return cached;
  }

  // ------------------------------------------------------------ frame
  // Draws one frame, layer by layer. A layer that breaks is skipped and the rest are still
  // drawn, so a faulty decoration cannot take the bullets off the screen. Returns false when
  // something the player must see to survive is missing (the game pauses on that).
  render(g, dt = 1 / 60) {
    const c = this.c, h = this.height, t = g.totalTime;
    let whole = true;
    const layer = (name, draw, vital = false) => {
      try { draw(); } catch (error) {
        if (!this.faults.has(name)) { this.faults.set(name, error); console.error(`drawing ${name} failed`, error); }
        if (vital) whole = false;
        for (let i = 0; i < 24; i++) c.restore(); // drop whatever it left half done: clips, rotations, blend modes
        open();
      }
    };
    const amp = Math.min(18, g.cam.shake || 0), k = Math.floor(t * 60);
    const open = () => {
      c.setTransform(this.scaleX, 0, 0, this.scaleY, 0, 0);
      c.globalAlpha = 1; c.globalCompositeOperation = 'source-over'; c.setLineDash([]);
      c.save();
      const dx = amp > .05 ? (hash(k) * 2 - 1) * amp : 0, dy = amp > .05 ? (hash(k + 7.3) * 2 - 1) * amp * .65 : 0;
      this.ox = this.scaleX * dx; this.oy = this.scaleY * dy;
      if (dx || dy) c.translate(dx, dy);
    };
    c.setTransform(this.scaleX, 0, 0, this.scaleY, 0, 0);
    c.globalAlpha = 1; c.globalCompositeOperation = 'source-over';
    c.fillStyle = '#070d1b'; c.fillRect(0, 0, 450, h);
    this.hurt = Math.max(0, this.hurt - dt * 1.8); this.warnBanner = Math.max(0, this.warnBanner - dt);
    if (g.phase !== 'warning') this.warnBanner = Math.min(this.warnBanner, .3);
    this.stepSpell(g, dt);
    open();
    layer('world', () => this.drawWorld(g, t));
    layer('spell field', () => this.drawSpellField(g, t));
    layer('hazards', () => this.drawHazards(g, t), true);
    layer('zones', () => this.drawZones(g, t));
    layer('sights', () => this.drawSights(g, t));
    if (g.weapon === 'melee' && ['wave', 'boss'].includes(g.phase) && !(g.bombTime > 0)) layer('reach', () => this.drawReach(g, dt));
    layer('pickups', () => this.drawPickups(g, t));
    layer('shots', () => this.drawShots(g, t));
    for (const f of g.effects) if (BEHIND.has(f.type)) layer(`effect ${f.type}`, () => this.drawEffect(f, g, t));
    layer('enemies', () => this.drawEnemies(g, t), true);
    const effects = back => { for (const f of g.effects) if (!BEHIND.has(f.type) && UNDER.has(f.type) === back) layer(`effect ${f.type}`, () => this.drawEffect(f, g, t), f.type === 'detonation'); }; // only a detonation hurts
    effects(true);
    layer('blasts', () => this.drawBlasts(g, t));
    layer('stars', () => this.drawCancels(g, t));
    layer('trait', () => this.drawTrait(g, t));
    layer('player', () => this.drawPlayer(g, t, dt), true);
    effects(false);
    layer('ultimate', () => this.drawBomb(g, t));
    layer('beams', () => this.drawLasers(g, t), true);
    layer('bullets', () => this.drawBullets(g, t), true);
    layer('sparks', () => this.drawSparks(g));
    layer('numbers', () => this.drawPopups(g));
    c.restore();
    layer('overlays', () => this.drawOverlays(g, t, dt));
    return whole;
  }
  drawShots(g, t) {
    const c = this.c;
    c.globalCompositeOperation = 'lighter';
    if (g.weapon === 'orbit' && (g.bombTime <= 0 || !g.usesHeroBomb)) for (const orb of g.orbitCenters()) { c.globalCompositeOperation = 'source-over'; this.sprite(this.art.sigil, orb.x, orb.y, 100.8, -t * 2, 1, .8); c.globalCompositeOperation = 'lighter'; }
    this.drawSunBeam(g, t);
    for (const s of g.shots) this.drawShot(s, g, t);
    c.globalCompositeOperation = 'source-over';
  }

  // ------------------------------------------------------------ world and spell fields
  drawWorld(g, t) {
    const c = this.c, h = this.height, background = this.art.worlds[g.stageIndex];
    // Each chapter is a single painted journey: travel through the painting toward its skyline.
    const worldHeight = Math.max(h + 360, 1320), journey = clamp(g.time / g.stage.duration, 0, 1);

    // Darkening tint, vignette and (once a spell card is fully up) the card's dark base are
    // one picture drawn in one pass. Streaks and motes then go on top at the strength they
    // would have kept under the card's base, so the frame looks the same.
    const base = this.spellBaked ? (BACKDROPS[this.spellKey] || BACKDROPS.prism).base : '';
    const y = -(worldHeight - h) * (1 - journey);
    // The camera stops scrolling at the boss. Cache one native-resolution frame
    // below moving lights. Shake must still resample the original painting.
    if (background && g.phase === 'boss' && !this.ox && !this.oy) {
      const { width, height } = this.canvas;
      let still = this.stillWorld;
      if (!still || still.image.width !== width || still.image.height !== height ||
          still.h !== h || still.y !== y || still.base !== base || still.background !== background) {
        const image = canvas(width, height), ctx = image.getContext('2d', { alpha: false });
        ctx.setTransform(this.scaleX, 0, 0, this.scaleY, 0, 0);
        ctx.fillStyle = '#070d1b'; ctx.fillRect(0, 0, 450, h);
        ctx.drawImage(background, 0, y, 450, worldHeight);
        ctx.drawImage(this.overlay(base), 0, 0, 450, h);
        this.stillWorld = still = { image, background, y, h, base };
      }
      c.resetTransform(); c.drawImage(still.image, 0, 0); this.place(0, 0);
    } else {
      if (background) c.drawImage(background, 0, y, 450, worldHeight);
      c.drawImage(this.overlay(base), 0, 0, 450, h);
    }
    const keep = base ? 1 - .66 : 1;
    // Speed: thin streaks rush past while flying, slow down for the boss.
    const speed = g.phase === 'wave' || g.phase === 'intro' ? 1 : g.phase === 'boss' ? .4 : .7;
    c.globalCompositeOperation = 'lighter'; c.fillStyle = '#dff3ff'; c.globalAlpha = (.05 + .08 * speed) * keep;
    for (let i = 0; i < (this.quality ? 22 : 10); i++) {
      const s = this.streaks[i], y = (s.y + t * s.speed * speed) % (h + 260) - 130;
      c.fillRect(s.x - s.w / 2, y, s.w, s.len * (.4 + speed)); // a butt-capped vertical line
    }
    c.fillStyle = g.stage.color;
    for (let i = 0; i < (this.quality ? 40 : 16); i++) { const m = this.motes[i]; c.globalAlpha = (.18 + Math.sin(t + i) * .1) * keep; c.beginPath(); c.arc(m.x + Math.sin(t * .3 + i) * 12, (m.y + t * m.speed * (1 + speed)) % h, m.r, 0, TAU); c.fill(); }
    c.globalAlpha = 1; c.globalCompositeOperation = 'source-over';
  }
  // One vertical strip, stretched across: world tint + vignette (+ spell base at full strength).
  overlay(base) {
    const H = this.canvas.height, h = this.height, s = this.strip;
    if (s && s.H === H && s.h === h && s.base === base) return s.image;
    const image = canvas(1, H), c = image.getContext('2d'); c.scale(1, H / h);
    c.fillStyle = '#050a193e'; c.fillRect(0, 0, 1, h);
    const vignette = c.createLinearGradient(0, 0, 0, h);
    vignette.addColorStop(0, '#06102199'); vignette.addColorStop(.2, '#06102110'); vignette.addColorStop(.8, '#080c2010'); vignette.addColorStop(1, '#080c2099');
    c.fillStyle = vignette; c.fillRect(0, 0, 1, h);
    if (base) { c.fillStyle = rgba(base, .66); c.fillRect(0, 0, 1, h); }
    this.strip = { image, H, h, base }; return image;
  }
  stepSpell(g, dt) {
    const b = g.boss, spell = g.spell, active = !!(spell && b && b.hp > 0 && g.phase === 'boss');
    if (spell) this.spellKey = spell.backdrop || 'prism';
    this.spellFade = clamp(this.spellFade + (active ? dt * 1.5 : -dt * 2.4), 0, 1);
    this.spellBaked = this.spellFade >= 1 && !!this.spellKey;
  }
  drawSpellField(g, t) {
    if (this.spellFade <= 0 || !this.spellKey) return;
    const b = g.boss, c = this.c, h = this.height, f = this.spellFade, spec = BACKDROPS[this.spellKey] || BACKDROPS.prism;
    const cx = b ? b.x : 225, cy = b ? b.y + 40 : 200;
    if (!this.spellBaked) { c.fillStyle = rgba(spec.base, .66 * f); c.fillRect(0, 0, 450, h); }
    c.globalCompositeOperation = 'lighter';
    const image = this.tint(spec.image, spec.tint, 512);
    if (image) {
      const size = spec.size; c.save(); c.translate(cx, cy); c.rotate(t * spec.spin); c.globalAlpha = (spec.image === 'godrays' ? .42 : .62) * f; this.fxDraw(spec.image, image, -size / 2, -size / 2, size, size);
      if (spec.tint2) { const second = this.tint(spec.image, spec.tint2, 512); c.rotate(-t * spec.spin * 2.4); c.globalAlpha = .34 * f; this.fxDraw(spec.image, second, -size * .36, -size * .36, size * .72, size * .72); }
      c.restore();
    }
    const extra = spec.extra;
    if (extra === 'stars' || extra === 'sea') {
      for (let i = 0; i < (this.quality ? 70 : 30); i++) { const x = hash(i * 3.1) * 450, y = (hash(i * 7.7) * h + (extra === 'sea' ? t * 14 : 0)) % h, tw = .4 + .6 * Math.abs(Math.sin(t * (1 + hash(i)) + i)); c.globalAlpha = f * tw * .7; c.fillStyle = extra === 'sea' ? '#9fdcff' : '#ffffff'; c.fillRect(x, y, 1.6, 1.6); }
      if (extra === 'sea') { c.strokeStyle = '#4fb6ff'; c.lineWidth = 1.5; for (let i = 0; i < 9; i++) { const y = (i * 110 + t * 26) % (h + 60) - 30; c.globalAlpha = .13 * f; c.beginPath(); for (let x = 0; x <= 450; x += 15) { const yy = y + Math.sin(x * .03 + t * 1.6 + i) * 9; if (!x) c.moveTo(x, yy); else c.lineTo(x, yy); } c.stroke(); } }
    } else if (extra === 'embers' || extra === 'glints') {
      for (let i = 0; i < (this.quality ? 46 : 20); i++) { const up = extra === 'embers', x = hash(i * 2.3) * 450 + Math.sin(t + i) * 14, y = up ? h - ((t * (40 + hash(i) * 60) + hash(i * 5.1) * h) % (h + 40)) : ((t * (30 + hash(i) * 30) + hash(i * 5.1) * h) % (h + 40)) - 20; c.globalAlpha = f * (.35 + .35 * Math.sin(t * 3 + i)); c.fillStyle = up ? '#ff9a55' : '#ffe39a'; if (up) c.fillRect(x, y, 2, 3); else { star(c, x, y, 3, 4, t + i); c.fill(); } }
    } else if (extra === 'cracks') {
      c.strokeStyle = '#ff9a4a'; c.lineWidth = 2;
      for (let k = 0; k < 7; k++) { let x = 30 + k * 66 + hash(k) * 20, y = h; c.globalAlpha = f * (.16 + .1 * Math.sin(t * 2 + k)); c.beginPath(); c.moveTo(x, y); for (let j = 0; j < 9; j++) { x += (hash(k * 13 + j) - .5) * 46; y -= 50 + hash(k * 3 + j) * 40; c.lineTo(x, y); } c.stroke(); }
    } else if (extra === 'horizon') {
      const grad = c.createLinearGradient(0, h, 0, h * .55); grad.addColorStop(0, rgba('#ffb36b', .35 * f)); grad.addColorStop(1, rgba('#ffb36b', 0)); c.globalAlpha = 1; c.fillStyle = grad; c.fillRect(0, h * .55, 450, h * .45);
    } else if (extra === 'shards') {
      c.strokeStyle = '#ffd1ec'; c.lineWidth = 1.2;
      for (let i = 0; i < 14; i++) { const x = hash(i * 4.4) * 450, y = (hash(i * 9.1) * h + t * 20) % h, a = t * (.3 + hash(i)) + i; c.globalAlpha = f * .3; c.save(); c.translate(x, y); c.rotate(a); c.beginPath(); c.moveTo(0, -14); c.lineTo(6, 0); c.lineTo(0, 14); c.lineTo(-6, 0); c.closePath(); c.stroke(); c.restore(); }
    } else if (extra === 'clock') {
      const second = this.tint('clockwork', '#e8d4ff', 512); if (second) { c.save(); c.translate(225, h * .62); c.rotate(-t * .09); c.globalAlpha = .3 * f; this.fxDraw('clockwork', second, -260, -260, 520, 520); c.restore(); }
    }
    c.globalAlpha = 1; c.globalCompositeOperation = 'source-over';
  }

  // ------------------------------------------------------------ danger telegraphs
  // Warnings fill up like a timer, blink faster as they near, and flash white just
  // before they fire. Active strikes are white-hot. (Owner: danger was hard to see.)
  drawHazards(g, t) {
    const c = this.c, h = this.height;
    for (const z of g.hazards) {
      const warn = Math.max(.001, z.warn), q = clamp(z.age / warn, 0, 1), activeFor = z.activeDuration ?? .85;
      const live = z.age > z.warn && z.age <= z.warn + activeFor, after = z.age > z.warn + activeFor;
      const color = z.color || '#ff5470', blink = .5 + .5 * Math.sin(t * (7 + q * 26)), hot = q > .82 && !live;
      c.save();
      if (z.kind === 'circle' || z.kind === 'targetBlast') {
        const R = z.radius; c.translate(z.x, z.y);
        if (!live && !after) {
          c.globalAlpha = .2 + .16 * q; c.fillStyle = this.hatch(color); c.beginPath(); c.arc(0, 0, R, 0, TAU); c.fill();
          c.globalAlpha = .18 + .22 * q; c.fillStyle = color; c.beginPath(); c.arc(0, 0, R * ease(q), 0, TAU); c.fill();
          const sigil = this.tint('dangersigil', lighten(color, .2));
          if (sigil) { c.globalCompositeOperation = 'lighter'; c.globalAlpha = .55 + .4 * blink; c.rotate(t * .7); this.fxDraw('dangersigil', sigil, -R * 1.1, -R * 1.1, R * 2.2, R * 2.2); c.rotate(-t * .7); c.globalCompositeOperation = 'source-over'; }
          if (z.style === 'slam') for (let k = 0; k < 3; k++) { const p = (q * 1.6 + k / 3) % 1; c.globalAlpha = p * .8; c.strokeStyle = color; c.lineWidth = 3; c.beginPath(); c.arc(0, 0, R * (2.1 - p * 1.1), 0, TAU); c.stroke(); }
          c.globalAlpha = .75 + .25 * blink; c.strokeStyle = hot ? '#ffffff' : color; c.lineWidth = 2.5 + q * 2.5; c.beginPath(); c.arc(0, 0, R, 0, TAU); c.stroke();
          if (R > 34) this.warnMark(0, 0, Math.min(16, R * .28), hot ? '#ffffff' : color, .6 + .4 * blink);
        } else if (live) {
          const a = clamp((z.age - z.warn) / activeFor, 0, 1); c.globalCompositeOperation = 'lighter';
          this.glowAt(color, 0, 0, R * 3, 1 - a); c.globalAlpha = (1 - a) * .9; c.fillStyle = '#ffffff'; c.beginPath(); c.arc(0, 0, R * (1 - a * .25), 0, TAU); c.fill();
        } else { const a = clamp((z.age - z.warn - activeFor) / .45, 0, 1); c.globalAlpha = (1 - a) * .35; c.strokeStyle = color; c.lineWidth = 2; c.beginPath(); c.arc(0, 0, R, 0, TAU); c.stroke(); }
      } else if (z.kind === 'rect') {
        if (!live && !after) {
          c.globalAlpha = .2 + .16 * q; c.fillStyle = this.hatch(color); c.fillRect(z.x, z.y, z.w, z.h);
          c.globalAlpha = .18 + .2 * q; c.fillStyle = color; c.fillRect(z.x, z.y + z.h * (1 - ease(q)), z.w, z.h * ease(q));
          c.globalAlpha = .75 + .25 * blink; c.strokeStyle = hot ? '#ffffff' : color; c.lineWidth = 2.5 + q * 2; c.strokeRect(z.x, z.y, z.w, z.h);
          if (Math.min(z.w, z.h) > 40) this.warnMark(z.x + z.w / 2, z.y + z.h / 2, 13, hot ? '#ffffff' : color, .6 + .4 * blink);
        } else if (live) {
          const a = clamp((z.age - z.warn) / activeFor, 0, 1); c.globalCompositeOperation = 'lighter';
          const grad = c.createLinearGradient(z.x, 0, z.x + z.w, 0); grad.addColorStop(0, rgba(color, 0)); grad.addColorStop(.5, rgba('#ffffff', .95)); grad.addColorStop(1, rgba(color, 0));
          c.globalAlpha = 1 - a * .6; c.fillStyle = grad; c.fillRect(z.x - 10, 0, z.w + 20, z.y + z.h); c.fillStyle = rgba(color, .55); c.fillRect(z.x, z.y, z.w, z.h);
        }
      } else {
        const vertical = z.axis !== 'horizontal', W = z.width, L = vertical ? h : 450;
        if (vertical) c.translate(z.x, 0); else { c.translate(0, z.x); c.rotate(-Math.PI / 2); }
        // Local frame: u across (−W/2..W/2), v along (0..L).
        if (!live && !after) {
          c.globalAlpha = .18 + .16 * q; c.fillStyle = this.hatch(color); c.fillRect(-W / 2, 0, W, L);
          c.globalAlpha = .16 + .18 * q; c.fillStyle = color; c.fillRect(-W / 2, 0, W, L * ease(q));
          c.globalAlpha = .7 + .3 * blink; c.strokeStyle = hot ? '#ffffff' : color; c.lineWidth = 2 + q * 2; c.setLineDash([14, 10]); c.lineDashOffset = -t * 70;
          c.beginPath(); c.moveTo(-W / 2, 0); c.lineTo(-W / 2, L); c.moveTo(W / 2, 0); c.lineTo(W / 2, L); c.stroke(); c.setLineDash([]);
          if (z.style === 'crack') {
            c.strokeStyle = hot ? '#ffffff' : lighten(color, .4); c.lineWidth = 3; c.beginPath(); let u = 0; c.moveTo(0, 0);
            for (let v = 30; v <= L * ease(q); v += 30) { u = (hash(z.x * .37 + v) - .5) * W * .55; c.lineTo(u, v); } c.stroke();
          } else for (let v = 60 + (t * 90) % 110; v < L; v += 110) { c.globalAlpha = .5 + .4 * blink; c.strokeStyle = color; c.lineWidth = 3; c.beginPath(); c.moveTo(-W * .22, v - 9); c.lineTo(0, v + 4); c.lineTo(W * .22, v - 9); c.stroke(); }
        } else if (live) {
          const a = clamp((z.age - z.warn) / activeFor, 0, 1); c.globalCompositeOperation = 'lighter';
          const grad = c.createLinearGradient(-W * .9, 0, W * .9, 0); grad.addColorStop(0, rgba(color, 0)); grad.addColorStop(.3, rgba(color, .7)); grad.addColorStop(.5, rgba('#ffffff', 1)); grad.addColorStop(.7, rgba(color, .7)); grad.addColorStop(1, rgba(color, 0));
          c.globalAlpha = 1 - a * .55; c.fillStyle = grad; c.fillRect(-W * .9, 0, W * 1.8, L);
          if (z.style === 'crack') for (let k = 0; k < 10; k++) { const v = hash(z.x + k) * L, rise = a * 120 * (.5 + hash(k)); c.globalAlpha = 1 - a; c.fillStyle = '#e0b98a'; c.fillRect((hash(k * 3) - .5) * W, v - rise, 5, 5); }
        } else { const a = clamp((z.age - z.warn - activeFor) / .3, 0, 1); c.globalAlpha = (1 - a) * .3; c.fillStyle = color; c.fillRect(-W / 2, 0, W, L); }
      }
      c.restore();
    }
  }
  warnMark(x, y, r, color, alpha) {
    const c = this.c; c.save(); c.globalAlpha = alpha; c.translate(x, y);
    c.beginPath(); c.moveTo(0, -r); c.lineTo(r * .95, r * .7); c.lineTo(-r * .95, r * .7); c.closePath(); c.fillStyle = 'rgba(12,6,20,.65)'; c.fill(); c.strokeStyle = color; c.lineWidth = 2.2; c.stroke();
    c.fillStyle = color; c.fillRect(-1.3, -r * .45, 2.6, r * .62); c.fillRect(-1.3, r * .3, 2.6, 2.6); c.restore();
  }
  // World-space bounds include maximum camera shake and antialiasing.
  outside(x, y, radius) {
    const margin = radius + 21;
    return x < -margin || x > 450 + margin || y < -margin || y > this.height + margin;
  }
  drawZones(g, t) {
    const c = this.c;
    for (const z of g.zones) {
      if (this.outside(z.x, z.y, z.r * 1.1 + 6)) continue;
      if (z.kind !== 'haven') { this.drawDream(z, t); continue; }
      const color = '#f8d8ec', a = Math.min(1, z.life * 1.5);
      c.globalCompositeOperation = 'lighter'; this.glowAt(color, z.x, z.y, z.r * 2.2, .28 * a); c.globalCompositeOperation = 'source-over';
      c.globalAlpha = .6 * a; c.strokeStyle = color; c.lineWidth = 2; c.setLineDash([6, 6]); c.lineDashOffset = t * 20; c.beginPath(); c.arc(z.x, z.y, z.r, 0, TAU); c.stroke(); c.setLineDash([]);
      c.fillStyle = color;
      for (let i = 0; i < 5; i++) { const ang = t * .7 + i * TAU / 5; star(c, z.x + Math.cos(ang) * z.r * .7, z.y + Math.sin(ang) * z.r * .7, 5); c.fill(); }
      c.globalAlpha = 1;
    }
  }
  // A place to dream: it blooms open with a burst of petals, turns slowly, and folds away.
  // The fine bright ring inside the clouds lies exactly on the zone's radius.
  drawDream(z, t) {
    const c = this.c, age = z.age || 0, k = clamp(age / .32, 0, 1), pop = 1 + 1.9 * (k - 1) ** 3 + .9 * (k - 1) ** 2; // a small overshoot
    const out = clamp(z.life / .45, 0, 1), a = Math.min(1, age * 8) * out, size = z.r / .366 * Math.max(0, pop) * (.86 + .14 * ease(out)), beat = 1 + .018 * Math.sin(t * 7);
    c.save(); c.translate(z.x, z.y);
    c.save(); c.rotate(t * .35); this.nightArt('dreamfield', size * beat, size * beat, a * .95); c.restore();
    c.save(); c.rotate(-t * .55); this.nightArt('dreamburst', size * .46, size * .46, a * (.3 + .1 * Math.sin(t * 5))); c.restore();
    if (age < .5) { const q = age / .5, open = size * (.5 + .9 * ease(q)); c.rotate(q * .8); this.nightArt('dreamburst', open, open, (1 - q) * 1.2, .3); }
    c.restore(); c.globalAlpha = 1; c.globalCompositeOperation = 'source-over';
  }
  // Aim lines: a diver's locked target and the sniper's harmless sight.
  drawSights(g, t) {
    const c = this.c;
    for (const e of g.enemies) {
      if (e.hp <= 0 || !e.aimPoint || e.diving || !(e.telegraph > 0)) continue;
      const blink = .5 + .5 * Math.sin(t * 30);
      c.save(); c.globalAlpha = .55 + .4 * blink; c.strokeStyle = '#ff6f8e'; c.lineWidth = 2; c.setLineDash([10, 7]); c.lineDashOffset = -t * 80;
      c.beginPath(); c.moveTo(e.x, e.y); c.lineTo(e.aimPoint.x, e.aimPoint.y); c.stroke(); c.setLineDash([]);
      c.translate(e.aimPoint.x, e.aimPoint.y); c.rotate(t * 3); c.lineWidth = 2.5; c.beginPath(); c.arc(0, 0, 15, 0, TAU); c.stroke();
      for (let i = 0; i < 4; i++) { c.rotate(TAU / 4); c.beginPath(); c.moveTo(0, -22); c.lineTo(0, -10); c.stroke(); } c.restore();
    }
  }

  // ------------------------------------------------------------ enemies and boss
  drawEnemies(g, t) {
    const c = this.c, b = g.boss;
    for (const e of g.enemies) {
      if (e.hp <= 0) continue;
      if (!e.boss && this.outside(e.x, e.y, Math.max(120, e.r * 2 + 45))) continue;
      const push = e.hitPush || 0, bob = Math.sin(e.age * (e.boss ? 2 : 5)) * (e.boss ? 6 : 3);
      const presentation = e.boss ? BOSS_PRESENTATION[e.image] || BOSS_PRESENTATION[0] : null;
      const image = e.boss ? this.art.bosses[e.image] : e.miniboss ? this.art.sentinels[e.image] : this.art.enemies[e.image];
      const size = e.boss ? presentation.size : e.miniboss ? 125 : e.offspring ? 32 : e.elite ? 84 : Math.max(48, (e.r || 18) * 2.7);
      const x = e.x, y = e.y + bob - push + (e.boss ? presentation.offsetY : 0), angle = e.boss ? Math.sin(e.age) * .025 : Math.sin(e.age * 2) * .08;
      if (e.boss && e === b) this.drawBossAura(g, e, t);
      if (e.elite || e.miniboss) { c.globalCompositeOperation = 'lighter'; this.glowAt(g.stage.color, x, y, size * 1.4, .22 + .08 * Math.sin(t * 4)); c.globalCompositeOperation = 'source-over'; }
      this.sprite(image, x, y, size, angle, 1 - Math.min(.1, push * .014), 1);
      if (e.flash > 0) { c.globalCompositeOperation = 'lighter'; this.sprite(this.silhouette(image), x, y, size, angle, 1 - Math.min(.1, push * .014), e.boss ? Math.min(.28, e.flash * 5) : Math.min(.75, e.flash * 11)); c.globalCompositeOperation = 'source-over'; }
      if (g.frostTime > 0) this.sprite(this.silhouette(image, '#9fe7ff'), x, y, size, angle, 1, .22);
      if (e.burnT > 0) { c.globalCompositeOperation = 'lighter'; for (let i = 0; i < 3; i++) this.glowAt('#ff8a3d', x + Math.sin(t * 9 + i * 2) * e.r * .6, y - e.r * .3 - ((t * 60 + i * 13) % 22), 20, .7); c.globalCompositeOperation = 'source-over'; }
      if (e.sleep > 0) { const size = 30 + 3 * Math.sin(t * 3 + e.x); if (this.art2d('sleepmark', 64)) { c.save(); c.translate(x + e.r * .7, y - e.r - 12 + Math.sin(t * 2.4 + e.x) * 4); c.rotate(Math.sin(t * 1.7 + e.x) * .16); this.nightArt('sleepmark', size, size, Math.min(1, e.sleep * 3), .25); c.restore(); } c.globalAlpha = 1; c.globalCompositeOperation = 'source-over'; }
      if (e.halt > 0) { c.globalAlpha = Math.min(1, e.halt * 3); c.strokeStyle = '#f6c2f2'; c.lineWidth = 2; c.beginPath(); c.arc(e.x, e.y, e.r + 6, -Math.PI / 2, -Math.PI / 2 + TAU * Math.min(1, e.halt / .6)); c.stroke(); c.globalAlpha = 1; }
      if (e.spawnInvincible > 0) { c.strokeStyle = '#fff4d5'; c.lineWidth = 2; c.beginPath(); c.arc(e.x, e.y, e.r + 5, 0, TAU); c.stroke(); }
      if (e.special !== undefined) { c.strokeStyle = g.stage.color; c.lineWidth = 2; c.beginPath(); c.arc(e.x, e.y, 31, 0, TAU); c.stroke(); c.fillStyle = '#fff'; c.font = `800 12px ${FONT}`; c.textAlign = 'center'; c.fillText(e.special === 2 ? Math.ceil(e.countdown || 0) : SPECIAL_MARKS[e.special] || '', e.x, e.y - 37); }
      if (e.marks) { c.fillStyle = '#ffbedf'; for (let i = 0; i < e.marks; i++) { star(c, e.x - 6 + i * 12, e.y - 30, 4); c.fill(); } }
      if (e.elite && !e.boss) { c.fillStyle = '#1c102b'; c.fillRect(e.x - 26, e.y - size * .45 - 6, 52, 3); c.fillStyle = g.stage.color; c.fillRect(e.x - 26, e.y - size * .45 - 6, 52 * Math.max(0, e.hp / e.maxHp), 3); }
    }
    if (b && b.hp > 0 && g.phase === 'boss') this.drawBossGauge(g, b, t);
  }
  drawBossAura(g, b, t) {
    const c = this.c, color = g.stage.color, declared = b.card >= 0, started = !!b.started;
    const declareQ = declared && !started ? clamp(1 - ((b.startAt ?? 0) - (g.bossClock ?? 0)) / 1.5, 0, 1) : 1;
    const circle = declared && this.tint('spellcircle', lighten(color, .35), 512);
    c.save(); c.globalCompositeOperation = 'lighter'; c.translate(b.x, b.y);
    if (circle && declared) {
      const size = 270 * (started ? 1 : 1 + (1 - ease(declareQ)) * 1.4), alpha = (started ? .38 : .85) * this.spellFade + (started ? 0 : .2);
      c.rotate(t * .35); c.globalAlpha = Math.min(1, alpha); this.fxDraw('spellcircle', circle, -size / 2, -size / 2, size, size);
      c.rotate(-t * .8); c.globalAlpha *= .5; this.fxDraw('spellcircle', circle, -size * .32, -size * .32, size * .64, size * .64);
    } else {
      c.rotate(t * .15); c.strokeStyle = rgba(color, .45); c.lineWidth = 1;
      for (let i = 0; i < 2; i++) { c.beginPath(); c.arc(0, 0, 73 + i * 10, 0, TAU); c.stroke(); }
    }
    c.restore();
    this.glowAt(color, b.x, b.y, 190, .18 + .06 * Math.sin(t * 3));
  }
  // Touhou-style ring gauge around the boss and the cards still to come.
  drawBossGauge(g, b, t) {
    if (b.card < 0) return;
    const c = this.c, q = clamp(b.hp / Math.max(1, b.maxHp), 0, 1), R = 86, color = g.stage.color;
    c.save(); c.translate(b.x, b.y); c.lineCap = 'round';
    c.strokeStyle = 'rgba(10,6,24,.55)'; c.lineWidth = 5; c.beginPath(); c.arc(0, 0, R, 0, TAU); c.stroke();
    c.globalCompositeOperation = 'lighter'; c.strokeStyle = rgba(color, .5); c.lineWidth = 8; c.beginPath(); c.arc(0, 0, R, -Math.PI / 2, -Math.PI / 2 + TAU * q); c.stroke();
    c.strokeStyle = '#ffffff'; c.lineWidth = 2.5; c.stroke(); c.globalCompositeOperation = 'source-over';
    const left = Math.max(0, g.stageSpells.length - b.card - 1);
    for (let i = 0; i < left; i++) { c.fillStyle = color; star(c, (i - (left - 1) / 2) * 15, -R - 14, 5.5, 4, t); c.fill(); c.strokeStyle = '#fff'; c.lineWidth = 1; c.stroke(); }
    c.restore();
    // Enemy marker on the bottom edge, so the boss can be found without looking up.
    c.fillStyle = color; c.globalAlpha = .85; c.beginPath(); c.moveTo(b.x, this.height - 16); c.lineTo(b.x - 9, this.height - 2); c.lineTo(b.x + 9, this.height - 2); c.closePath(); c.fill(); c.globalAlpha = 1;
  }

  // ------------------------------------------------------------ pickups and score stars
  drawPickups(g, t) {
    const c = this.c;
    for (const d of g.pickups) {
      c.save(); c.translate(d.x, d.y + Math.sin(t * 5 + d.x) * 3);
      if (d.type === 'score') { c.rotate(t * 1.5); c.fillStyle = '#fff0b3'; c.strokeStyle = '#906539'; c.lineWidth = 1.5; star(c, 0, 0, 7, 4); c.fill(); c.stroke(); }
      else {
        const color = d.type === 'power' ? '#53d6e6' : '#ff9cb8';
        c.globalCompositeOperation = 'lighter'; c.drawImage(this.glow(color), -20, -20, 40, 40); c.globalCompositeOperation = 'source-over';
        c.fillStyle = color; c.strokeStyle = '#fff7db'; c.lineWidth = 2; c.beginPath(); c.roundRect(-11, -11, 22, 22, 6); c.fill(); c.stroke();
        c.fillStyle = '#142533'; c.font = `800 14px ${FONT}`; c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillText(d.type === 'power' ? 'P' : '♥', 0, 1);
      }
      c.restore();
    }
  }
  drawCancels(g, t) {
    if (!g.cancels.length) return;
    const c = this.c; c.globalCompositeOperation = 'lighter';
    for (const s of g.cancels) {
      if (this.outside(s.x, s.y, 9)) continue;
      const size = s.age < .28 ? 18 : 12; c.globalAlpha = .9; c.drawImage(this.glow(s.value ? '#ffd86b' : '#6d7690'), s.x - size / 2, s.y - size / 2, size, size);
      // Grey: the card's time was up when this star was born, so it pays nothing.
      c.fillStyle = s.value ? '#fff6cf' : '#8d95ab'; star(c, s.x, s.y, 4, 4, s.age * 6); c.fill();
    }
    c.globalAlpha = 1; c.globalCompositeOperation = 'source-over';
  }

  // ------------------------------------------------------------ player and her shots
  // Guardian traits under the hero: progress lights, planted stars, the frost circle.
  drawTrait(g, t) {
    const c = this.c, p = g.player, tr = g.trait, color = g.hero.color; if (!tr) return;
    if (tr.stars.length) {
      c.save(); c.globalCompositeOperation = 'lighter'; c.strokeStyle = 'rgba(150,225,255,.5)'; c.lineWidth = 1.5; c.setLineDash([3, 6]); c.beginPath();
      tr.stars.forEach((s, i) => i ? c.lineTo(s.x, s.y) : c.moveTo(s.x, s.y)); c.stroke(); c.setLineDash([]);
      for (const s of tr.stars) { const r = 7 + Math.sin(t * 6 + s.x) * 1.5; this.glowAt('#bdf6ff', s.x, s.y, 34, .8); c.fillStyle = '#ffffff'; c.beginPath(); for (let k = 0; k < 8; k++) { const a = k * Math.PI / 4, q = k % 2 ? r * .34 : r; c.lineTo(s.x + Math.cos(a) * q, s.y + Math.sin(a) * q); } c.fill(); }
      c.restore();
    }
    if (tr.aura > 2) {
      c.save(); c.translate(p.x, p.y); const grad = c.createRadialGradient(0, 0, tr.aura * .35, 0, 0, tr.aura); grad.addColorStop(0, 'rgba(165,234,255,0)'); grad.addColorStop(1, 'rgba(165,234,255,.2)');
      c.fillStyle = grad; c.beginPath(); c.arc(0, 0, tr.aura, 0, TAU); c.fill(); c.rotate(t * .35); c.strokeStyle = 'rgba(223,247,255,.75)'; c.lineWidth = 2; c.setLineDash([2, 10]); c.lineCap = 'round'; c.beginPath(); c.arc(0, 0, tr.aura, 0, TAU); c.stroke();
      c.lineWidth = 1.5; c.setLineDash([]); c.strokeStyle = 'rgba(223,247,255,.55)';
      for (let k = 0; k < 6; k++) { c.rotate(TAU / 6); c.beginPath(); c.moveTo(0, -tr.aura + 4); c.lineTo(0, -tr.aura - 8); c.moveTo(-5, -tr.aura - 5); c.lineTo(0, -tr.aura); c.lineTo(5, -tr.aura - 5); c.stroke(); }
      c.restore();
    }
    const m = traitMeter(g); if (!m) return;
    const full = m.value >= m.max; c.save(); c.globalCompositeOperation = 'lighter';
    for (let i = 0; i < m.max; i++) {
      const a = Math.PI * (.5 + (.5 - (i + .5) / m.max) * Math.min(.9, .12 * m.max)), x = p.x + Math.cos(a) * 46, y = p.y + 4 + Math.sin(a) * 46, on = i < m.value;
      if (on) this.glowAt(color, x, y, full ? 24 : 17, .9);
      c.globalAlpha = on ? 1 : .34; c.fillStyle = on ? '#ffffff' : color; c.beginPath(); c.arc(x, y, on ? 2.6 : 1.7, 0, TAU); c.fill();
    }
    c.restore(); c.globalAlpha = 1;
  }
  drawPlayer(g, t, dt) {
    const c = this.c, p = g.player;
    const transformed = g.heroIndex === 8 && g.usesHeroBomb && g.bombTime > 0;
    const image = transformed ? this.art.dark : (this.art.costumes[g.costumeIndex] || this.art.heroes[g.heroIndex]);
    const size = g.heroIndex === 7 ? 112 : 82, color = g.hero.color;
    this.trailClock -= dt;
    if (this.trailClock <= 0) { this.trailClock = .03; this.trail.unshift({ x: p.x, y: p.y, tilt: p.tilt }); if (this.trail.length > 6) this.trail.pop(); }
    // Fast moves leave afterimages: speed you can see.
    const ghost = this.silhouette(image, color);
    if (ghost) { c.globalCompositeOperation = 'lighter'; for (let i = this.trail.length - 1; i >= 2; i--) { const q = this.trail[i]; if (Math.hypot(q.x - p.x, q.y - p.y) < 14) continue; this.sprite(ghost, q.x, q.y, size, q.tilt, 1, .2 * (1 - i / 7)); } c.globalCompositeOperation = 'source-over'; }
    // Time Magician: where a blow would send her back, and the path she runs back along.
    const tr = g.trait;
    if (g.heroIndex === 8 && tr && ['wave', 'boss'].includes(g.phase)) {
      const pink = this.silhouette(image, '#efa5ed');
      c.globalCompositeOperation = 'lighter';
      if (tr.slide) { const n = tr.slide.path.length - 1, k = Math.min(1, tr.slide.age / .3); for (let i = 1; i <= 5; i++) { const at = tr.slide.path[Math.round(Math.max(0, k - i * .07) * n)]; this.sprite(pink, at.x, at.y, size, 0, 1, .32 * (1 - i / 6)); } }
      else if (!tr.rewindUsed && tr.trail.length) { const q = tr.trail[0]; if (Math.hypot(q.x - p.x, q.y - p.y) > 10) this.sprite(pink, q.x, q.y, size, 0, 1, .2 + Math.sin(t * 4) * .06); }
      c.globalCompositeOperation = 'source-over';
    }
    if (g.artifacts.has('leaf')) this.sprite(this.art.companions[3], p.x + 44, p.y - 22 + Math.sin(t * 2) * 8, 40);
    if (g.artifacts.has('mirror')) this.sprite(this.art.darkFairy, p.x - 44, p.y - 22 - Math.sin(t * 2) * 8, 40);
    c.save(); c.translate(p.x, p.y); c.globalAlpha = .3; c.strokeStyle = color; c.lineWidth = 1.5;
    c.beginPath(); c.ellipse(0, 19, 25, 8, 0, 0, TAU); c.stroke();
    for (const side of [-1, 1]) { c.beginPath(); c.moveTo(side * 14, 10); c.quadraticCurveTo(side * 23 + Math.sin(t * 4) * 7, 37, side * 9, 59); c.stroke(); }
    c.restore(); c.globalAlpha = 1;
    const opacity = p.invincible > 0 && g.bombTime <= 0 ? .58 + Math.sin(t * 20) * .26 : 1;
    if (p.muzzle > 0 || p.fire > 0) { c.globalCompositeOperation = 'lighter'; this.glowAt(color, p.x, p.y - 34, 22 + (p.muzzle || 0) * 120, .5 + (p.muzzle || 0) * 3); c.globalCompositeOperation = 'source-over'; }
    // The body is drawn exactly on the core (the kick shows in the muzzle flash only).
    // The Assassin leans into each cut; everyone's core stays put.
    const lean = g.weapon === 'melee' && g.ws.rest > 0 ? ([.34, -.34, .5][(g.ws.beat + 2) % 3]) * (p.recoil || 0) : 0;
    this.sprite(image, p.x, p.y, size, p.tilt + lean, 1, opacity);
    if (p.barrier) this.sprite(this.art.barrier, p.x, p.y, 118 + Math.sin(t * 3) * 3, t * .12, 1, .9);
    if (p.invincible > 0) { c.strokeStyle = rgba(color, .6); c.lineWidth = 1; c.beginPath(); c.arc(p.x, p.y, 36 + Math.sin(t * 5) * 2, 0, TAU); c.stroke(); }
    // The tiny luminous core is the actual hitbox. A ring shows up when bullets are close.
    let near = Infinity; for (const b of g.bullets) { const d = Math.abs(b.x - p.x) + Math.abs(b.y - p.y); if (d < near) { near = d; if (near <= 24) break; } }
    const danger = clamp(1 - (near - 24) / 80, 0, 1);
    if (danger > 0) { c.save(); c.translate(p.x, p.y); c.rotate(t * 4); c.globalAlpha = danger * .9; c.strokeStyle = '#ffffff'; c.lineWidth = 1.5; c.setLineDash([5, 4]); c.beginPath(); c.arc(0, 0, p.radius + 9, 0, TAU); c.stroke(); c.restore(); c.setLineDash([]); }
    c.fillStyle = '#11162a'; c.beginPath(); c.arc(p.x, p.y, p.radius + .5, 0, TAU); c.fill();
    c.strokeStyle = '#fff8dc'; c.lineWidth = 1.8; c.stroke(); c.fillStyle = '#b6f9ff'; c.beginPath(); c.arc(p.x, p.y, 2.5, 0, TAU); c.fill();
  }
  // The sun beam's light across its width: a wide honey halo or a narrow white core. The lower
  // part narrows to a rounded, faded point, so the beam grows out of her light, never a flat edge.
  beamArt(part) {
    const key = `sunbeam ${part}`; let cached = this.tints.get(key); if (cached) return cached.get('own').get(128);
    const size = 128, im = canvas(size, size), c = im.getContext('2d'), px = c.createImageData(size, size), [r, g, b] = part === 'halo' ? [255, 196, 104] : [255, 251, 236];
    for (let y = 0, i = 0; y < size; y++) {
      const v = y / (size - 1), narrow = Math.max(.02, Math.sqrt(1 - v * v)), fade = 1 - Math.pow(v, 3);
      for (let x = 0; x < size; x++, i += 4) {
        const u = Math.abs((x + .5) / size * 2 - 1) / narrow, edge = u >= 1 ? 0 : 1 - u * u;
        px.data[i] = r; px.data[i + 1] = g; px.data[i + 2] = b;
        px.data[i + 3] = Math.round(255 * fade * (part === 'halo' ? edge * edge : Math.pow(edge, 3)));
      }
    }
    c.putImageData(px, 0, 0); this.tints.set(key, new Map([['own', new Map([[size, im]])]])); return im;
  }
  drawSunBeam(g, t) {
    const beam = g.ws?.beam; if (!beam || g.weapon !== 'laser') return;
    const c = this.c, p = g.player, heat = beam.heat || 0, w = beam.width * (1 + heat * .35) * (1 + Math.sin(t * 70) * .05);
    // The point sits behind her body (she is drawn later); the narrowing part grows with the width.
    const foot = p.y - 8, cap = Math.min(foot, 46 + w * 1.7), y = foot - cap;
    for (const [part, half, alpha] of [['halo', w * 1.5, .55 + heat * .3], ['core', w * .52, .85 + heat * .15]]) {
      const image = this.beamArt(part); c.globalAlpha = alpha;
      if (y > 0) c.drawImage(image, 0, 0, 128, 1, p.x - half, 0, half * 2, y);
      c.drawImage(image, 0, 0, 128, 128, p.x - half, y, half * 2, cap);
    }
    // Sun blossom at the hands, breathing with the beam.
    const bloom = this.art2d('sunflare', 256), s = (72 + w * 1.5) * (1 + Math.sin(t * 13) * .04);
    if (bloom) { c.globalAlpha = .62 + heat * .2; this.fxDraw('sunflare', bloom, p.x - s / 2, p.y - 30 - s / 2, s, s); }
    else this.glowAt('#ffd36b', p.x, p.y - 30, w * 3.2, .9);
    for (let i = 0; i < 5; i++) { const yy = (y - (t * 900 + i * 170) % Math.max(1, y)); c.globalAlpha = .7; c.fillStyle = '#fffbe8'; c.fillRect(p.x + Math.sin(t * 40 + i) * w * .4, yy, 2, 9); }
    c.globalAlpha = 1;
  }
  drawShot(s, g, t) {
    const c = this.c, color = g.hero.color, angle = Math.atan2(s.vy || -1, s.vx || 0) + Math.PI / 2, speed = Math.hypot(s.vx || 0, s.vy || 0);
    c.save(); c.translate(s.x, s.y); c.rotate(angle); c.globalAlpha = .9;
    const glow = (col, w, h = w) => c.drawImage(this.glow(col), -w / 2, -h / 2, w, h);
    switch (s.type) {
      case 'star': { const hang = s.launch && s.age < s.launch; glow(color, hang ? 34 : 26); c.fillStyle = '#fff6c8'; star(c, 0, 0, hang ? 9 : 7.5, 5, t * 6, .45); c.fill(); break; }
      case 'dagger': case 'shadowknife': { const shade = s.type === 'dagger' ? '#d9c7ff' : '#7a4fd0'; c.globalAlpha = .4; glow(shade, 18, 46); this.lunaArt('knife', 50, 50, s.type === 'dagger' ? 1 : .8); break; }
      case 'crescent': this.lunaArt('moon', 42, 42, 1); this.lunaArt('moon', 42, 42, .6); break;
      case 'moon': { const grow = Math.min(1, .55 + (s.age || 0) * 4); this.lunaArt('moon', 78 * grow, 78 * grow, 1); this.lunaArt('moon', 78 * grow, 78 * grow, .6); break; }
      case 'fire': case 'wing': { const len = 9 + Math.min(18, speed * .016), col = s.type === 'fire' ? '#ff9a4d' : '#ff86a8'; glow(col, 26, len * 3.4); c.fillStyle = '#fff2b8'; c.beginPath(); c.ellipse(0, 0, 4, len, 0, 0, TAU); c.fill(); break; }
      case 'lance': glow('#ff8a4a', 46, 130); { const grad = c.createLinearGradient(0, -46, 0, 30); grad.addColorStop(0, '#ffffff'); grad.addColorStop(.5, '#ffc08a'); grad.addColorStop(1, 'rgba(255,120,60,0)'); c.fillStyle = grad; c.beginPath(); c.moveTo(0, -48); c.lineTo(9, -8); c.lineTo(5, 30); c.lineTo(-5, 30); c.lineTo(-9, -8); c.closePath(); c.fill(); } break;
      case 'bud': glow('#ffd27a', 30); c.fillStyle = '#ffe9f2'; c.beginPath(); c.arc(0, 0, 6, 0, TAU); c.fill(); c.fillStyle = '#ff9cc8'; star(c, 0, 0, 5, 5, t * 3); c.fill(); break;
      case 'petal': glow('#ffb8d8', 20, 26); c.fillStyle = '#fff1f7'; c.beginPath(); c.ellipse(0, 0, 3.4, 8, 0, 0, TAU); c.fill(); break;
      case 'ice': case 'iceshard': { const big = s.type === 'ice'; glow('#9decff', big ? 24 : 16, big ? 52 : 28); c.fillStyle = '#ffffff'; c.beginPath(); c.moveTo(0, big ? -20 : -10); c.lineTo(big ? 5 : 3, 0); c.lineTo(0, big ? 12 : 6); c.lineTo(big ? -5 : -3, 0); c.closePath(); c.fill(); break; }
      case 'snow': c.rotate(t * 4); glow('#a5eaff', 40); c.strokeStyle = '#ffffff'; c.lineWidth = 2; for (let i = 0; i < 6; i++) { c.rotate(TAU / 6); c.beginPath(); c.moveTo(0, 0); c.lineTo(0, -12); c.moveTo(0, -7); c.lineTo(3.5, -10); c.moveTo(0, -7); c.lineTo(-3.5, -10); c.stroke(); } break;
      case 'glass': { const run = (s.age || 0) * 700, focus = run > 150 && run < 270; glow(focus ? '#ffffff' : '#ffbce9', focus ? 46 : 28, focus ? 60 : 42); c.fillStyle = focus ? '#ffffff' : '#ffd8f0'; c.beginPath(); c.moveTo(0, -18); c.lineTo(6, 0); c.lineTo(0, 12); c.lineTo(-6, 0); c.closePath(); c.fill(); break; }
      case 'darkglass': glow('#c56cff', 40, 52); c.fillStyle = '#2a0d3a'; c.strokeStyle = '#f2b6ff'; c.lineWidth = 1.5; c.beginPath(); c.moveTo(0, -22); c.lineTo(9, 0); c.lineTo(0, 15); c.lineTo(-9, 0); c.closePath(); c.fill(); c.stroke(); break;
      case 'clock': glow('#ffc4e3', 28); c.strokeStyle = '#ffffff'; c.lineWidth = 1.6; c.beginPath(); c.arc(0, 0, 7, 0, TAU); c.stroke(); c.rotate(t * 8); c.beginPath(); c.moveTo(0, 0); c.lineTo(0, -5); c.stroke(); break;
      case 'timehand': { const run = s.released, held = s.frozen; if (held) c.globalAlpha = .55 + .4 * Math.max(0, 1 - (g.ws.beat ?? 3) / 3); glow(run ? HAND_COLORS.released : held ? HAND_COLORS.frozen : HAND_COLORS.flying, run ? 30 : 22, 56); c.fillStyle = '#f2f6ff'; c.beginPath(); c.moveTo(0, -24); c.lineTo(3, -12); c.lineTo(1.4, 14); c.lineTo(-1.4, 14); c.lineTo(-3, -12); c.closePath(); c.fill(); break; }
      case 'nightmoon': { // it turns as it falls, dragging a veil of night behind it
        const r = s.r || 29, fall = clamp(speed / 900, 0, 1); glow('#a87dff', r * 3.8, r * (3.8 + fall * 3)); c.globalAlpha = .5 * fall; glow('#e5c6ff', r * 1.5, r * (3 + fall * 5));
        c.rotate((s.age || 0) * 1.6); this.nightArt('sleepmoon', r * 2.86, r * 2.86, 1, .1); break;
      }
      case 'nightstar': c.globalAlpha = .5; glow('#c48bff', 30, 54); c.translate(0, 13); this.nightArt('lullstar', 54, 54, 1, .2); break;
      case 'seed': { const bud = 70 + 4 * Math.sin(t * 9); c.globalAlpha = .8; glow('#b678ff', 74, 92); c.rotate(Math.sin(t * 5) * .12); this.nightArt('dreamseed', bud, bud, 1, .15); break; }
      case 'promise': { const r = s.r || 10; glow(s.zoneKind === 'haven' ? '#f8d8ec' : '#e3c4fa', r * 3.4); c.fillStyle = '#ffffff'; star(c, 0, 0, r * .55, 4, t * 3); c.fill(); break; }
      default: glow(color, 24); c.fillStyle = '#fff1c8'; c.beginPath(); c.ellipse(0, 0, 4, 9, 0, 0, TAU); c.fill();
    }
    c.restore();
  }

  // ------------------------------------------------------------ effects
  drawBlasts(g, t) {
    const c = this.c, explosion = this.fxImage('explosion'); c.globalCompositeOperation = 'lighter';
    for (const b of g.fx.blasts) {
      if (b.age < 0 || this.outside(b.x, b.y, b.size * 2.2)) continue;
      const q = b.age / b.life, size = b.size * (.5 + .9 * ease(q / .5)), alpha = q < .3 ? 1 : 1 - (q - .3) / .7;
      if (b.age < .07) this.glowAt('#ffffff', b.x, b.y, b.size * 1.3, 1 - b.age / .07);
      const image = !explosion ? null : warm(b.color) ? explosion : this.tint('explosion', b.color);
      if (image) { this.place(b.x, b.y, b.rot + q * .5); c.globalAlpha = alpha; this.fxDraw('explosion', image, -size * .6, -size * .6, size * 1.2, size * 1.2); this.place(0, 0); }
      else this.glowAt(b.color, b.x, b.y, size * 1.4, alpha);
      const ring = this.tint('shockwave', lighten(b.color, .4));
      if (ring) { const rs = b.size * (.6 + 1.6 * ease(q)); c.globalAlpha = (1 - q) * .8; this.fxDraw('shockwave', ring, b.x - rs, b.y - rs, rs * 2, rs * 2); }
    }
    c.globalAlpha = 1;
    for (const r of g.fx.rings) {
      const q = 1 - r.life / r.max, radius = r.radius * (.25 + .75 * ease(q));
      c.globalAlpha = (1 - q) * .9; c.strokeStyle = r.color; c.lineWidth = Math.max(.6, r.width * (1 - q)); c.beginPath(); c.arc(r.x, r.y, radius, 0, TAU); c.stroke();
    }
    for (const b of g.fx.beams) {
      const q = b.life / b.max; c.globalAlpha = q; c.lineJoin = 'round';
      c.beginPath(); c.moveTo(b.x, b.y);
      const n = 7, dx = b.tx - b.x, dy = b.ty - b.y, len = Math.hypot(dx, dy) || 1, nx = -dy / len, ny = dx / len;
      for (let i = 1; i < n; i++) { const off = (hash(b.seed + i + Math.floor(t * 30)) - .5) * Math.min(28, len * .18); c.lineTo(b.x + dx * i / n + nx * off, b.y + dy * i / n + ny * off); }
      c.lineTo(b.tx, b.ty);
      c.strokeStyle = b.color; c.lineWidth = b.width * 1.8; c.stroke();
      c.strokeStyle = '#ffffff'; c.lineWidth = Math.max(1.2, b.width * .4); c.stroke();
      this.glowAt(b.color, b.tx, b.ty, 50, q);
    }
    c.globalAlpha = 1; c.globalCompositeOperation = 'source-over';
    for (const d of g.fx.debris) { if (this.outside(d.x, d.y, d.size * 2)) continue; this.place(d.x, d.y, d.rot); c.globalAlpha = clamp(d.life / d.max * 1.5, 0, 1); c.fillStyle = d.color; c.beginPath(); c.moveTo(0, -d.size); c.lineTo(d.size, d.size); c.lineTo(-d.size, d.size * .6); c.closePath(); c.fill(); }
    this.place(0, 0);
    for (const q of g.fx.ghosts) { const image = q.image === 'boss' ? this.art.bosses[g.stageIndex] : q.image; if (image) this.sprite(q.tint ? this.silhouette(image, q.tint) : image, q.x, q.y, q.size, 0, 1, q.alpha * q.life / q.max); }
    c.globalAlpha = 1;
  }
  drawSparks(g) {
    const c = this.c; c.globalCompositeOperation = 'lighter'; c.lineCap = 'round';
    for (const s of g.fx.sparks) {
      if (this.outside(s.x, s.y, s.w + .032 * Math.max(Math.abs(s.vx), Math.abs(s.vy)))) continue;
      const a = clamp(s.life / s.max, 0, 1), len = .032; c.globalAlpha = a; c.strokeStyle = s.color; c.lineWidth = s.w * 1.6;
      c.beginPath(); c.moveTo(s.x, s.y); c.lineTo(s.x - s.vx * len, s.y - s.vy * len); c.stroke();
      c.strokeStyle = '#ffffff'; c.lineWidth = s.w * .6; c.stroke();
    }
    for (let i = 0; i < g.particles.length; i += this.quality ? 1 : 2) { const q = g.particles[i]; if (this.outside(q.x, q.y, q.r)) continue; c.globalAlpha = clamp(q.life / .4, 0, 1); c.fillStyle = q.color; star(c, q.x, q.y, q.r, 4, q.life * 2); c.fill(); }
    c.globalAlpha = 1; c.globalCompositeOperation = 'source-over'; c.lineCap = 'butt';
  }
  drawPopups(g) {
    const c = this.c; c.textAlign = 'center'; c.textBaseline = 'middle'; c.lineJoin = 'round';
    for (const q of g.fx.popups) {
      const age = q.max - q.life, pop = q.big ? 1 + Math.max(0, .35 - age) * 1.6 : 1, a = clamp(q.life / q.max * 2, 0, 1);
      c.globalAlpha = a; c.font = `900 ${Math.round((q.big ? 21 : 12) * pop)}px ${FONT}`;
      c.strokeStyle = 'rgba(14,8,28,.85)'; c.lineWidth = q.big ? 5 : 3.5; c.strokeText(q.text, q.x, q.y); c.fillStyle = q.color; c.fillText(q.text, q.x, q.y);
    }
    c.globalAlpha = 1; c.textBaseline = 'alphabetic';
  }
  drawEffect(f, g, t) {
    const c = this.c, q = clamp(f.age / f.life, 0, 1), x = f.follow ? f.follow.x : f.x, y = f.follow ? f.follow.y : f.y, h = this.height, col = f.color || '#ffffff';
    const fade = Math.min(1, f.age / .2) * Math.min(1, (f.life - f.age) / .3);
    c.save();
    switch (f.type) {
      case 'charge': {
        c.globalCompositeOperation = 'lighter';
        for (let k = 0; k < 3; k++) { const p = (q * 1.5 + k / 3) % 1; c.globalAlpha = p * .9; c.strokeStyle = col; c.lineWidth = 2 + p * 2; c.beginPath(); c.arc(x, y, f.radius * (1.6 - p * 1.4), 0, TAU); c.stroke(); }
        for (let i = 0; i < 12; i++) { const a = i * TAU / 12 + t, r1 = f.radius * (1.5 - q) , r2 = r1 - 18; c.globalAlpha = .7 * q; c.strokeStyle = '#ffffff'; c.lineWidth = 1.5; c.beginPath(); c.moveTo(x + Math.cos(a) * r1, y + Math.sin(a) * r1); c.lineTo(x + Math.cos(a) * r2, y + Math.sin(a) * r2); c.stroke(); }
        this.glowAt(col, x, y, 30 + q * f.radius * 1.4, .5 + q * .5); break;
      }
      case 'flare': { c.globalCompositeOperation = 'lighter'; const rays = this.tint('godrays', col); const s = f.radius * (1.6 + q); if (rays) { c.translate(x, y); c.rotate(t); c.globalAlpha = 1 - q; this.fxDraw('godrays', rays, -s, -s, s * 2, s * 2); } else this.glowAt(col, x, y, s * 2, 1 - q); break; }
      case 'starline': {
        // Five stars, joined one line at a time, then the whole figure glows.
        const draw = clamp(f.age / .22, 0, 1), fade = clamp((f.life - f.age) / .5, 0, 1), n = f.points.length - 1;
        c.globalCompositeOperation = 'lighter'; c.globalAlpha = fade; c.lineCap = 'round';
        for (const [w, shade] of [[14, 'rgba(90,200,255,.35)'], [5, col], [2, '#ffffff']]) {
          c.strokeStyle = shade; c.lineWidth = w; c.beginPath(); c.moveTo(f.points[0].x, f.points[0].y);
          for (let i = 0; i < n; i++) { const k = clamp(draw * n - i, 0, 1); if (k <= 0) break; const a = f.points[i], b = f.points[i + 1]; c.lineTo(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k); }
          c.stroke();
        }
        for (const q of f.points) this.glowAt('#e8fdff', q.x, q.y, 62, fade);
        break;
      }
      case 'slash': {
        // One, two: an edge whips across, then back. Three: the whole moon, and two long cuts that
        // cross on the way to its rim. Each trail is gone before the next cut begins.
        const heavy = f.beat === 2, R = f.radius, out = clamp((f.age - MELEE.turn) / (f.life - MELEE.turn), 0, .999), gone = 1 - out * out * .6;
        const step = f.age < MELEE.turn ? Math.floor(f.age / MELEE.turn * (OPENED + 1)) : OPENED + Math.floor(out * (SWEEPS - OPENED + 1));
        c.translate(x, y + MELEE.back);
        if (f.shadow) { // her moon shadow darts out beside her and cuts while she breathes
          const dart = ease(q * 3), body = this.moonShadow(this.art.costumes[g.costumeIndex] || this.art.heroes[g.heroIndex]), fade = clamp((1 - q) * 2.2, 0, 1);
          for (let i = 3; i >= 0; i--) { const k = Math.max(0, dart - i * .16); this.sprite(body, 50 * k, -MELEE.back - 62 * k, 82, .22, 1, (i ? .16 : .85) * fade); }
          c.scale(-1, 1); c.globalCompositeOperation = 'lighter'; this.fanArt(R, this.blade('full-shadow', step), gone); this.fanArt(R, this.blade('thin', step), gone); break;
        }
        c.save(); c.scale(f.beat === 1 ? -1 : 1, 1); const look = heavy ? 'full' : 'thin';
        c.globalCompositeOperation = 'source-over'; this.fanArt(R, this.blade(look + '-shade', step), (heavy ? .7 : .55) * gone);
        c.globalCompositeOperation = 'lighter'; this.fanArt(R, this.blade(look, step), gone); c.restore();
        if (heavy) for (const side of [-1, 1]) {
          const age = f.age - (side > 0 ? .01 : .06), open = ease(age / .09), shut = ease((age - .12) / .16); if (age <= 0 || shut >= 1) continue;
          const x0 = -side * R * .42, y0 = -R * .2, dx = side * R * 1.0, dy = -R * .58; this.lunaStreak(x0 + dx * shut, y0 + dy * shut, x0 + dx * open, y0 + dy * open, 40 * (1 - shut) + 5, 1, .8);
        }
        break;
      }
      case 'wound': {
        // The answer to a hit: a line of light through the enemy, then splinters of it.
        const age = f.age - f.delay, w = clamp(age / (f.life - f.delay), 0, 1); if (age < 0 || w >= 1) break;
        const reach = f.radius * 1.35, open = ease(w * 6), tail = ease((w - .35) / .65);
        c.translate(x, y); c.rotate(f.angle);
        this.lunaStreak(-reach + reach * 2 * tail, 0, -reach + reach * 2 * open, 0, (f.deep ? 34 : 26) * (1 - w) + 4, 1 - w * w, .9);
        if (f.deep && !f.shadow) { c.rotate(1.25); this.lunaStreak(-reach * .8, 0, -reach * .8 + reach * 1.6 * ease((w - .1) * 5), 0, 13 * (1 - w) + 2, (1 - w) * .9, .7); }
        const size = f.radius * (1.1 + 1.2 * ease(w)); c.rotate(w * .4); this.lunaArt('shatter', size, size, (1 - w * w) * (f.shadow ? .6 : 1), .7);
        break;
      }
      case 'windup': { c.globalCompositeOperation = 'lighter'; c.globalAlpha = .9; c.strokeStyle = col; c.lineWidth = 3; c.beginPath(); c.arc(x, y, f.radius * (1.3 - q), 0, TAU); c.stroke(); this.glowAt(col, x, y, 18 + q * 44, 1); break; }
      case 'scar': { c.translate(x, y); c.globalCompositeOperation = 'lighter'; c.globalAlpha = .9 * (1 - q * .5); c.strokeStyle = col; c.lineWidth = 6; c.lineCap = 'round'; for (const s of [-1, 1]) { c.beginPath(); c.moveTo(-14 * s, -16); c.lineTo(14 * s, 16); c.stroke(); } c.strokeStyle = '#fff2d8'; c.lineWidth = 2; for (const s of [-1, 1]) { c.beginPath(); c.moveTo(-14 * s, -16); c.lineTo(14 * s, 16); c.stroke(); } break; }
      case 'ward': {
        c.translate(x, y); c.globalCompositeOperation = 'lighter'; const r = f.radius * (.4 + .6 * ease(q)); c.globalAlpha = 1 - q; c.strokeStyle = col; c.lineWidth = 3; c.beginPath(); c.arc(0, 0, r, 0, TAU); c.stroke();
        for (let i = 0; i < 8; i++) { c.rotate(TAU / 8); c.fillStyle = '#fff3d6'; c.beginPath(); c.ellipse(0, -r, 4, 9, 0, 0, TAU); c.fill(); } break;
      }
      case 'rewind': {
        // A pink clock face whose hands run backwards over the spot she returns to.
        c.globalCompositeOperation = 'lighter';
        if (f.path?.length > 1) { c.globalAlpha = .5 * (1 - q); c.strokeStyle = col; c.lineWidth = 3; c.lineCap = 'round'; c.setLineDash([2, 7]); c.beginPath(); f.path.forEach((a, i) => i ? c.lineTo(a.x, a.y) : c.moveTo(a.x, a.y)); c.stroke(); c.setLineDash([]); }
        const face = this.tint('clockwork', col, 512), r = f.radius * (.7 + .3 * ease(Math.min(1, q * 3)));
        c.translate(x, y); c.globalAlpha = fade * .85; c.rotate(-q * TAU * 1.5);
        if (face) this.fxDraw('clockwork', face, -r * 1.3, -r * 1.3, r * 2.6, r * 2.6);
        c.strokeStyle = '#ffffff'; c.lineWidth = 4; c.beginPath(); c.moveTo(0, 0); c.lineTo(0, -r * .62); c.stroke();
        c.rotate(-q * TAU * 4); c.lineWidth = 2.5; c.beginPath(); c.moveTo(0, 0); c.lineTo(0, -r * .85); c.stroke();
        this.glowAt(col, 0, 0, r * 1.2, fade * .6); break;
      }
      case 'clockmark': { c.translate(x, y); c.globalAlpha = 1 - q; c.strokeStyle = col; c.lineWidth = 2; c.beginPath(); c.arc(0, 0, f.radius * (.5 + q * .5), 0, TAU); c.stroke(); c.rotate(q * TAU); c.beginPath(); c.moveTo(0, 0); c.lineTo(0, -f.radius * .5); c.stroke(); break; }
      case 'detonation': {
        const wait = f.wait ?? .75, w = clamp(f.age / wait, 0, 1);
        if (f.age < wait) { c.globalAlpha = .2 + .2 * w; c.fillStyle = this.hatch('#ff9f49'); c.beginPath(); c.arc(x, y, f.radius, 0, TAU); c.fill(); c.globalAlpha = .3; c.fillStyle = '#ff9f49'; c.beginPath(); c.arc(x, y, f.radius * ease(w), 0, TAU); c.fill(); c.globalAlpha = .9; c.strokeStyle = w > .8 ? '#ffffff' : '#ffd199'; c.lineWidth = 3; c.beginPath(); c.arc(x, y, f.radius, 0, TAU); c.stroke(); this.warnMark(x, y, 13, '#ffd199', .9); }
        else { c.globalCompositeOperation = 'lighter'; this.glowAt('#ffe6bc', x, y, f.radius * 2.6, 1 - (f.age - wait) / Math.max(.01, f.life - wait)); }
        break;
      }
      case 'teleport': c.strokeStyle = col; c.globalAlpha = .5 + q * .5; c.lineWidth = 2; c.beginPath(); c.arc(x, y, f.radius * (1.4 - q * .4), 0, TAU); c.stroke(); this.sprite(this.art.bloomFx?.[3], x, y, 60, 0, 1, .5); break;
      case 'barrierBreak': c.strokeStyle = '#b8f8ff'; c.globalAlpha = 1 - q; c.lineWidth = 2; for (let i = 0; i < 6; i++) { const a = i * TAU / 6 + q * .3; c.beginPath(); c.arc(x, y, f.radius * (1 + q * .7), a, a + .55); c.stroke(); } break;
      // ---- hero bombs
      case 'constellation': {
        const pts = f.points || [], drawn = clamp(f.age / .9, 0, 1) * (pts.length - 1);
        c.globalCompositeOperation = 'lighter'; c.globalAlpha = fade; c.strokeStyle = col; c.lineWidth = 2; c.beginPath();
        for (let i = 0; i < pts.length; i++) { if (i > drawn + 1) break; const p = pts[i], prev = pts[i - 1]; if (!i) c.moveTo(p.x, p.y); else { const k = clamp(drawn - (i - 1), 0, 1); c.lineTo(prev.x + (p.x - prev.x) * k, prev.y + (p.y - prev.y) * k); } }
        c.stroke();
        pts.forEach((p, i) => { if (i <= drawn) { this.glowAt(col, p.x, p.y, 34 + Math.sin(t * 8 + i) * 6, fade); c.fillStyle = '#ffffff'; star(c, p.x, p.y, 6, 4, t); c.fill(); } });
        break;
      }
      case 'meteor': {
        c.globalCompositeOperation = 'lighter'; const sx = x + 150, sy = y - 330, hx = sx + (x - sx) * ease(q), hy = sy + (y - sy) * ease(q);
        const grad = c.createLinearGradient(sx, sy, hx, hy); grad.addColorStop(0, rgba(col, 0)); grad.addColorStop(1, '#ffffff');
        c.strokeStyle = grad; c.lineWidth = 9; c.lineCap = 'round'; c.beginPath(); c.moveTo(sx + (x - sx) * Math.max(0, ease(q) - .45), sy + (y - sy) * Math.max(0, ease(q) - .45)); c.lineTo(hx, hy); c.stroke();
        this.glowAt(col, hx, hy, 60, 1); break;
      }
      case 'eclipse': {
        const dark = g.timeStop > 0 ? 1 : fade; c.fillStyle = `rgba(16,8,32,${.45 * dark})`; c.fillRect(-20, -20, 490, h + 40);
        c.globalCompositeOperation = 'lighter'; c.translate(g.player.x, g.player.y); c.globalAlpha = dark;
        this.glowAt(col, 0, 0, 220, .35 * dark);
        c.rotate(t * .2); const wide = 236 * (.8 + .2 * ease(f.age / .35)); this.lunaArt('eclipse', wide, wide, dark); break;
      }
      case 'slashline': {
        // A cut drawn in the stopped moment: a blade light that stays in the air, waiting.
        const k = ease(clamp(f.age / .18, 0, 1)), ex = f.x1 + (f.x2 - f.x1) * k, ey = f.y1 + (f.y2 - f.y1) * k, drawn = clamp(1 - (f.age - .18) / .25, 0, 1);
        this.lunaStreak(f.x1, f.y1, ex, ey, 10 + drawn * 7, 1, .8);
        if (drawn > 0) { c.globalCompositeOperation = 'lighter'; this.glowAt('#c7a4ff', ex, ey, 40, drawn); this.glowAt('#ffffff', ex, ey, 14, drawn); }
        break;
      }
      case 'slashcut': {
        // Time runs again: every waiting cut opens at once, then closes to a hair.
        const dx = f.x2 - f.x1, dy = f.y2 - f.y1, k = .1 + .12 * ease(q), gone = 1 - q * q;
        this.lunaStreak(f.x1 - dx * k, f.y1 - dy * k, f.x2 + dx * k, f.y2 + dy * k, 36 * (1 - ease(q)) + 4, gone, .9);
        if (Math.round(f.x1) % 2) break; // about half the cuts throw shards: the rest would only pile up on the same spot
        c.translate((f.x1 + f.x2) / 2, (f.y1 + f.y2) / 2); c.rotate(Math.atan2(dy, dx)); const s = 110 + 150 * ease(q); this.lunaArt('shatter', s, s, gone * .6); break;
      }
      case 'phoenix': {
        const band = g.bombState?.bandY ?? (f.y - q * (h + 200)), a = Math.min(1, (1 - q) * 3);
        c.globalCompositeOperation = 'lighter';
        const grad = c.createLinearGradient(0, band - 90, 0, band + 110); grad.addColorStop(0, 'rgba(255,120,60,0)'); grad.addColorStop(.4, 'rgba(255,150,80,.55)'); grad.addColorStop(.55, 'rgba(255,250,220,.9)'); grad.addColorStop(.75, 'rgba(255,110,50,.45)'); grad.addColorStop(1, 'rgba(255,90,40,0)');
        c.globalAlpha = a; c.fillStyle = grad; c.fillRect(0, band - 90, 450, 200);
        const flap = Math.sin(t * 9) * 24;
        for (const s of [-1, 1]) { c.fillStyle = 'rgba(255,170,90,.6)'; c.beginPath(); c.moveTo(225, band); c.bezierCurveTo(225 + s * 90, band - 120 - flap, 225 + s * 200, band - 70 - flap, 225 + s * 235, band - 10 - flap); c.bezierCurveTo(225 + s * 160, band + 10, 225 + s * 90, band + 30, 225, band + 20); c.fill(); }
        this.glowAt('#fff1c8', 225, band, 120, a);
        for (let i = 0; i < 16; i++) { const fx = hash(i * 3.3) * 450, fy = band + 40 - ((t * 200 + i * 37) % 120); c.globalAlpha = a * .8; c.fillStyle = '#ffd08a'; c.fillRect(fx, fy, 3, 7); }
        break;
      }
      case 'pillar': {
        const w = f.width || 120; c.globalCompositeOperation = 'lighter'; c.globalAlpha = fade;
        const grad = c.createLinearGradient(x - w * .7, 0, x + w * .7, 0); grad.addColorStop(0, 'rgba(255,230,160,0)'); grad.addColorStop(.25, 'rgba(255,225,150,.45)'); grad.addColorStop(.5, 'rgba(255,255,245,.95)'); grad.addColorStop(.75, 'rgba(255,225,150,.45)'); grad.addColorStop(1, 'rgba(255,230,160,0)');
        c.fillStyle = grad; c.fillRect(x - w * .7, 0, w * 1.4, h);
        for (let i = 0; i < 14; i++) { const py = h - ((t * 260 + i * 71) % h), px = x + (hash(i * 5.7) - .5) * w * .9; c.fillStyle = '#fffbe8'; star(c, px, py, 3, 4, t); c.fill(); }
        break;
      }
      case 'blizzard': {
        c.fillStyle = `rgba(200,240,255,${.16 * fade})`; c.fillRect(-20, -20, 490, h + 40);
        c.globalCompositeOperation = 'lighter'; c.fillStyle = '#ffffff';
        for (let i = 0; i < (this.quality ? 90 : 40); i++) { const fx = (hash(i * 1.7) * 600 + t * 260) % 600 - 75, fy = (hash(i * 2.9) * (h + 80) + t * 420) % (h + 80) - 40; c.globalAlpha = .7 * fade; c.fillRect(fx, fy, 2.4, 2.4); }
        break;
      }
      case 'midnightclock': {
        const face = this.tint('clockwork', col, 512), chimes = clamp(Math.floor((f.age - .55) / .24) + 1, 0, 12);
        c.globalCompositeOperation = 'lighter'; c.globalAlpha = fade; c.translate(x, y);
        if (face) this.fxDraw('clockwork', face, -150, -150, 300, 300);
        for (let i = 0; i < 12; i++) { const a = i * TAU / 12 - Math.PI / 2; c.fillStyle = i < chimes ? '#ffffff' : rgba(col, .4); c.beginPath(); c.arc(Math.cos(a) * 124, Math.sin(a) * 124, i < chimes ? 6 : 3.5, 0, TAU); c.fill(); }
        c.strokeStyle = '#ffffff'; c.lineCap = 'round'; c.lineWidth = 5; c.rotate(chimes / 12 * TAU); c.beginPath(); c.moveTo(0, 0); c.lineTo(0, -96); c.stroke();
        break;
      }
      case 'blanket': {
        // Goodnight Hug: the starry quilt is drawn down, and a rabbit made of night sky comes to
        // sleep on its moon behind the enemies, holding them until the dream bursts open.
        const a = clamp((f.life - f.age) / .35, 0, 1), lift = ease((f.age - 2.75) / .3), hem = ease(f.age / .7) * h * .84 - lift * 70 + Math.sin(t * 1.8) * 5;
        const quilt = this.art2d('quilt', 512), w = 520, part = w * .86, above = w * .79, fold = w * .7, left = 225 - w / 2 + Math.sin(t * 1.1) * 8;
        if (quilt) {
          c.globalAlpha = a * .86; c.drawImage(quilt, 0, 0, 512, 512 * .86, left, hem - above, w, part);
          for (let i = 1, top = hem - above; top > 0 && i < 4; i++, top -= fold) { // the same cloth folded upwards, so the seam always meets
            if (i % 2) { c.save(); c.translate(0, top); c.scale(1, -1); c.drawImage(quilt, 0, 0, 512, 512 * .7, left, -.5, w, fold); c.restore(); } else c.drawImage(quilt, 0, 0, 512, 512 * .7, left, top - fold + .5, w, fold);
          }
        }
        const come = clamp((f.age - .22) / .55, 0, 1), pop = come <= 0 ? 0 : 1 + 1.9 * (come - 1) ** 3 + .9 * (come - 1) ** 2, cy = h * .3 + Math.sin(t * 1.9) * 7 - (1 - ease(come)) * 120, hug = 1 + .05 * Math.max(0, Math.sin(f.age * TAU)) + lift * .2;
        if (pop > 0) {
          const image = this.sleeper(), size = (image?.width === 736 ? 560 : 390) * pop * hug; c.translate(225, cy); c.rotate(Math.sin(t * 1.5) * .045);
          if (image) { c.globalAlpha = a; c.drawImage(image, -size / 2, -size / 2, size, size); }
        }
        break;
      }
      case 'dreampulse': {
        c.translate(x, y); const size = f.radius * 2 * (.45 + .85 * ease(q * 1.3)); c.rotate(q * .9 + f.x); this.nightArt('dreamburst', size, size, 1 - q * q);
        c.globalCompositeOperation = 'lighter'; this.glowAt('#c48bff', 0, 0, size * .8, (1 - q) * .35); break;
      }
      case 'dreamfinale': {
        // The dream opens: the blossom fills the sky, a second one turns against it, a ring of light runs out.
        c.translate(x, y); const size = 260 + 720 * ease(q * 1.15);
        c.save(); c.rotate(q * 1.1); this.nightArt('dreamburst', size, size, clamp((1 - q) * 1.6, 0, 1)); c.restore();
        c.save(); c.rotate(-q * 1.4 + .5); this.nightArt('dreamburst', size * .6, size * .6, 1 - q); c.restore();
        const wave = this.tint('shockwave', '#f0dcff', 512); if (wave) { const r = size * 1.25; c.globalCompositeOperation = 'lighter'; c.globalAlpha = (1 - q) * .9; this.fxDraw('shockwave', wave, -r / 2, -r / 2, r, r); }
        break;
      }
      case 'infinity': {
        const st = g.bombState || {}, A = f.a || 165; c.globalCompositeOperation = 'lighter'; c.globalAlpha = .35 * fade; c.strokeStyle = col; c.lineWidth = 2; c.beginPath();
        for (let i = 0; i <= 64; i++) { const u = i / 64 * TAU, den = 1 + Math.sin(u) ** 2, px = x + A * Math.cos(u) / den, py = y + A * Math.sin(u) * Math.cos(u) / den; if (!i) c.moveTo(px, py); else c.lineTo(px, py); } c.stroke();
        [[st.ax, st.ay, '#c7a4ff'], [st.bx, st.by, '#f5dba2']].forEach(([lx, ly, lc], k) => {
          if (lx === undefined) return; const trail = this.lightTrails[k]; trail.unshift([lx, ly]); if (trail.length > 10) trail.pop();
          trail.forEach(([tx, ty], i) => this.glowAt(lc, tx, ty, 44 - i * 3, fade * (1 - i / 10)));
          this.glowAt('#ffffff', lx, ly, 26, fade);
        });
        break;
      }
      case 'darkcinder': { c.globalCompositeOperation = 'lighter'; for (let k = 0; k < 3; k++) { c.globalAlpha = (1 - q) * .8; c.strokeStyle = k % 2 ? '#2a1033' : col; c.lineWidth = 6 - k * 1.5; c.beginPath(); c.arc(x, y, 30 + q * (120 + k * 60), 0, TAU); c.stroke(); } this.glowAt('#c56cff', x, y, 160 * (1 - q), 1 - q); break; }
      default: { c.translate(x, y); c.globalAlpha = 1 - q; c.strokeStyle = col; c.lineWidth = Math.max(1, (1 - q) * 5); c.beginPath(); c.arc(0, 0, (f.radius || 30) * (.2 + q), 0, TAU); c.stroke(); }
    }
    c.restore();
  }
  // Artifact bombs (holy flame, corona). Hero bombs draw through their effects above.
  drawBomb(g, t) {
    if (g.bombTime <= 0) return;
    const age = (g.bombDuration || 5) - g.bombTime;
    if (g.bombKind === 'holyflame') {
      const q = clamp(age / 2, 0, 1), rise = 1 - Math.pow(1 - Math.min(1, q * 3), 3), fade = Math.min(1, q * 9) * Math.min(1, (1 - q) * 3), origin = g.bombOrigin || g.player;
      this.sprite(this.art.holyFlame, origin.x, origin.y - 120 - rise * 100, 190 + rise * 250, 0, 1, fade * .92);
      for (const enemy of g.enemies) if (enemy.hp > 0 && age < 1.35) this.sprite(this.art.holyFlame, enemy.x, enemy.y - 25, 80 + rise * 65, Math.sin(enemy.x) * .08, 1, fade * .65);
      return;
    }
    if (g.bombKind === 'corona') {
      const q = age / g.bombDuration, c = this.c, rays = this.tint('godrays', '#ffd36b', 512);
      c.save(); c.globalCompositeOperation = 'lighter'; c.translate(225, this.height * .4); c.rotate(t * .3);
      if (rays) { const s = 300 + q * 500; c.globalAlpha = Math.sin(Math.PI * Math.min(.99, q)) * .8; this.fxDraw('godrays', rays, -s / 2, -s / 2, s, s); }
      c.restore();
      this.sprite(this.art.bloomFx?.[1], 225, this.height * .4, 220 + q * 400, q * .2, 1, Math.sin(Math.PI * Math.min(.99, q)) * .9);
    }
  }

  // ------------------------------------------------------------ lasers and bullets
  drawLasers(g, t) {
    // Wide beams use flat ends: a flat-ended straight stroke is a plain rectangle to the GPU,
    // while round ends make it build a curved outline every frame. Every beam starts inside its
    // glow and ends off screen, so the flat ends are hidden; thin lines keep their round ends.
    const c = this.c, wide = () => { c.lineCap = 'butt'; }, thin = () => { c.lineCap = 'round'; }; thin();
    for (const l of g.lasers) {
      const s = laserSegment(l), col = l.color || '#ff8ad8';
      if (l.age < l.warn) {
        const q = l.age / Math.max(.001, l.warn), hot = l.warn - l.age < .16;
        if (l.harmless) { c.globalAlpha = .45 + .3 * Math.sin(t * 20); c.strokeStyle = col; c.lineWidth = 1.2; c.setLineDash([8, 8]); c.lineDashOffset = -t * 60; c.beginPath(); c.moveTo(s.x, s.y); c.lineTo(s.tx, s.ty); c.stroke(); c.setLineDash([]); continue; }
        wide(); c.globalAlpha = .08 + .1 * q; c.strokeStyle = col; c.lineWidth = l.width * .9; c.beginPath(); c.moveTo(s.x, s.y); c.lineTo(s.tx, s.ty); c.stroke();
        thin(); c.globalAlpha = hot ? 1 : .55 + .4 * Math.sin(t * (12 + q * 20)); c.strokeStyle = hot ? '#ffffff' : col; c.lineWidth = 1.2 + q * 2.2; c.stroke();
        c.globalCompositeOperation = 'lighter'; this.glowAt(col, s.x, s.y, 20 + q * 50, .6 + q * .4); c.globalCompositeOperation = 'source-over';
      } else if (!l.harmless) {
        const w = laserHitWidth(l), after = l.age > l.warn + l.active;
        if (after) { const a = clamp((l.age - l.warn - l.active) / .25, 0, 1); c.globalAlpha = (1 - a) * .3; c.strokeStyle = col; c.lineWidth = 2; c.beginPath(); c.moveTo(s.x, s.y); c.lineTo(s.tx, s.ty); c.stroke(); continue; }
        const flick = 1 + Math.sin(t * 60 + l.angle * 10) * .06;
        wide(); c.globalCompositeOperation = 'lighter'; c.beginPath(); c.moveTo(s.x, s.y); c.lineTo(s.tx, s.ty);
        c.globalAlpha = .3; c.strokeStyle = col; c.lineWidth = w * 2.3 * flick; c.stroke();
        c.globalAlpha = .9; c.lineWidth = w * flick; c.stroke();
        c.globalAlpha = 1; c.strokeStyle = '#ffffff'; c.lineWidth = Math.max(1.5, w * .38); c.stroke();
        this.glowAt(col, s.x, s.y, w * 2.6, .7); c.globalCompositeOperation = 'source-over'; thin();
      }
    }
    c.globalAlpha = 1; c.lineCap = 'butt';
  }
  drawBullets(g, t) {
    const c = this.c;
    for (const b of g.bullets) {
      if (b.dead) continue;
      const spec = BULLET_KINDS[b.kind] || BULLET_KINDS.orb, sprite = this.bulletSprite(b.kind || 'orb', b.color || '#ffffff');
      let scale = 1, alpha = 1, sx = 1, angle = 0;
      if (b.delay && b.age < b.delay) { const q = b.age / b.delay; scale = .45 + .55 * q; alpha = .3 + .4 * q; }
      else if (b.age < b.armAt) alpha = .6; // drawn but not yet dangerous
      else if (b.age < .1) scale = 1 + (1 - b.age / .1) * .7; // spawn pop
      if (spec.long) angle = Math.atan2(b.vy, b.vx) || b.angle || 0;
      else if (b.kind === 'coin') sx = Math.max(.3, Math.abs(Math.cos(b.age * 7)));
      else if (spec.spin) angle = b.age * spec.spin;
      const size = sprite.box * scale;
      if (this.outside(b.x, b.y, Math.max(size * .71, b.split ? b.r + 13 : 0))) continue;
      c.globalAlpha = alpha;
      if (angle || sx !== 1) { this.place(b.x, b.y, angle); c.drawImage(sprite.image, -size * sx / 2, -size / 2, size * sx, size); this.place(0, 0); }
      else c.drawImage(sprite.image, b.x - size / 2, b.y - size / 2, size, size);
      if (b.split) { c.globalAlpha = .7; c.strokeStyle = '#ffe6ff'; c.lineWidth = 1.2; c.beginPath(); c.arc(b.x, b.y, b.r + 10 + Math.sin(b.age * 7) * 2, 0, TAU); c.stroke(); }
    }
    c.globalAlpha = 1;
  }

  // ------------------------------------------------------------ screen overlays (not shaken)
  drawOverlays(g, t, dt) {
    const c = this.c, h = this.height, p = g.player;
    if (g.timeStop > 0 && !g.effects.some(f => f.type === 'eclipse')) {
      c.fillStyle = 'rgba(120,140,255,.13)'; c.fillRect(0, 0, 450, h);
      const face = this.tint('clockwork', '#c8d6ff', 512); if (face) { c.globalCompositeOperation = 'lighter'; c.globalAlpha = .22; this.fxDraw('clockwork', face, 25, h / 2 - 200, 400, 400); c.globalCompositeOperation = 'source-over'; c.globalAlpha = 1; }
    }
    if (g.frostTime > 0) { const a = Math.min(1, g.frostTime / 2) * .5, grad = c.createRadialGradient(225, h / 2, h * .3, 225, h / 2, h * .75); grad.addColorStop(0, 'rgba(200,240,255,0)'); grad.addColorStop(1, `rgba(200,240,255,${a})`); c.fillStyle = grad; c.fillRect(0, 0, 450, h); }
    // Cut-ins sit across the middle band, away from the player's row and the boss.
    if (this.cutin) {
      const cut = this.cutin; cut.t += dt; const q = cut.t / 1.15;
      if (q >= 1) this.cutin = null;
      else if (cut.kind === 'hero') {
        const image = g.heroIndex === 8 ? this.art.dark : (this.art.costumes[g.costumeIndex] || this.art.heroes[g.heroIndex]), color = g.hero.color;
        const x = q < .18 ? 600 - ease(q / .18) * 290 : q < .78 ? 310 - (q - .18) / .6 * 40 : 270 - ease((q - .78) / .22) * 460, a = q < .1 ? q / .1 : q > .85 ? (1 - q) / .15 : 1, y = h * .42;
        c.save(); c.globalAlpha = a * .55; c.fillStyle = color; c.beginPath(); c.moveTo(-10, y - 40); c.lineTo(470, y - 95); c.lineTo(470, y + 45); c.lineTo(-10, y + 100); c.closePath(); c.fill();
        c.globalAlpha = a * .8; c.strokeStyle = '#ffffff'; c.lineWidth = 2; c.stroke(); c.restore();
        this.sprite(image, x, y, 330, -.06, 1, a);
      }
    }
    if (this.declareCut && g.boss) {
      const cut = this.declareCut; cut.t += dt; const q = cut.t / 1.4;
      if (q >= 1) this.declareCut = null;
      else { const b = g.boss, a = Math.sin(Math.PI * q), image = this.art.bosses[b.image], x = -80 + ease(q) * 300, y = h * .36;
        c.save(); c.globalAlpha = a * .35; c.fillStyle = g.stage.color; c.fillRect(0, y - 60, 450, 120); c.restore(); this.sprite(image, x, y, 280, .05, 1, a * .55);
        c.save(); c.globalCompositeOperation = 'lighter'; c.globalAlpha = (1 - q) * .8; c.strokeStyle = g.stage.color; c.lineWidth = 4; c.beginPath(); c.arc(b.x, b.y, 40 + q * 400, 0, TAU); c.stroke(); c.restore(); }
    }
    if (this.breakFx) {
      const fx = this.breakFx; fx.t += dt; const q = fx.t / 1.6;
      if (q >= 1) this.breakFx = null;
      else {
        const perfect = fx.bonus > 0, pop = 1 + .7 * (1 - ease(clamp(q / .1, 0, 1)));
        const line = (text, y, size, fill) => { c.font = `900 ${size}px ${FONT}`; c.lineWidth = size * .28; c.strokeText(text, 0, y); c.fillStyle = fill; c.fillText(text, 0, y); };
        c.save(); c.translate(225, h * .3 - ease(q) * 16); c.transform(1, 0, -.14, 1, 0, 0); c.scale(pop, pop);
        c.textAlign = 'center'; c.lineJoin = 'round'; c.globalAlpha = Math.min(1, q * 14, (1 - q) * 3); c.strokeStyle = '#17307f';
        line(fx.timeout ? '시간 초과' : '페이즈 클리어', 0, perfect ? 22 : 28, '#ffffff');
        if (perfect) { line('퍼펙트!', 44, 44, '#ffdc3d'); line(`+${fx.bonus.toLocaleString()}`, 74, 24, '#ffffff'); }
        c.restore();
      }
    }
    if (this.warnBanner > 0 || g.phase === 'warning') {
      const a = Math.min(1, this.warnBanner * 2, 1) * (.7 + .3 * Math.sin(t * 10));
      for (const y of [Math.round(h * .2), Math.round(h * .7)]) { // clear of the score, boss bar and bomb button
        c.save(); c.globalAlpha = a; c.fillStyle = 'rgba(120,10,30,.55)'; c.fillRect(0, y, 450, 34); c.beginPath(); c.rect(0, y, 450, 34); c.clip();
        c.fillStyle = '#ff4466'; for (let x = -60 + (t * 80) % 40; x < 470; x += 40) { c.beginPath(); c.moveTo(x, y); c.lineTo(x + 18, y); c.lineTo(x + 2, y + 34); c.lineTo(x - 16, y + 34); c.closePath(); c.globalAlpha = a * .35; c.fill(); }
        c.globalAlpha = a; c.font = `900 20px ${FONT}`; c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillStyle = '#ffffff'; const off = (t * (y < h / 2 ? 60 : -60)) % 150;
        for (let x = -150 + off; x < 600; x += 150) c.fillText('WARNING', x, y + 18); c.restore();
      }
    }
    if (g.cam.flash > 0) { c.globalAlpha = Math.min(.85, g.cam.flash); c.fillStyle = g.cam.flashColor || '#ffffff'; c.fillRect(0, 0, 450, h); c.globalAlpha = 1; }
    const lowLife = p.lives <= 1 && ['wave', 'boss', 'warning'].includes(g.phase) ? .14 + .1 * Math.sin(t * 5) : 0, edge = Math.max(lowLife, this.hurt * .7);
    if (edge > 0) { const grad = c.createRadialGradient(225, h / 2, h * .28, 225, h / 2, h * .72); grad.addColorStop(0, 'rgba(255,40,80,0)'); grad.addColorStop(1, `rgba(255,40,80,${edge})`); c.fillStyle = grad; c.fillRect(0, 0, 450, h); }
    c.textBaseline = 'alphabetic';
  }
}
