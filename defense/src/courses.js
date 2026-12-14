// Study courses: the beginner courses (English, Japanese, AI trivia) and the PM exam course (course.js) as one list.
// Data shapes (every course file in src/courses/ is one frozen export {id,title,subject,lang,stages[],terms[],lectures[]}):
//   quiz     {id, prompt, choices[4], answer 0-3, explain, source, tier?}   ids are unique across all courses
//   word     {id, stage, term, reading, pos, meaning, example, exampleKo, rumi, quizzes:[meaning '-m', blank '-b']}
//   trivia   {id, stage, term, meaning, rumi, asOf, changing, evidence, company[], quizzes:[one]}
//   grammar  lecture like course.js (titleOrig in place of titleJa) with quizzes [basic×3 (tier 'basic'), mid×3 (tier 'mid')]
// Lecture questions are kind 'concept' and term questions kind 'term', as in the PM course, so saves keep the same shape.
// A track is what the player studies at a time: its word/trivia cards feed the 10-pull quiz and its lectures the daily
// accelerate quiz (the heavier question at the rarer spot); the PM track keeps lectures→10-pull and terms→accelerate.
import {COURSE} from './course.js';
import {EN_WORDS} from './courses/en-words.js';
import {EN_GRAMMAR} from './courses/en-grammar.js';
import {JA_WORDS} from './courses/ja-words.js';
import {JA_GRAMMAR} from './courses/ja-grammar.js';
import {AI_BASICS} from './courses/ai.js';

export const PM_ID=COURSE.id;
const pm=Object.freeze({...COURSE,lang:'ja',type:'pm',stages:[],lectureLabel:'강의',termLabel:'용어'});
export const COURSES=Object.freeze([
  Object.freeze({...EN_WORDS,type:'words',termLabel:'단어'}),
  Object.freeze({...EN_GRAMMAR,type:'grammar',lectureLabel:'문법'}),
  Object.freeze({...JA_WORDS,type:'words',termLabel:'단어'}),
  Object.freeze({...JA_GRAMMAR,type:'grammar',lectureLabel:'문법'}),
  Object.freeze({...AI_BASICS,type:'trivia',termLabel:'상식'}),
  pm,
]);
export const courseById=id=>COURSES.find(c=>c.id===id)||null;
const T=(id,name,lectures,terms,gacha,accel)=>Object.freeze({id,name,lectures,terms,gacha:Object.freeze(gacha),accel:Object.freeze(accel)});
export const TRACKS=Object.freeze([
  T('en','영어','en-grammar','en-words',['en-words','term'],['en-grammar','concept']),
  T('ja','일본어','ja-grammar','ja-words',['ja-words','term'],['ja-grammar','concept']),
  T('ai','AI 상식',null,'ai',['ai','term'],['ai','term']),
  T('pm','PM 시험',PM_ID,PM_ID,[PM_ID,'concept'],[PM_ID,'term']),
]);
export const trackById=id=>TRACKS.find(t=>t.id===id)||null;
