import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {build} from 'esbuild';
import {buildEvidence} from '../src/model.js';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),out=path.join(root,'dist','StarGardenFullRosterBalanceLab.html');
const check=process.argv.includes('--check'),evidence=buildEvidence();
const bundled=await build({entryPoints:[path.join(root,'src/app.js')],bundle:true,write:false,format:'iife',target:'es2020',minify:true,metafile:true});
for(const input of Object.keys(bundled.metafile.inputs)){
  const absolute=path.resolve(input),relative=path.relative(root,absolute);
  if(relative.startsWith('..'+path.sep)||path.isAbsolute(relative))throw new Error('External runtime input in independent test lab: '+input);
}
const [template,style]=await Promise.all([fs.readFile(path.join(root,'lab.html'),'utf8'),fs.readFile(path.join(root,'src/style.css'),'utf8')]);
const data=`window.__FULL_ROSTER_BALANCE__=${JSON.stringify(evidence).replace(/<\//g,'<\\/')};`;
let html=template.replace('/*__STYLE__*/',style).replace('/*__DATA__*/',data).replace('/*__SCRIPT__*/',bundled.outputFiles[0].text.replace(/<\/script/gi,'<\\/script'));
if(/\/\*__\w+__\*\//.test(html))throw new Error('Build token remains');
if(check){const current=await fs.readFile(out,'utf8');if(current.replace(/\r\n/g,'\n')!==html.replace(/\r\n/g,'\n'))throw new Error('Committed full-roster balance lab is stale');console.log('StarGardenFullRosterBalanceLab.html · verified');}
else{await fs.mkdir(path.dirname(out),{recursive:true});await fs.writeFile(out,html);console.log(`StarGardenFullRosterBalanceLab.html · ${(Buffer.byteLength(html)/1024).toFixed(1)} KiB · ${evidence.roster.total} heroes`);}
