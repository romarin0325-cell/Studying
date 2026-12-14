// Beginner study courses (src/courses/): data shape, unique ids, unlock rules, tracks and save compatibility.
import test from 'node:test';
import assert from 'node:assert/strict';
import {COURSE} from '../src/course.js';
import {COURSES,TRACKS,PM_ID,courseById,trackById} from '../src/courses.js';
import {questionOf,questionByKey,pickQuestion,allQuestions,labelOf} from '../src/quiz.js';
import {STUDY_RULES,stageStatus,lectureStatus,openKeys,trackOpen,currentTrack,quizPool,drawKey,firstStepCleared} from '../src/study-path.js';
import {tutorPrompt,personaFor} from '../src/tutor.js';

const beginner=COURSES.filter(c=>c.id!==PM_ID);
const quizzesOf=c=>[...c.terms.flatMap(t=>t.quizzes),...c.lectures.flatMap(l=>l.quizzes)];
const keysOf=(kind,list)=>list.map(q=>`${kind}:${q.id}`);

test('every beginner course has well-formed cards, lectures and four-choice questions with balanced answers',()=>{
  assert.deepEqual(beginner.map(c=>c.id),['en-words','en-grammar','ja-words','ja-grammar','ai']);
  for(const c of beginner){
    for(const k of ['id','title','subject','lang'])assert.ok(c[k],c.id+' '+k);
    for(const t of c.terms){
      assert.ok(c.stages.some(s=>s.id===t.stage),t.id+' stage');for(const k of ['term','meaning','rumi'])assert.ok(t[k],t.id+' '+k);
      if(c.type==='words'){for(const k of ['pos','example','exampleKo'])assert.ok(t[k],t.id+' '+k);assert.deepEqual(t.quizzes.map(q=>q.id.slice(-2)),['-m','-b']);assert.match(t.quizzes[1].prompt,/____/);}
      else{assert.equal(t.quizzes.length,1);assert.ok(t.asOf&&t.evidence&&Array.isArray(t.company),t.id);assert.match(t.quizzes[0].source,/^https:\/\//,t.id);}
    }
    c.lectures.forEach((l,i)=>{assert.equal(l.no,i+1);assert.equal(l.principles.length,3);assert.ok(l.body.at(-1).startsWith('자, 강의는 여기까지!'),l.id);
      assert.deepEqual(l.quizzes.map(q=>q.tier),['basic','basic','basic','mid','mid','mid'],l.id);});
    const qs=quizzesOf(c),at=[0,0,0,0];
    for(const q of qs){assert.equal(q.choices.length,4,q.id);assert.equal(new Set(q.choices.map(x=>x.trim())).size,4,q.id);assert.ok(Number.isInteger(q.answer)&&q.answer>=0&&q.answer<4,q.id);assert.ok(q.explain.length>=8&&q.source,q.id);at[q.answer]++;}
    for(const n of at)assert.ok(n/qs.length>=.2&&n/qs.length<=.3,`${c.id} answer positions ${at}`);
  }
  for(const c of COURSES.filter(c=>c.type==='words')){const words=c.terms.map(t=>t.term.toLowerCase());assert.equal(new Set(words).size,words.length,c.id+' repeats a word');}
});

test('question ids are unique across every course, the PM course included, and each resolves to its own course',()=>{
  const ids=COURSES.flatMap(c=>[...c.terms,...c.lectures,...quizzesOf(c)].map(x=>x.id));
  assert.equal(new Set(ids).size,ids.length);
  for(const c of COURSES){for(const q of c.lectures.flatMap(l=>l.quizzes))assert.equal(questionOf('concept',q.id).course,c.id);for(const q of c.terms.flatMap(t=>t.quizzes))assert.equal(questionOf('term',q.id).course,c.id);}
  assert.equal(labelOf(questionOf('term','enw-001-m')),'단어');assert.equal(labelOf(questionOf('concept','eg01-b1')),'문법');assert.equal(labelOf(questionOf('concept',COURSE.lectures[0].quizzes[0].id)),'강의');
});

test('a word or trivia stage opens when the stage before it is 70% solved; nothing else is served early',()=>{
  const en=courseById('en-words'),first=en.terms.filter(t=>t.stage==='en-w1').flatMap(t=>t.quizzes);
  assert.deepEqual(stageStatus(en,[]).map(s=>s.open),[true,false,false]);
  assert.equal(stageStatus(en,[])[0].need,Math.ceil(first.length*STUDY_RULES.stageRate));
  const almost=keysOf('term',first.slice(0,139)),enough=keysOf('term',first.slice(0,140));
  assert.deepEqual(stageStatus(en,almost).map(s=>s.open),[true,false,false]);
  assert.deepEqual(stageStatus(en,enough).map(s=>s.open),[true,true,false]);
  assert.equal(openKeys(en,[]).length,first.length);assert.equal(openKeys(en,enough).length,first.length*2);
  assert.deepEqual(stageStatus(en,enough,{...STUDY_RULES,stageRate:1}).map(s=>s.open),[true,false,false],'the strict option needs every question');
  const ai=courseById('ai'),aiFirst=ai.terms.filter(t=>t.stage==='ai-1').flatMap(t=>t.quizzes);
  assert.deepEqual(stageStatus(ai,keysOf('term',aiFirst.slice(0,7))).map(s=>s.open),[true,true,false]);
});

test('a grammar lecture opens its mid quizzes and the next lecture once its three basic quizzes are solved',()=>{
  const g=courseById('ja-grammar'),[l1,l2]=g.lectures,basic=l1.quizzes.slice(0,3);
  assert.deepEqual(openKeys(g,[]),keysOf('concept',basic));
  assert.deepEqual(lectureStatus(g,keysOf('concept',basic.slice(0,2))).slice(0,2).map(s=>[s.open,s.midOpen]),[[true,false],[false,false]]);
  const done=keysOf('concept',basic),st=lectureStatus(g,done);
  assert.deepEqual(st.slice(0,3).map(s=>[s.open,s.midOpen]),[[true,true],[true,false],[false,false]]);
  assert.deepEqual(openKeys(g,done),keysOf('concept',[...l1.quizzes,...l2.quizzes.slice(0,3)]));
  assert.ok(firstStepCleared(g,done));
});

test('tracks: the PM track waits for one cleared first step or earlier PM progress; old players stay on PM',()=>{
  const pm=trackById('pm'),fresh={solved:[],wrong:[]};
  assert.equal(trackOpen(pm,fresh),false);assert.equal(trackOpen(pm,fresh,{...STUDY_RULES,pmGate:'open'}),true);
  const g=courseById('en-grammar'),cleared={solved:keysOf('concept',g.lectures[0].quizzes.slice(0,3)),wrong:[]};assert.equal(trackOpen(pm,cleared),true);
  const old={solved:['concept:'+COURSE.lectures[0].quizzes[0].id],wrong:[]};assert.equal(trackOpen(pm,old),true);
  assert.equal(currentTrack(null,fresh).id,'en');assert.equal(currentTrack(null,old).id,'pm');assert.equal(currentTrack('pm',fresh).id,'en','a locked pick falls back');
  assert.equal(currentTrack('ai',fresh).id,'ai');assert.equal(currentTrack('nope',old).id,'pm');
  for(const t of TRACKS)for(const [course,kind] of [t.gacha,t.accel])assert.ok(courseById(course)&&allQuestions(kind,course).length,t.id);
});

test('game quizzes draw only open questions, most often unsolved ones; the PM draw is unchanged',()=>{
  const pool=quizPool('en-grammar','concept',[]);assert.equal(pool.length,3);
  const solved=[pool[0],pool[1]];let fresh=0;
  for(let i=0;i<200;i++){const k=drawKey(pool,solved);assert.ok(pool.includes(k));if(k===pool[2])fresh++;}
  assert.ok(fresh>120,'unsolved questions come first most of the time');
  assert.equal(drawKey(pool,[],()=>0,pool[0]),pool[1],'the last question shown is avoided');
  assert.equal(drawKey([],[]),null);assert.ok(questionByKey(drawKey(quizPool('ai','term',[]),[])).course==='ai');
  for(let i=0;i<30;i++)assert.equal(pickQuestion('concept').course,PM_ID);
});

test('a save can hold any course question; Rumi explains beginner questions with that course and its card',async()=>{
  const {createProfile,command,validateProfile,parseProfile}=await import('../src/profile.js');
  const p=createProfile(0),w=questionOf('term','jaw-001-b'),g=questionOf('concept','eg01-m1');
  assert.deepEqual(command(p,'answer',{kind:'term',id:w.id,choice:w.answer},0),{ok:true,correct:true});
  command(p,'answer',{kind:'concept',id:g.id,choice:(g.answer+1)%4},0);
  assert.ok(validateProfile(p));assert.deepEqual(parseProfile(JSON.stringify(p)).study.solved,['term:jaw-001-b']);
  assert.equal(parseProfile(JSON.stringify(p)).study.wrong[0].id,'eg01-m1');
  const ai=questionOf('term','ai-05-q');
  assert.match(personaFor(ai),/재미로 배우는 AI 상식/);assert.match(personaFor(ai),/## 실전에서는 이렇게 써/);assert.doesNotMatch(personaFor(ai),/시험에서는 이렇게 나와/);
  assert.match(personaFor({prompt:'x'}),new RegExp(COURSE.subject.replace(/[()]/g,'.')));
  assert.match(tutorPrompt(w,(w.answer+1)%4),/\[관련 단어\]/);assert.match(tutorPrompt(g,0),/\[관련 강의\] 제1강/);assert.match(tutorPrompt(ai,0),/\[관련 상식\]/);
});
