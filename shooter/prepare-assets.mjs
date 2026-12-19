import fs from 'node:fs/promises';
import { createHash } from 'node:crypto';
import path from 'node:path';
import { availableParallelism } from 'node:os';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import { fileURLToPath } from 'node:url';
import { COSTUMES } from './meta.js';

const scriptPath = fileURLToPath(import.meta.url);
const root = path.dirname(scriptPath);
let sharp;
const getSharp = async () => sharp ||= (await import('sharp')).default;
const CACHE_VERSION = 1;
const GENERATED_ASSETS = path.join(root, 'generated-assets');
const EVENT_ASSETS = ['harmonious', 'gold-dragon', 'ancient-soul', 'behemoth', 'time-ruler'];
const FX_SHEETS = ['combat-fx', 'spell-fx', 'spell-backdrops'];
// Painted on black like the others, but stored with brightness as transparency, so the same
// picture can be added as light and also laid down as a dark shade under that light.
const CLEAR_FX_SHEETS = ['luna-fx', 'hero-fx', 'night-fx', 'dream-fx'];
const ASSET_INPUTS = [...FX_SHEETS, ...CLEAR_FX_SHEETS, 'heroes', 'bosses', 'enemies', 'worlds', 'companions', 'secrets', 'sentinels', 'relics', 'tides', 'bloom-fx', 'tide-worlds', 'tide-relics', 'shield-relics', 'astea', 'celestial-relics', 'celestial-world', 'balance-relics', 'astral-relics', 'holy-flame', 'wardrobe-veil', 'shop-items', 'dark-fairy', 'costume-tickets', ...COSTUMES.map(costume=>`costumes/${costume.id}`), ...EVENT_ASSETS.flatMap(name => [name, `${name}-world`])];
const OUTPUT_COUNT = 149;
const ART_WEBP = { quality: 88, alphaQuality: 100, effort: 6 };
const WORLD_WEBP = { quality: 84, alphaQuality: 100, effort: 6 };
const CHARACTER_KINDS = new Set(['heroes', 'companions', 'secrets']);
const KEEP_SOURCE_ALPHA = new Set(['tides', 'bloom-fx']);
const FACE_WIDTHS = {
  heroes: [.106, .102, .099, .101],
  companions: [.13, .110, .119, .105],
  secrets: [.078, .100, .103, .35]
};
// Register to anatomy, never the clothing/weapon alpha box. New art uses bare face width;
// legacy art retains its approved eye-spacing scale. The eye midpoint is the shared anchor.
export const REFERENCE_EYES = Object.freeze({"0":[260,183,307,199],"1":[240,188,285,208],"2":[276,183,321,193],"3":[228,171,277,172],"4":[234,202,273,223],"6":[240,216,283,221]});
export const REFERENCE_FACE_WIDTHS = Object.freeze({1:76,3:83,4:89});
export const COSTUME_REGISTRATION = Object.freeze({
  "rumi-school": {
    "hero": 0,
    "eyes": [
      278,
      146,
      342,
      174
    ]
  },
  "rumi-sailor": {
    "hero": 0,
    "eyes": [
      260,
      151,
      325,
      176
    ]
  },
  "luna-gothic": {
    "hero": 1,
    "eyes": [
      376,
      289,
      449,
      320
    ],
    "faceWidth": 128
  },
  "luna-shadowcat": {
    "hero": 1,
    "eyes": [
      344,
      301,
      417,
      333
    ],
    "faceWidth": 131
  },
  "zeke-paladin": {
    "hero": 2,
    "eyes": [
      306,
      169,
      366,
      179
    ]
  },
  "zeke-yukata": {
    "hero": 2,
    "eyes": [
      306,
      198,
      368,
      211
    ]
  },
  "jasmine-idol": {
    "hero": 3,
    "eyes": [
      380,
      228,
      458,
      228
    ],
    "faceWidth": 149
  },
  "jasmine-wedding": {
    "hero": 3,
    "eyes": [
      359,
      213,
      439,
      217
    ],
    "faceWidth": 150
  },
  "snow-snowmaid": {
    "hero": 4,
    "eyes": [
      344,
      304,
      429,
      344
    ],
    "faceWidth": 209
  },
  "snow-sakurabunny": {
    "hero": 4,
    "eyes": [
      346,
      309,
      430,
      349
    ],
    "faceWidth": 211
  },
  "night-pajama": {
    "hero": 6,
    "eyes": [
      174,
      218,
      245,
      227
    ]
  },
  "night-longcoat": {
    "hero": 6,
    "eyes": [
      181,
      227,
      251,
      235
    ]
  }
});
export function costumeLayout(width,height,id) {
  const entry=COSTUME_REGISTRATION[id];
  if(!entry)throw new Error('Missing costume registration: '+id);
  const reference=REFERENCE_EYES[entry.hero],eyes=entry.eyes;
  const distance=points=>Math.hypot(points[2]-points[0],points[3]-points[1]);
  const scale=entry.faceWidth ? REFERENCE_FACE_WIDTHS[entry.hero]/entry.faceWidth : distance(reference)/distance(eyes);
  const targetWidth=Math.round(width*scale),targetHeight=Math.round(height*targetWidth/width);
  const scaleX=targetWidth/width,scaleY=targetHeight/height;
  const left=Math.round((reference[0]+reference[2])/2-(eyes[0]+eyes[2])/2*scaleX);
  const top=Math.round((reference[1]+reference[3])/2-(eyes[1]+eyes[3])/2*scaleY);
  if(left<0||top<0||left+targetWidth>512||top+targetHeight>512)throw new Error('Costume would clip: '+id);
  return {left,top,width:targetWidth,height:targetHeight,scaleX,scaleY,referenceEyes:reference,sourceEyes:eyes, ...(entry.faceWidth ? {sourceFaceWidth:entry.faceWidth,referenceFaceWidth:REFERENCE_FACE_WIDTHS[entry.hero]} : {})};
}


