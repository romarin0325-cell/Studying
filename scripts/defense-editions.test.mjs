import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {canonical,materialize,survey,checkEditions,syncEditions,updateManifest,splitFiles,loadManifest} from './defense-editions.mjs';

// A throwaway repository: {edition: {file: text}} plus the list of shared files.
function tree(files,shared){
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'editions-'));
  for(const [edition,entries] of Object.entries(files))for(const [file,text] of Object.entries(entries)){
    const p=path.join(root,edition,file);fs.mkdirSync(path.dirname(p),{recursive:true});fs.writeFileSync(p,text);
  }
  fs.mkdirSync(path.join(root,'scripts'),{recursive:true});
  fs.writeFileSync(path.join(root,'scripts/defense-editions.json'),JSON.stringify({files:shared}));
  return root;
}
const text=(root,edition,file)=>fs.readFileSync(path.join(root,edition,file),'utf8');
const kinds=problems=>problems.map(p=>`${p.file}:${p.kind}:${p.editions.join('+')}`).sort();

test('an edition\'s own folder name compares equal, but a pointer to another edition does not',()=>{
  const own=canonical('defense','node defense/scripts/a.mjs');
  assert.equal(canonical('defense_public','node defense_public/scripts/a.mjs'),own);
  assert.equal(canonical('defense_expansion','node defense_expansion/scripts/a.mjs'),own);
  // The public edition has no image tools and points at the original's: a different instruction.
  assert.notEqual(canonical('defense_public','node defense/scripts/a.mjs'),own);
  // Whole path segments only.
  assert.equal(canonical('defense','star-defense/x defense_public/y'),'star-defense/x defense_public/y');
  assert.equal(materialize('defense','defense_public','see defense/a and ../defense/b, not star-defense/c'),'see defense_public/a and ../defense_public/b, not star-defense/c');
});

test('check reports drift, a missing copy and an identical file nobody listed',()=>{
  const root=tree({
    defense:{'src/a.js':'one','src/b.js':'same','src/c.js':'x'},
    defense_public:{'src/a.js':'one','src/b.js':'same'},
    defense_expansion:{'src/a.js':'two','src/c.js':'x'},
  },{'src/a.js':['defense','defense_public','defense_expansion'],'src/b.js':['defense','defense_public','defense_expansion']});
  assert.deepEqual(kinds(checkEditions(root)),['src/a.js:differs:defense+defense_expansion','src/b.js:missing:defense_expansion','src/c.js:unlisted:defense+defense_expansion']);
});

test('sync rewrites the edition folder name and refuses a copy that would change meaning',()=>{
  const root=tree({
    defense:{'scripts/a.mjs':'run node defense/scripts/a.mjs','scripts/b.mjs':'v1 defense_public/dist'},
    defense_public:{'scripts/a.mjs':'run node defense_public/scripts/a.mjs','scripts/b.mjs':'v1 defense_public/dist'},
    defense_expansion:{'scripts/a.mjs':'run node defense_expansion/scripts/a.mjs'},
  },{'scripts/a.mjs':['defense','defense_public','defense_expansion'],'scripts/b.mjs':['defense','defense_public']});
  fs.writeFileSync(path.join(root,'defense/scripts/a.mjs'),'run node defense/scripts/a.mjs --fast');
  fs.writeFileSync(path.join(root,'defense/scripts/b.mjs'),'v2 defense_public/dist');
  const {written,refused}=syncEditions(root,'defense');
  assert.deepEqual(written.sort(),['defense_expansion/scripts/a.mjs','defense_public/scripts/a.mjs']);
  assert.equal(text(root,'defense_public','scripts/a.mjs'),'run node defense_public/scripts/a.mjs --fast');
  assert.equal(text(root,'defense_expansion','scripts/a.mjs'),'run node defense_expansion/scripts/a.mjs --fast');
  // The original names the public folder; written into the public edition it would read as "my own folder".
  assert.deepEqual(refused,['defense_public/scripts/b.mjs']);
  assert.equal(text(root,'defense_public','scripts/b.mjs'),'v1 defense_public/dist');
  assert.deepEqual(kinds(checkEditions(root)),['scripts/b.mjs:differs:defense+defense_public']);
});

test('update lists newly shared files but never drops a drifted one; split does that on purpose',()=>{
  const root=tree({
    defense:{'src/a.js':'one','src/n.js':'new'},
    defense_public:{'src/a.js':'changed','src/n.js':'new'},
  },{'src/a.js':['defense','defense_public']});
  assert.deepEqual(kinds(updateManifest(root).drifted),['src/a.js:differs:defense+defense_public']);
  assert.deepEqual(loadManifest(root).files,{'src/a.js':['defense','defense_public']});
  assert.deepEqual(splitFiles(root,['src/a.js']),['src/a.js: no longer shared']);
  assert.deepEqual(updateManifest(root),{added:['src/n.js']});
  assert.deepEqual(loadManifest(root).files,{'src/n.js':['defense','defense_public']});
  assert.deepEqual(checkEditions(root),[]);
  assert.deepEqual(Object.keys(survey(root).shared),['src/n.js']);
});

test('the repository\'s editions match their list',()=>{
  assert.deepEqual(checkEditions(),[]);
});
