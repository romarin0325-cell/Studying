/* Standalone UI. All conversion and validation comes from the game's own parser. */
(()=>{
  const $=id=>document.getElementById(id),adapters=window.GARDEN_MIGRATORS;
  const labels={original:'원본',public:'공개판',expansion:'확장본',normal:'일반',solo:'1인',unlocked:'전체 해금',preview:'신규 콘텐츠'};
  const storageKeys=new Map(Object.entries(adapters).flatMap(([id,a])=>[[a.SAVE_KEY,id],[a.SAVE_KEY+'.backup',id]]));
  const urls=[];
  const status=(text,error=false)=>{$('status').textContent=text;$('status').className=error?'error':'';};
  const node=(tag,text,cls)=>{const el=document.createElement(tag);el.textContent=text;if(cls)el.className=cls;return el;};
  function download(parent,text,name,label,cls='download'){
    const url=URL.createObjectURL(new Blob([text],{type:'application/json'}));urls.push(url);
    const a=node('a',label,cls);a.href=url;a.download=name;parent.append(a);
  }
  function clear(){for(const url of urls)URL.revokeObjectURL(url);urls.length=0;$('results').replaceChildren(node('h2','2. 변환 결과'));}
  function convertOne(raw,name,id){
    const article=node('article','');$('results').append(article);article.append(node('strong',name));
    try{
      const input=typeof raw==='string'?JSON.parse(raw):raw;
      const {profile,runDropped}=adapters[id].convert(input),[edition,mode]=id.split(':');
      const text=JSON.stringify(profile,null,2);
      // The game file picker enforces the same 2 MiB limit. Never offer an unusable output.
      if(new Blob([text]).size>2*1024*1024)throw new Error('변환 백업이 게임의 2MB 불러오기 제한을 넘습니다. 원본 게임에서 전투를 마친 뒤 백업하세요.');
      const changed=[...new Set([...Object.keys(input),...Object.keys(profile)])].filter(key=>JSON.stringify(input[key])!==JSON.stringify(profile[key]));
      article.append(node('pre',`${labels[edition]} · ${labels[mode]}\n클리어 ${profile.cleared} · 별의 보석 ${profile.dreams.toLocaleString('ko-KR')} · 꿈의 결정 ${profile.dust.toLocaleString('ko-KR')}\n보유 동료 ${Object.values(profile.heroes).filter(h=>h.owned).length}명 · 전투 ${profile.active?(runDropped?'첫 웨이브부터 재시작':profile.active.run?'체크포인트 유지':'출격 유지'):'없음'}\n변환 항목: ${changed.join(', ')||'없음 (현재 형식)'}`));
      if(runDropped)article.append(node('p','전투 체크포인트가 현재 규칙과 호환되지 않아 첫 웨이브부터 다시 시작합니다. 출격과 재화·보상 기록은 유지됩니다.','warning'));
      const safe=name.replace(/\.json$/i,'').replace(/[^\p{L}\p{N}._-]/gu,'_').slice(0,100);
      download(article,text,`${safe}-${edition}-${mode}-migrated.json`,'변환 백업 저장');
      download(article,typeof raw==='string'?raw:JSON.stringify(raw,null,2),`${safe}-original.json`,'원본 백업 보관','download secondary');
      article.dataset.ok='true';return true;
    }catch(error){article.append(node('p',error.message||'변환하지 못했습니다.','error'));return false;}
  }
  function convertInput(raw,name,id){
    let value;try{value=JSON.parse(raw);}catch{convertOne(raw,name,id);return [0,1];}
    if(value&&typeof value==='object'&&!Array.isArray(value)&&value.version===undefined){
      const entries=Object.entries(value).filter(([key])=>storageKeys.has(key));
      if(entries.length){let good=0;for(const [key,data] of entries)good+=Number(convertOne(data,key,storageKeys.get(key)));return [good,entries.length];}
    }
    return [Number(convertOne(raw,name,id)),1];
  }
  const selected=()=>$('edition').value+':'+$('mode').value;
  const finish=(good,total)=>status(`${total}개 중 ${good}개 변환 완료. 원본 저장소는 변경하지 않았습니다.`,good!==total);
  $('files').addEventListener('change',()=>{$('convert').disabled=!$('files').files.length;});
  $('convert').addEventListener('click',async()=>{
    clear();const files=[...$('files').files],id=selected();let good=0,total=0;
    $('convert').disabled=true;
    try{for(const file of files){if(file.size>16*1024*1024){$('results').append(node('p',`${file.name}: 16MB 이하의 백업을 선택하세요.`,'error'));total++;continue;}try{const result=convertInput(await file.text(),file.name,id);good+=result[0];total+=result[1];}catch{$('results').append(node('p',`${file.name}: 파일을 읽지 못했습니다.`,'error'));total++;}}finish(good,total);}
    finally{$('convert').disabled=!$('files').files.length;}
  });
  $('paste').addEventListener('click',()=>{clear();const [good,total]=convertInput($('raw').value,'StarGarden-backup.json',selected());finish(good,total);});
  $('storage').addEventListener('click',()=>{
    clear();let good=0,total=0;
    try{for(const [key,id] of storageKeys){const raw=localStorage.getItem(key);if(raw!==null){total++;good+=Number(convertOne(raw,key,id));}}if(total)finish(good,total);else status('현재 주소에는 읽을 수 있는 게임 저장 칸이 없습니다. 게임에서 백업 저장한 JSON을 선택하세요.',true);}
    catch{status('현재 주소의 저장소를 읽을 수 없습니다. 게임의 백업 저장을 사용하세요.',true);}
  });
})();
