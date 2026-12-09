// Sixteen companions adapted from the card game. Combat handlers are wired in the
// defense engine; this module owns their stable identities, numbers and copy.
const portraitCenters=Object.freeze({
  ancient_soul:[249,188],victoria:[256,215],deep_lord:[237,181],sakura:[256,214],
  dainichi_nyorai:[257,170],gumiho:[256,212],archangel:[256,222],sylphid:[245,197],
  succubus:[255,225],skull_dragon:[249,185],mad_scientist:[254,224],crystal_dancer:[249,222],
  blessing_tail:[241,229],marshmallow:[256,215],mimic:[253,203],silent_librarian:[256,224],
});

const art=id=>({
  atlas:'unit-'+id,row:0,columns:2,foot:.9375,scale:1,directional:true,
  portrait:{x:portraitCenters[id][0],y:portraitCenters[id][1],size:250},
});

export const EXPANSION_RARITIES=Object.freeze({
  UR:Object.freeze(['ancient_soul','victoria','deep_lord','sakura']),
  SR:Object.freeze(['dainichi_nyorai','gumiho','archangel','sylphid']),
  R:Object.freeze(['succubus','skull_dragon','mad_scientist','crystal_dancer']),
  C:Object.freeze(['blessing_tail','marshmallow','mimic','silent_librarian']),
});

export const EXPANSION_IDS=Object.freeze(Object.values(EXPANSION_RARITIES).flat());

// Shared burn rules for basic attacks and ultimates. Ember spread has its own duration.
export const BURN=Object.freeze({attack:.3,attackSeconds:4,skill:.7,skillSeconds:7});

// Expansion tuning used by combat, skill previews and companion descriptions.
export const EXPANSION_RULES=Object.freeze({
  ancientSoul:Object.freeze({base:4,perDebuff:1.5,divineSeconds:7,damage:54,interval:1.5,range:520,radius:24,shape:'beam'}),
  victoria:Object.freeze({auraPower:.12,trainingPower:.02,auraSpeed:.1,trainingSpeed:.015}),
  deepLord:Object.freeze({threshold:3,basicBonus:.75,base:3,empowered:9,push:180,stun:1.2}),
  sakura:Object.freeze({radius:90,every:4,exposure:.1,factor:8,skillRadius:150,stun:2}),
  dainichi:Object.freeze({perBuff:.08,traitCap:.4,divineBonus:.25,base:3,perBuffSkill:1.5}),
  gumiho:Object.freeze({factor:2,shots:9,radius:30}),
  archangel:Object.freeze({factor:2.5,marked:1.5,statusSeconds:6}),
  sylphid:Object.freeze({critDamage:.5,factor:3,galeFactor:2,galeChance:.2,galeSeconds:6}),
  succubus:Object.freeze({factor:4,radius:160,every:4,basicStun:2,basicSlow:.35,basicSlowSeconds:5,skillSlow:.4,seconds:6,exposure:.15,stun:1.2}),
  skullDragon:Object.freeze({isolatedPower:.5,factor:17,radius:190,silenceSeconds:10}),
  madScientist:Object.freeze({auraPower:.25,trainingPower:.03,auraSpeed:.15,trainingSpeed:.02,lockSeconds:3,base:7,cost:70,radius:150,poison:3,poisonSeconds:10,exposure:.15,exposureSeconds:10}),
  crystalDancer:Object.freeze({cooldown:10,reflectFactor:4,reflectStun:1,base:6,controlled:12,targets:5,extendStun:1}),
  blessingTail:Object.freeze({damage:26,factor:6,marked:12,mergeSeconds:8}),
  marshmallow:Object.freeze({shape:'beam',beamWidth:22,mergeCritDamage:1,mergeSeconds:8,factor:5,radius:150,slow:.6,trainingSlow:.02,slowSeconds:10}),
  mimic:Object.freeze({powerPerStack:.1,factor:5,cost:65}),
  silentLibrarian:Object.freeze({exposure:.2,mergeSeconds:7,skillSeconds:6,factor:2,stun:2}),
});
const {ancientSoul,victoria,sakura,gumiho,archangel,sylphid,succubus,skullDragon,madScientist,blessingTail,marshmallow,mimic,silentLibrarian}=EXPANSION_RULES;
const percent=value=>Math.round(value*100);
// The memorial viewer uses this list to show its explicit "준비 중" state.
export const PENDING_MEMORIAL_IDS=Object.freeze([...EXPANSION_IDS]);

