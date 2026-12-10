// Star Garden's three editions (defense/, defense_public/, defense_expansion/) each build and run on their own, so
// shared code is copied, not imported. This keeps the copies honest: scripts/defense-editions.json lists every
// file that must stay the same in the editions named for it.
//
// Files are compared with each edition's own folder name read as one placeholder, so `node defense_expansion/x.mjs`
// in the expansion matches `node defense/x.mjs` in the original. A copy that names another edition's folder (the
// public edition pointing at `defense/scripts/optimize-images.mjs`, which it does not have) means something else and
// is not the same file.
//
//   node scripts/defense-editions.mjs --check            fail when a listed file differs or is missing, or when files
//                                                        are identical in two editions but not listed (CI, npm test)
//   node scripts/defense-editions.mjs --report           also list the files the editions keep different on purpose
//   node scripts/defense-editions.mjs --sync <edition> [file ...]
//                                                        copy listed files from <edition> to the other editions that
//                                                        share them (all listed files when none is named); review the diff
//   node scripts/defense-editions.mjs --update           list files that have become identical in two or more editions.
//                                                        Refuses while a listed file has drifted: port it with --sync.
//   node scripts/defense-editions.mjs --split <file ...> stop sharing files on purpose (the editions now differ); the
//                                                        list keeps only the editions still identical. Say why in the commit.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

export const EDITIONS=Object.freeze(['defense','defense_public','defense_expansion']);
const DIRECTORIES=['src','tests','scripts','tools'];
const repo=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const MANIFEST='scripts/defense-editions.json';
const OWN='\u0000edition\u0000/';

// A folder name counts only as a whole path segment: `defense/` but not `star-defense/` or `defense_public/`.
const folder=edition=>new RegExp(`(?<![\\w.-])${edition}/`,'g');
export const canonical=(edition,text)=>text.replace(folder(edition),OWN);
export const materialize=(from,to,text)=>text.replace(folder(from),`${to}/`);

const read=(root,edition,file)=>{const p=path.join(root,edition,file);return fs.existsSync(p)?fs.readFileSync(p,'utf8').replace(/\r\n/g,'\n'):null;};