const SHIELD_BOUNDS = [[8,4,350,351],[400,0,320,350],[750,25,340,330],[1165,30,256,320],[8,365,352,340],[390,350,346,368],[750,382,330,322],[1130,360,304,344],[5,700,357,360],[377,710,346,350],[750,720,340,340]];

const clamp = (value, low, high) => Math.max(low, Math.min(high, value));
const imagePath = name => path.join(root, 'assets', `${name}${name === 'worlds' ? '.jpg' : name === 'costume-tickets' ? '.svg' : '.png'}`);
const webpPath = (destination, group, index) => path.join(destination, group, `${index}.webp`);
const sha256 = data => createHash('sha256').update(data).digest('hex');

async function sourceInventory() {
  return Promise.all(ASSET_INPUTS.map(async name => {
    const file = imagePath(name), raw = await fs.readFile(file);
    // SVG is source text. Git checkout line endings must not invalidate the WebP cache.
    const data = file.endsWith('.svg') ? Buffer.from(raw.toString('utf8').replace(/\r\n/g, '\n')) : raw;
    return { file: path.basename(file), bytes: data.length, sha256: sha256(data) };
  }));
}

function cacheFilePath(directory, file) {
  const rootPath = path.resolve(directory), candidate = path.resolve(rootPath, file);
  return candidate.startsWith(`${rootPath}${path.sep}`) ? candidate : null;
}

