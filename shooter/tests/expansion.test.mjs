import { shoot } from '../danmaku.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import {Game} from '../engine.js';
import {ARTIFACTS,DIFFICULTIES,createProfile,dailyHeroes,heroAvailable,unlockHero,weekKey,claimDungeon,drawArtifact,loadoutStats,normalizeDifficulty,randomHero} from '../meta.js';
import {LIBRARY,makeQuestion,recordAnswer} from '../learning.js';
import {Renderer} from '../render.js';
import {HEROES} from '../content.js';
import {WEAPON_COEF as C} from '../arsenal.js';
import {bossCardHp} from '../spells.js';
import {finishBoss} from './helpers.mjs';
const tick=(g,t)=>{for(let i=0;i<t*60;i++)g.update(1/60);};
function target(g,x=225,y=200){g.spawnEnemy(x,y,{hp:100000,r:30,speed:0,fire:999,image:0});return g.enemies.at(-1);}
function combat(options={}){const g=new Game(options);g.phase='boss';g.player.x=g.player.targetX=225;g.player.y=g.player.targetY=400;return g;}
test('chain stays silent without targets and reacquires without petal fallback',()=>{const g=combat({hero:3});tick(g,.5);assert.equal(g.shots.length,0);assert.equal(g.stats.shots,0);const e=target(g);tick(g,.06);assert.ok(e.hp<e.maxHp);assert.ok(g.fx.beams.length>0,'lightning is drawn from the sky and from the hand');});
test('laser focus resets across a gap and creates no stored beam trails',()=>{const g=combat({weapon:1}),e=target(g);tick(g,2);assert.ok(e.lock>1.5);assert.ok(!g.effects.some(f=>f.type==='beam'));g.move(400,400);tick(g,.5);g.move(225,400);tick(g,.3);assert.ok(e.lock<.4);tick(g,5);assert.equal(e.lock,3.25);});
test('artifact catalog and legacy effects have live effects and stacking respects three distinct slots',()=>{
  assert.equal(ARTIFACTS.length,50);assert.deepEqual(['normal','rare','epic'].map(r=>ARTIFACTS.filter(a=>a.rarity===r).length),[24,18,6]);
  const base=combat(),e=target(base);base.damage(e,100,0,0);
  for(const [ids,expected] of [[['pendant'],120],[['dragon'],150],[['chocolate'],150]]){const g=combat({artifacts:ids}),t=target(g);if(ids[0]==='pendant')g.power=5;if(ids[0]==='dragon')g.player.lives=1;if(ids[0]==='chocolate')t.miniboss=true;g.damage(t,100,0,0);assert.equal(g.stats.damage,expected);}
  assert.deepEqual(loadoutStats(['frozen','dream','nail']).maxLife,5);assert.equal(loadoutStats(['nail']).maxLife,2);assert.equal(loadoutStats(['nail','crystal']).attack,1.3);
  assert.equal(loadoutStats(['spellbook','crown','core']).bomb,2);assert.equal(loadoutStats(['holy']).bombs,4);assert.equal(loadoutStats(['holy']).maxBombs,6);
  assert.equal(loadoutStats(['dream','dream']).maxLife,6);assert.equal(loadoutStats(['spellbook','crown','core','dream']).maxLife,4);
  const cloak=combat({artifacts:['cloak']});cloak.player.invincible=0;cloak.hitPlayer();assert.equal(cloak.player.invincible,4);
  const shield=combat({artifacts:['shield']});shield.player.invincible=0;shield.hitPlayer();assert.equal(shield.player.lives,3);assert.equal(shield.bombs,2);shield.bombs=0;shield.player.invincible=0;shield.hitPlayer();assert.equal(shield.player.lives,2);
  const fairy=combat({artifacts:['leaf'],hero:3});tick(fairy,.35);assert.ok(fairy.stats.shots>=2);assert.ok(fairy.shots.some(s=>s.homing));
  const blast=ids=>{const b=combat({artifacts:ids});b.power=1;const t=target(b);b.player.fire=999;b.bomb();for(let i=0;i<6*60;i++){b.player.fire=999;b.update(1/60);}return t.maxHp-t.hp;};
  assert.ok(Math.abs(blast(['spellbook','crown','core'])-blast([])*2)<1e-6);
});
test('madness mask cannot refund Jasmine, overlap, or exceed three uses per run',()=>{
  const g=combat({hero:3,artifacts:['mask','frozen','dream']});g.bombs=0;target(g);
  assert.equal(g.player.lives,6);assert.ok(g.bomb());assert.equal(g.player.lives,5);assert.equal(g.maskUses,1);
  assert.equal(g.bomb(),false);assert.equal(g.player.lives,5);assert.equal(g.maskUses,1);
  let successes=1;
  for(let i=0;i<99;i++){g.bombTime=0;if(g.bomb())successes++;}
  assert.equal(successes,3);assert.equal(g.stats.bombs,3);assert.equal(g.maskUses,3);assert.equal(g.player.lives,3);
  g.startStage(0,1);g.phase='boss';g.bombs=0;assert.equal(g.maskUses,3);assert.equal(g.bomb(),false);assert.equal(g.player.lives,3);
});
test('permanent and conditional attack artifacts add once while bomb bonuses stay separate',()=>{
  const mixed=combat({artifacts:['nail','crystal','chocolate']}),boss=target(mixed);boss.miniboss=true;mixed.damage(boss,100,0,0);assert.equal(mixed.stats.damage,180);
  const bomb=combat({artifacts:['nail','chocolate','spellbook']}),bombBoss=target(bomb);bombBoss.miniboss=true;bomb.damage(bombBoss,260,0,0,'bomb');assert.ok(Math.abs(bomb.stats.damage-260*1.75)<1e-9,'attack relics apply to bombs once; the bomb relic multiplies at the source');
});
test('all four special monsters produce their promised patterns',()=>{
  const empire=combat();const e=target(empire);e.special=0;empire.damage(e,1e6,e.x,e.y);assert.equal(empire.bullets.length,0);tick(empire,.8);assert.ok(empire.bullets.length>=10);
  const light=combat({stage:1}),s=target(light);s.special=1;light.damage(s,1e6,s.x,s.y);const offspring=light.enemies.filter(e=>e.offspring);assert.equal(offspring.length,3);assert.ok(offspring.every(e=>e.speed===170&&e.special===undefined));
  const dark=combat({stage:2}),d=target(dark);d.special=2;d.countdown=.1;tick(dark,.2);assert.ok(dark.bullets.length>=20);
  const chaos=combat({stage:5}),seed=target(chaos,225,200);seed.special=5;seed.fire=0;chaos.update(1/60);const big=chaos.bullets.find(b=>b.split);assert.equal(big.r,17);
  big.y=chaos.player.y-100;big.x=225;chaos.player.invincible=9;tick(chaos,.02);assert.equal(chaos.bullets.filter(b=>b.kind==='crystal').length,9);assert.ok(chaos.bullets.every(b=>!b.split));
});
test('revival is one attempt per whole dungeon and all heals respect loadout cap',()=>{const g=combat();g.player.lives=1;g.player.invincible=0;g.hitPlayer();assert.equal(g.phase,'defeat');assert.ok(g.revive(true));assert.equal(g.player.lives,2);g.player.lives=1;g.player.invincible=0;g.hitPlayer();assert.equal(g.revive(true),false);const low=combat({hero:3,artifacts:['nail']});low.bomb();low.collect('life');assert.equal(low.player.lives,2);const wrong=combat();wrong.player.lives=1;wrong.player.invincible=0;wrong.hitPlayer();assert.equal(wrong.revive(false),false);assert.equal(wrong.revive(true),false);});
test('calendar rotation and off-day unlock expire at the next local day',()=>{const p=createProfile();for(let d=14;d<21;d++){const date=new Date(2026,8,d,12);assert.deepEqual(dailyHeroes(date),d<16?[0,1]:d<18?[2,3]:d<20?[4,6]:[0,1,2,3,4,6]);}const mon=new Date(2026,8,14,23,59);assert.equal(heroAvailable(p,4,mon),false);unlockHero(p,4,mon);assert.ok(heroAvailable(p,4,mon));assert.equal(heroAvailable(p,4,new Date(2026,8,15)),false);});
test('invalid difficulty falls back to normal',()=>{assert.equal(normalizeDifficulty('easy'),'easy');assert.equal(normalizeDifficulty('normal'),'normal');assert.equal(normalizeDifficulty('hard'),'hard');assert.equal(normalizeDifficulty('unknown'),'normal');assert.equal(normalizeDifficulty(undefined),'normal');});
test('six weekly claims across difficulties, hard awards two tickets, fixed odds',()=>{const p=createProfile(),sunday=new Date(2026,8,20,23,59),monday=new Date(2026,8,21);assert.notEqual(weekKey(sunday),weekKey(monday));for(let d=0;d<6;d++){assert.ok(claimDungeon(p,d,'hard',sunday));assert.equal(claimDungeon(p,d,'easy',sunday),null);}assert.equal(p.tickets.length,12);assert.ok(claimDungeon(p,0,'easy',monday));assert.equal(p.tickets.length,13);const reload=createProfile(JSON.parse(JSON.stringify(p)));assert.equal(claimDungeon(reload,0,'normal',monday),null);for(const mode of DIFFICULTIES){const profile=createProfile();profile.tickets=[{difficulty:mode.id,dungeon:0}];let calls=0;const result=drawArtifact(profile,()=>calls++===0?.149:0);assert.equal(result.artifact.rarity,'rare');assert.equal(profile.tickets.length,0);assert.equal(drawArtifact(profile),null);}});
test('library uses actual Card content, grammar lecture references and persistent mistakes',()=>{assert.equal(LIBRARY.grammar.length,35);assert.ok(LIBRARY.vocab.length>300);assert.ok(LIBRARY.collocation.length>=130);for(const kind of ['vocab','collocation','grammar'])for(const n of [0,.13,.53,.999]){const q=makeQuestion(kind,()=>n);assert.ok(q.options.includes(q.answer));assert.equal(new Set(q.options).size,q.options.length);if(kind==='grammar')assert.ok(q.lecture.content.length>100);const p=createProfile();recordAnswer(p,q,'wrong');assert.equal(p.learning.mistakes.length,1);recordAnswer(p,q,q.answer);assert.equal(p.learning.mistakes.length,0);assert.equal(p.learning.total,2);assert.equal(p.learning.correct,1);}});
test('each difficulty changes actual health and projectile speed, later dungeons scale',()=>{const hp=[],speed=[];for(const mode of DIFFICULTIES){const g=combat({mode:mode.id}),e=target(g);hp.push(e.maxHp);shoot(g, 0,0,0,100);speed.push(g.bullets[0].vx);}assert.ok(hp[0]<hp[1]&&hp[1]<hp[2]);assert.ok(speed[0]<speed[1]&&speed[1]<speed[2]);});
// Every piece of beam light drawn, as [x, y, width, height]: body and narrowing foot of the halo, then of the core.
const sunBeam=g=>{const rects=[],c={fillRect(){},drawImage:(...v)=>rects.push(v.slice(-4))};Renderer.prototype.drawSunBeam.call({c,glowAt(){},beamArt:()=>({}),art2d:()=>null},g,0);return rects;};
test('the sun beam follows the player on every frame and disappears with the weapon',()=>{const g=combat({weapon:1});target(g);g.fire(.01);const middle=r=>r[0]+r[2]/2;for(const x of [225,370]){g.player.x=x;const rects=sunBeam(g);assert.equal(rects.length,4);assert.ok(rects.every(r=>Math.abs(middle(r)-x)<1e-9));}g.ws.beam=null;assert.equal(sunBeam(g).length,0);});
test('frost slows movement, snowflakes jump, and midnight marks explode on three hits',()=>{
 const frost=combat({hero:4});const e=target(frost,225,260);e.speed=100;tick(frost,.4);assert.ok(e.slow>0);const old=e.y;tick(frost,.3);assert.ok(e.y-old<30);
 const snow=combat({hero:4,weapon:1});const a=target(snow,225,260),b=target(snow,320,250);tick(snow,2);assert.ok(a.hp<a.maxHp&&b.hp<b.maxHp);
 const midnight=combat({hero:5,weapon:1});const t=target(midnight,225,260);let marked=false;for(let i=0;i<84;i++){midnight.update(1/60);marked||=midnight.effects.some(e=>e.type==='clockmark');}assert.ok(marked);assert.ok(t.hp<t.maxHp-150);
});
test('all imported grammar and collocation questions have valid options and lecture links',()=>{for(const q of LIBRARY.collocation){assert.ok(q.options.includes(q.answer),`collocation ${q.id}`);assert.ok(q.question&&q.expression&&q.meaning);}for(const l of LIBRARY.grammar)for(const q of l.quizzes){assert.ok(q.options.includes(q.answer));assert.ok(LIBRARY.grammar.some(t=>t.id===q.lecture_id));}});
test('final quiz adds ten percent exactly once, and declining still completes the dungeon',()=>{
  const g=combat();g.room=2;g.phase='quiz';g.score=12345;const lives=g.player.lives,bombs=g.bombs;
  assert.equal(g.completeQuiz('life'),false);assert.ok(g.completeQuiz('score'));assert.equal(g.score,17580);assert.equal(g.scoreBonus,1235);assert.equal(g.rankBonus,4000);
  assert.equal(g.completeQuiz('score'),false);assert.equal(g.player.lives,lives);assert.equal(g.bombs,bombs);
  const skip=combat();skip.room=2;skip.phase='quiz';skip.score=456;assert.ok(skip.completeQuiz());assert.equal(skip.phase,'victory');assert.equal(skip.score,4456);
});
test('boss combat resets combo, ignores its multiplier and adds exact time and rank bonuses at victory',()=>{
  const g=combat();g.phase='wave';g.combo=49;g.comboTime=2;g.spawnBoss();assert.equal(g.combo,0);assert.equal(g.comboTime,0);
  g.bossElapsed=20;g.bullets=Array.from({length:80},()=>({x:0,y:0}));finishBoss(g);
  const card=g.spellBonusTotal;assert.ok(card>4000,'breaking a spell card unhurt pays a bonus');
  assert.equal(g.score,15000+card);assert.equal(g.combo,0);assert.equal(g.bullets.length,0);
  g.phase='quiz';g.room=2;g.completeQuiz();assert.equal(g.timeBonus,15000);assert.equal(g.rankBonus,4000);assert.equal(g.score,34000+card);
  for(const [seconds,deaths,timeBonus,rankBonus] of [[60,0,15000,4000],[80,1,10000,2000],[100,4,5000,0],[100.01,0,0,4000]]){
    const run=combat();run.room=2;run.phase='quiz';run.bossClearTime=seconds;run.stats.deaths=deaths;run.completeQuiz();assert.equal(run.timeBonus,timeBonus);assert.equal(run.rankBonus,rankBonus);
  }
});
test('combo countdown freezes between targets, during quizzes and between rooms',()=>{
  const g=combat();g.combo=15;g.comboTime=1;tick(g,2);assert.equal(g.combo,15);assert.equal(g.comboTime,1);
  const e=target(g);g.phase='quiz';tick(g,5);assert.equal(g.comboTime,1);
  g.phase='clear';tick(g,.5);assert.equal(g.comboTime,1);g.phase='boss';tick(g,.4);assert.ok(g.comboTime<.7);
  e.hp=0;const remaining=g.comboTime;tick(g,.5);assert.equal(g.comboTime,remaining);
  target(g);tick(g,1);assert.equal(g.combo,0);
});
test('hidden heroes never unlock into normal rotation; random can draw every hidden hero',()=>{
  const p=createProfile(),date=new Date(2026,8,13,12);
  for(const h of [5,7,8]){unlockHero(p,h,date);p.unlocks[h]='2026-09-13';assert.equal(heroAvailable(p,h,date),false);}
  for(let i=0;i<9;i++)assert.equal(randomHero(()=>(i+.5)/9),i);
});
test('new hitboxes, life caps and Zeke movement speed are reflected in the simulation',()=>{
  for(const h of [4,6])assert.equal(combat({hero:h}).player.radius,4);
  for(const h of [2,7])assert.equal(combat({hero:h}).player.radius,6);
  for(const h of [5,7,8])assert.equal(combat({hero:h}).maxLife,5);
  const z=combat({hero:2});z.move(225,800);z.update(.05);assert.equal(z.player.y,455);
});
test('health tuning applies difficulty, dungeon and elite/boss multipliers exactly once',()=>{
  for(const [i,prior,multiplier] of [[0,.76,1.1],[1,1,1.15],[2,1.3,1.2]]){
    const g=combat({mode:DIFFICULTIES[i].id});g.spawnEnemy(0,0,{hp:100});g.spawnEnemy(0,0,{hp:100,elite:true});
    assert.ok(Math.abs(g.enemies[0].hp-100*prior*multiplier*1.12)<1e-9);
    assert.ok(Math.abs(g.enemies[1].hp/g.enemies[0].hp-1.2)<1e-9);
    g.spawnBoss();g.boss.cardHp.forEach((hp,card)=>assert.ok(Math.abs(hp-bossCardHp(0,card)*g.difficulty.hp)<1e-9));assert.equal(g.boss.maxHp,g.boss.cardHp[0]);
  }
});
test('golden magnet attracts items beyond ordinary range and respects pickup bounds',()=>{
  const plain=combat(),magnet=combat({artifacts:['magnet']});
  for(const g of [plain,magnet]){g.drop(225,80,'power');g.pickups[0].vx=0;g.update(.05);}
  assert.ok(magnet.pickups[0].y>plain.pickups[0].y+10);
  const p=magnet.powerPoints;tick(magnet,1);assert.ok(magnet.powerPoints>p);
});
test('Luna cuts in a beat of three, then breathes and leaves a window for incoming bullets',()=>{
  const g=combat({hero:1,weapon:1}),at=[];target(g,225,g.player.y-120);const effect=g.effect.bind(g);let t=0;
  g.effect=(type,o)=>{if(type==='slash')at.push([t,o.beat]);return effect(type,o);};
  for(;t<2.9;t+=1/120){g.fire(1/120);for(const e of g.timers.splice(0))e.fn();}
  assert.deepEqual(at.map(a=>a[1]),[0,1,2,0,1,2,0]);
  const gaps=at.slice(1).map((a,i)=>a[0]-at[i][0]);gaps.forEach((gap,i)=>assert.ok(Math.abs(gap-[.27,.27,.8][i%3])<.02,`gap ${i}: ${gap}`));
});
test('laser reaches top of viewport in both damage and all rendered layers',()=>{
  const g=combat({weapon:1}),e=target(g,225,2);g.fire(.01);assert.ok(e.hp<e.maxHp);
  const rects=sunBeam(g);assert.equal(rects.length,4);
  for(const [body,foot] of [rects.slice(0,2),rects.slice(2)]){
    assert.equal(body[1],0);assert.equal(foot[1],body[3],'no gap between the body and its foot');assert.deepEqual([foot[0],foot[2]],[body[0],body[2]]);
    assert.ok(Math.abs(foot[1]+foot[3]-(g.player.y-8))<1e-9,'the foot ends behind her');
  }
});
test('Rumi and Sisters use their table coefficients with a fixed cadence',()=>{
  const rumi=combat({hero:0});rumi.power=1;rumi.player.fire=0;rumi.fire(.001);assert.ok(Math.abs(rumi.shots[0].damage-12.5*C.homing)<1e-9);assert.ok(rumi.player.fire>0&&rumi.player.fire<.4);
  const laser=combat({hero:0,weapon:1}),laserTarget=target(laser,225,200);laser.power=1;laser.player.fire=0;laser.fire(.001);assert.ok(Math.abs(laserTarget.maxHp-laserTarget.hp-12.5*C.laser*1.015)<1e-9);assert.equal(laser.player.fire,.075);
  const promise=combat({hero:7}),haven=combat({hero:7,weapon:1});for(const g of [promise,haven]){g.power=1;g.player.fire=0;g.fire(.001);}
  assert.ok(Math.abs(promise.shots[0].damage-12.5*C.promise)<1e-9);assert.equal(promise.player.fire,.20);
  assert.ok(Math.abs(haven.shots[0].damage-12.5*C.haven)<1e-9);assert.ok(Math.abs(haven.shots[0].zoneDamage-12.5*C.havenField)<1e-9);assert.equal(haven.player.fire,.42);
});
test('new weapon descriptions omit P5 callouts while their mechanics remain active',()=>{
  assert.ok(HEROES.slice(4).flatMap(hero=>hero.weapons).every(weapon=>!weapon.description.includes('P5')));
});
test('night and sanctuary zones persist, deal damage and do not stack without limit',()=>{
  for(const h of [6,7]){const g=combat({hero:h,weapon:1}),e=target(g,225,200);tick(g,4);assert.ok(g.zones.length>0);assert.ok(g.zones.length<=8);assert.ok(g.stats.damage>200);const before=e.hp;g.player.fire=999;tick(g,.4);assert.ok(e.hp<before);g.startStage(0,1);assert.equal(g.zones.length,0);}
});
test('time orbit deals high damage at a safe offset, transformation expires and costs a bomb',()=>{
  const orbit=combat({hero:8,weapon:1});target(orbit,225,280);tick(orbit,3);assert.ok(orbit.stats.damage/3>250);
  orbit.player.invincible=0;const bombs=orbit.bombs;assert.ok(orbit.bomb());assert.equal(orbit.bombs,bombs-1);assert.equal(orbit.bombTime,10);assert.equal(orbit.player.invincible,2);assert.equal(orbit.bombInvincibility,2);
  tick(orbit,2.1);assert.ok(orbit.shots.some(s=>s.type==='darkglass'));assert.equal(orbit.player.invincible,0);assert.equal(orbit.bomb(),false);
  tick(orbit,8.1);assert.equal(orbit.bombTime,0);tick(orbit,3);assert.ok(!orbit.shots.some(s=>s.type==='darkglass'));
});
test('Time Magician keeps ten-second transformation but its surrounding bloom ends with two-second immunity',()=>{
  const g=combat({hero:8});g.bomb();g.bombTime=7;g.bombElapsed=3;let sprites=0;
  Renderer.prototype.drawBomb.call({c:{},art:{},height:900,sprite(){sprites++;}},g);
  assert.equal(sprites,0);assert.equal(g.bombDuration,10);assert.equal(g.bombInvincibility,2);
});
