// Builds the deterministic VFX harness (scripts/review/vfx-harness.js) into one offline HTML file.
// usage: node defense_expansion/scripts/review/build-vfx-harness.mjs <out.html>
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {build} from 'esbuild';
import {loadImagePack} from '../image-pack.mjs';
import {RUNTIME_ASSET_PATHS} from '../../src/asset-policy.js';

const here=path.dirname(fileURLToPath(import.meta.url));
const out=process.argv[2]||path.join(here,'../../test-results/vfx-harness.html');
const pack=await loadImagePack();
const assets={};
for(const [id,relative] of Object.entries(RUNTIME_ASSET_PATHS))assets[id]='data:image/webp;base64,'+pack.read(relative).toString('base64');
const js=await build({entryPoints:[path.join(here,'vfx-harness.js')],bundle:true,write:false,format:'iife',target:'es2020',minify:false});
const html=`<!doctype html><meta charset="utf-8"><title>vfx</title><body style="margin:0;background:#111"><canvas id="canvas" width="720" height="780"></canvas>
<script>window.__ASTRA_ASSETS__=${JSON.stringify(assets)};</script><script>${js.outputFiles[0].text.replace(/<\/script/gi,'<\\/script')}</script>`;
await fs.mkdir(path.dirname(out),{recursive:true});
await fs.writeFile(out,html);
console.log('wrote',out,(html.length/1e6).toFixed(1)+'MB');