async function readCachedReport(directory, fingerprint) {
  try {
    const manifest = JSON.parse(await fs.readFile(path.join(directory, 'manifest.json'), 'utf8'));
    if (manifest.version !== CACHE_VERSION || manifest.sourceHash !== fingerprint.sourceHash || manifest.processorHash !== fingerprint.processorHash) return null;
    const files = manifest.report?.output?.files;
    if (!Array.isArray(files) || files.length !== OUTPUT_COUNT) return null;
    for (const file of files) {
      const destination = cacheFilePath(directory, file.file);
      if (!destination || !Number.isInteger(file.bytes) || typeof file.sha256 !== 'string') return null;
      const data = await fs.readFile(destination);
      if (data.length !== file.bytes || sha256(data) !== file.sha256) return null;
    }
    return manifest.report;
  } catch {
    return null;
  }
}

async function writeReport(report) {
  const reportDirectory = path.join(root, 'artifacts');
  await fs.mkdir(reportDirectory, { recursive: true });
  await fs.writeFile(path.join(reportDirectory, 'asset-report.json'), `${JSON.stringify(report, null, 2)}\n`);
}

function cropPixels(data, sourceWidth, left, top, width, height) {
  const output = Buffer.alloc(width * height * 4);
  for (let y = 0; y < height; y++) {
    const from = ((top + y) * sourceWidth + left) * 4;
    data.copy(output, y * width * 4, from, from + width * 4);
  }
  return output;
}

function chromaKey(data, width, height) {
  const keyed = new Uint8Array(width * height);
  for (let pixel = 0, offset = 0; pixel < keyed.length; pixel++, offset += 4) {
    const red = data[offset], green = data[offset + 1], blue = data[offset + 2];
    if (green > 150 && green > red * 1.7 && green > blue * 1.65) {
      keyed[pixel] = 1;
      const alpha = clamp((Math.max(red, blue) - 45) / 80, 0, 1);
      data[offset + 3] = Math.round(alpha * 255);
      data[offset + 1] = Math.min(green, Math.max(red, blue) * 1.12);
    }
  }
  for (let y = 1; y < height - 1; y++) for (let x = 1; x < width - 1; x++) {
    const pixel = y * width + x, offset = pixel * 4;
    if (!keyed[pixel] && (keyed[pixel - 1] || keyed[pixel + 1] || keyed[pixel - width] || keyed[pixel + width])) {
      const strongest = Math.max(data[offset], data[offset + 2]);
      const spill = data[offset + 1] - strongest;
      if (spill > 12) {
        data[offset + 1] = strongest + 5;
        data[offset + 3] = Math.round(data[offset + 3] * (1 - clamp((spill - 12) / 230, 0, .8)));
      }
    }
  }
  return data;
}

function alphaBounds(data, width, height) {
  let left = width, top = height, right = -1, bottom = -1;
  for (let pixel = 0, offset = 3; pixel < width * height; pixel++, offset += 4) if (data[offset] > 30) {
    const x = pixel % width, y = Math.floor(pixel / width);
    left = Math.min(left, x); top = Math.min(top, y); right = Math.max(right, x); bottom = Math.max(bottom, y);
  }
  return right < left ? { left: 0, top: 0, width: width, height: height } : { left, top, width: right - left + 1, height: bottom - top + 1 };
}

async function resizeRaw(data, width, height, targetWidth, targetHeight) {
  const sharp = await getSharp();
  return sharp(data, { raw: { width, height, channels: 4 } })
    .resize(targetWidth, targetHeight, { fit: 'fill', kernel: sharp.kernel.lanczos3 })
    .raw().toBuffer();
}

async function containRaw(data, width, height, targetWidth, targetHeight) {
  const scale = Math.min(targetWidth / width, targetHeight / height);
  const resizedWidth = Math.max(1, Math.round(width * scale)), resizedHeight = Math.max(1, Math.round(height * scale));
  const resized = await resizeRaw(data, width, height, resizedWidth, resizedHeight);
  const output = Buffer.alloc(targetWidth * targetHeight * 4);
  const left = Math.floor((targetWidth - resizedWidth) / 2), top = Math.floor((targetHeight - resizedHeight) / 2);
  for (let y = 0; y < resizedHeight; y++) resized.copy(output, ((top + y) * targetWidth + left) * 4, y * resizedWidth * 4, (y + 1) * resizedWidth * 4);
  return output;
}