export const EXPANSION_HEROES=Object.freeze([
  {
    id:'ancient_soul',name:'에인션트소울',title:'성염을 품은 오래된 혼',color:'#f2b15f',art:art('ancient_soul'),
    damage:ancientSoul.damage,interval:ancientSoul.interval,range:ancientSoul.range,radius:ancientSoul.radius,shape:ancientSoul.shape,attack:'fire',heightGroup:'medium',role:'관통 · 화상·성광',
    trait:{type:'burn_divine',text:`기본 공격이 일직선으로 관통하며 적에게 화상과 ${ancientSoul.divineSeconds}초간 성광 1중첩(최대 3중첩)을 부여합니다.`},
    skill:{name:'영혼수확',cost:80,type:'soul_harvest',text:`적 전체에게 공격력 ${ancientSoul.base}배 피해를 줍니다. 대상에게 걸린 디버프(감속·노출·기절·빙결·성광·중독·화상) 1종당 피해가 +${ancientSoul.perDebuff}배씩 증가하며, 디버프는 유지됩니다.`},
  },
  {
    id:'victoria',name:'빅토리아',title:'기적을 지휘하는 금장',color:'#f1d26f',art:art('victoria'),
    damage:24,interval:1.2,range:550,radius:24,shape:'beam',attack:'light',heightGroup:'medium',role:'대열 지휘 · 전체 강화',
    trait:{type:'formation_command',text:`기본 공격이 일직선으로 관통합니다. 자기 행과 열에 있는 동료의 공격력이 ${percent(victoria.auraPower)}%, 공격 속도가 ${percent(victoria.auraSpeed)}% 증가합니다.`},
    skill:{name:'기적의증명',cost:80,type:'miracle_proof',text:'5초간 힘을 모은 뒤 8초간 모든 동료의 공격력이 70%, 공격 속도가 40% 증가합니다. 힘을 모으는 동안에는 기본 공격을 하지 않습니다.'},
  },
  {
    id:'deep_lord',name:'심해의주인',title:'월광 해류의 군주',color:'#55bfc2',art:art('deep_lord'),
    damage:44,interval:1.55,range:510,radius:96,shape:'splash',attack:'water',heightGroup:'medium',role:'디버프 사냥 · 심해 포옹',
    trait:{type:'debuff_hunter',text:'기본 공격 시 디버프가 3종 이상 걸린 적에게 주는 피해가 75% 증가합니다.'},
    skill:{name:'심연의포옹',cost:75,type:'abyss_embrace',text:'적 전체에게 공격력 3배(디버프가 3종 이상 걸린 적은 9배) 피해를 줍니다. 디버프가 3종 이상 걸린 적은 밀려나며 1.2초간 기절합니다. 디버프(감속·노출·기절·빙결·성광·중독·화상)는 유지됩니다.'},
  },
  {
    id:'sakura',name:'사쿠라',title:'불꽃 부적의 무녀',color:'#ef8ea0',art:art('sakura'),
    damage:32,interval:.85,range:560,radius:0,shape:'single',attack:'fire',heightGroup:'medium',role:'강한 화상·노출 · 광역 기절',
    trait:{type:'sakura_seal',text:`${sakura.every}번째 기본 공격마다 대상과 주변(반경 ${sakura.radius}) 적에게 ${BURN.skillSeconds}초간 필살기 위력의 화상과 노출(받는 피해 +${percent(sakura.exposure)}%)을 부여합니다.`},
    skill:{name:'폭염부',cost:70,type:'blazing_seal',text:`적이 가장 밀집한 반경 ${sakura.skillRadius} 범위에 공격력 ${sakura.factor}배 피해를 주고 ${sakura.stun}초간 기절시킵니다.`},
  },
  {
    id:'dainichi_nyorai',name:'대일여래',title:'연화 광배의 현신',color:'#e8c86f',art:art('dainichi_nyorai'),
    damage:31,interval:1.45,range:260,radius:260,shape:'pulse',attack:'light',heightGroup:'tall',role:'강화 공명 · 대지의 축복',
    trait:{type:'field_resonance',text:'자기 칸 주변(반경 260)의 적을 공격하며, 기본 공격 시 성광 상태인 적에게 주는 피해가 25% 증가합니다. 모든 동료에게 걸린 강화 효과 1종당 공격력이 8% 증가합니다(최대 40%).'},
    skill:{name:'파쇄륜',cost:80,type:'vajra_wheel',text:'모든 동료에게 걸린 강화 효과를 해제하고 적 전체에게 공격력 3배 피해를 줍니다. 해제한 효과 1종당 피해가 +1.5배씩 증가합니다. 이후 10초간 모든 동료의 공격력이 25%, 공격 속도가 15% 증가합니다.'},
  },
  {
    id:'gumiho',name:'구미호',title:'물결을 놀리는 아홉 꼬리',color:'#8fd0e7',art:art('gumiho'),
    damage:38,interval:1.15,range:500,radius:145,shape:'bounce',attack:'fire',heightGroup:'medium',role:'동급 편성 · 여우불',
    trait:{type:'same_rarity',text:'기본 공격이 적을 맞힌 뒤 근처 적 1명에게 65% 피해로 튑니다. 같은 등급의 동료로만 편성하면 공격력이 100% 증가합니다.'},
    skill:{name:'요화천벌',cost:75,type:'fox_judgment',text:`살아 있는 적을 무작위로 골라 여우불 ${gumiho.shots}발을 차례로 날립니다. 한 발마다 대상 주변(반경 ${gumiho.radius})의 모든 적에게 공격력 ${gumiho.factor}배 피해를 줍니다. 같은 적이 여러 번 맞을 수 있습니다.`},
  },
  {
    id:'archangel',name:'대천사',title:'별빛 성역의 지휘자',color:'#f4dd83',art:art('archangel'),
    damage:25,interval:1.1,range:540,radius:24,shape:'beam',attack:'light',heightGroup:'medium',role:'성광 연계 · 성역 해제',
    trait:{type:'holy_balance',text:`기본 공격이 일직선으로 관통하며, 성광 상태인 적에게 주는 피해가 ${percent(archangel.marked-1)}% 증가합니다.`},
    skill:{name:'성역전개',cost:70,type:'sanctuary',text:`적 전체에게 공격력 ${archangel.factor}배 피해를 주고 ${archangel.statusSeconds}초간 성광 1중첩을 부여합니다. 모든 동료의 기절·저주·침묵을 해제하고 각자 다음 기절 1회를 막으며, 8초간 모든 동료의 공격력이 20% 증가합니다.`},
  },
  {
    id:'sylphid',name:'실피드',title:'질풍을 가르는 러너',color:'#9bdf62',art:art('sylphid'),
    damage:34,interval:.72,range:600,radius:0,shape:'single',attack:'wind',heightGroup:'medium',role:'치명타 · 질풍',
    trait:{type:'opening_gale',text:`자신의 치명타 피해가 ${percent(sylphid.critDamage)}%p 증가합니다. 웨이브 시작 시 질풍이 불어 ${sylphid.galeSeconds}초간 모든 동료의 치명타 확률이 ${percent(sylphid.galeChance)}%p 증가합니다.`},
    skill:{name:'템페스트크로',cost:75,type:'tempest_claw',text:`적 전체에게 공격력 ${sylphid.factor}배 피해를 줍니다(질풍이 불고 있으면 ${sylphid.factor*sylphid.galeFactor}배). 이후 ${sylphid.galeSeconds}초간 질풍이 불어 모든 동료의 치명타 확률이 ${percent(sylphid.galeChance)}%p 증가합니다.`},
  },
  {
    id:'succubus',name:'서큐버스',title:'초승달빛 달콤한 꿈',color:'#e889bd',art:art('succubus'),
    damage:26,interval:.95,range:500,radius:0,shape:'single',attack:'shadow',heightGroup:'short',role:'유혹 · 기절·감속',
    trait:{type:'fatal_charm',text:`${succubus.every}번째 기본 공격마다 대상을 ${succubus.basicStun}초간 기절시키고 ${succubus.basicSlowSeconds}초간 ${percent(succubus.basicSlow)}% 감속시킵니다.`},
    skill:{name:'다크판타지',cost:75,type:'dark_fantasy',text:'적이 가장 밀집한 반경 160 범위에 공격력 4배 피해를 주고 6초간 40% 감속과 노출(받는 피해 +15%)을 부여합니다. 이미 감속 상태인 적은 1.2초간 기절합니다.'},
  },
  {
    id:'skull_dragon',name:'스컬드래곤',title:'보라 불씨의 독룡',color:'#8560b8',art:art('skull_dragon'),
    damage:45,interval:1.75,range:480,radius:92,shape:'splash',attack:'shadow',heightGroup:'tall',role:'독거 · 위험한 브레스',
    trait:{type:'solitary_dragon',text:`상하좌우에 동료가 없으면 공격력이 ${percent(skullDragon.isolatedPower)}% 증가합니다.`},
    skill:{name:'스컬브레스',cost:85,type:'skull_breath',text:`적이 가장 밀집한 반경 ${skullDragon.radius} 범위에 공격력 ${skullDragon.factor}배 피해를 줍니다. 시전자와 모든 동료는 ${skullDragon.silenceSeconds}초간 침묵합니다.`},
  },
  {
    id:'mad_scientist',name:'매드사이언티스트',title:'한계를 두 배로 시험하는 연구자',color:'#58bea9',art:art('mad_scientist'),
    damage:22,interval:1.3,range:470,radius:58,shape:'splash',attack:'syringe',heightGroup:'medium',role:'인접 촉매 · 침묵',
    trait:{type:'mad_aura',text:`상하좌우 동료의 공격력이 ${percent(madScientist.auraPower)}%, 공격 속도가 ${percent(madScientist.auraSpeed)}% 증가합니다. 이 효과를 받는 동료는 받는 동안과 벗어난 뒤 ${madScientist.lockSeconds}초간 침묵합니다.`},
    skill:{name:'익스페리먼트',cost:madScientist.cost,type:'experiment',text:`적이 가장 밀집한 반경 ${madScientist.radius} 범위에 공격력 ${madScientist.base}배 피해를 주고, ${madScientist.exposureSeconds}초간 노출(받는 피해 +${percent(madScientist.exposure)}%)과 ${madScientist.poisonSeconds}초간 중독 ${madScientist.poison}중첩을 부여합니다.`},
  },
  {
    id:'crystal_dancer',name:'수정의무희',title:'물빛 단검의 무인',color:'#76cde0',art:art('crystal_dancer'),
    damage:31,interval:.85,range:460,radius:120,shape:'bounce',attack:'ice',heightGroup:'medium',role:'반격 회피 · 연속 단검',
    trait:{type:'crystal_riposte',text:'기본 공격이 적을 맞힌 뒤 근처 적 1명에게 65% 피해로 튑니다. 보스가 거는 기절을 10초마다 1회 막고, 그 보스에게 공격력 4배 피해를 주며 1초간 기절시킵니다.'},
    skill:{name:'하트브레이커',cost:75,type:'heartbreaker',text:'가장 앞선 적부터 최대 5명에게 공격력 6배(기절 상태인 적은 12배) 피해를 주고, 기절 상태인 적의 기절을 1초 연장합니다.'},
  },
  {
    id:'blessing_tail',name:'블레싱테일',title:'별 축복을 담은 흰 꼬리',color:'#f1d478',art:art('blessing_tail'),
    damage:blessingTail.damage,interval:1.05,range:520,radius:22,shape:'beam',attack:'light',heightGroup:'medium',role:'관통 · 합성 성광',
    trait:{type:'blessing_tail',text:`기본 공격이 일직선으로 관통합니다. 블레싱테일을 합성하면 적 전체에게 ${blessingTail.mergeSeconds}초간 성광 1중첩을 부여합니다.`},
    skill:{name:'홀리블레싱',cost:60,type:'blessing_beam',text:`적 전체에게 공격력 ${blessingTail.factor}배(성광 상태인 적은 ${blessingTail.marked}배) 피해를 줍니다.`},
  },
  {
    id:'marshmallow',name:'마시멜로',title:'녹아도 달콤한 구름',color:'#f39bc1',art:art('marshmallow'),
    damage:20,interval:.9,range:430,radius:marshmallow.beamWidth,shape:marshmallow.shape,attack:'sugar',heightGroup:'medium',role:'관통 화상 · 달콤한 햇살',
    trait:{type:'melting_blessing',text:`기본 공격이 일직선으로 관통하며 화상을 부여합니다. 마시멜로를 합성하면 달콤한 햇살이 비쳐 ${marshmallow.mergeSeconds}초간 모든 동료의 치명타 피해가 ${percent(marshmallow.mergeCritDamage)}%p 증가합니다.`},
    skill:{name:'멜팅허그',cost:60,type:'marshmallow_bomb',text:`적이 가장 밀집한 반경 ${marshmallow.radius} 범위에 공격력 ${marshmallow.factor}배 피해를 주고 ${marshmallow.slowSeconds}초간 ${percent(marshmallow.slow)}% 감속시킵니다.`},
  },
  {
    id:'mimic',name:'미믹',title:'웃는 자물쇠의 미끼',color:'#9b68be',art:art('mimic'),
    damage:30,interval:1.5,range:440,radius:76,shape:'splash',attack:'cards',heightGroup:'medium',role:'보물 축적 · 보물상자',
    trait:{type:'mimic_loot',text:`미믹이 전장에 있으면 웨이브를 클리어할 때마다 보물 1스택을 쌓습니다. 보물 1스택당 미믹의 공격력이 ${percent(mimic.powerPerStack)}% 증가합니다.`},
    skill:{name:'서프라이즈체스트',cost:mimic.cost,type:'treasure_bite',text:`적 전체에게 공격력 ${mimic.factor}배 피해를 주고 보물을 모두 써서 골드를 획득합니다. 보물이 많이 쌓일수록 스택당 골드가 늘어납니다.`},
  },
  {
    id:'silent_librarian',name:'침묵의사서',title:'한 줄의 소음도 놓치지 않는 사서',color:'#799eb0',art:art('silent_librarian'),
    damage:18,interval:1.15,range:570,radius:0,shape:'single',attack:'cards',heightGroup:'medium',role:'합성 노출 · 광역 기절',
    trait:{type:'silent_tome',text:`침묵의사서를 합성하면 적 전체에게 ${silentLibrarian.mergeSeconds}초간 노출(받는 피해 +${percent(silentLibrarian.exposure)}%)을 부여합니다.`},
    skill:{name:'사일런스',cost:55,type:'silent_archive',text:`적 전체에게 공격력 ${silentLibrarian.factor}배 피해를 주고 ${silentLibrarian.stun}초간 기절시키며, ${silentLibrarian.skillSeconds}초간 노출(받는 피해 +${percent(silentLibrarian.exposure)}%)을 부여합니다.`},
  },
]);

export const EXPANSION_VFX_ASSET_PATHS=Object.freeze({
  'effects-card-expansion-ur':'./assets/merge/effects-card-expansion-ur.webp',
  'effects-card-expansion-sr':'./assets/merge/effects-card-expansion-sr.webp',
  'effects-card-expansion-r':'./assets/merge/effects-card-expansion-r.webp',
  'effects-card-expansion-c':'./assets/merge/effects-card-expansion-c.webp',
});

const EXPANSION_20261209_IDS=new Set(['victoria','sakura','gumiho','archangel','mad_scientist','crystal_dancer','marshmallow','silent_librarian']);

export const EXPANSION_ASSET_PATHS=Object.freeze({
  ...Object.fromEntries(EXPANSION_IDS.map(id=>['unit-'+id,(EXPANSION_20261209_IDS.has(id)?'./assets/cast-expansion-20261209/':'./assets/cast-v2/')+id+'.webp'])),
  ...EXPANSION_VFX_ASSET_PATHS,
});
