import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import {releaseConfig,webReleaseConfig} from '../scripts/public-web.mjs';

test('web config keeps ranking optional, boolean and independent of analytics',async t=>{
  const example=fileURLToPath(new URL('../release.example.json',import.meta.url));
  const legacy={channel:'public',analytics:{enabled:true}};
  assert.deepEqual(await releaseConfig(example),legacy);
  assert.deepEqual(await webReleaseConfig(example),{...legacy,ranking:{enabled:true}});
  assert.deepEqual(await webReleaseConfig(''),{channel:'public',analytics:{enabled:false},ranking:{enabled:false}});
  const config={channel:'test',analytics:{enabled:false}};
  t.mock.method(fs,'readFile',async()=>JSON.stringify(config));
  assert.deepEqual(await webReleaseConfig(example),{...config,ranking:{enabled:false}});
  config.ranking={enabled:true};assert.deepEqual(await webReleaseConfig(example),config);
  for(const invalid of [null,true,[],{}, {enabled:'true'},{enabled:true,url:'https://example.com'}]){
    config.ranking=invalid;await assert.rejects(webReleaseConfig(example),/Invalid release config/);
  }
});