function removeRelicEdgeFragments(pixels, width, height) {
  // A neighboring atlas item can leak into a crop. Remove only small components
  // touching its edges; retain the main silhouette and detached interior sparkles.
  const seen = new Uint8Array(width * height);
  for (let seed = 0; seed < seen.length; seed++) {
    const x = seed % width, y = Math.floor(seed / width);
    if ((x !== 0 && y !== 0 && x !== width - 1 && y !== height - 1) || seen[seed] || pixels[seed * 4 + 3] <= 30) continue;
    const component = [seed]; seen[seed] = 1;
    for (let next = 0; next < component.length; next++) {
      const pixel = component[next], px = pixel % width, py = Math.floor(pixel / width);
      for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
        const nx = px + dx, ny = py + dy, neighbor = ny * width + nx;
        if (nx < 0 || ny < 0 || nx >= width || ny >= height || seen[neighbor] || pixels[neighbor * 4 + 3] <= 30) continue;
        seen[neighbor] = 1; component.push(neighbor);
      }
    }
    if (component.length < width * height * .01) for (const pixel of component) pixels[pixel * 4 + 3] = 0;
  }
}

async function relicPixels(pixels, width, height, size, removeMatte = false) {
  if (removeMatte) {
    // Only these legacy atlases have a baked-in navy matte. Sample their corners
    // and key matching blue pixels, including the holes inside rings and handles.
    const corners = [0, width - 1, (height - 1) * width, width * height - 1];
    const background = [0, 1, 2].map(channel => corners.map(pixel => pixels[pixel * 4 + channel]).sort((a, b) => a - b)[1]);
    for (let offset = 0; offset < pixels.length; offset += 4) {
      const [red, green, blue] = pixels.subarray(offset, offset + 3);
      if (blue <= red || blue <= green) continue;
      const difference = Math.max(Math.abs(red - background[0]), Math.abs(green - background[1]), Math.abs(blue - background[2]));
      pixels[offset + 3] = Math.round(pixels[offset + 3] * clamp((difference - 14) / 24, 0, 1));
    }
  }
  removeRelicEdgeFragments(pixels, width, height);
  // Center the visible artwork, not its uneven atlas cell, and retain aspect ratio.
  const box = alphaBounds(pixels, width, height);
  const cropped = cropPixels(pixels, width, box.left, box.top, box.width, box.height);
  const padding = Math.round(size / 32), innerSize = size - padding * 2;
  const contained = await containRaw(cropped, box.width, box.height, innerSize, innerSize);
  const sharp = await getSharp();
  return sharp(contained, { raw: { width: innerSize, height: innerSize, channels: 4 } })
    .extend({ top: padding, bottom: padding, left: padding, right: padding, background: '#00000000' }).raw().toBuffer();
}

async function writeRaw(destination, data, width, height, options, outputs) {
  const sharp = await getSharp();
  await fs.mkdir(path.dirname(destination), { recursive: true });
  await sharp(data, { raw: { width, height, channels: 4 } }).webp(options).toFile(destination);
  const output = await fs.readFile(destination);
  outputs.push({ file: path.relative(path.dirname(path.dirname(destination)), destination).replaceAll('\\', '/'), bytes: output.length, width, height, sha256: sha256(output) });
}

