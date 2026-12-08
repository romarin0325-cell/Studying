import fs from 'node:fs/promises';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {fileURLToPath, pathToFileURL} from 'node:url';
import sharp from 'sharp';
import {HEROES, ASSET_PATHS} from '../../src/content.js';
import {EXPANSION_IDS} from '../../src/expansion-companions.js';
import {assetFile} from '../local-inputs.mjs';
import {loadImagePack} from '../image-pack.mjs';

// The UI is the reviewed offline comparison workbench. This builder deliberately
// supplies a new payload from the expansion game's current roster and asset
// manifest, so the viewer cannot silently fall back to the retired 46-character
// cast list.
const here = path.dirname(fileURLToPath(import.meta.url));
const game = path.resolve(here, '../..');
const repo = path.resolve(game, '..');
const templatePath = path.join(game, 'docs/art/turnaround-20261120/cast-comparison.html.in');
const defaultOutput = path.join(here, 'StarGardenExpansionSDComparison.html');
const CANONICAL = 512;
const ALPHA_THRESHOLD = 32;
const VIEW_NAMES = ['down', 'up', 'left', 'right'];
const expansionIds = new Set(EXPANSION_IDS);

sharp.cache(false);

const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');
const dataUri = bytes => 'data:image/webp;base64,' + bytes.toString('base64');
const clamp = (n, lo, hi) => Math.max(lo, Math.min(hi, n));
const round = n => Math.round(n * 100) / 100;
const cleanPath = value => value.replace(/\\/g, '/').replace(/^\.\//, '');

function gitHead() {
  try {
    return execFileSync('git', ['rev-parse', 'HEAD'], {cwd: repo, encoding: 'utf8'}).trim();
  } catch {
    return 'working-tree';
  }
}

function replaceOnce(source, from, to, label) {
  if (!source.includes(from)) throw new Error(`Comparison template changed; missing ${label}.`);
  return source.replace(from, to);
}

async function decoded(bytes) {
  const metadata = await sharp(bytes).metadata();
  const raw = await sharp(bytes).ensureAlpha().raw().toBuffer({resolveWithObject: true});
  return {bytes, metadata, data: raw.data, info: raw.info};
}

function pixelAlpha(image, x, y) {
  const i = (y * image.info.width + x) * 4;
  return image.data[i + 3];
}

function scanView(image, direction) {
  const cellWidth = image.info.width / 2;
  const cellHeight = image.info.height / 2;
  if (!Number.isInteger(cellWidth) || !Number.isInteger(cellHeight) || cellWidth !== cellHeight) {
    throw new Error(`Directional atlas must be a 2×2 square atlas: ${image.metadata.width}×${image.metadata.height}`);
  }
  const ox = (direction % 2) * cellWidth;
  const oy = Math.floor(direction / 2) * cellHeight;
  let x0 = cellWidth, y0 = cellHeight, x1 = -1, y1 = -1, count = 0;
  for (let y = 0; y < cellHeight; y++) for (let x = 0; x < cellWidth; x++) {
    if (pixelAlpha(image, ox + x, oy + y) < ALPHA_THRESHOLD) continue;
    count++;
    x0 = Math.min(x0, x); y0 = Math.min(y0, y);
    x1 = Math.max(x1, x); y1 = Math.max(y1, y);
  }
  if (!count) throw new Error(`Empty directional cell ${VIEW_NAMES[direction]}.`);
  const sx = CANONICAL / cellWidth, sy = CANONICAL / cellHeight;
  const box = [Math.round(x0 * sx), Math.round(y0 * sy), Math.round(x1 * sx), Math.round(y1 * sy)];
  const bodyHeight = Math.max(1, box[3] - box[1]);
  const headCut = y0 + (y1 - y0) * 0.48;
  let hx0 = cellWidth, hy0 = cellHeight, hx1 = -1, hy1 = -1, headCount = 0;
  for (let y = 0; y < cellHeight; y++) {
    if (y > headCut) continue;
    for (let x = 0; x < cellWidth; x++) {
      if (pixelAlpha(image, ox + x, oy + y) < ALPHA_THRESHOLD) continue;
      headCount++;
      hx0 = Math.min(hx0, x); hy0 = Math.min(hy0, y);
      hx1 = Math.max(hx1, x); hy1 = Math.max(hy1, y);
    }
  }
  if (!headCount) { hx0 = x0; hy0 = y0; hx1 = x1; hy1 = y0 + (y1 - y0) * 0.48; }
  const headBox = [Math.round(hx0 * sx), Math.round(hy0 * sy), Math.round(hx1 * sx), Math.round(hy1 * sy)];
  const headWidth = Math.max(32, headBox[2] - headBox[0]);
  const crownY = clamp(headBox[1], 0, 480);
  const chinY = clamp(Math.round(box[1] + bodyHeight * 0.48), crownY + 16, 479);
  const headX = clamp(round((headBox[0] + headBox[2]) / 2), 0, 512);
  const headHeight = Math.max(28, chinY - crownY);
  const skull = [headX, round(crownY + headHeight / 2), headWidth, headHeight, 0];
  const faceWidth = Math.max(26, Math.round(headWidth * 0.68));
  const faceTop = round(crownY + headHeight * 0.18);
  const faceBottom = clamp(round(crownY + headHeight * 0.93), faceTop + 16, 480);
  const faceBox = [
    clamp(round(headX - faceWidth / 2), 0, 512), faceTop,
    clamp(round(headX + faceWidth / 2), 0, 512), faceBottom,
  ];
  const eye = [headX, round(crownY + headHeight * 0.52)];
  const sole = [256, 480];
  const coreView = {
    crown: [headX, crownY],
    chin: [headX, chinY],
    span: [clamp(round(headX - headWidth / 2), 0, 511), clamp(round(headX + headWidth / 2), 1, 512)],
    tip: null,
    kind: 'none',
    u: [6, 6],
  };
  return {
    bounds: box,
    foot: box[3],
    measure: {
      skull,
      chin: [headX, chinY],
      sole,
      eyes: [],
      crownY,
      shoulders: null,
      hips: null,
      anatomicalHeight: round(480 - crownY),
      belowChin: round(480 - chinY),
      skullUncertainty: 8,
      heightUncertainty: Math.max(8, round(bodyHeight * 0.05)),
    },
    optics: {box: faceBox, eye, u: 8, note: '현재 알파 외곽의 상단 머리 후보에서 계산한 비교용 얼굴창입니다.'},
    core: coreView,
  };
}

function normalizedRecord(scans, sourceHash) {
  return {
    source: '자동 알파 측정 · 현재 게임 배포본',
    views: scans.map(s => s.measure),
    heightClass: null,
    heightClassSource: 'src/content.js',
    targetBelowChin: null,
    bodyFrame: null,
    note: '자동 알파 기준: 상단 48%를 머리 후보로 계산했습니다. 머리·얼굴·비율은 같은 발선에서 그림을 함께 보고 최종 판정하세요.',
    sourceHash,
  };
}

function actorRecord(hero, sourceBytes, sourceImage, gameBytes, gameImage, manifest, commit) {
  const sourcePath = ASSET_PATHS[hero.art.atlas];
  const imageEntry = manifest.images.find(image => image.source === sourcePath);
  if (!imageEntry) throw new Error(`Asset manifest entry missing: ${sourcePath}`);
  const outputPath = imageEntry.output?.path || sourcePath;
  const sourceHash = sha256(sourceBytes), gameHash = sha256(gameBytes);
  const sourceScans = VIEW_NAMES.map((_, direction) => scanView(sourceImage, direction));
  const gameScans = VIEW_NAMES.map((_, direction) => scanView(gameImage, direction));
  const coreViews = gameScans.map(view => view.core);
  const sourcePathForViewer = 'defense_expansion/' + cleanPath(sourcePath);
  const gamePathForViewer = 'defense_expansion/' + cleanPath(outputPath);
  return {
    id: hero.id,
    name: hero.name,
    kind: 'hero',
    parent: null,
    rarity: hero.rarity,
    hidden: Boolean(hero.hidden),
    expansion: expansionIds.has(hero.id),
    heightGroup: hero.heightGroup || 'unknown',
    atlasKey: hero.art.atlas,
    foot: hero.art.foot ?? 0.9375,
    renderScale: hero.art.scale ?? 1,
    portrait: hero.art.portrait || null,
    sourcePath: sourcePathForViewer,
    sourceHash,
    sourceWidth: sourceImage.metadata.width,
    sourceBytes: sourceBytes.length,
    sourceData: dataUri(sourceBytes),
    gamePath: gamePathForViewer,
    gameHash,
    gameWidth: gameImage.metadata.width,
    gameBytes: gameBytes.length,
    gameData: dataUri(gameBytes),
    bounds: sourceScans.map(view => view.bounds),
    gameBounds: gameScans.map(view => view.bounds),
    measure: {...normalizedRecord(gameScans, sourceHash), heightClass: hero.heightGroup || 'unknown'},
    optics: {views: gameScans.map(view => view.optics), sourceHash},
    core: {
      sourceHash,
      views: coreViews,
      decision: 'review',
      side: '정면·후면·왼쪽·오른쪽 자동 기준선',
      note: '자동 기준선은 비교 시작점입니다. 장식·머리카락·얼굴 가림은 실제 그림을 보고 별도 판정하세요.',
      action: '같은 발선과 같은 배율에서 머리 본체, 얼굴, 장비의 일관성을 시각 확인합니다.',
    },
    sourceCommit: commit,
  };
}

function customizeTemplate(template) {
  let output = template.replaceAll('SD 캐릭터 비교실', '확장판 SD 캐릭터 비교실');
  output = replaceOnce(
    output,
    '<label class="tick"><input type="checkbox" id="guide"> 두개부·발선</label>',
    '<label class="tick"><input type="checkbox" id="guide"> 머리 기준선·발선</label><label class="tick"><input type="checkbox" id="alignFeet" checked> 발선 정렬</label>',
    '발선 정렬 toggle',
  );
  output = replaceOnce(output, "quality:'game',guide:false,rosterView", "quality:'game',guide:false,alignFeet:true,rosterView", 'alignFeet state');
  output = replaceOnce(output, "pins:['siren','luna','cherry_prince'].filter", "pins:['ancient_soul','victoria','deep_lord'].filter", 'new companion default selection');
  output = replaceOnce(output, "who:'siren'", "who:'ancient_soul'", 'new companion review default');
  output = replaceOnce(output, "ref:'siren'", "ref:'ancient_soul'", 'new companion lineup default');
  output = replaceOnce(output, "const coreState={id:'phantom'", "const coreState={id:'ancient_soul'", 'new companion head default');
  output = replaceOnce(
    output,
    '<select id="lineDir" aria-label="한 줄 방향"></select><select id="lineRef"',
    '<select id="lineDir" aria-label="한 줄 방향"></select><label class="tick"><input id="lineFrontLock" type="checkbox"> 정면 키 순위 고정</label><button id="lineStep" class="btn small">회전 한 번</button><select id="lineRef"',
    'front-ranked lineup controls',
  );
  output = replaceOnce(output, '<option value="forms">변신만</option>', '<option value="forms">변신만</option><option value="expansion">확장 신규 16명</option>', 'expansion roster filter');
  output = replaceOnce(output, "state.filter==='forms'?a.kind==='form':v===state.filter", "state.filter==='forms'?a.kind==='form':state.filter==='expansion'?a.expansion===true:v===state.filter", 'expansion roster predicate');
  output = replaceOnce(output, "on('guide','change',()=>{state.guide=$('guide').checked;refreshImages();});", "on('guide','change',()=>{state.guide=$('guide').checked;refreshImages();});on('alignFeet','change',()=>{state.alignFeet=$('alignFeet').checked;refreshImages();});", 'alignFeet handler');
  output = replaceOnce(
    output,
    'ctx.drawImage(im,(d%2)*cell+w[0]*cell/512,Math.floor(d/2)*cell+w[1]*cell/512,w[2]*cell/512,w[3]*cell/512,0,0,c.width,c.height);',
    "const alignFoot=settings.alignFoot??state.alignFeet,rawFoot=alignFoot&&crop==='full'?(quality==='game'?a.gameBounds:a.bounds)?.[d]?.[3]:null,shift=Number.isFinite(rawFoot)?(480-rawFoot)/512*c.height:0;ctx.drawImage(im,(d%2)*cell+w[0]*cell/512,Math.floor(d/2)*cell+w[1]*cell/512,w[2]*cell/512,w[3]*cell/512,0,shift,c.width,c.height);",
    'sprite foot alignment',
  );
  output = replaceOnce(output, "fmt(v?.[3])])", "fmt(v? v[3]-v[1] : null)])", 'outer bounds height metric');
  output = replaceOnce(output, "case 'outerDelta':return bd?.[3];", "case 'outerDelta':return bd?bd[3]-bd[1]:null;", 'outer bounds ranking metric');
  output = replaceOnce(output, "const lineState={scope:'all',dir:0,order:'group',zoom:'96',ref:'ancient_soul',feature:'crown',height:340,size:96,lines:[]};", "const lineState={scope:'all',dir:0,order:'group',zoom:'96',ref:'ancient_soul',feature:'crown',height:340,size:96,frontLock:false,lines:[]};", 'front-ranked lineup state');
  const lineupPattern = /function lineupList\(\)\{[\s\S]*?return list;\s*\}/;
  if (!lineupPattern.test(output)) throw new Error('Comparison template changed; missing front-ranked lineup sorting.');
  output = output.replace(
    lineupPattern,
    "function lineupList(){const list=scoped(lineState.scope),d=lineState.dir;if(lineState.frontLock)list.sort((a,b)=>(measure(a,0).anatomicalHeight??Infinity)-(measure(b,0).anatomicalHeight??Infinity)||actors.indexOf(a)-actors.indexOf(b));else {if(lineState.order==='group')list.sort((a,b)=>groupRank[groupOf(a)]-groupRank[groupOf(b)]||(measure(a,d).anatomicalHeight??Infinity)-(measure(b,d).anatomicalHeight??Infinity));if(lineState.order==='height')list.sort((a,b)=>(measure(a,d).anatomicalHeight??Infinity)-(measure(b,d).anatomicalHeight??Infinity));if(lineState.order==='face')list.sort((a,b)=>(optics(a,d).height??Infinity)-(optics(b,d).height??Infinity));}return list;}"
  );
  output = replaceOnce(
    output,
    "$('lineHint').textContent=list.length+'종 · '+dirNames[lineState.dir]+' · 셀 '+size+'px · 민트색은 공통 발선, 금색은 선택한 기준선입니다. 아래 막대는 현재 줄 안에서 추정 키 차이를 확대한 값입니다. 누르면 해당 인물로 이동합니다.';",
    "$('lineHint').textContent=list.length+'종 · '+dirNames[lineState.dir]+' · 셀 '+size+'px · '+(lineState.frontLock?'정면 키 순위 고정 · ':'')+'민트색은 공통 발선, 금색은 선택한 기준선입니다. 회전 한 번으로 방향만 바꾸고 순위 위치는 유지할 수 있습니다. 아래 막대는 현재 줄 안에서 추정 키 차이를 확대한 값입니다. 누르면 해당 인물로 이동합니다.';",
    'front-ranked lineup hint',
  );
  output = replaceOnce(
    output,
    "p('보스 '+D.excludedBosses.length+'종은 보스 시트의 단일 프레임을 사용합니다. 네 방향 동료 비교 범위는 46종입니다.');",
    "p('확장판의 현재 게임 등록 동료 '+actors.length+'종을, 게임 배포본과 보관 원본으로 비교합니다. 네 방향은 정면·후면·왼쪽·오른쪽입니다. 신규 확장 동료는 전체판의 필터에서 따로 볼 수 있습니다.');",
    'current roster source note',
  );
  output = output.replace("$('releaseBranch').textContent=D.previousCommit?'측면 적용본':'main';", "$('releaseBranch').textContent=D.previousCommit?'측면 적용본':'확장판 현재 자산';");
  const lineHandlerPattern = /for\(const \[id,key\] of \[\['lineScope'[\s\S]*?\}\);\s*on\('lineRef'/;
  if (!lineHandlerPattern.test(output)) throw new Error('Comparison template changed; missing front-ranked lineup handlers.');
  output = output.replace(
    lineHandlerPattern,
    "for(const [id,key] of [['lineScope','scope'],['lineOrder','order'],['lineZoom','zoom'],['lineDir','dir']])on(id,'change',()=>{lineState[key]=key==='dir'?Number($(id).value):$(id).value;renderLineup();});on('lineFrontLock','change',()=>{lineState.frontLock=$('lineFrontLock').checked;renderLineup();});on('lineStep','click',()=>{lineState.dir=(lineState.dir+1)%4;$('lineDir').value=String(lineState.dir);renderLineup();});on('lineRef'"
  );
  output = output.replace("[['#561 당시',byId.get('ref_siren')],['10월 cast-v2',D.octSiren],['현재 NEW4',byId.get('siren')]]", "[['현재 보관 원본',byId.get('ref_siren')],['현재 게임 배포본',D.octSiren],['현재 기준',byId.get('siren')]]");
  output = output.replace('장식 포함 정면 / 후면 / 좌 / 우 높이(px). #561 시점 372 / 372 / 378 / 378, 10월판 393 / 394 / 340 / 340, 현행 NEW4 392 / 392 / 400 / 400. 실제 머리 크기는 별도로 판단합니다.', '네 방향은 같은 셀 좌표와 현재 게임 연결 자산을 사용합니다. 보관 원본과 게임 배포본의 압축 차이는 이미지 선택에서 전환해 확인할 수 있습니다.');
  output = output.replaceAll('defense/docs/art/expansion/GENERATION_LOG.json', 'defense_expansion/docs/EXPANSION_20261122.md');
  output = output.replaceAll('defense/docs/art/selected-cast-20261108/README.md', 'defense_expansion/src/expansion-companions.js');
  output = output.replaceAll('defense/docs/art/sd-pipeline/RUNBOOK.md', 'defense_expansion/docs/art/sd-pipeline/RUNBOOK.md');
  output = output.replaceAll('defense/src/data.js', 'defense_expansion/src/content.js');
  output = output.replaceAll('defense/src/new-companions.js', 'defense_expansion/src/expansion-companions.js');
  output = output.replaceAll('defense/scripts/art/sd-pipeline/init-brief.mjs', 'defense_expansion/scripts/art/build-expansion-comparison.mjs');
  output = output.replaceAll('defense/docs/art/time-magician-left-20261109/README.md', 'defense_expansion/scripts/art/build-expansion-comparison.mjs');
  output = output.replaceAll('defense/scripts/art/pack-phantom.mjs', 'defense_expansion/scripts/art/build-expansion-comparison.mjs');
  output = output.replaceAll('defense/docs/art/phantom-20261024/packing.json', 'defense_expansion/scripts/art/build-expansion-comparison.mjs');
  output = output.replaceAll('46종', '확장판 전체');
  output = output.replaceAll('#561', '확장판');
  output = output.replaceAll('세이렌으로 확인한 버전 차이', '보관 원본과 게임 배포본 차이');
  output = output.replaceAll('10월판', '보관 원본');
  output = output.replaceAll('현재 설치본', '게임 배포본');
  output = output.replaceAll('현행 A–G', '현재 자산 검수');
  output = output.replaceAll('A–G', '현재 자산 검수');
  output = output.replaceAll('루나 시트', '확장판 동료 시트');
  output = output.replaceAll('체리프린스', '확장판 동료');
  output = output.replaceAll('한 방향만 교체한 사례', '방향별 비교 사례');
  output = output.replace(
    /p\('2026년 11월 18일 로컬 비교판의 현재 세이렌 행은 .*?현재 설치본을 대조할 수 있습니다\.'\);/,
    "p('현재 확장판 게임 연결 자산의 보관 원본과 배포본을 같은 512px 셀에서 대조합니다.');",
  );
  output = output.replace(
    /p\('장식 포함 정면 \/ 후면 \/ 좌 \/ 우 높이\(px\)\. .*?실제 머리 크기는 별도로 판단합니다\.'\);/,
    "p('네 방향의 외곽 높이와 발선 차이는 선택한 이미지와 측정표에서 확인합니다. 머리 본체와 얼굴은 그림을 함께 보고 최종 판정하세요.');",
  );
  return output;
}

async function build(outputFile = defaultOutput, {check = false} = {}) {
  const [template, pack] = await Promise.all([
    fs.readFile(templatePath, 'utf8'),
    loadImagePack({includeDerived: false}),
  ]);
  const commit = gitHead();
  const actors = [];
  for (const hero of HEROES) {
    const sourcePath = ASSET_PATHS[hero.art.atlas];
    const sourceBytes = await fs.readFile(assetFile(sourcePath));
    const gameBytes = pack.read(sourcePath);
    actors.push(actorRecord(
      hero,
      sourceBytes,
      await decoded(sourceBytes),
      gameBytes,
      await decoded(gameBytes),
      pack.manifest,
      commit,
    ));
  }
  const siren = actors.find(actor => actor.id === 'siren') || actors[0];
  const reference = {
    id: 'ref_siren',
    name: siren.name + ' · 현재 보관 원본',
    kind: 'reference',
    version: '현재 원본',
    sourcePath: siren.sourcePath,
    sourceHash: siren.sourceHash,
    sourceWidth: siren.sourceWidth,
    sourceBytes: siren.sourceBytes,
    sourceData: siren.sourceData,
    sourceCommit: commit,
    bounds: siren.bounds,
    gameBounds: siren.gameBounds,
  };
  const deployedReference = {
    id: 'oct_siren',
    name: siren.name + ' · 현재 게임 배포본',
    kind: 'reference',
    version: '현재 배포본',
    sourcePath: siren.gamePath,
    sourceHash: siren.gameHash,
    sourceWidth: siren.gameWidth,
    sourceBytes: siren.gameBytes,
    sourceData: siren.gameData,
    sourceCommit: commit,
    bounds: siren.gameBounds,
    gameBounds: siren.gameBounds,
  };
  const payload = {
    commit,
    viewOrder: VIEW_NAMES,
    canonicalCell: CANONICAL,
    alphaThreshold: ALPHA_THRESHOLD,
    manifestPath: 'defense_expansion/docs/ASSET_OPTIMIZATION.json',
    builds: [
      'defense_expansion/dist/StarGardenExpansion.html',
      'defense_expansion/dist/StarGardenExpansionBright.html',
    ],
    actors,
    excludedBosses: [],
    references: [reference],
    octSiren: deployedReference,
    previousCommit: null,
  };
  let html = customizeTemplate(template);
  const tag = '<script id="payload" type="application/json">';
  const start = html.indexOf(tag), end = html.indexOf('</script>', start + tag.length);
  if (start < 0 || end <= start) throw new Error('Comparison template payload marker is missing.');
  const packed = JSON.stringify(payload).replace(/</g, '\\u003c');
  html = html.slice(0, start + tag.length) + packed + html.slice(end);
  if (check) {
    const existing = (await fs.readFile(outputFile, 'utf8')).replace(/\r\n/g, '\n');
    if (existing !== html.replace(/\r\n/g, '\n')) throw new Error(`${path.basename(outputFile)} is stale; rebuild the expansion comparison.`);
    console.log(`StarGardenExpansionSDComparison.html · ${actors.length} game companions · current asset payload verified`);
    return payload;
  }
  await fs.writeFile(outputFile, html);
  console.log(`StarGardenExpansionSDComparison.html · ${actors.length} game companions · ${EXPANSION_IDS.length} expansion companions · ${path.resolve(outputFile)}`);
  return payload;
}

const args = process.argv.slice(2);
const check = args.includes('--check');
const targetArg = args.find(arg => !arg.startsWith('--'));
const target = targetArg ? path.resolve(repo, targetArg) : defaultOutput;
await build(target, {check});

export {build};
