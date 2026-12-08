// Authored ultimate values. Engine exports remain compatible for tools and reports.
export const DEATHHAND=Object.freeze({base:4,perDebuff:4,radius:180,critDamage:.5});
export const FINISHER_DELAY = .3;
// Field-wide ultimate buffs. They multiply with placement auras, so they stay modest.
export const ULT_BUFF=Object.freeze({haste:{speed:.35,seconds:10},awaken:{power:.4,seconds:10},march:{speed:.2,seconds:10},festive:{speed:.2,seconds:6},radiance:{power:.5,seconds:10},harmony:{power:.25,speed:.25,seconds:10},echo:{ratio:.65,seconds:10}});
export const STARFALL_FACTOR=.5,THUNDER_FACTOR=8;
export const QUAKE_FACTOR=2.4;
export const WINTER_EXPOSURE=.15;
// Burn from basic attacks (trait, venom, red joker, flame floor) and from ultimates. The ember relic spread keeps its own 3 s.
export const BURN=Object.freeze({attack:.3,attackSeconds:4,skill:.7,skillSeconds:7});
// Time Magician trauma form: fixed power and speed while the buff lasts.
export const TRAUMA=Object.freeze({power:1.5,speed:.35});
export const SNOW_RABBIT=Object.freeze({slow:.35,trainingSlow:.02,freeze:2,skillSlow:.5,seconds:6});
export const WINTER_COURT=Object.freeze({slow:.5,seconds:6,killFreeze:.8});
// Behemoth: three 6x shocks, half a second apart, around one random enemy.
// queue: how many casts' worth of pending shocks a save may hold (each cast queues three). Casting is not locked,
// so plenty of starlight (high spring bed, test builds, smart auto) can stack several casts inside 1.25 s.
export const CRUSH=Object.freeze({factor:6,radius:112.5,trainingRadius:.05,hits:3,first:.25,gap:.5,queue:24});
// Opening artillery: charge on the actual body, then read live power/targets at release.
// Flight is presentation travel, not another five-second damage snapshot.
export const GOLD_DRAGON=Object.freeze({opening:10,bonus:1,charge:5,factor:22,radius:180,flight:.62});
// Galaxy whale harvests divine marks into the blast (8x, +100% per mark, 3 marks = 32x) and does not stun.
export const WHALE=Object.freeze({factor:8,perMark:1});
// Rumi's hidden dream form: a 5★ Rumi casts it instead of the echo (same starlight). Sun, moon and star
// strike the whole field in turn, then imagination becomes real. Not in the hero sheet; the battle peek shows it.
export const RUMI_DREAM=Object.freeze({rank:5,name:'꿈의 형태',phases:Object.freeze([{at:.45,factor:12},{at:1,factor:12},{at:1.55,factor:12},{at:2.3,factor:14}])});
// Immediate gold from the Queen's ultimate. +50% of this wave's base income is edictWave, once per wave.
export const QUEEN_TAX=20;
// Doom's black market: 7x base (+1x per training level), +1x for every 40 gold left after paying, up to +5x.
export const fortuneFactor=(goldAfter,level=0)=>7+level+Math.min(5,Math.floor(Math.max(0,goldAfter)/40));
export const executeThresholdFor=k=>Math.min(.5,.4+(k-1)*.2);
// The highest-rank Cinderella carries the solo bonus; ties keep the oldest.
// The true Cinderella (highest rank, then oldest) carries the clock. Every attack moves it one hour
// (three during the ultimate); the twelfth strikes the midnight bell on the boss, or on the target.
export const CINDERELLA=Object.freeze({top:1.5,bell:10,splash:3,radius:150,ult:3,haste:.5});
// Underdog (노멀 덱 다크호스) and Toffee Apple (저축 폭탄): numbers from docs/plans/UPCOMING_BALANCE.md.
export const UNDERDOG=Object.freeze({bonus:1,factor:10,stun:2});
export const APPLEBOMB=Object.freeze({factor:18,max:5,trigger:80,stun:3,radius:200,bloom:.3});
// Sunflower: one shared stack (0..3) of sunlight, +1 when a wave ends while a sunflower stands on the board. Its basic
// attack bursts around the target with the radius of the current stack; Solar Flare spends the whole stack.
export const SUNFLOWER=Object.freeze({max:3,radius:Object.freeze([0,30,60,90]),base:2,per:4});
// Five colours, including the initial red, unlock the Chaos Roulette. Casting it is what enters Chaos.
export const JOKER=Object.freeze({colors:Object.freeze(['red','blue','green','white','black']),all:31,chaosCost:100,roulette:3,chaosRoulette:6,burn:.3,slow:.2,exposure:.06});
export const REQUIEM=Object.freeze({factor:9});
export const LEMONADE=Object.freeze({seconds:4});
// Ash burns the lowest other ally (an immune pick is guarded, not skipped), then hits the densest pack inside the radius.
export const ARMAGEDDON=Object.freeze({factor:22,radius:180});
// Venom Plague strikes for 3x, stacks poison, then burn and poison ticks deal double (1+amp) for the buff.
export const VENOM_PLAGUE=Object.freeze({factor:3,stacks:3,seconds:10,amp:1});