function cellGeometry(kind, index, sourceWidth, sourceHeight, columns) {
  const nominalWidth = sourceWidth * (kind === 'secrets' && index === 0 ? .52 : kind === 'secrets' && index === 1 ? .46 : 1 / columns);
  const left = Math.floor(kind === 'secrets' && index === 1 ? sourceWidth * .54 : (index % columns) * nominalWidth);
  const topFraction = kind === 'tides' ? (index < 2 ? 0 : .53) : kind === 'companions' && index === 3 ? .54 : kind === 'companions' && index === 2 ? .51 : Math.floor(index / columns) / columns;
  const bottomFraction = kind === 'tides' ? (index < 2 ? .53 : 1) : kind === 'companions' && index === 1 ? .535 : Math.floor(index / columns + 1) / columns;
  return {
    left,
    top: Math.floor(topFraction * sourceHeight),
    width: Math.min(sourceWidth - left, Math.floor(nominalWidth)),
    height: Math.min(sourceHeight - Math.floor(topFraction * sourceHeight), Math.floor((bottomFraction - topFraction) * sourceHeight))
  };
}

async function readRaw(name) {
  const sharp = await getSharp();
  const input = imagePath(name);
  const { data, info } = await sharp(input).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  return { input, data, width: info.width, height: info.height };
}

async function processSpriteSheet(name, destination, outputs) {
  const source = await readRaw(name);
  const standalone = name === 'astea' || EVENT_ASSETS.includes(name);
  const columns = standalone ? 1 : name === 'relics' ? 4 : 2;
  for (let index = 0; index < columns * columns; index++) {
    const area = cellGeometry(name, index, source.width, source.height, columns);
    let pixels = cropPixels(source.data, source.width, area.left, area.top, area.width, area.height);
    if (!KEEP_SOURCE_ALPHA.has(name)) pixels = chromaKey(pixels, area.width, area.height);
    let output, size;
    if (CHARACTER_KINDS.has(name)) {
      const box = alphaBounds(pixels, area.width, area.height);
      const cropped = cropPixels(pixels, area.width, box.left, box.top, box.width, box.height);
      const targetFace = name === 'secrets' && index === 0 ? 73 : 100;
      const scale = name === 'secrets' && index === 3 ? 470 / Math.max(box.width, box.height) : Math.min(targetFace / (source.width * FACE_WIDTHS[name][index]), 470 / Math.max(box.width, box.height));
      const resizedWidth = Math.max(1, Math.round(box.width * scale)), resizedHeight = Math.max(1, Math.round(box.height * scale));
      const resized = await resizeRaw(cropped, box.width, box.height, resizedWidth, resizedHeight);
      output = Buffer.alloc(512 * 512 * 4);
      const left = Math.floor((512 - resizedWidth) / 2), top = Math.floor((512 - resizedHeight) / 2);
      for (let y = 0; y < resizedHeight; y++) resized.copy(output, ((top + y) * 512 + left) * 4, y * resizedWidth * 4, (y + 1) * resizedWidth * 4);
      size = 512;
    } else if (name === 'relics') {
      output = await relicPixels(pixels, area.width, area.height, 384);
      size = 384;
    } else if (standalone) {
      output = await containRaw(pixels, area.width, area.height, 384, 384);
      size = 384;
    } else {
      output = await resizeRaw(pixels, area.width, area.height, 384, 384);
      size = 384;
    }
    await writeRaw(webpPath(destination, name, index), output, size, size, ART_WEBP, outputs);
  }
}

async function processCostumes(destination, outputs) {
  const sharp = await getSharp();
  for (let index=0; index<COSTUMES.length; index++) {
    const source=await sharp(imagePath(`costumes/${COSTUMES[index].id}`)).ensureAlpha().raw().toBuffer({resolveWithObject:true});
    const layout=costumeLayout(source.info.width,source.info.height,COSTUMES[index].id);
    const resized=await sharp(source.data,{raw:{width:source.info.width,height:source.info.height,channels:4}}).resize({width:layout.width,kernel:sharp.kernel.lanczos3}).png().toBuffer();
    const pixels=await sharp({create:{width:512,height:512,channels:4,background:'#00000000'}}).composite([{input:resized,left:layout.left,top:layout.top}]).raw().toBuffer();
    await writeRaw(webpPath(destination,'costumes',index),pixels,512,512,ART_WEBP,outputs);
    outputs.at(-1).registration=layout;
  }
  const fairy=await sharp(imagePath('dark-fairy')).ensureAlpha().raw().toBuffer({resolveWithObject:true});
  if(fairy.info.width!==512||fairy.info.height!==512)throw new Error('Dark fairy size mismatch');
  await writeRaw(path.join(destination,'companions','dark-fairy.webp'),fairy.data,512,512,ART_WEBP,outputs);
}

