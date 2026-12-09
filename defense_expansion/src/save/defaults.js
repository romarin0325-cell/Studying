import {calendar} from '../economy.js';

export const PROFILE_REVISION=1;
export const QUIZ_REV=2;
export const WRONG_MAX=60;
export const entry=owned=>({owned,level:1,enhance:0,copies:0,bond:0,bondXp:0});
export const freshFtue=legacy=>({legacy,done:[],seen:[],skipped:false,tours:[]});
export const freshBeginner=now=>({count:1,last:calendar(now).day,claimed:[],tasks:[],did:[],choice:null,closed:false});
export const freshStudy=()=>({wrong:[],solved:[],library:{index:0,stars:0,unlocked:[],day:''},quizRev:QUIZ_REV});
export function freshDaily(now){return {day:calendar(now).day,combat:false,merges:0,idle:false,free:false,relicFree:false,bouquet:false,accel:false,claimed:[]};}