function walk(root,edition){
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

export const loadManifest=(root=repo)=>JSON.parse(fs.readFileSync(path.join(root,MANIFEST),'utf8'));
function writeManifest(root,files){
  const about='Files each listed Star Garden edition keeps identical (after reading its own folder name as one placeholder). Checked by node scripts/defense-editions.mjs --check; see that script for --update and --split.';
  const lines=Object.entries(files).sort(([a],[b])=>a.localeCompare(b)).map(([file,editions])=>`  ${JSON.stringify(file)}: ${JSON.stringify(editions)}`);
  fs.writeFileSync(path.join(root,MANIFEST),`{\n "about": ${JSON.stringify(about)},\n "files": {\n${lines.join(',\n')}\n }\n}\n`);
}

// Every file present in two or more editions, grouped by identical content.
export function survey(root=repo){
  const byFile=new Map();
  for(const edition of EDITIONS)for(const file of walk(root,edition)){if(!byFile.has(file))byFile.set(file,[]);byFile.get(file).push(edition);}
  const shared={},different=[];
  for(const [file,editions] of [...byFile].sort(([a],[b])=>a.localeCompare(b))){
    if(editions.length<2)continue;
    const groups=new Map();
    for(const edition of editions){const key=canonical(edition,read(root,edition,file));if(!groups.has(key))groups.set(key,[]);groups.get(key).push(edition);}
    const largest=[...groups.values()].sort((a,b)=>b.length-a.length)[0];
    if(largest.length>=2)shared[file]=largest;
    if(groups.size>1)different.push({file,groups:[...groups.values()]});
  }
  return {shared,different};
}

// Listed files that differ or are missing, and editions whose copy is identical but not listed.
export function checkEditions(root=repo,manifest=loadManifest(root)){
  const problems=[];
  for(const [file,editions] of Object.entries(manifest.files)){
    const texts=editions.map(edition=>[edition,read(root,edition,file)]);
    for(const [edition,text] of texts)if(text===null)problems.push({file,kind:'missing',editions:[edition]});
    const present=texts.filter(([,text])=>text!==null),first=present[0];
    if(!first)continue;
    const differ=present.filter(([edition,text])=>canonical(edition,text)!==canonical(first[0],first[1])).map(([edition])=>edition);
    if(differ.length)problems.push({file,kind:'differs',editions:[first[0],...differ]});
  }
  for(const [file,editions] of Object.entries(survey(root).shared)){
    const listed=manifest.files[file]||[];
    if(editions.some(edition=>!listed.includes(edition)))problems.push({file,kind:'unlisted',editions});
  }
  return problems;
}

// Copy listed files from one edition. A copy whose meaning would change (the source names the target's folder,
// which then reads as the target's own) is refused, not written.
export function syncEditions(root,from,only=[]){
  const manifest=loadManifest(root),written=[],refused=[];
  for(const [file,editions] of Object.entries(manifest.files)){
    if(!editions.includes(from)||only.length&&!only.includes(file))continue;
    const source=read(root,from,file);if(source===null)throw new Error(`${from}/${file} does not exist`);
    for(const to of editions){
      if(to===from)continue;
      const text=materialize(from,to,source);
      if(canonical(to,text)!==canonical(from,source)){refused.push(`${to}/${file}`);continue;}
      if(read(root,to,file)===text)continue;
      const target=path.join(root,to,file);
      fs.mkdirSync(path.dirname(target),{recursive:true});fs.writeFileSync(target,text);written.push(`${to}/${file}`);
    }
  }
  return {written,refused};
}

// Add files that became identical. A listed file that drifted is never dropped here: that is --split, on purpose.
export function updateManifest(root=repo){
  const manifest=loadManifest(root),drifted=checkEditions(root,manifest).filter(p=>p.kind!=='unlisted');
  if(drifted.length)return {drifted};
  const files={...manifest.files},added=[];
  for(const [file,editions] of Object.entries(survey(root).shared))if(String(files[file])!==String(editions)){files[file]=editions;added.push(file);}
  writeManifest(root,files);return {added};
}

export function splitFiles(root,names){
  const manifest=loadManifest(root),{shared}=survey(root),files={...manifest.files},changed=[];
  for(const file of names){
    if(!files[file])throw new Error(`${file} is not listed`);
    if(shared[file])files[file]=shared[file];else delete files[file];
    changed.push(`${file}: ${files[file]?files[file].join('+'):'no longer shared'}`);
  }
  writeManifest(root,files);return changed;
}

const describe=p=>p.kind==='missing'?`missing in ${p.editions[0]}`:p.kind==='unlisted'?`identical in ${p.editions.join(', ')} but not listed (run --update)`:`differs in ${p.editions.slice(1).join(', ')} from ${p.editions[0]}`;

if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  const args=process.argv.slice(2),mode=args[0]||'--check';
  if(mode==='--check'||mode==='--report'){
    const manifest=loadManifest(),problems=checkEditions(repo,manifest),count=Object.keys(manifest.files).length;
    if(mode==='--report'){
      console.log(`Shared and checked: ${count} files.`);
      console.log('Different between editions on purpose (port changes by hand; see each edition\'s AGENTS.md):');
      for(const {file,groups} of survey().different)console.log(`  ${file}: ${groups.map(g=>g.join('+')).join(' | ')}`);
    }
    if(problems.length){
      console.error('Star Garden editions have drifted apart:');
      for(const p of problems)console.error(`  ${p.file}: ${describe(p)}`);
      console.error('Port a change to every edition with --sync <edition> <file>. If the editions should now differ, run --split <file> and record why; if files became shared, run --update.');
      process.exit(1);
    }
    console.log(`Star Garden editions: ${count} shared files match.`);
  }else if(mode==='--sync'){
    const from=args[1];if(!EDITIONS.includes(from)){console.error('Use --sync <defense|defense_public|defense_expansion> [file ...]');process.exit(2);}
    const {written,refused}=syncEditions(repo,from,args.slice(2));
    for(const file of written)console.log(`  ${file}`);
    console.log(`Copied ${written.length} file(s) from ${from}. Review the diff, then build and test each edition that changed.`);
    if(refused.length){console.error(`Not copied, because the source names the target edition's folder (port by hand):\n  ${refused.join('\n  ')}`);process.exit(1);}
  }else if(mode==='--update'){
    const {drifted,added}=updateManifest();
    if(drifted){console.error('Listed files have drifted; port them with --sync, or --split them on purpose, before --update:');for(const p of drifted)console.error(`  ${p.file}: ${describe(p)}`);process.exit(1);}
    console.log(`Listed: ${added.join(', ')||'nothing new'}.`);
  }else if(mode==='--split'){
    if(args.length<2){console.error('Use --split <file ...>');process.exit(2);}
    for(const line of splitFiles(repo,args.slice(1)))console.log(`  ${line}`);
  }else{console.error('Use --check, --report, --sync <edition> [file ...], --update or --split <file ...>.');process.exit(2);}
}
