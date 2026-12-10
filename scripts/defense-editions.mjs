// Star Garden's three editions (defense/, defense_public/, defense_expansion/) each build and run on their own, so
// shared code is copied, not imported. This keeps the copies honest: scripts/defense-editions.json lists every
// file that must stay the same in the editions named for it. Text is compared after the edition's own folder name
// is read as `defense/` (a script that says `node defense_expansion/scripts/x.mjs` matches the original's
// `node defense/scripts/x.mjs`).
//
//   node scripts/defense-editions.mjs --check            fail when a listed file differs or is missing (CI, npm test)
//   node scripts/defense-editions.mjs --report           also list the files the editions keep different on purpose
//   node scripts/defense-editions.mjs --sync <edition> [file ...]
//                                                        copy listed files from <edition> to the other editions that
//                                                        share them (all listed files when none is named); review the diff
//   node scripts/defense-editions.mjs --update           rewrite the list from the tree: files identical in two or more
//                                                        editions are shared. Run it after deliberately sharing or
//                                                        splitting a file, and say why in the commit.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

export const EDITIONS=Object.freeze(['defense','defense_public','defense_expansion']);
const DIRECTORIES=['src','tests','scripts','tools'];
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const manifestPath=path.join(root,'scripts/defense-editions.json');

const read=(edition,file)=>{const p=path.join(root,edition,file);return fs.existsSync(p)?fs.readFileSync(p,'utf8').replace(/\r\n/g,'\n'):null;};
// The original's folder name is the common spelling.
const canonical=(edition,text)=>edition==='defense'?text:text.split(edition+'/').join('defense/');
const materialize=(from,to,text)=>from===to?text:text.split(from+'/').join(to+'/');

function walk(edition){
  const out=[];
  for(const directory of DIRECTORIES){
    const base=path.join(root,edition,directory);if(!fs.existsSync(base))continue;
    const stack=[base];
    while(stack.length){
      const dir=stack.pop();
      for(const entry of fs.readdirSync(dir,{withFileTypes:true})){
        const file=path.join(dir,entry.name);
        if(entry.isDirectory()){if(entry.name!=='node_modules')stack.push(file);}
        else if(/\.(?:m?js|css|html|json|md)$/.test(entry.name)&&fs.statSync(file).size<4e6)out.push(path.relative(path.join(root,edition),file).split(path.sep).join('/'));
      }
    }
  }
  return out;
}

export function loadManifest(){return JSON.parse(fs.readFileSync(manifestPath,'utf8'));}

// Every listed file, the editions it is shared by, and where it differs.
export function checkEditions(manifest=loadManifest()){
  const problems=[];
  for(const [file,editions] of Object.entries(manifest.files)){
    const texts=editions.map(edition=>[edition,read(edition,file)]);
    for(const [edition,text] of texts)if(text===null)problems.push({file,kind:'missing',editions:[edition]});
    const present=texts.filter(([,text])=>text!==null),first=present[0];
    if(!first)continue;
    const differ=present.filter(([edition,text])=>canonical(edition,text)!==canonical(first[0],first[1])).map(([edition])=>edition);
    if(differ.length)problems.push({file,kind:'differs',editions:[first[0],...differ]});
  }
  return problems;
}

function survey(){
  const byFile=new Map();
  for(const edition of EDITIONS)for(const file of walk(edition)){if(!byFile.has(file))byFile.set(file,[]);byFile.get(file).push(edition);}
  const shared={},different=[];
  for(const [file,editions] of [...byFile].sort(([a],[b])=>a.localeCompare(b))){
    if(editions.length<2)continue;
    const groups=new Map();
    for(const edition of editions){const key=canonical(edition,read(edition,file));if(!groups.has(key))groups.set(key,[]);groups.get(key).push(edition);}
    const largest=[...groups.values()].sort((a,b)=>b.length-a.length)[0];
    if(largest.length>=2)shared[file]=largest;
    if(groups.size>1)different.push({file,groups:[...groups.values()]});
  }
  return {shared,different};
}

const args=process.argv.slice(2),mode=args[0]||'--check';
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  if(mode==='--check'||mode==='--report'){
    const manifest=loadManifest(),problems=checkEditions(manifest);
    const count=Object.keys(manifest.files).length;
    if(mode==='--report'){
      const {shared,different}=survey();
      const unlisted=Object.keys(shared).filter(file=>!manifest.files[file]);
      console.log(`Shared and checked: ${count} files.`);
      if(unlisted.length)console.log(`Identical but not listed (run --update if they should stay together):\n  ${unlisted.join('\n  ')}`);
      console.log('Different between editions on purpose (port changes by hand; see each edition\'s AGENTS.md):');
      for(const {file,groups} of different)console.log(`  ${file}: ${groups.map(g=>g.join('+')).join(' | ')}`);
    }
    if(problems.length){
      console.error('Star Garden editions have drifted apart:');
      for(const p of problems)console.error(`  ${p.file}: ${p.kind==='missing'?'missing in '+p.editions[0]:'differs in '+p.editions.slice(1).join(', ')+' from '+p.editions[0]}`);
      console.error('Port the change to every edition (node scripts/defense-editions.mjs --sync <edition> <file>), or, if the editions should now differ, run --update and record the difference in the edition docs.');
      process.exit(1);
    }
    console.log(`Star Garden editions: ${count} shared files match.`);
  }else if(mode==='--sync'){
    const from=args[1];if(!EDITIONS.includes(from)){console.error('Use --sync <defense|defense_public|defense_expansion> [file ...]');process.exit(2);}
    const manifest=loadManifest(),only=args.slice(2);
    let written=0;
    for(const [file,editions] of Object.entries(manifest.files)){
      if(!editions.includes(from)||only.length&&!only.includes(file))continue;
      const source=read(from,file);if(source===null){console.error(`${from}/${file} does not exist`);process.exit(1);}
      for(const to of editions){
        if(to===from)continue;
        const text=materialize(from,to,source),target=path.join(root,to,file);
        if(read(to,file)===text)continue;
        fs.mkdirSync(path.dirname(target),{recursive:true});fs.writeFileSync(target,text);written++;console.log(`  ${to}/${file}`);
      }
    }
    console.log(`Copied ${written} file(s) from ${from}. Review the diff, then build and test each edition that changed.`);
  }else if(mode==='--update'){
    const before=fs.existsSync(manifestPath)?loadManifest().files:{},{shared}=survey();
    const added=Object.keys(shared).filter(f=>!before[f]),removed=Object.keys(before).filter(f=>!shared[f]);
    const about='Files each listed Star Garden edition keeps identical (after reading its folder name as defense/). Checked by node scripts/defense-editions.mjs --check; regenerate with --update.';
    const lines=Object.entries(shared).map(([file,editions])=>`  ${JSON.stringify(file)}: ${JSON.stringify(editions)}`);
    fs.writeFileSync(manifestPath,`{\n "about": ${JSON.stringify(about)},\n "files": {\n${lines.join(',\n')}\n }\n}\n`);
    console.log(`${Object.keys(shared).length} shared files. Added: ${added.join(', ')||'none'}. No longer shared: ${removed.join(', ')||'none'}.`);
  }else{console.error('Use --check, --report, --sync <edition> [file ...] or --update.');process.exit(2);}
}
