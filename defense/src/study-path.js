// Which study questions are open. Progress is read from the save's solved list ("kind:id"), so unlocking adds nothing
// to the save. Rules (defaults, with the other options kept as settings):
//   stages (word and trivia courses)  a stage opens when the stage before it has stageRate of its questions solved.
//     0.7 by default: questions come at random, so the last few unsolved ones of a stage are a long wait; 1 is the strict option.
//   lectures (grammar courses)  lecture 1 is open; a lecture's mid quizzes open when its three basic quizzes are solved,
//     and the next lecture opens at the same moment.
//   PM track  pmGate 'first-step' opens it once any beginner course clears its first step (word or trivia stage 1, or
//     grammar lecture 1's basic quizzes) or the player already has PM progress; 'open' keeps it open from the start.
import {COURSE} from './course.js';
import {COURSES,TRACKS,PM_ID,courseById,trackById} from './courses.js';

export const STUDY_RULES=Object.freeze({stageRate:.7,pmGate:'first-step'});
const solvedSet=solved=>solved instanceof Set?solved:new Set(solved||[]);
const count=(set,kind,quizzes)=>quizzes.filter(q=>set.has(`${kind}:${q.id}`)).length;

// [{id,name,level,total,solved,need,open,cleared}] for a staged course.
export function stageStatus(course,solved,rules=STUDY_RULES){
  const set=solvedSet(solved);let open=true;
  if(!course.terms.length)return [];
  return course.stages.map(s=>{
    const quizzes=course.terms.filter(t=>t.stage===s.id).flatMap(t=>t.quizzes),total=quizzes.length,done=count(set,'term',quizzes),need=Math.ceil(total*rules.stageRate);
    const row={id:s.id,name:s.name,level:s.level,total,solved:done,need,open,cleared:done>=need};open=open&&row.cleared;return row;
  });
}
// [{id,open,basic,mid,basicDone,midOpen}] for a lecture course (basic/mid are solved counts out of 3).
export function lectureStatus(course,solved){
  const set=solvedSet(solved);let open=true;
  return course.lectures.map(l=>{
    const basicQ=l.quizzes.filter(q=>q.tier!=='mid'),midQ=l.quizzes.filter(q=>q.tier==='mid'),basic=count(set,'concept',basicQ),mid=count(set,'concept',midQ);
    const row={id:l.id,open,basic,mid,basicTotal:basicQ.length,midTotal:midQ.length,basicDone:basic===basicQ.length,midOpen:open&&basic===basicQ.length};open=row.midOpen;return row;
  });
}
const pmCourse=c=>c.id===PM_ID;
// Question keys ("kind:id") open in a course right now. The PM course has no inner locks.
export function openKeys(course,solved,rules=STUDY_RULES){
  if(pmCourse(course))return [...course.lectures.flatMap(l=>l.quizzes.map(q=>'concept:'+q.id)),...course.terms.flatMap(t=>t.quizzes.map(q=>'term:'+q.id))];
  const keys=[];
  if(course.terms.length){const open=new Set(stageStatus(course,solved,rules).filter(s=>s.open).map(s=>s.id));for(const t of course.terms)if(open.has(t.stage))for(const q of t.quizzes)keys.push('term:'+q.id);}
  lectureStatus(course,solved).forEach((s,i)=>{if(!s.open)return;for(const q of course.lectures[i].quizzes)if(q.tier!=='mid'||s.midOpen)keys.push('concept:'+q.id);});
  return keys;
}
// Has the course cleared its first step (see the header)?
export function firstStepCleared(course,solved,rules=STUDY_RULES){
  if(course.terms.length)return !!stageStatus(course,solved,rules)[0]?.cleared;
  return !!lectureStatus(course,solved)[0]?.basicDone;
}
const pmKeys=new Set([...COURSE.lectures.flatMap(l=>l.quizzes.map(q=>'concept:'+q.id)),...COURSE.terms.flatMap(t=>t.quizzes.map(q=>'term:'+q.id))]);
const hasPm=study=>(study?.solved||[]).some(k=>pmKeys.has(k))||(study?.wrong||[]).some(w=>pmKeys.has(`${w.kind}:${w.id}`));
// study: the save's p.study ({solved, wrong}).
export function trackOpen(track,study,rules=STUDY_RULES){
  if(track.id!=='pm'||rules.pmGate==='open'||hasPm(study))return true;
  return COURSES.some(c=>!pmCourse(c)&&firstStepCleared(c,study?.solved,rules));
}
// The track to show: the stored choice when it is open, else PM for a player who already studies it, else English.
export function currentTrack(stored,study,rules=STUDY_RULES){
  const pick=trackById(stored);if(pick&&trackOpen(pick,study,rules))return pick;
  return hasPm(study)?trackById('pm'):TRACKS[0];
}
// Open question keys of one kind in a course: the pool a game quiz draws from.
export function quizPool(courseId,kind,solved,rules=STUDY_RULES){
  const course=courseById(courseId);if(!course)return [];return openKeys(course,solved,rules).filter(k=>k.startsWith(kind+':'));
}
// Draws a key from a pool, most often one not yet solved (so a stage can be finished), avoiding the last one shown.
export function drawKey(pool,solved,rand=Math.random,avoid=null,fresh=.75){
  const set=solvedSet(solved),list=pool.length>1?pool.filter(k=>k!==avoid):pool;if(!list.length)return null;
  const unsolved=list.filter(k=>!set.has(k)),from=unsolved.length&&rand()<fresh?unsolved:list;
  return from[Math.floor(rand()*from.length)];
}
