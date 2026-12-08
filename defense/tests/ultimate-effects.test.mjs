import test from 'node:test';
import assert from 'node:assert/strict';
import * as E from '../src/combat/engine.js';
import {DEFAULT_DECK} from '../src/content.js';

function arena({artifacts=['tide'],sand=0}={}){
  const s=E.newRun({deck:DEFAULT_DECK,artifacts,seed:33,crit:null}),template=s.board.find(Boolean);
  s.board.fill(null);s.board[12]={...template,hero:'snow_rabbit',uid:s.nextId++,cooldown:999};
  s.queue=[{kind:'grunt',hp:1e8}];s.spawnIn=0;E.step(s,.001);
  s.enemies[0].speed=0;s.enemies[0].progress=1200;s.queue=[{kind:'grunt',hp:1e8}];s.spawnIn=999;
  s.gauge=120;s.sandStore=sand;return s;
}

test('damage previews use the same paid wallet as casting, including Tide, lantern and stored sand',()=>{
  for(const options of [{},{artifacts:['tide','lantern']},{sand:50},{artifacts:['tide','lantern'],sand:50}]){
    const s=arena(options),raw=E.serialize(s),preview=E.castPreview(s,'snow_rabbit');
    assert.equal(E.serialize(s),raw,'preview must not spend resources or change the run');
    const shown=Number(preview.lines[0].match(/([\d,]+) 피해/)[1].replaceAll(',',''));
    const before=s.stats.damage;assert.equal(E.cast(s,'snow_rabbit').ok,true);
    assert.equal(Math.round(s.stats.damage-before),shown,JSON.stringify(options));
    assert.ok(E.restore(E.serialize(s)),'paid state and status effects remain resumable');
  }
});
