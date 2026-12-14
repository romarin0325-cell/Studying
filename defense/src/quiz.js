// Quiz helpers over every study course (courses.js). A question is {kind, id, prompt, choices[], answer, explain, source,
// course, lang, label, lecture?|term?}. kind 'concept' = a lecture question, kind 'term' = a term (word, trivia card) question.
// Question ids are unique across courses, so a save's "kind:id" names one question whatever the course.
import {COURSE} from './course.js';
import {COURSES} from './courses.js';

const lectures=new Map(),terms=new Map(),index=new Map();
for(const c of COURSES){
  for(const l of c.lectures){lectures.set(l.id,l);for(const q of l.quizzes)index.set('concept:'+q.id,{kind:'concept',...q,lecture:l.id,course:c.id,lang:c.lang,label:c.lectureLabel});}
  for(const t of c.terms){terms.set(t.id,t);for(const q of t.quizzes)index.set('term:'+q.id,{kind:'term',...q,term:t.id,course:c.id,lang:c.lang,label:c.termLabel});}
}
export const lectureById=id=>lectures.get(id)||null;
export const termById=id=>terms.get(id)||null;
export const questionOf=(kind,id)=>index.get(`${kind}:${id}`)||null;
export const questionByKey=key=>index.get(key)||null;
export const conceptQuestion=id=>questionOf('concept',id);
export const termQuestion=id=>questionOf('term',id);
export const lectureQuestions=id=>(lectureById(id)?.quizzes||[]).map(q=>questionOf('concept',q.id));
export const termQuestions=id=>(termById(id)?.quizzes||[]).map(q=>questionOf('term',q.id));
// Questions of a kind in one course (all courses when course is null).
export const allQuestions=(kind,course=null)=>[...index.values()].filter(q=>q.kind===kind&&(!course||q.course===course));
// Picks a question of a kind from one course (the PM course unless named), avoiding the last one shown when possible.
export function pickQuestion(kind,rand=Math.random,avoid=null,course=COURSE.id){
  const pool=allQuestions(kind,course),choices=pool.length>1?pool.filter(q=>q.id!==avoid):pool;
  return choices.length?choices[Math.floor(rand()*choices.length)]:null;
}
export const KIND_NAME={concept:'강의',term:'용어'};
export const labelOf=q=>q?.label||KIND_NAME[q?.kind]||'';