async function processWorldAtlas(name, columns, destination, outputs) {
  const sharp = await getSharp();
  const input = imagePath(name), metadata = await sharp(input).metadata();
  for (let index = 0; index < columns; index++) {
    const left = Math.floor(index * metadata.width / columns), right = Math.floor((index + 1) * metadata.width / columns);
    const output = webpPath(destination, name, index);
    await fs.mkdir(path.dirname(output), { recursive: true });
    await sharp(input).extract({ left, top: 0, width: right - left, height: metadata.height }).resize(450, 1200, { fit: 'fill' }).webp(WORLD_WEBP).toFile(output);
    const data = await fs.readFile(output); outputs.push({ file: `${name}/${index}.webp`, bytes: data.length, width: 450, height: 1200, sha256: sha256(data) });
  }
}

async function processTideRelics(destination, outputs) {
  const source = await readRaw('tide-relics');
  for (let index = 0; index < 6; index++) {
    const width = Math.floor(source.width / 3), height = Math.floor(source.height / 2);
    const pixels = cropPixels(source.data, source.width, index % 3 * width, Math.floor(index / 3) * height, width, height);
    await writeRaw(webpPath(destination, 'tide-relics', index), await relicPixels(pixels, width, height, 384), 384, 384, ART_WEBP, outputs);
  }
}

async function processShieldRelics(destination, outputs) {
  const source = await readRaw('shield-relics');
  for (let index = 0; index < SHIELD_BOUNDS.length; index++) {
    const [x, y, width, height] = SHIELD_BOUNDS[index];
    const left = Math.floor(x / 1448 * source.width), top = Math.floor(y / 1086 * source.height);
    const cropWidth = Math.floor(width / 1448 * source.width), cropHeight = Math.floor(height / 1086 * source.height);
    const pixels = cropPixels(source.data, source.width, left, top, cropWidth, cropHeight);
    const output = await relicPixels(pixels, cropWidth, cropHeight, 192, true);
    await writeRaw(webpPath(destination, 'shield-relics', index), output, 192, 192, ART_WEBP, outputs);
  }
}

async function processSmallRelics(name, columns, rows, destination, outputs, boxes = null) {
  const source = await readRaw(name);
  for (let index = 0; index < columns * rows; index++) {
    const box = boxes?.[index] || [index % columns / columns, Math.floor(index / columns) / rows, 1 / columns, 1 / rows];
    const left = Math.floor(box[0] * source.width), top = Math.floor(box[1] * source.height);
    const width = Math.floor(box[2] * source.width), height = Math.floor(box[3] * source.height);
    const pixels = cropPixels(source.data, source.width, left, top, width, height);
    const isRelic = ['celestial-relics', 'balance-relics', 'astral-relics'].includes(name);
    const sharp=await getSharp();
    const resized=isRelic ? await relicPixels(pixels,width,height,192,name!=='astral-relics')
      : await sharp(pixels,{raw:{width,height,channels:4}}).resize(192,192,{fit:'contain',background:'#142036'}).raw().toBuffer();
    await writeRaw(webpPath(destination, name, index), resized, 192, 192, ART_WEBP, outputs);
  }
}

async function processEffect(name, destination, outputs) {
  const sharp=await getSharp();
  const pixels=await sharp(imagePath(name)).resize(512,512,{fit:'contain',background:{r:0,g:0,b:0,alpha:0}}).ensureAlpha().raw().toBuffer();
  await writeRaw(webpPath(destination,name,0),pixels,512,512,ART_WEBP,outputs);
}

