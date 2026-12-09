// Builds an offline before/after review page for expansion VFX captures made by capture-vfx.mjs.
// usage: node build-vfx-review.mjs <beforeDir> <afterDir> <outDir> [notes.json] [refDir]
// The page shows, per companion, the basic attack and the ultimate as animated WebP with a
// before/after/side-by-side toggle. Pairs whose files are byte-identical are flagged, so a
// "before" column that silently shows the new build is caught.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

const [,,beforeDir,afterDir,outDir,notesFile,refDir]=process.argv;
if(!beforeDir||!afterDir||!outDir)throw new Error('usage: build-vfx-review.mjs <beforeDir> <afterDir> <outDir> [notes.json] [refDir]');
const NAMES={ancient_soul:'에인션트소울',victoria:'빅토리아',deep_lord:'심해의주인',sakura:'사쿠라',dainichi_nyorai:'대일여래',gumiho:'구미호',archangel:'대천사',sylphid:'실피드',succubus:'서큐버스',skull_dragon:'스컬드래곤',mad_scientist:'매드사이언티스트',crystal_dancer:'수정의무희',blessing_tail:'블레싱테일',marshmallow:'마시멜로',mimic:'미믹',silent_librarian:'침묵의사서'};
const RARITY={ancient_soul:'UR',victoria:'UR',deep_lord:'UR',sakura:'UR',dainichi_nyorai:'SR',gumiho:'SR',archangel:'SR',sylphid:'SR',succubus:'R',skull_dragon:'R',mad_scientist:'R',crystal_dancer:'R',blessing_tail:'C',marshmallow:'C',mimic:'C',silent_librarian:'C'};
const notes=notesFile&&fs.existsSync(notesFile)?JSON.parse(fs.readFileSync(notesFile,'utf8')):{};
const img=path.join(outDir,'img');fs.mkdirSync(img,{recursive:true});
const hash=f=>crypto.createHash('sha1').update(fs.readFileSync(f)).digest('hex');
const copy=(dir,name,as)=>{const f=path.join(dir,name);if(!fs.existsSync(f))return null;fs.copyFileSync(f,path.join(img,as));return {file:'img/'+as,hash:hash(f)};};
const rows=[],same=[];
for(const id of Object.keys(NAMES)){
  const row={id,name:NAMES[id],rarity:RARITY[id],note:notes[id]||'',modes:{}};
  for(const mode of ['attack','skill']){
    const b=copy(beforeDir,`${id}-${mode}.webp`,`${id}-${mode}-before.webp`),a=copy(afterDir,`${id}-${mode}.webp`,`${id}-${mode}-after.webp`);
    if(!b||!a)throw new Error(`missing capture ${id}-${mode}`);
    const identical=b.hash===a.hash;if(identical)same.push(`${id}-${mode}`);
    row.modes[mode]={before:b.file,after:a.file,identical};
  }
  rows.push(row);
}
const refs=[];
if(refDir&&fs.existsSync(refDir)){
  for(const f of fs.readdirSync(refDir).filter(f=>f.endsWith('-skill.webp'))){const id=f.replace('-skill.webp','');copy(refDir,f,`ref-${id}.webp`);refs.push(id);}
}
const data=JSON.stringify({rows,refs,refNotes:notes.__refs||{}});
const html=`<!doctype html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>확장본 VFX 전후 비교 · 2026-12-09</title>
<style>
:root{--bg:#12131c;--panel:#1c1e2b;--line:#2e3146;--text:#eceefa;--dim:#9aa0bd;--accent:#f6d27a;--before:#ff8f8f;--after:#8fe3b0}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:14px/1.5 system-ui,'Malgun Gothic',sans-serif}
header{position:sticky;top:0;z-index:5;background:rgba(18,19,28,.95);border-bottom:1px solid var(--line);padding:10px 16px;display:flex;flex-wrap:wrap;gap:10px;align-items:center}
h1{font-size:16px;margin:0 12px 0 0}.seg{display:inline-flex;border:1px solid var(--line);border-radius:10px;overflow:hidden}
.seg button{background:transparent;color:var(--dim);border:0;padding:6px 12px;cursor:pointer;font:inherit}.seg button[aria-pressed=true]{background:#2c3150;color:var(--accent);font-weight:700}
main{padding:16px;display:grid;gap:16px;max-width:1400px;margin:0 auto}
.card{background:var(--panel);border:1px solid var(--line);border-radius:14px;padding:12px 14px}
.card h2{font-size:15px;margin:0 0 4px;display:flex;gap:8px;align-items:center}.badge{font-size:11px;padding:1px 6px;border-radius:6px;background:#383c5c;color:var(--accent)}
.note{color:var(--dim);margin:0 0 10px;white-space:pre-line}
.pair{display:flex;gap:12px;flex-wrap:wrap}.shot{flex:1 1 360px;max-width:420px}.shot img{width:100%;border-radius:10px;border:1px solid var(--line);background:#000;display:block}
.label{font-size:12px;font-weight:700;margin:4px 0}.label.before{color:var(--before)}.label.after{color:var(--after)}
.warn{color:#ffb35c;font-weight:700}.hint{color:var(--dim);font-size:12px}
.refs{display:flex;gap:10px;flex-wrap:wrap}.refs figure{margin:0;width:220px}.refs img{width:100%;border-radius:8px;border:1px solid var(--line)}.refs figcaption{font-size:12px;color:var(--dim)}
</style></head><body>
<header><h1>확장본 VFX 전후 비교</h1>
<span class="seg" id="mode"><button data-v="attack" aria-pressed="true">기본 공격</button><button data-v="skill" aria-pressed="false">필살기</button></span>
<span class="seg" id="view"><button data-v="both" aria-pressed="true">나란히</button><button data-v="before" aria-pressed="false">전</button><button data-v="after" aria-pressed="false">후</button></span>
<span class="seg" id="filter"><button data-v="all" aria-pressed="true">전체</button><button data-v="UR" aria-pressed="false">UR</button><button data-v="SR" aria-pressed="false">SR</button><button data-v="R" aria-pressed="false">R</button><button data-v="C" aria-pressed="false">C</button></span>
<span class="hint">필살기 영상의 어두운 띠는 실제 게임의 컷인 띠(UR 1.6초·그 외 1.1초)가 가리는 영역입니다. 전/후 모두 같은 시점·같은 적 배치로 촬영했습니다.</span></header>
<main id="list"></main>
<script>
const D=${data};
const st={mode:'attack',view:'both',filter:'all'};
function render(){
  const list=document.getElementById('list');
  const rows=D.rows.filter(r=>st.filter==='all'||r.rarity===st.filter);
  list.innerHTML=rows.map(r=>{const m=r.modes[st.mode];
    const shot=(k)=>'<div class="shot"><div class="label '+k+'">'+(k==='before'?'전':'후')+'</div><img loading="lazy" src="'+m[k]+'?'+Date.now()+'" alt="'+r.name+' '+k+'"></div>';
    return '<section class="card"><h2>'+r.name+' <span class="badge">'+r.rarity+'</span></h2>'+(r.note?'<p class="note">'+r.note+'</p>':'')+
      (m.identical?'<p class="warn">전/후 파일이 같습니다. 이 항목은 바뀌지 않았습니다.</p>':'')+
      '<div class="pair">'+(st.view!=='after'?shot('before'):'')+(st.view!=='before'?shot('after'):'')+'</div></section>';}).join('')+
    (D.refs.length&&st.mode==='skill'?'<section class="card"><h2>참고: 기존 동료 필살기</h2><p class="note">전체·범위 필살기 규칙과 엠블럼 크기의 기준입니다.</p><div class="refs">'+D.refs.map(id=>'<figure><img loading="lazy" src="img/ref-'+id+'.webp"><figcaption>'+(D.refNotes[id]||id)+'</figcaption></figure>').join('')+'</div></section>':'');
}
for(const g of ['mode','view','filter'])document.getElementById(g).addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;st[g]=b.dataset.v;for(const x of e.currentTarget.children)x.setAttribute('aria-pressed',x===b);render();});
render();
</script></body></html>`;
fs.writeFileSync(path.join(outDir,'index.html'),html);
console.log(`review: ${rows.length} companions, ${refs.length} references, identical pairs: ${same.length?same.join(' '):'none'}`);
