import fs from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import {inline,readCardScripts} from '../card/build-shared.mjs';

const root = new URL('./',import.meta.url);
const game = fileURLToPath(new URL('../card/game/',root));
const read = (name, encoding='utf8') => fs.readFile(new URL(name,root),encoding);
const asset = async (path,mime) => 'data:'+mime+';base64,'+(await read(path,null)).toString('base64');
const source = await read('../card/game/index.html');
const part = (start,end) => {
  const a=source.indexOf(start), b=source.indexOf(end,a+1);
  if(a<0||b<0) throw Error('Missing view '+start);
  return source.slice(a,b);
};
const {controller,bundled}=await readCardScripts(source,game);
// Archive still has a complete challenge ruleset in Card. Make the route selectable here.
const filter = " !['origin', 'archive'].includes(m.id)";
if (!controller.includes(filter)) throw Error('Review challenge mode selection');
// Keep all five original post-win quiz callbacks and their mode-specific rewards.
// Present the choice directly on the victory sheet, leaving archive review intact.
const bonus=/this\.showConfirm\(("(?:추가 퀴즈에|추가 보상을 위한|창조신 격파 보너스!)[^"]+")/g;
if([...controller.matchAll(bonus)].length!==5) throw Error('Review battle bonus prompts');
const viewController=once(controller.replace(filter, " m.id !== 'origin'"),
  'this.openInfoModal("전투 결과", msg, () => {',
  'Combat.victory(msg, offer => {').replace(bonus,'offer($1');
let css = part('<style>','</style>').slice(7);
for (const file of ['music_player','chain_challenge','card_pool_editor']) css+='\n'+await read('../card/game/'+file+'.css');
for (const file of ['base','journey','battle','dialogs','expedition','frames']) css+='\n'+await read('src/'+file+'.css');
for (const file of ['pretendard','cinzel','barlow-condensed','phosphor']) css+='\n/* '+(await read('assets/'+file+'.txt')).replaceAll('*/','* /')+' */';
for (const [tag,file,ext] of css.matchAll(/url\(@([\w-]+\.(webp|woff2|svg))\)/g)) {
  css=css.replaceAll(tag,'url("'+await asset('assets/'+file,ext==='woff2'?'font/woff2':ext==='svg'?'image/svg+xml':'image/webp')+'")');
}
// An optional roll lets the skill bar show non-critical damage without
// touching the live RNG. Existing engine calls still roll normally.
function once(input,token,replacement){
  if(input.split(token).length!==2) throw Error('Review Card integration: '+token);
  return input.replace(token,()=>replacement);
}
const paced=once(bundled,'setTimeout(() => BattleRuntime.TurnManager.startEnemyTurn(rpg), 500);',
  'setTimeout(() => BattleRuntime.TurnManager.startEnemyTurn(rpg), Combat.delay());');
const rules=once(once(paced,
  'calculateDamage: function (source, target, skill, fieldBuffs, activeTraits, logFn, mode, deck, turn, artifacts)',
  'calculateDamage: function (source, target, skill, fieldBuffs, activeTraits, logFn, mode, deck, turn, artifacts, previewRoll)'),
  'const criticalRoll = Math.random() * 100;', 'const criticalRoll = previewRoll ?? Math.random() * 100;');
const parts={
  STYLES:'<style>'+css+'</style>',
  OTHER_SCREENS:part('<div id="screen-factory-draft"','<div id="screen-collection"')+part('<div id="screen-chaos-roulette"','<div id="screen-battle"'),
  MODALS:part('<div id="modal-mode-select"','<script>')+part('<!-- Fortune Cookie Modal -->','</body>'),
  SCRIPTS:inline('window._scriptLoadErrors=[]; window._scriptLoadComplete=true;')
    +rules+inline(viewController)+inline(await read('../card/src/astra.js'))+inline(await read('src/effects.js'))+inline(await read('src/voyage.js'))+inline(await read('src/battle.js'))+inline(await read('src/expedition.js'))+inline(await read('src/stage.js'))
};
const html=(await read('src/index.html')).replace(/{{(\w+)}}/g,(_,k)=>parts[k]??(()=>{throw Error(k)})()).replace(/[ \t]+$/gm,'');
await fs.mkdir(new URL('dist',root),{recursive:true});
await fs.writeFile(new URL('dist/DREAMWEAVER.html',root),html);
console.log('DREAMWEAVER · Astra 6.3   '+(Buffer.byteLength(html)/1048576).toFixed(2)+' MiB');
