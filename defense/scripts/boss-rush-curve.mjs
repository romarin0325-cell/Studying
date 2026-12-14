// Tension curve of the full-moon hunt (mode `monthly`, 18 bosses): how close each boss gets to the core before it falls.
// A run that only gets easier after some round has no tension left; this shows where that happens.
//   node defense/scripts/boss-rush-curve.mjs [--edition defense|defense_public|defense_expansion] [--cases easy:20,easy:40,hard:50]
//     [--seeds 3] [--target 0.75] [--jobs 8] [--decks "a,b,c,d,e;..."] [--powers file.json] [--json out.json]
// A case is tier:G. G is a main stage of that edition, and the deck fights at P(G): the smallest hero power at which the
// same deck clears stage G in --target of its tries with the reasonable auto (smart-auto, which also moves units). So
// "easy:20" reads "a player who can just clear stage 20 enters the easy hunt". Spring, seed and crit follow the stage.
// Reach is the farthest point of the boss on its path (0% = spawn, 100% = core) in the runs that met it.
import fs from 'node:fs/promises';
import {isMainThread,Worker,parentPort,workerData} from 'node:worker_threads';
import {fileURLToPath} from 'node:url';

const DT=.05,AUTO=.32,MAIN_TICKS=900/DT,RUSH_TICKS=3600/DT;
export const DECKS=[
  ['star_boy','snow_rabbit','night_rabbit','siren','santa'],
  ['luna','jasmine','ancient_dragon','great_detective','aurora'],
  ['flame_sage','red_dragon','cherry_prince','siren','time_magician'],
  ['silver_rabbit','jasmine','galaxy_whale','cherry_prince','aurora'],
  ['rumi','storm_sage','guardian','great_detective','santa'],
  ['venom','ash','cure_master','antropy','luna'],
];

async function load(edition){
  const at=path=>import(new URL(`../../${edition}/src/${path}`,import.meta.url));
  const [content,economy,engine,battle,smart]=await Promise.all(['content.js','economy.js','combat/engine.js','battle.js','smart-auto.js'].map(at));
  // Both editions are read on the original's stage line, so one growth model serves both.
  const line=stage=>edition==='defense_public'?content.routeAt(stage):stage;
  return {content,economy,engine,clearedRounds:battle.clearedRounds,smartAutoPlay:smart.smartAutoPlay,line};
}
// The growth model of stage-sim / challenge-sim, on the original's stage line before the nine intro stages.
const growth=at=>{const stage=Math.max(1,at-9);return {
  spring:stage>=15?Math.min(30,Math.round(3*(stage-14))):0,seed:stage>=30?Math.min(20,Math.round(2*(stage-29))):0,
  crit:stage<=45?undefined:stage<=70?{chance:.13,damage:1.8}:{chance:.2,damage:2}};};

function play(m,options,limit,watch){
  const s=m.engine.newRun(options);if(options.mode==='monthly')s.health=m.engine.MONTHLY_HEALTH;
  let autoIn=0,pick=false,ticks=0;
  while(s.phase!=='victory'&&s.phase!=='defeat'&&ticks<limit){
    const before=s.phase;m.engine.step(s,DT);ticks++;watch?.(s);
    if(pick){m.smartAutoPlay(s);autoIn=0;pick=false;}
    else if(before!=='reward'&&s.phase==='reward')pick=true;
    else if(s.phase==='combat'||s.phase==='intermission'){autoIn+=DT;if(autoIn>=AUTO){m.smartAutoPlay(s);autoIn=0;}}
    s.events.length=0;
  }
  return s;
}
function base(m,deck,stage,power,seed){
  const g=growth(m.line(stage)),meta=Object.fromEntries(deck.map(id=>[id,{power,special:m.economy.specialMultiplier(0)}]));
  return {deck,seed,meta,gaugeMax:m.economy.springGauge(g.spring),startGold:m.economy.seedGold(g.seed),...(g.crit?{crit:g.crit}:{})};
}
function findPower(m,deck,stage,seeds,target){
  const rate=power=>{let won=0;for(let seed=1;seed<=seeds;seed++)if(play(m,{...base(m,deck,stage,power,seed),chapter:stage-1,mode:'main'},MAIN_TICKS).phase==='victory')won++;return won/seeds;};
  let lo=1,hi=1;while(rate(hi)<target&&hi<4000)hi*=2;lo=Math.max(1,hi/2);
  for(let i=0;i<6;i++){const mid=Math.sqrt(lo*hi);if(rate(mid)>=target)hi=mid;else lo=mid;}
  return hi;
}
function rush(m,deck,tier,stage,power,seed){
  const reach=[],seconds=[];
  const s=play(m,{...base(m,deck,stage,power,seed),chapter:0,mode:'monthly',tier,met:Math.min(9,stage)},RUSH_TICKS,s=>{
    if(s.phase!=='combat')return;const i=s.wave-1;seconds[i]=s.waveTime;
    for(const e of s.enemies)if(e.boss)reach[i]=Math.max(reach[i]||0,Math.min(1,e.progress/m.engine.PATH_LENGTH));
  });
  const rounds=m.clearedRounds(s);if(s.phase==='defeat')reach[rounds]=1;
  return {rounds,won:s.phase==='victory',reach,seconds,minutes:s.time/60};
}

