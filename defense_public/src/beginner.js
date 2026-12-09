import {heroPool,lateOpen} from './economy.js';
import {stageForUnlocks} from './content.js';

export const UNLOCKS=Object.freeze({garden:2,relic:4,library:6,draft:8,dispatch:10,season:12,request:16,monthly:20,event:23});
export const featureOpen=(p,id)=>p.ftue?.legacy===true||!Object.hasOwn(UNLOCKS,id)||stageForUnlocks(p)>=UNLOCKS[id]||p.ftue?.seen?.includes(id)===true;
export const newlyOpened=p=>p.ftue?.legacy?[]:Object.keys(UNLOCKS).filter(id=>featureOpen(p,id)&&!p.ftue?.seen.includes(id));
export const FTUE_STEPS=Object.freeze(['lobby','prepare','summon','merge','cast','auto','firstTen','formation']);
// Feature tours: when a feature has opened, Rumi walks through its main control once, the first time its screen is
// open (app.js TOURS). A finished or skipped tour is remembered; saves that never had the tutorial get none.
export const TOUR_IDS=Object.freeze(['garden','relic','library','draft','dispatch','season','monthly','event']);

export const tourOpen=(p,id)=>!!p.ftue&&!p.ftue.legacy&&TOUR_IDS.includes(id)&&featureOpen(p,id)&&!(p.ftue.tours||[]).includes(id);
export const ftueNext=p=>!p.ftue||p.ftue.legacy||p.ftue.skipped?null:FTUE_STEPS.find(id=>!p.ftue.done.includes(id))??null;
// The seventh step (a UR of the player's choice) is the stage just before the first wall (stage 9, old step 20), so even an
// unlucky account meets that wall with a UR in the team.
export const FINAL_BEGINNER_STAGE=8;
export const BEGINNER_DAYS=Object.freeze([
  {day:1,login:{dreams:500},task:{id:'clear1',text:'스테이지 1 클리어',reward:{dreams:100}}},
  {day:2,login:{dreams:2000},big:true,task:{id:'greet',text:'파트너에게 인사',reward:{dreams:100}}},
  {day:3,login:{dust:1000},task:{id:'water',text:'온실에 물 주기',reward:{dreams:100}}},
  {day:4,login:{dreams:300,bouquet:2},task:{id:'gift',text:'동료에게 선물 주기',reward:{dreams:100}}},
  {day:5,login:{dreams:800},task:{id:'relic',text:'유물 소환 1회',reward:{dreams:100}}},
  {day:6,login:{dust:1500},task:{id:'draft',text:'유성 드래프트 1회 완료',reward:{dreams:200}}},
  {day:7,login:{choice:'UR'},big:true,task:{id:`clear${FINAL_BEGINNER_STAGE}`,text:`스테이지 ${FINAL_BEGINNER_STAGE} 클리어`,reward:{dreams:200}}},
]);
export const urChoices=p=>heroPool('UR',lateOpen(stageForUnlocks(p))).map(id=>({id,owned:!!p.heroes[id]?.owned}));
export function beginnerState(p){
  const b=p.beginner,active=!!b&&!b.closed;
  const fullyClaimed=day=>!!b?.claimed.includes(day)&&b.tasks.includes(day);
  const pending=BEGINNER_DAYS.find(d=>!fullyClaimed(d.day));
  const count=b?(pending?.day??BEGINNER_DAYS.length):0;
  const days=BEGINNER_DAYS.map(({day,big,login,task:{id,text,reward:taskReward}})=>{
    const unlocked=day<=count,claimed=fullyClaimed(day);
    const done=!!b?.tasks.includes(day)||(id.startsWith('clear')?stageForUnlocks(p)>=Number(id.slice(5)):!!b?.did.includes(id));
    const reward={...login,...taskReward};
    if(login.dreams&&taskReward.dreams)reward.dreams=login.dreams+taskReward.dreams;
    return {day,big:!!big,unlocked,done,claimed,claimable:active&&unlocked&&done&&!claimed,task:{id,text},reward};
  });
  return {active,count,days,choice:b?.choice??null};
}