// GPT effect sheets (2x2 on pure black, drawn with additive blending): no keying, no alpha.
// Black ground to transparency. Premultiplied, the result is the painted colour again, so
// drawing it with 'lighter' looks the same as the original on black.
function clearBlack(pixels) {
  for (let i = 0; i < pixels.length; i += 4) {
    const peak = Math.max(pixels[i], pixels[i + 1], pixels[i + 2]), alpha = peak <= 8 ? 0 : Math.min(255, Math.round((peak - 8) * 255 / 247));
    for (let k = 0; k < 3; k++) pixels[i + k] = alpha ? Math.min(255, Math.round(pixels[i + k] * 255 / peak)) : 0;
    pixels[i + 3] = alpha;
  }
  return pixels;
}

async function processFxSheet(name, destination, outputs, clear = false) {
  const sharp = await getSharp();
  const input = imagePath(name), meta = await sharp(input).metadata(), half = Math.floor(meta.width / 2);
  for (let index = 0; index < 4; index++) {
    const pixels = await sharp(input).extract({ left: (index % 2) * half, top: Math.floor(index / 2) * half, width: half, height: half }).resize(512, 512).ensureAlpha().raw().toBuffer();
    await writeRaw(webpPath(destination, name, index), clear ? clearBlack(pixels) : pixels, 512, 512, ART_WEBP, outputs);
  }
}

async function qualityProbe() {
  const sharp = await getSharp();
  const probes = [];
  for (const name of ['heroes', 'worlds']) {
    const input = imagePath(name), sourceBytes = (await fs.stat(input)).size;
    const qualities = [];
    for (const quality of [72, 80, 88, 94]) qualities.push({ quality, bytes: (await sharp(input).webp({ quality, alphaQuality: 100, effort: 6 }).toBuffer()).length });
    probes.push({ source: path.basename(input), sourceBytes, qualities });
  }
  return probes;
}

// Every sheet is cut on its own, so the sheets are spread over a few worker threads. The list of
// outputs keeps the order below, whichever sheet happens to finish first.
const STEPS = [
  ...['heroes', 'bosses', 'enemies', 'companions', 'secrets', 'sentinels', 'relics', 'tides', 'bloom-fx', 'astea', ...EVENT_ASSETS].map(name => ['sprite', name]),
  ['costumes'], ['world', 'worlds', 4], ['world', 'tide-worlds', 2], ['world', 'celestial-world', 1], ...EVENT_ASSETS.map(name => ['world', `${name}-world`, 1]),
  ['tideRelics'], ['shieldRelics'],
  ['small', 'celestial-relics', 2, 2, [[0,0,.5,.455],[.5,0,.5,.455],[.008,.455,.484,.484],[.5,.455,.5,.545]]],
  ['small', 'balance-relics', 3, 2, Array.from({length:6}, (_,index) => [index%3/3,index<3?0:.485,1/3,index<3?.485:.515])],
  ['small', 'shop-items', 3, 1], ['small', 'costume-tickets', 2, 2], ['small', 'astral-relics', 3, 2],
  ['effect', 'holy-flame'], ['effect', 'wardrobe-veil'],
  ...FX_SHEETS.map(name => ['fx', name, false]), ...CLEAR_FX_SHEETS.map(name => ['fx', name, true])
];
async function runStep([kind, name, ...rest], directory) {
  const outputs = [];
  if (kind === 'sprite') await processSpriteSheet(name, directory, outputs);
  else if (kind === 'costumes') await processCostumes(directory, outputs);
  else if (kind === 'world') await processWorldAtlas(name, rest[0], directory, outputs);
  else if (kind === 'tideRelics') await processTideRelics(directory, outputs);
  else if (kind === 'shieldRelics') await processShieldRelics(directory, outputs);
  else if (kind === 'small') await processSmallRelics(name, rest[0], rest[1], directory, outputs, rest[2] || null);
  else if (kind === 'effect') await processEffect(name, directory, outputs);
  else if (kind === 'fx') await processFxSheet(name, directory, outputs, rest[0]);
  else throw new Error(`Unknown asset step: ${kind}`);
  return outputs;
}
const inWorker = (index, directory) => new Promise((resolve, reject) => {
  const worker = new Worker(new URL(import.meta.url), { workerData: { assetStep: index, directory } }); let outputs;
  worker.once('message', value => { outputs = value; }); worker.once('error', reject);
  worker.once('exit', code => code || !outputs ? reject(new Error(`Asset step ${STEPS[index].slice(0, 2).join(' ')} stopped (${code})`)) : resolve(outputs));
});
// Every thread has ended when this returns or throws, so nothing still writes into the folder.
async function runSteps(directory) {
  const results = [], queue = STEPS.map((_, index) => index), threads = Math.max(1, Math.min(6, availableParallelism() - 2));
  const lanes = await Promise.allSettled(Array.from({ length: threads }, async () => {
    while (queue.length) { const index = queue.shift(); try { results[index] = await inWorker(index, directory); } catch (error) { queue.length = 0; throw error; } }
  }));
  const failed = lanes.find(lane => lane.status === 'rejected'); if (failed) throw failed.reason;
  return results.flat();
}