if(!isMainThread){
  const {edition,deck,tier,stage,seeds,target,power}=workerData,m=await load(edition);
  const at=power??findPower(m,deck,stage,seeds,target);
  parentPort.postMessage({deck,tier,stage,power:at,runs:Array.from({length:seeds},(_,i)=>rush(m,deck,tier,stage,at,i+11))});
}else if(process.argv[1]===fileURLToPath(import.meta.url)){
  const args=process.argv.slice(2),opt=(n,f)=>{const i=args.indexOf('--'+n);return i<0?f:args[i+1];};
  const edition=opt('edition','defense'),seeds=Number(opt('seeds',3)),target=Number(opt('target',.75)),limit=Number(opt('jobs',8));
  const cases=opt('cases',edition==='defense'?'easy:15,easy:30,easy:45,hard:45,hard:63,hard:81,abyss:81,abyss:95,abyss:108':'easy:20,easy:24,hard:20,hard:26,hard:32,hard:36,abyss:36').split(',').map(c=>{const [tier,stage]=c.split(':');return {tier,stage:Number(stage)};});
  const decks=opt('decks',null)?.split(';').map(d=>d.split(','))??DECKS,file=opt('powers',null),known=file?JSON.parse(await fs.readFile(file,'utf8').catch(()=>'{}')):{};
  const key=(deck,stage)=>`${edition}|${deck}|${stage}`,jobs=cases.flatMap(c=>decks.map(deck=>({...c,deck,edition,seeds,target,power:known[key(deck,c.stage)]})));
  const results=[];let cursor=0;
  await Promise.all(Array.from({length:Math.min(limit,jobs.length)},async()=>{while(cursor<jobs.length){const i=cursor++;results[i]=await new Promise((ok,no)=>{const w=new Worker(new URL(import.meta.url),{workerData:jobs[i]});w.once('message',ok);w.once('error',no);});}}));
  for(const r of results)known[key(r.deck,r.stage)]=r.power;if(file)await fs.writeFile(file,JSON.stringify(known,null,1)+'\n');
  const median=v=>{const a=[...v].sort((x,y)=>x-y);return a.length?a[Math.floor((a.length-1)/2)]:NaN;};
  console.log(`만월 토벌전 긴장 곡선 · ${edition} · 덱 ${decks.length} × 시드 ${seeds} · 칸 = 보스가 간 거리 중앙값(%) · 마지막 줄 = 도달한 판 수`);
  const table=cases.map(c=>{
    const runs=results.filter(r=>r.tier===c.tier&&r.stage===c.stage).flatMap(r=>r.runs),rounds=runs.map(r=>r.rounds);
    const reach=Array.from({length:18},(_,i)=>runs.map(r=>r.reach[i]).filter(v=>v!==undefined));
    console.log(`\n${c.tier}:${c.stage}  격파 중앙값 ${median(rounds)} (${Math.min(...rounds)}~${Math.max(...rounds)}) · 완주 ${runs.filter(r=>r.won).length}/${runs.length} · ${median(runs.map(r=>r.minutes)).toFixed(1)}분(게임 시간)`);
    console.log('  보스  '+reach.map((_,i)=>String(i+1).padStart(4)).join(''));
    console.log('  거리  '+reach.map(v=>(v.length?String(Math.round(median(v)*100)):'·').padStart(4)).join(''));
    console.log('  판 수 '+reach.map(v=>String(v.length).padStart(4)).join(''));
    return {...c,rounds,reach:reach.map(v=>v.length?median(v):null),perDeck:results.filter(r=>r.tier===c.tier&&r.stage===c.stage).map(r=>({deck:r.deck,power:r.power,rounds:r.runs.map(x=>x.rounds)}))};
  });
  const out=opt('json',null);if(out)await fs.writeFile(out,JSON.stringify(table,null,1)+'\n');
}
