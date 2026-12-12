import { shoot, column, row } from '../danmaku.js';
import { readSave } from '../save.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import {Game,CORONA_DAMAGE} from '../engine.js';
import {BOMB_SPECS,WEAPON_COEF} from '../arsenal.js';
import {bossCardHp} from '../spells.js';
import {finishBoss,startCard} from './helpers.mjs';
import {DUNGEONS} from '../content.js';
import {createProfile,consumeRandom,randomRemaining,randomHero,RANDOM_DAILY_LIMIT,claimDungeon,drawArtifact,loadoutStats,recordDungeonClear,achievementProgress} from '../meta.js';
const tick=(g,t,dt=1/60)=>{for(let elapsed=0;elapsed<t-1e-9;elapsed+=dt)g.update(Math.min(dt,t-elapsed));};
function combat(options={}){const g=new Game(options);g.phase='boss';g.player.x=g.player.targetX=225;g.player.y=g.player.targetY=500;g.player.invincible=0;return g;}
function target(g,x=225,y=150,r=25){g.spawnEnemy(x,y,{hp:1e7,r,speed:0,fire:999,image:0});return g.enemies.at(-1);}
test('random is uniform over all nine heroes and limited to three persisted reveals per local day',()=>{
 for(let i=0;i<9;i++)assert.equal(randomHero(()=>(i+.5)/9),i);
 let p=createProfile();const today=new Date(2026,8,14,23,59),tomorrow=new Date(2026,8,15);
 for(let i=0;i<RANDOM_DAILY_LIMIT;i++){assert.equal(consumeRandom(p,()=>(i+.5)/9,today),i);p=createProfile(JSON.parse(JSON.stringify(p)));}
 assert.equal(randomRemaining(p,today),0);
 assert.equal(consumeRandom(p,()=>{throw Error('exhausted draw must not roll')},today),null);
 assert.equal(randomRemaining(p,tomorrow),RANDOM_DAILY_LIMIT);assert.equal(consumeRandom(p,()=>.99,tomorrow),8);assert.equal(randomRemaining(p,tomorrow),RANDOM_DAILY_LIMIT-1);
});
test('old Chaos claims and tickets migrate once and all ticket rarities use the same 15 percent base boundary',()=>{
 const date=new Date(2026,8,14),old={version:2,claims:{'2026-09-14:3':'hard'},tickets:[{dungeon:3,difficulty:'hard'}]};
 const p=readSave({ campaign: old }).campaign;assert.equal(p.claims['2026-09-14:5'],'hard');assert.equal(p.claims['2026-09-14:3'],undefined);assert.equal(p.tickets[0].dungeon,5);
 assert.equal(claimDungeon(p,5,'hard',date),null);assert.equal(claimDungeon(p,3,'hard',date).count,2);assert.equal(p.tickets.length,3);
 assert.deepEqual(createProfile(JSON.parse(JSON.stringify(p))),p);
 for(const difficulty of ['easy','normal','hard'])for(const [chance,rarity] of [[.1499,'rare'],[.15,'epic'],[.16,'normal']]){
   const q=createProfile();q.tickets=[{dungeon:0,difficulty}];let n=0;assert.equal(drawArtifact(q,()=>n++===0?chance:0).artifact.rarity,rarity);
 }
});
test('movement and initial power artifacts add together without changing hitbox or later-stage power',()=>{
 assert.equal(loadoutStats(['mirror','boots']).speed,-100);
 for(const [ids,speed] of [[[],1250],[['mirror'],950],[['boots'],1450],[['mirror','boots'],1150]]){
  const g=combat({artifacts:ids});g.move(225,800);g.update(.05);assert.equal(g.player.y,500+speed*.05);
 }
 const g=combat({artifacts:['origin']});assert.equal(g.power,2);g.power=4;g.startStage(0,1);assert.equal(g.power,4);
});
test('light and dark fairies each fire independently with identical damage',()=>{
 const damage=[];
 for(const artifacts of [['leaf'],['mirror'],['leaf','mirror']]){
  const g=combat({hero:3,artifacts});g.player.fire=999;const e=target(g,225,250,80);tick(g,3);damage.push(e.maxHp-e.hp);
 }
  assert.ok(damage[0]>0);assert.equal(damage[0],damage[1]);assert.ok(Math.abs(damage[2]-damage[0]*2)<1e-6);
  const shot=combat({artifacts:['leaf']});shot.player.fire=999;shot.update(.01);assert.equal(shot.shots[0].damage,15);
});
test('stage recovery triggers once before optional quiz, also on final boss and respects caps',()=>{
 const g=combat({artifacts:['will','moonlight']});g.player.lives=1;g.bombs=0;g.phase='wave';g.clearRoom();g.clearRoom();assert.equal(g.player.lives,2);assert.equal(g.bombs,1);
 g.phase='quiz';g.completeQuiz();g.phase='wave';g.clearRoom();assert.equal(g.player.lives,3);assert.equal(g.bombs,2);
 g.startStage(0,2);g.spawnBoss();finishBoss(g);assert.equal(g.player.lives,4);assert.equal(g.bombs,3);
 g.roomRecovered=false;g.player.lives=g.maxLife;g.bombs=g.maxBombs;g.recoverRoom();assert.equal(g.player.lives,g.maxLife);assert.equal(g.bombs,g.maxBombs);
});
test('shortened bombs retain damage budgets at different frame steps and Night pays a power level',()=>{
 // 2026-12-11: nine different motions, one damage band (about two to two and a half
 // times the old one, like boss health). Fixed 60 Hz totals on one target at P3.
 const totals=[2795,2600,2500,1815,2115,2804,3290,2800,300];
  for(const dt of [1/60,.05])for(let hero=0;hero<9;hero++){
  const g=combat({hero});g.player.fire=999;target(g);g.power=3;g.bomb();
   assert.equal(g.bombDuration,BOMB_SPECS.heroes[hero].duration);assert.equal(g.player.invincible,BOMB_SPECS.heroes[hero].invuln);
  if(hero===6)assert.equal(g.power,2);g.hitstop=0;tick(g,g.bombDuration+1.2,dt);
  // Zeke's burn ticks every .2 s, so a coarse step may lose one tick; the game itself always runs at 60 Hz.
  assert.ok(Math.abs(g.stats.damage-totals[hero])<=(dt>.02&&hero===2?125:1e-5),`${hero} at ${dt}: ${g.stats.damage}`);assert.equal(g.bombTime,0);
 }
});
test('Corona replaces every hero ultimate including healing, power cost, freeze and transformation',()=>{
 for(let hero=0;hero<9;hero++){
  const g=combat({hero,artifacts:['sun']});g.player.fire=999;g.player.lives=1;g.power=3;target(g);g.bomb();
   assert.equal(g.bombTime,1);assert.equal(g.player.invincible,1);const sun=CORONA_DAMAGE*(hero===2?1.2:1);assert.equal(g.stats.damage,sun);assert.equal(g.player.lives,1);assert.equal(g.power,3);assert.equal(g.frostTime,0);
   g.hitstop=0;tick(g,1.1);assert.equal(g.stats.damage,sun);assert.equal(g.bombTime,0);
  }
  const g=combat({artifacts:['sun','spellbook','core']});target(g);g.bomb();assert.equal(g.stats.damage,CORONA_DAMAGE*1.7);
});
test('Snow slow remains useful for five seconds after bomb immunity ends',()=>{
  const g=combat({hero:4});g.player.fire=999;g.bomb();g.hitstop=0;tick(g,3);assert.ok(g.frostTime>4.99);assert.ok(g.player.invincible<1e-8);
 shoot(g, 20,200,Math.PI/2,100);tick(g,1);assert.ok(Math.abs(g.bullets[0].y-235)<1e-7);tick(g,4.1);assert.equal(g.frostTime,0);
});
test('Night large shot retains its size, gains damage and does not track an off-axis enemy',()=>{
 const g=combat({hero:6});target(g,400,150);g.fire(.01);const shot=g.shots[0];assert.equal(shot.r,28.8);assert.ok(Math.abs(shot.damage-12.5*WEAPON_COEF.nightmoon)<1e-8);assert.ok(!shot.homing);tick(g,.2);assert.equal(shot.x,225);
});
test('the stopped clocks erase the bullets under them on every tick, and nothing farther out',()=>{
 const g=combat({hero:8,weapon:1});g.player.fire=999;tick(g,.1);const c=g.orbitCenters()[0];g.bullets=[];
 const base={vx:0,vy:0,age:0,angle:0,r:5,kind:'orb',shape:'orb',color:'#fff',speedScale:1};
 for(let i=0;i<30;i++){const q=g.orbitCenters()[0];g.bullets.push({...base,x:q.x,y:q.y});g.update(1/60);}
 const near=g.stats.cancelled;assert.ok(near>0,'a tick cut the bullets on the clock');
 g.bullets=[{...base,x:c.x,y:60}];for(let i=0;i<60;i++)g.update(1/60);assert.equal(g.bullets.length,1);assert.equal(g.stats.cancelled,near);
});
test('orbit sweeps fast movement and each enemy and each orb has its own damage cooldown',()=>{
 const g=combat({hero:8,weapon:1});g.player.x=g.player.targetX=30;
 const center=g.orbitCenters()[0],a=target(g,center.x,center.y),b=target(g,center.x+3,center.y);
 g.update(.001);assert.ok(a.hp<a.maxHp&&b.hp<b.maxHp);// The clocks tick like a second hand, so keep the target under the moving hand.
 const first=a.hp,ride=seconds=>{for(let i=0;i<seconds*60;i++){const c=g.orbitCenters()[0];a.x=c.x;a.y=c.y;g.update(1/60);}};
 ride(.10);assert.equal(a.hp,first);ride(.05);assert.ok(a.hp<first);
 const fast=combat({hero:8,weapon:1});fast.player.x=fast.player.targetX=30;const initial=fast.orbitCenters()[0];const crossed=target(fast,initial.x-80,initial.y,1);
 // Radius endpoints miss; relative sweep must still catch an enemy crossed in this frame.
 const before={x:initial.x-160,y:initial.y};fast.orbitHits=[new WeakMap(),new WeakMap()];
 fast.updateOrbit([before,{x:-999,y:-999}]);assert.ok(crossed.hp<crossed.maxHp);
 const size=fast.orbitCenters();assert.ok(Math.abs(size[0].x-size[1].x-230)<1e-6);
});
test('forest teleports after a visible warning and sea projectiles reflect only for their lifetime',()=>{
 const g=combat({stage:3});g.player.fire=999;const e=target(g,60,130);e.special=3;e.move='sentry';tick(g,2.4);assert.ok(e.teleportTarget);assert.ok(g.effects.some(f=>f.type==='teleport'));const old=e.x;tick(g,.7);assert.notEqual(e.x,old);
 const sea=combat({stage:4});sea.player.fire=999;shoot(sea, 443,200,0,200,{r:6,ricochet:5});tick(sea,.05);assert.ok(sea.bullets[0].vx<0);
 const bullet=sea.bullets[0];bullet.age=5.01;bullet.x=443;bullet.vx=200;tick(sea,.05);assert.ok(bullet.vx>0);
});
test('only Poseidon aims a warned horizontal and vertical cross at once, and both axes can hit',()=>{
 // His two currents come in from the left and top edges and meet on the player.
 const crossing=ls=>ls.some(l=>l.x===-10&&Math.abs(Math.sin(l.angle))<.01)&&ls.some(l=>l.y===-10&&Math.abs(Math.cos(l.angle))<.01);
 for(let stage=0;stage<6;stage++){
  let cross=false;for(let card=0;card<3;card++){const g=startCard(Game,{stage},card);for(let i=0;i<9*60;i++){g.update(1/60);if(crossing(g.lasers)){cross=true;assert.ok(g.lasers.every(l=>l.warn>=.75));}}}
  assert.equal(cross,stage===4,`stage ${stage}`);
 }
 for(const axis of ['horizontal','vertical']){
  const g=combat({stage:4});(axis==='horizontal'?row:column)(g,axis==='horizontal'?g.player.y:g.player.x,30,{warn:1.4});g.hazards[0].age=1.3;g.player.fire=999;
  g.update(.05);assert.equal(g.player.lives,3);tick(g,.1);assert.equal(g.player.lives,2);
 }
});
test('boss health rises in steps from dungeon to dungeon',()=>{
 assert.equal(DUNGEONS.filter(d=>!d.challengeOnly&&!d.event).length,6);const totals=DUNGEONS.slice(0,6).map((_,stage)=>[0,1,2].reduce((sum,card)=>sum+bossCardHp(stage,card),0));
 assert.ok(totals.every((hp,i)=>i===0||hp>totals[i-1]));assert.equal(totals[5],25000);
 const g=combat({stage:2});g.player.fire=999;const e=target(g);e.special=2;e.countdown=3;tick(g,2.9);assert.equal(g.bullets.length,0);tick(g,.15);assert.equal(g.bullets.length,20);
});
test('one abyss achievement per dungeon grants three crystals once',()=>{
 const profile=createProfile();
 for(let dungeon=0;dungeon<12;dungeon++){
   assert.equal(recordDungeonClear(profile,3,0,dungeon,'hard'),true);
   assert.equal(profile.dreamShards,dungeon*3);
   assert.equal(recordDungeonClear(profile,3,0,dungeon,'abyss'),true);
   assert.equal(profile.dreamShards,(dungeon+1)*3);
   assert.equal(recordDungeonClear(profile,2,1,dungeon,'abyss'),true);
   assert.equal(profile.dreamShards,(dungeon+1)*3);
 }
 assert.equal(achievementProgress(profile).length,12);
 assert.ok(achievementProgress(createProfile(JSON.parse(JSON.stringify(profile)))).every(row=>row.complete));
 assert.equal(recordDungeonClear(profile,3,0,12,'abyss'),false);
});
test('power drops follow destroyed value: seven points or an elite each give one at 90 percent',()=>{
 // 2026-12-11: rooms are scripted with many small fighters, so "every fourth kill" became
 // "every seven points" (small fighter 1, gunner 2, sniper 3, turret 4). Elites are unchanged.
 for(const [value,elite,chance] of [[1,false,1/7],[4,false,4/7],[1,true,1]]){
  let dropped=0;const g=combat();g.drop=(_x,_y,type)=>{if(type==='power')dropped++;};
  for(let i=0;i<2100;i++){g.enemies=[];const e=target(g,100,100);e.elite=elite;e.dropValue=value;g.damage(e,1e9,e.x,e.y);}
  const rate=dropped/(2100*chance);assert.ok(rate>.84&&rate<.96,`${value}/${elite}: ${rate}`);
 }
});
test('challenge ordinary enemies drop power at about twenty percent while elites keep legacy drops',()=>{
 let ordinary=0,elite=0;const g=combat({challenge:true});g.drop=(_x,_y,type)=>{if(type==='power')(g.__elite?elite++:ordinary++);};
 for(let i=0;i<4000;i++){g.enemies=[];const e=target(g,100,100);g.__elite=false;g.damage(e,1e9,e.x,e.y);}
 for(let i=0;i<1000;i++){g.enemies=[];const e=target(g,100,100);e.elite=true;g.__elite=true;g.damage(e,1e9,e.x,e.y);}
 assert.ok(ordinary/4000>.18&&ordinary/4000<.22,`${ordinary}/4000`);assert.ok(elite/1000>.86&&elite/1000<.94,`${elite}/1000`);
});