export async function prepareAssets({ outputDirectory = GENERATED_ASSETS, writeReport: shouldWriteReport = false, requireCache = false } = {}) {
  const cacheDirectory = path.resolve(outputDirectory);
  if (!cacheDirectory.startsWith(`${root}${path.sep}`)) throw new Error(`Asset cache must stay inside shooter/: ${cacheDirectory}`);
  const source = await sourceInventory();
  const processorSource = (await fs.readFile(scriptPath, 'utf8')).replace(/\r\n/g, '\n');
  const fingerprint = { sourceHash: sha256(JSON.stringify(source)), processorHash: sha256(processorSource) };
  const cached = await readCachedReport(cacheDirectory, fingerprint);
  if (cached) {
    const report = { ...cached, cache: { hit: true, directory: path.relative(root, cacheDirectory).replaceAll('\\', '/') } };
    if (shouldWriteReport) await writeReport(report);
    return report;
  }
  if (requireCache) throw new Error('Committed WebP cache is missing or stale; run npm run build --prefix shooter and commit generated-assets');
  await fs.rm(cacheDirectory, { recursive: true, force: true });
  const outputs = await runSteps(cacheDirectory);
  const sourceBytes = source.reduce((total, item) => total + item.bytes, 0), outputBytes = outputs.reduce((total, item) => total + item.bytes, 0);
  const report = {
    source: { fileCount: source.length, bytes: sourceBytes, files: source },
    output: { fileCount: outputs.length, bytes: outputBytes, format: 'webp', files: outputs },
    reduction: { bytes: sourceBytes - outputBytes, percent: Number(((1 - outputBytes / sourceBytes) * 100).toFixed(2)) },
    qualityProbes: await qualityProbe()
  };
  await fs.writeFile(path.join(cacheDirectory, 'manifest.json'), `${JSON.stringify({ version: CACHE_VERSION, ...fingerprint, report }, null, 2)}\n`);
  const result = { ...report, cache: { hit: false, directory: path.relative(root, cacheDirectory).replaceAll('\\', '/') } };
  if (shouldWriteReport) await writeReport(result);
  return result;
}

if (!isMainThread && workerData?.assetStep !== undefined) parentPort.postMessage(await runStep(STEPS[workerData.assetStep], workerData.directory));
else if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const report = await prepareAssets({ writeReport: true });
  console.log(JSON.stringify({ sourceBytes: report.source.bytes, outputBytes: report.output.bytes, reductionPercent: report.reduction.percent, files: report.output.fileCount, cacheHit: report.cache.hit }, null, 2));
}
