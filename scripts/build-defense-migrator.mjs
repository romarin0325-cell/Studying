import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {build} from 'esbuild';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const editions={original:'defense',public:'defense_public',expansion:'defense_expansion'};
const modes=['normal','solo','unlocked','preview'];
const bundles=[];
for(const [edition,folder] of Object.entries(editions))for(const mode of modes){
  const result=await build({
    stdin:{contents:`import {parseProfile,SAVE_KEY} from './${folder}/src/profile.js';
import {resumeBattle} from './${folder}/src/battle.js';
import {serialize} from './${folder}/src/combat/engine.js';
export {SAVE_KEY};
export function convert(input){
  const notes={},profile=parseProfile(input,notes);
  if(!profile)throw new Error('지원하지 않는 형식이거나 손상된 저장입니다. 판본과 저장 칸을 확인하세요.');
  if(profile.active?.run){const run=resumeBattle(profile);if(!run)throw new Error('전투를 확인할 수 없습니다.');profile.active.run=serialize(run);}
  return {profile,runDropped:notes.runDropped===true};
}`,resolveDir:root,sourcefile:`${edition}-${mode}-adapter.js`},
    bundle:true,write:false,format:'iife',globalName:'GardenMigration',minify:true,target:['es2020'],charset:'utf8',
    define:{__GARDEN_SOLO__:String(mode==='solo'),__GARDEN_UNLOCKED__:String(mode==='unlocked'||mode==='preview'),__GARDEN_PREVIEW__:String(mode==='preview')},
  });
  bundles.push(`(()=>{${result.outputFiles[0].text}\nwindow.GARDEN_MIGRATORS[${JSON.stringify(edition+':'+mode)}]=GardenMigration;})();`);
}
const ui=await fs.readFile(path.join(root,'defense/tools/save-migrator.js'),'utf8');
const template=await fs.readFile(path.join(root,'defense/tools/save-migrator.html'),'utf8');
const js=('window.GARDEN_MIGRATORS={};\n'+bundles.join('\n')+'\n'+ui).replace(/<\/script/gi,'<\\/script');
const html=template.replace('/*__MIGRATOR__*/',()=>js);
const output=path.join(root,'defense/dist/StarGardenSaveMigrator.html');
if(process.argv.includes('--check')||process.env.CI==='true'){
  // Compare without line endings: a Windows checkout (core.autocrlf) holds the committed file with CRLF.
  const lf=text=>text.replace(/\r\n/g,'\n');
  if(lf(await fs.readFile(output,'utf8'))!==lf(html))throw new Error('마이그레이션 HTML을 다시 빌드하세요.');
}else await fs.writeFile(output,html);
console.log(`Save migrator: ${Buffer.byteLength(html).toLocaleString()} bytes (12 save variants, offline)`);
