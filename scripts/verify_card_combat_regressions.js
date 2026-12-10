const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');

function createStorage() {
  const values = new Map();
  return {
    getItem: key => values.has(key) ? values.get(key) : null,
    setItem: (key, value) => values.set(key, String(value)),
    removeItem: key => values.delete(key)
  };
}

function run() {
  const scheduledCallbacks = [];
  const sandbox = {
    assert,
    console,
    localStorage: createStorage(),
    scheduledCallbacks,
    setTimeout: callback => {
      scheduledCallbacks.push(callback);
      return scheduledCallbacks.length;
    },
    clearTimeout: () => {}
  };
  sandbox.window = sandbox;
  sandbox.globalThis = sandbox;
  vm.createContext(sandbox);

  const cardRoot = path.join(process.cwd(), 'card', 'game');
  const indexHtml = fs.readFileSync(path.join(cardRoot, 'index.html'), 'utf8');
  const rpgFeaturesSource = fs.readFileSync(path.join(cardRoot, 'rpg_features.js'), 'utf8');
  assert.strictEqual(indexHtml.includes('#448af f'), false);
  assert(indexHtml.includes('올스탯 +${Math.round(b.multiplier * 100)}%'));
  assert(rpgFeaturesSource.includes('올스탯 +${Math.round(b.multiplier * 100)}%'));
  assert(/\.lumi-chat-top\s*\{[^}]*flex-direction:\s*column;/s.test(indexHtml));
  ['data.js', 'logic.js', 'save.js', 'card_pool_rules.js', 'skill_display.js', 'battle_runtime.js', 'rpg_features.js'].forEach(fileName => {
    const filePath = path.join(cardRoot, fileName);
    vm.runInContext(fs.readFileSync(filePath, 'utf8'), sandbox, { filename: filePath });
  });

  vm.runInContext(`
    const quiet = () => {};
    const getCard = id => GameUtils.getCardById(id);
    const makeUnit = (overrides = {}) => ({
      id: 'unit', name: 'unit', hp: 1000, maxHp: 1000, mp: 100, maxMp: 100,
      atk: 100, matk: 100, def: 0, mdef: 0,
      baseCrit: -100, baseEva: 0, buffs: {}, element: null,
      ...overrides
    });

    // Approved data changes and explicit exclusions.
    const golem = getCard('golem');
    const colosseum = golem.skills.find(skill => skill.name === '콜로세움');
    assert(colosseum && colosseum.type === 'sup' && colosseum.tier === 3 && colosseum.cost === 30);
    assert.deepStrictEqual(Array.from(colosseum.effects, effect => effect.type), ['field_buff', 'debuff']);
    assert.strictEqual(golem.skills.find(skill => skill.name === '차지어택').val, 3.0);
    assert.strictEqual(getCard('prism_twin').skills.find(skill => skill.name === '프리즘셔플').effects[0].type, 'prism_shuffle_field');
    assert.strictEqual(getCard('joker').skills.find(skill => skill.name === '레인보우룰렛').effects[0].type, 'roulette_field');

    const cherryPrince = getCard('cherry_prince');
    assert.deepStrictEqual(
      [cherryPrince.trait.type, cherryPrince.trait.val, cherryPrince.trait.desc],
      ['burn_stack_phy_pen', 0.3, '작열 1스택당 적의 물리 방어력 30% 관통']
    );
    const cherryPhysicalSkill = cherryPrince.skills.find(skill => skill.type === 'phy');
    const cherryDamageLog = [];
    const cherryDamage = Logic.calculateDamage(
      makeUnit({ atk: cherryPrince.stats.atk, proto: cherryPrince }),
      makeUnit({ def: 100, buffs: { burn: 1 } }),
      cherryPhysicalSkill,
      [],
      [],
      message => cherryDamageLog.push(message),
      'default',
      [],
      1,
      []
    ).dmg;
    assert.strictEqual(cherryDamage, 132);
    assert(cherryDamageLog.some(message => message.includes('물리방어 30% 관통')));

    // The complete August–October wave is registered with deterministic release gates.
    const bonusWaveExpectations = [
      ['discipline_captain', '선도부장', 'normal', 'nature', 'balancer', '2026-08-01', [330, 65, 65, 60, 60]],
      ['supernova', '초신성', 'legend', 'fire', 'dealer', '2026-08-01', [500, 125, 105, 60, 60]],
      ['shooting_star_boy', '별똥별소년', 'normal', 'light', 'dealer', '2026-08-15', [290, 85, 60, 45, 55]],
      ['victoria', '빅토리아', 'legend', 'light', 'buffer', '2026-08-15', [540, 100, 95, 80, 75]],
      ['holy_bomb', '홀리밤', 'normal', 'light', 'dealer', '2026-09-01', [300, 85, 55, 45, 45]],
      ['paladin', '팔라딘', 'epic', 'light', 'balancer', '2026-09-01', [400, 105, 75, 70, 70]],
      ['mad_scientist', '매드사이언티스트', 'rare', 'nature', 'balancer', '2026-09-15', [350, 80, 80, 55, 55]],
      ['grand_merchant', '대상인', 'rare', 'light', 'balancer', '2026-09-15', [340, 75, 90, 55, 60]],
      ['comet_tracker', '혜성추적자', 'rare', 'fire', 'balancer', '2026-10-01', [345, 65, 100, 55, 60]],
      ['prophet', '예언자', 'legend', 'water', 'buffer', '2026-10-01', [500, 90, 110, 75, 85]],
      ['fireworks_girl', '폭죽소녀', 'epic', 'fire', 'dealer', '2026-10-15', [390, 100, 80, 55, 55]],
      ['astrologer', '점성술사', 'epic', 'water', 'buffer', null, [390, 90, 85, 60, 70]],
      ['sun_moon_sword_maiden', '일월검희', 'legend', 'light', 'dealer', null, [500, 130, 110, 65, 70]]
    ];
    const bonusWaveIds = bonusWaveExpectations.map(entry => entry[0]);
    bonusWaveExpectations.forEach(([id, name, grade, element, role, releaseDate, stats]) => {
      const card = getCard(id);
      assert(card, 'missing bonus card: ' + id);
      assert.deepStrictEqual(
        [card.name, card.grade, card.element, card.role, card.releaseDate || null],
        [name, grade, element, role, releaseDate]
      );
      assert.deepStrictEqual(
        [card.stats.hp, card.stats.atk, card.stats.matk, card.stats.def, card.stats.mdef],
        stats
      );
      assert.strictEqual(card.unlockSource, releaseDate ? 'bonus' : 'hidden');
      assert(card.trait.desc && card.trait.desc.trim());
      assert(card.skills.every(skill => SkillDisplay.body(skill) && SkillDisplay.body(skill).trim()));
    });
    assert.strictEqual(
      GameUtils.getBonusCards().filter(card => bonusWaveIds.includes(card.id)).length,
      bonusWaveIds.length
    );

    const dragonClaw = getCard('gold_dragon').skills.find(skill => skill.name === '드래곤크로');
    const starfallDash = getCard('shooting_star_boy').skills.find(skill => skill.name === '스타폴대쉬');
    const comparableSkill = skill => JSON.stringify({
      type: skill.type,
      tier: skill.tier,
      cost: skill.cost,
      val: skill.val,
      desc: SkillDisplay.body(skill),
      effects: skill.effects
    });
    assert.strictEqual(comparableSkill(starfallDash), comparableSkill(dragonClaw));

    const traitWiring = {
      discipline_captain: { type: 'vanguard_all_grade_party_def_mdef', gradeRequired: 'normal', val: 100 },
      supernova: { type: 'death_dmg_phy_debuff', val: 4, debuff: 'burn', stack: 3 },
      shooting_star_boy: { type: 'opening_self_atk_party_mdef_down', turns: 2, atkBoost: 100, mdefDown: 30 },
      victoria: { type: 'leader_field_stat_double', val: 2 },
      holy_bomb: { type: 'death_dmg_phy', val: 3 },
      paladin: { type: 'pos_stat_boost', pos: 1, stat: 'atk', val: 100 },
      mad_scientist: { type: 'party_all_stats_mana_cost', statVal: 30, costMult: 2 },
      grand_merchant: { type: 'death_next_ally_max_mana', val: 20 },
      comet_tracker: { type: 'vanguard_delayed_mana_restore', val: 10 },
      prophet: { type: 'field_kaleidoscope_each_turn' },
      fireworks_girl: { type: 'death_dmg_phy_same_grade', val: 8 },
      astrologer: { type: 'alternate_party_atk_matk_turn', val: 50 },
      sun_moon_sword_maiden: { type: 'alternate_skill_type_mana', val: 10 }
    };
    Object.entries(traitWiring).forEach(([cardId, expected]) => {
      const trait = getCard(cardId).trait;
      Object.entries(expected).forEach(([key, value]) => {
        assert.strictEqual(trait[key], value, cardId + ' trait.' + key);
      });
    });

    const expectedSkills = [
      ['discipline_captain', '잔소리', 'phy', 2, 20, 2, [{ type: 'debuff', id: 'silence' }]],
      ['discipline_captain', '기강확립', 'mag', 2, 20, 2, [{ type: 'debuff', id: 'weak' }]],
      ['supernova', '파이널버스트', 'phy', 3, 30, 6, [{ type: 'suicide' }]],
      ['supernova', '코어멜트다운', 'mag', 3, 30, 2.5, [{ type: 'consume_debuff_all', debuff: 'burn', multPerStack: 2 }]],
      ['shooting_star_boy', '슈팅플레어', 'mag', 2, 20, 1.5, [{ type: 'debuff', id: 'burn', stack: 1 }]],
      ['victoria', '디바인아머', 'sup', 2, 20, null, [{ type: 'buff', id: 'damage_half', duration: 3 }]],
      ['victoria', '에테르랜스', 'mag', 2, 20, 2, [{ type: 'debuff', id: 'corrosion' }]],
      ['victoria', '기적의증명', 'sup', 3, 30, null, [{ type: 'delayed_field_buffs', turns: 3, buffs: ['goddess_descent', 'twinkle_party'] }]],
      ['holy_bomb', '샤이닝팝', 'phy', 2, 20, 2, []],
      ['holy_bomb', '라스트캐럴', 'phy', 3, 30, 4, [{ type: 'consume_debuff_all', debuff: 'divine', multPerStack: 2 }, { type: 'suicide' }]],
      ['paladin', '디바인아머', 'sup', 2, 20, null, [{ type: 'buff', id: 'damage_half', duration: 3 }]],
      ['paladin', '홀리그라운드', 'mag', 3, 30, 1, [{ type: 'field_buff', id: 'sanctuary' }]],
      ['paladin', '듀얼브레이커', 'mag', 2, 20, 2, [{ type: 'consume_field_buff_dmg', buff: 'arena', mult: 3 }]],
      ['mad_scientist', '익스페리먼트', 'mag', 2, 20, 2, [{ type: 'dmg_boost', condition: 'target_debuff', debuff: 'silence', mult: 2 }]],
      ['mad_scientist', '다크인젝션', 'phy', 2, 20, 1.5, [{ type: 'debuff', id: 'darkness' }]],
      ['grand_merchant', '마나콜렉트', 'sup', 1, 10, null, [{ type: 'mana_restore', val: 30 }]],
      ['grand_merchant', '골드러쉬', 'mag', 3, 30, 2, [{ type: 'dmg_boost', condition: 'target_debuff', debuff: 'weak', mult: 2.5 }]],
      ['comet_tracker', '코멧트래킹', 'mag', 3, 30, 4, [{ type: 'delayed_attack', turns: 2 }]],
      ['comet_tracker', '코멧플레임', 'mag', 3, 30, 2.5, [{ type: 'debuff', id: 'burn', stack: 1 }]],
      ['prophet', '샤이닝오라클', 'sup', 2, 20, null, [{ type: 'random_field_buff' }]],
      ['prophet', '슈퍼내추럴', 'sup', 3, 30, null, [{ type: 'random_skill_trigger_from_list' }]],
      ['fireworks_girl', '스파클캐논', 'mag', 2, 20, 2, [{ type: 'debuff', id: 'burn', stack: 1 }]],
      ['astrologer', '스텔라리딩', 'sup', 3, 30, null, [{ type: 'moon_to_sun' }]],
      ['astrologer', '솔라브레이커', 'mag', 2, 20, 2, [{ type: 'consume_field_buff_dmg', buff: 'sun_bless', mult: 4 }]],
      ['sun_moon_sword_maiden', '솔라크레센트', 'phy', 3, 30, 2.5, [{ type: 'dmg_boost', condition: 'field_buff', buff: 'sun_bless', mult: 2 }]],
      ['sun_moon_sword_maiden', '루나크레센트', 'mag', 3, 30, 2.5, [{ type: 'dmg_boost', condition: 'field_buff', buff: 'moon_bless', mult: 2 }]]
    ];
    expectedSkills.forEach(([cardId, name, type, tier, cost, val, effects]) => {
      const skill = getCard(cardId).skills.find(candidate => candidate.name === name);
      assert(skill, cardId + ' is missing ' + name);
      assert.deepStrictEqual(
        [skill.type, skill.tier, skill.cost, Number.isFinite(skill.val) ? skill.val : null],
        [type, tier, cost, val]
      );
      assert.strictEqual(JSON.stringify(skill.effects), JSON.stringify(effects), cardId + ' ' + name);
    });
    const festivalWiring = getCard('fireworks_girl').skills.find(skill => skill.name === '페스티벌나이트');
    assert.deepStrictEqual(
      [
        festivalWiring.type,
        festivalWiring.tier,
        festivalWiring.cost,
        festivalWiring.val,
        JSON.stringify(festivalWiring.effects[0].turns),
        festivalWiring.effects[1].debuff,
        festivalWiring.effects[1].mult
      ],
      ['phy', 3, 30, 1.5, '[1,2,3]', 'burn', 2]
    );
    assert.strictEqual(getCard('paladin').skills.length, 3);
    assert.strictEqual(getCard('victoria').skills.length, 3);

    const auroraReflection = getCard('aurora').skills.find(skill => skill.name === '리플렉션');
    assert.strictEqual(auroraReflection.effects[0].id, 'silence');
    assert.strictEqual(SkillDisplay.body(auroraReflection).includes('침묵'), true);

    const transAres = getCard('trans_ares');
    const absoluteArmor = transAres.skills.find(skill => skill.name === '앱솔루트아머');
    const terraSword = transAres.skills.find(skill => skill.name === '테라소드');
    assert.strictEqual(
      JSON.stringify(absoluteArmor.effects),
      JSON.stringify([{ type: 'field_buff', id: 'twinkle_party' }, { type: 'buff', id: 'damage_half', duration: 3 }])
    );
    assert.deepStrictEqual([absoluteArmor.tier, terraSword.tier], [3, 2]);
    assert.strictEqual(JSON.stringify(terraSword.effects), JSON.stringify([{ type: 'field_buff', id: 'arena' }]));

    assert.strictEqual(getCard('ash').trait.desc.startsWith('애쉬가 생존해 있을 경우,'), true);
    assert.strictEqual(getCard('jasmine_christmas').trait.desc.startsWith('자스민이 생존해 있을 경우,'), true);

    const succubus = getCard('succubus');
    assert.deepStrictEqual(
      [succubus.name, succubus.grade, succubus.element, succubus.role, succubus.unlockSource, succubus.releaseDate],
      ['서큐버스', 'rare', 'dark', 'debuffer', 'bonus', '2026-10-30']
    );
    assert.deepStrictEqual(
      [succubus.stats.hp, succubus.stats.atk, succubus.stats.matk, succubus.stats.def, succubus.stats.mdef],
      [340, 70, 95, 55, 65]
    );
    assert.strictEqual(succubus.trait.type, 'death_debuff');
    assert.strictEqual(succubus.trait.debuff, 'silence');
    assert.strictEqual(
      JSON.stringify(succubus.skills.find(skill => skill.name === '다크판타지').effects),
      JSON.stringify([
        { type: 'consume_debuff_fixed', debuff: 'darkness', count: 1, mult: 1.0, customLog: '암흑 1스택 소모!' },
        { type: 'debuff', id: 'weak' },
        { type: 'debuff', id: 'corrosion' },
        { type: 'debuff', id: 'curse' }
      ])
    );

    const trauma = getCard('trauma');
    assert.deepStrictEqual(
      [trauma.name, trauma.grade, trauma.element, trauma.role, trauma.unlockSource, trauma.releaseDate || null],
      ['트라우마', 'epic', 'dark', 'dealer', 'hidden', null]
    );
    assert.deepStrictEqual(
      [trauma.stats.hp, trauma.stats.atk, trauma.stats.matk, trauma.stats.def, trauma.stats.mdef],
      [400, 75, 115, 65, 75]
    );
    assert.deepStrictEqual(
      [trauma.trait.type, trauma.trait.ratio],
      ['leader_hp_cost_on_skill', 0.35]
    );
    assert.strictEqual(
      JSON.stringify(trauma.skills.find(skill => skill.name === '스티그마').effects),
      JSON.stringify([{ type: 'debuff', id: 'curse' }, { type: 'debuff', id: 'silence' }, { type: 'debuff', id: 'darkness' }])
    );
    assert.strictEqual(
      JSON.stringify(trauma.skills.find(skill => skill.name === '마인드브레이커').effects),
      JSON.stringify([{ type: 'delayed_attack', turns: 3 }])
    );

    const greatDetective = getCard('great_detective');
    assert.deepStrictEqual(
      [greatDetective.name, greatDetective.grade, greatDetective.element, greatDetective.role, greatDetective.unlockSource, greatDetective.releaseDate || null],
      ['명탐정', 'epic', 'water', 'balancer', 'hidden', null]
    );
    assert.deepStrictEqual(
      [greatDetective.stats.hp, greatDetective.stats.atk, greatDetective.stats.matk, greatDetective.stats.def, greatDetective.stats.mdef],
      [395, 90, 90, 65, 65]
    );
    assert.deepStrictEqual([greatDetective.trait.type, greatDetective.trait.mod], ['deck_turn_modulo_force_crit', 5]);
    assert.strictEqual(
      JSON.stringify(greatDetective.skills.find(skill => skill.name === '루시드플래시').effects),
      JSON.stringify([{ type: 'turn_modulo_debuffs', mod: 5, debuffs: ['silence', 'curse', 'divine'] }])
    );

    const blueMoonPriest = getCard('blue_moon_priest');
    assert.deepStrictEqual(
      [blueMoonPriest.name, blueMoonPriest.grade, blueMoonPriest.element, blueMoonPriest.role, blueMoonPriest.unlockSource, blueMoonPriest.releaseDate],
      ['푸른달의사제', 'legend', 'water', 'buffer', 'bonus', '2026-10-30']
    );
    assert.deepStrictEqual(
      [blueMoonPriest.stats.hp, blueMoonPriest.stats.atk, blueMoonPriest.stats.matk, blueMoonPriest.stats.def, blueMoonPriest.stats.mdef],
      [500, 90, 120, 75, 80]
    );
    assert.deepStrictEqual([blueMoonPriest.trait.type, blueMoonPriest.trait.mod], ['vanguard_moon_bless_every_3_turns', 3]);
    assert.strictEqual(
      JSON.stringify(blueMoonPriest.skills.find(skill => skill.name === '창조의기도').effects),
      JSON.stringify([{ type: 'delayed_attack_field', turns: 3, field: 'sanctuary' }, { type: 'debuff', id: 'divine', stack: 1 }])
    );

    const featureHost = {
      global: { unlocked_special_cards: [] },
      getCardData: getCard
    };
    RPGFeatureModules.install(featureHost);
    const datedWaveIds = bonusWaveExpectations.filter(entry => entry[5]).map(entry => entry[0]);
    const releasedWaveIds = date => featureHost.getReleasedStandardBonusCards(date)
      .map(card => card.id)
      .filter(id => datedWaveIds.includes(id))
      .sort();
    const october30BonusIds = ['succubus', 'blue_moon_priest'];
    const expectedReleasedIds = ids => [...ids].sort();
    assert.deepStrictEqual(releasedWaveIds(new Date(2026, 6, 31, 12)), []);
    assert.deepStrictEqual(
      releasedWaveIds(new Date(2026, 7, 1, 12)),
      expectedReleasedIds(['discipline_captain', 'supernova'])
    );
    assert.deepStrictEqual(
      releasedWaveIds(new Date(2026, 7, 15, 12)),
      expectedReleasedIds(['discipline_captain', 'supernova', 'shooting_star_boy', 'victoria'])
    );
    assert.deepStrictEqual(
      releasedWaveIds(new Date(2026, 8, 1, 12)),
      expectedReleasedIds([
        'discipline_captain', 'supernova', 'shooting_star_boy', 'victoria',
        'holy_bomb', 'paladin'
      ])
    );
    assert.deepStrictEqual(
      releasedWaveIds(new Date(2026, 8, 15, 12)),
      expectedReleasedIds([
        'discipline_captain', 'supernova', 'shooting_star_boy', 'victoria',
        'holy_bomb', 'paladin', 'mad_scientist', 'grand_merchant'
      ])
    );
    assert.deepStrictEqual(
      releasedWaveIds(new Date(2026, 9, 1, 12)),
      expectedReleasedIds([
        'discipline_captain', 'supernova', 'shooting_star_boy', 'victoria',
        'holy_bomb', 'paladin', 'mad_scientist', 'grand_merchant',
        'comet_tracker', 'prophet'
      ])
    );
    assert.deepStrictEqual(
      releasedWaveIds(new Date(2026, 9, 15, 12)),
      expectedReleasedIds(datedWaveIds)
    );
    assert.strictEqual(
      featureHost.getReleasedStandardBonusCards(new Date(2026, 9, 29, 12))
        .some(card => october30BonusIds.includes(card.id)),
      false
    );
    assert.deepStrictEqual(
      featureHost.getReleasedStandardBonusCards(new Date(2026, 9, 30, 12))
        .filter(card => october30BonusIds.includes(card.id))
        .map(card => card.id)
        .sort(),
      october30BonusIds.slice().sort()
    );
    assert(featureHost.getHiddenBonusCards().some(card => card.id === 'astrologer'));
    assert(featureHost.getHiddenBonusCards().some(card => card.id === 'sun_moon_sword_maiden'));
    assert.strictEqual(
      featureHost.getReleasedStandardBonusCards(new Date(2030, 0, 1))
        .some(card => ['astrologer', 'sun_moon_sword_maiden'].includes(card.id)),
      false
    );
    const allHiddenBonusIds = featureHost.getHiddenBonusCards().map(card => card.id);
    ['astrologer', 'sun_moon_sword_maiden'].forEach(targetId => {
      const monthlyMissionHost = {
        global: {
          unlocked_bonus_cards: allHiddenBonusIds.filter(id => id !== targetId)
        },
        getCardData: getCard
      };
      RPGFeatureModules.install(monthlyMissionHost);
      assert.strictEqual(
        monthlyMissionHost.createMonthlyMissionState().rewardCardId,
        targetId,
        targetId + ' must remain obtainable from the monthly mission'
      );
    });

    // Swimsuit Luna is reachable through the real beach mission reward selection.
    const beachHost = {
      global: {
        unlocked_special_cards: [
          'jasmine_swimsuit', 'rumi_swimsuit', 'zeke_swimsuit',
          'snow_rabbit_swimsuit', 'night_rabbit_swimsuit', 'silver_rabbit_swimsuit'
        ]
      },
      getCardData: getCard
    };
    RPGFeatureModules.install(beachHost);
    assert.deepStrictEqual(
      Array.from(beachHost.getRemainingSpecialRewardCards('beach'), card => card.id),
      ['luna_swimsuit']
    );
    const beachMission = beachHost.createSpecialMissionState({
      season: beachHost.getCurrentSpecialSeason(new Date(2026, 6, 15)),
      unlocked: true
    });
    assert.strictEqual(beachMission.rewardCardId, 'luna_swimsuit');

    // Beginner safety gives Factory/Restriction/Balance tickets instead of a free Rumi.
    ['factory', 'restriction', 'balance'].forEach((mode, index) => {
      const safetyHost = {
        global: { unlocked_bonus_cards: [] },
        state: { gameType: 'challenge', tickets: index === 0 ? 20 : 10, inventory: [] }
      };
      RPGFeatureModules.install(safetyHost);
      safetyHost.applyBeginnerChallengeSafety(mode);
      assert.strictEqual(safetyHost.state.tickets, index === 0 ? 23 : 13);
      assert.strictEqual(safetyHost.state.inventory.includes('rumi'), false);
    });

    // Divine artifact unlocks replace their base artifact in both new mode pools.
    const divineArtifactPool = GameUtils.getArtifactSelectionPool({ unlocked_divine_artifacts: ['divine_flora'] });
    assert(divineArtifactPool.some(artifact => artifact.id === 'divine_flora'));
    assert.strictEqual(divineArtifactPool.some(artifact => artifact.id === 'nature_blessing'), false);

    const reserveHost = {
      global: { unlocked_divine_artifacts: ['divine_flora'] },
      state: {
        mode: 'artifact_reserve',
        artifacts: [],
        artifactReservePool: [],
        artifactReserveDraft: { active: true, round: 1, maxRounds: 4, pool: [], currentBundles: [] }
      },
      showScreen: quiet,
      renderArtifactReserveDraftScreen: quiet,
      showAlert: quiet,
      toMenu: quiet
    };
    RPGFeatureModules.install(reserveHost);
    reserveHost.saveGame = quiet;
    for (let round = 0; round < 4; round++) {
      reserveHost.generateArtifactReserveBundles();
      const bundles = reserveHost.state.artifactReserveDraft.currentBundles;
      assert.deepStrictEqual(Array.from(bundles, bundle => bundle.length), [3, 3]);
      assert.strictEqual(new Set(bundles.flat()).size, 6);
      assert.strictEqual(
        bundles.flat().some(id => reserveHost.state.artifactReserveDraft.pool.includes(id)),
        false
      );
      reserveHost.selectArtifactReserveBundle(0);
    }
    assert.strictEqual(reserveHost.state.artifactReserveDraft.active, false);
    assert.strictEqual(reserveHost.state.artifactReservePool.length, 12);
    assert.strictEqual(new Set(reserveHost.state.artifactReservePool.map(entry => entry.id)).size, 12);
    assert(reserveHost.state.artifactReservePool.every(entry => entry.remainingUses === 2));
    const reserveIds = reserveHost.state.artifactReservePool.map(entry => entry.id);
    reserveIds.slice(0, 4).forEach(id => assert.strictEqual(reserveHost.toggleArtifactReserveArtifact(id), true));
    assert.strictEqual(reserveHost.state.artifacts.length, 4);
    assert.strictEqual(reserveHost.toggleArtifactReserveArtifact(reserveIds[4]), false);
    assert.deepStrictEqual(Array.from(reserveHost.consumeArtifactReserveUsesForBattle()).sort(), Array.from(reserveIds.slice(0, 4)).sort());
    assert(reserveHost.state.artifactReservePool.slice(0, 4).every(entry => entry.remainingUses === 1));
    assert.strictEqual(reserveHost.state.artifacts.length, 0);
    reserveHost.state.artifactReservePool[0].remainingUses = 0;
    assert.strictEqual(reserveHost.toggleArtifactReserveArtifact(reserveIds[0]), false);

    // Verify autoSave control in consumeArtifactReserveUsesForBattle
    let saveGameCallCount = 0;
    reserveHost.saveGame = () => { saveGameCallCount++; };
    reserveHost.state.artifactReservePool[1].remainingUses = 2;
    reserveHost.state.artifacts = [reserveIds[1]];
    assert.deepStrictEqual(reserveHost.consumeArtifactReserveUsesForBattle(false), [reserveIds[1]]);
    assert.strictEqual(reserveHost.state.artifactReservePool[1].remainingUses, 1);
    assert.strictEqual(saveGameCallCount, 0, 'consumeArtifactReserveUsesForBattle(false) must not call saveGame');

    reserveHost.state.artifacts = [reserveIds[1]];
    assert.deepStrictEqual(reserveHost.consumeArtifactReserveUsesForBattle(true), [reserveIds[1]]);
    assert.strictEqual(reserveHost.state.artifactReservePool[1].remainingUses, 0);
    assert.strictEqual(saveGameCallCount, 1, 'consumeArtifactReserveUsesForBattle(true) must call saveGame');

    // Verify loseBattle does NOT save game in artifact_reserve mode
    saveGameCallCount = 0;
    reserveHost.battle = { isFinished: false, players: [] };
    reserveHost.cleanupTranscendenceCards = () => '';
    reserveHost.handlePermadeath = () => '';
    reserveHost.openInfoModal = quiet;
    reserveHost.state.chaosBlessingUses = 2;
    reserveHost.state.chaosBuffs = [{ id: 'test', multiplier: 0.2 }];
    reserveHost.loseBattle();
    assert.strictEqual(saveGameCallCount, 0, 'loseBattle in artifact_reserve must not call saveGame on defeat');
    assert.strictEqual(reserveHost.state.chaosBlessingUses, GAME_CONSTANTS.DEFAULT_BLESSING_USES);
    assert.strictEqual(reserveHost.state.chaosBuffs.length, 0);

    const artifactChaosHost = {
      global: { unlocked_divine_artifacts: ['divine_flora'], unlocked_bonus_cards: [] },
      state: {
        mode: 'artifact_chaos', artifacts: [], chaosPool: [], inventory: [], deck: [null, null, null],
        activeTranscendenceCards: [], activeBonusPoolIds: [], activeSpecialCardSelections: {}, activeEventCards: []
      }
    };
    RPGFeatureModules.install(artifactChaosHost);
    const artifactChaosIds = artifactChaosHost.resetArtifactChaosRound();
    const allowedArtifactIds = new Set(divineArtifactPool.map(artifact => artifact.id));
    assert.strictEqual(artifactChaosHost.state.chaosPool.length, GAME_CONSTANTS.CHAOS_POOL_SIZE);
    assert.deepStrictEqual(Array.from(artifactChaosHost.state.inventory), Array.from(artifactChaosHost.state.chaosPool));
    assert.strictEqual(artifactChaosIds.length, GAME_CONSTANTS.MAX_ARTIFACTS);
    assert.strictEqual(new Set(artifactChaosIds).size, GAME_CONSTANTS.MAX_ARTIFACTS);
    assert(artifactChaosIds.every(id => allowedArtifactIds.has(id)));

    // One Joker can fill only one missing slot in a conjunctive card requirement.
    assert.strictEqual(
      GameUtils.buildDeckContext(['snow_rabbit_christmas', 'joker', 'marshmallow'])
        .matchesRequiredCardSlots(['night_rabbit', 'silver_rabbit']),
      false
    );
    assert.strictEqual(
      GameUtils.buildDeckContext(['snow_rabbit_christmas', 'night_rabbit', 'joker'])
        .matchesRequiredCardSlots(['night_rabbit', 'silver_rabbit']),
      true
    );
    const christmasSnow = getCard('snow_rabbit_christmas');
    assert.strictEqual(
      Logic.calculateInitialStats(christmasSnow, ['snow_rabbit_christmas', 'joker', 'marshmallow'], GameUtils.getAllCards(), 0).activeTrait,
      null
    );
    assert.strictEqual(
      Logic.calculateInitialStats(christmasSnow, ['snow_rabbit_christmas', 'night_rabbit', 'joker'], GameUtils.getAllCards(), 0).activeTrait,
      'christmas_rabbit_trio'
    );

    // Variant rabbit copies follow the active trait of their actual source card.
    [
      'snow_rabbit_valentine', 'silver_rabbit_valentine',
      'snow_rabbit_halloween', 'silver_rabbit_halloween',
      'snow_rabbit_christmas', 'silver_rabbit_christmas'
    ]
      .forEach(id => {
        const conditionalCopy = getCard(id).skills.find(skill =>
          ['실버스톰', '헤븐리루어'].includes(skill.name)
        );
        assert(conditionalCopy);
        assert.strictEqual(conditionalCopy.effects[0].condition, 'source_trait_active');
      });

    // Positive statuses are neither counted nor removed as debuffs.
    const statusTarget = makeUnit({ buffs: { guard: 1, weak: 1, burn: 2 } });
    assert.strictEqual(StatusRules.countNegativeKinds(statusTarget.buffs), 2);
    SideEffects.apply({ target: statusTarget, source: makeUnit(), logFn: quiet }, { type: 'clear_target_debuffs' });
    assert.deepStrictEqual({ ...statusTarget.buffs }, { guard: 1 });

    // Delayed presence-only statuses never become artificial stacks.
    const delayedEffect = { type: 'delayed_attack_debuffs', turns: 3, debuffs: ['weak', 'burn', 'stun'] };
    const resolvedDelayed = buildResolvedDelayedSkill(
      { name: 'test', type: 'mag', val: 1, effects: [delayedEffect] },
      delayedEffect,
      1
    );
    assert.strictEqual(Object.hasOwn(resolvedDelayed.effects.find(effect => effect.id === 'weak'), 'stack'), false);
    assert.strictEqual(resolvedDelayed.effects.find(effect => effect.id === 'burn').stack, 1);
    assert.strictEqual(Object.hasOwn(resolvedDelayed.effects.find(effect => effect.id === 'stun'), 'stack'), false);

    const christmasStats = Logic.calculateInitialStats(
      christmasSnow,
      ['snow_rabbit_christmas', 'night_rabbit', 'joker'],
      GameUtils.getAllCards(),
      0
    );
    const activeChristmasSnow = makeUnit({ ...christmasStats.stats, proto: christmasSnow, activeTrait: christmasStats.activeTrait, baseCrit: -100 });
    const inactiveChristmasSnow = { ...activeChristmasSnow, activeTrait: null, buffs: {} };
    const copiedSilverStorm = christmasSnow.skills.find(skill => skill.name === '실버스톰');
    const copiedSkillTarget = makeUnit();
    const activeCopyDamage = Logic.calculateDamage(activeChristmasSnow, copiedSkillTarget, copiedSilverStorm, [], [], quiet, 'default', [], 1, []).dmg;
    const inactiveCopyDamage = Logic.calculateDamage(inactiveChristmasSnow, makeUnit(), copiedSilverStorm, [], [], quiet, 'default', [], 1, []).dmg;
    assert.strictEqual(activeCopyDamage, inactiveCopyDamage * 2);

    // Every stack grant uses the artifact-aware cap and increment rule.
    const stackTarget = makeUnit();
    SideEffects.apply(
      { target: stackTarget, source: makeUnit(), artifacts: ['over_flame'], logFn: quiet },
      { type: 'debuff', id: 'burn', stack: 1 }
    );
    assert.strictEqual(stackTarget.buffs.burn, 2);
    const divineTarget = makeUnit();
    SideEffects.apply(
      { target: divineTarget, source: makeUnit(), artifacts: ['over_divine'], logFn: quiet },
      { type: 'check_divine_3_stun_else_add' }
    );
    assert.strictEqual(divineTarget.buffs.divine, 2);

    // Zero is a valid multiplier, and guard applies on the player-to-enemy path.
    const attacker = makeUnit();
    const zeroTarget = makeUnit();
    assert.strictEqual(
      Logic.calculateDamage(attacker, zeroTarget, { name: 'zero', type: 'phy', val: 0, effects: [] }, [], [], quiet, 'default', [], 1, []).dmg,
      0
    );
    const guardedTarget = makeUnit({ buffs: { guard: 1 } });
    assert.strictEqual(
      Logic.calculateDamage(attacker, guardedTarget, { name: 'hit', type: 'phy', val: 1, effects: [] }, [], [], quiet, 'default', [], 1, []).dmg,
      50
    );
    const enhancedGuardTarget = makeUnit({
      buffs: { guard: 1 },
      guardDamageReduction: 0.75,
      guardEnhancedTurns: 1
    });
    assert.strictEqual(
      Logic.calculateDamage(attacker, enhancedGuardTarget, { name: 'hit', type: 'phy', val: 1, effects: [] }, [], [], quiet, 'default', [], 1, []).dmg,
      25
    );

    const nonEnhancedGuardTarget = makeUnit({ buffs: { guard: 3 }, guardDamageReduction: 0.75 });
    assert.strictEqual(
      Logic.calculateDamage(attacker, nonEnhancedGuardTarget, { name: 'hit', type: 'phy', val: 1, effects: [] }, [], [], quiet, 'default', [], 1, []).dmg,
      50
    );

    // A short refresh cannot erase a longer guard; only the exact "가드" skill is enhanced.
    const longGuardSource = makeUnit({ buffs: { guard: 3 } });
    SideEffects.apply(
      { source: longGuardSource, skill: { name: '가드' } },
      { type: 'buff', id: 'guard', duration: 1 }
    );
    assert.strictEqual(longGuardSource.buffs.guard, 3);
    assert.strictEqual(longGuardSource.guardEnhancedTurns, 1);
    const divineArmorSource = makeUnit({ buffs: {} });
    SideEffects.apply(
      { source: divineArmorSource, skill: { name: '디바인아머' } },
      { type: 'buff', id: 'damage_half', duration: 3 }
    );
    assert.strictEqual(divineArmorSource.guardEnhancedTurns, undefined);
    tickTurnBuffs(longGuardSource);
    assert.strictEqual(longGuardSource.buffs.guard, 2);
    assert.strictEqual(longGuardSource.guardEnhancedTurns, undefined);

    // The real Guardian deck setup shares the reduction value, but only the exact skill activates it.
    const guardianBattle = {
      state: {
        mode: 'origin', gameType: 'challenge', hardMode: false, enemyScale: 0,
        deck: ['guardian', 'victoria', null], chaosBuffs: [], artifacts: []
      },
      battle: { players: [], enemy: null, fieldBuffs: [], activeTraits: [], delayedEffects: [] },
      getCardData: getCard,
      getCurrentStageEnemyData: () => ENEMIES[0],
      showBattleScreen: quiet,
      initLogs: [],
      clearCalls: 0,
      clearBattleLog() { this.clearCalls += 1; this.initLogs.length = 0; },
      renderBattleView: quiet,
      hasArtifact: () => false,
      log(message) { this.initLogs.push(String(message)); },
      loseBattle: quiet
    };
    const originalStartPlayerTurn = BattleRuntime.TurnManager.startPlayerTurn;
    BattleRuntime.TurnManager.startPlayerTurn = quiet;
    BattleRuntime.startBattleInit(guardianBattle);
    BattleRuntime.TurnManager.startPlayerTurn = originalStartPlayerTurn;
    assert.strictEqual(guardianBattle.clearCalls, 1);
    assert(guardianBattle.initLogs.some(line => line.includes('[특성] 가디언')));
    assert(guardianBattle.initLogs.some(line => line.includes('전투 개시!')));
    const rejectedBattle = {
      state: { mode: 'origin', deck: [null, null, null] },
      showAlert: quiet,
      clearBattleLog() { throw new Error('rejected battle must not clear the log'); }
    };
    BattleRuntime.startBattleInit(rejectedBattle);
    const guardianUnit = guardianBattle.battle.players[0];
    const victoriaUnit = guardianBattle.battle.players[1];
    assert.strictEqual(guardianUnit.guardDamageReduction, 0.75);
    assert.strictEqual(victoriaUnit.guardDamageReduction, 0.75);
    const guardianGuard = guardianUnit.skills.find(skill => skill.name === '가드');
    SideEffects.apply({ source: guardianUnit, skill: guardianGuard }, guardianGuard.effects[0]);
    const divineArmor = victoriaUnit.skills.find(skill => skill.name === '디바인아머');
    SideEffects.apply({ source: victoriaUnit, skill: divineArmor }, divineArmor.effects[0]);
    assert.strictEqual(guardianUnit.guardEnhancedTurns, 1);
    assert.strictEqual(victoriaUnit.guardEnhancedTurns, undefined);
    guardianUnit.def = 0;
    victoriaUnit.def = 0;
    assert.strictEqual(
      Logic.calculateDamage(attacker, guardianUnit, { name: 'hit', type: 'phy', val: 1, effects: [] }, [], [], quiet, 'default', [], 1, []).dmg,
      25
    );
    assert.strictEqual(
      Logic.calculateDamage(attacker, victoriaUnit, { name: 'hit', type: 'phy', val: 1, effects: [] }, [], [], quiet, 'default', [], 1, []).dmg,
      50
    );

    // "Critical chance +40%" adds percentage points instead of rolling a second 40% lottery.
    const criticalRandom = Math.random;
    const dimensionZero = getCard('trans_gray').skills.find(skill => skill.name === '디멘션제로');
    Math.random = () => 0.49;
    assert.strictEqual(
      Logic.calculateDamage(
        makeUnit({ baseCrit: 10, proto: getCard('trans_gray') }),
        makeUnit(),
        dimensionZero,
        [],
        [],
        quiet,
        'default',
        [],
        1,
        []
      ).isCrit,
      true
    );
    Math.random = () => 0.05;
    assert.strictEqual(
      Logic.calculateDamage(
        makeUnit({ baseCrit: 0 }),
        makeUnit(),
        { name: 'zero crit', type: 'phy', val: 1, effects: [] },
        [],
        [],
        quiet,
        'default',
        [],
        1,
        []
      ).isCrit,
      false
    );
    const dreamForm = getCard('trans_lumi').skills.find(skill => skill.name === '꿈의형태');
    Math.random = () => 0.99;
    assert.strictEqual(
      Logic.calculateDamage(
        makeUnit({ baseCrit: -100, proto: getCard('trans_lumi') }),
        makeUnit(),
        dreamForm,
        [{ name: 'sun_bless', turns: 1 }],
        [],
        quiet,
        'default',
        [],
        1,
        []
      ).isCrit,
      true,
      'Dream Form must be able to promote a non-critical roll to a critical hit'
    );
    const dreamAttacker = makeUnit({
      atk: 100, matk: 100, def: 0, mdef: 0, baseCrit: -100, proto: getCard('trans_lumi')
    });
    const stunTarget = makeUnit({ def: 0, mdef: 0, buffs: { stun: 1 } });
    const fusedTarget = makeUnit({ def: 0, mdef: 0 });
    const iceDream = Logic.calculateDamage(
      dreamAttacker, stunTarget, dreamForm, [{ name: 'sun_bless', turns: 1 }], [], quiet, 'default', [], 1, ['ice_break']
    ).dmg;
    const rouletteDream = Logic.calculateDamage(
      dreamAttacker, fusedTarget, dreamForm, [{ name: 'sun_bless', turns: 1 }], [], quiet, 'default', [], 1, ['death_roulette']
    ).dmg;
    assert.strictEqual(iceDream, rouletteDream, '2x artifacts must multiply after Dream Form fusion');
    Math.random = criticalRandom;

    assert.strictEqual(isBehemothTraitType('behemoth_trait'), true);
    assert.strictEqual(isBehemothTraitType('behemoth_liberated_trait'), true);
    assert.strictEqual(
      ENEMIES.find(enemy => enemy.id === 'demon_god').skills.some(skill => skill.name === '데스핸드'),
      false
    );

    // Enemy debuffs use the same mode-aware stat calculation as player attacks.
    const weakenedEnemy = makeUnit({ buffs: { weak: 1 } });
    assert.strictEqual(Logic.calculateStats(weakenedEnemy, [], 'default', [], 1).atk, 80);
    assert.strictEqual(Logic.calculateStats(weakenedEnemy, [], 'curse', [], 1).atk, 60);

    // Gray's random multiplier reaches all declared values.
    const graySkill = ENEMIES.find(enemy => enemy.id === 'gray').skills.find(skill => skill.name === '영혼절단');
    const originalRandom = Math.random;
    Math.random = () => 0;
    assert.strictEqual(Logic.resolveSkillMultiplier(graySkill, ENEMIES.find(enemy => enemy.id === 'gray'), quiet), 2);
    Math.random = () => 0.4;
    assert.strictEqual(Logic.resolveSkillMultiplier(graySkill, ENEMIES.find(enemy => enemy.id === 'gray'), quiet), 3);
    Math.random = () => 0.999;
    assert.strictEqual(Logic.resolveSkillMultiplier(graySkill, ENEMIES.find(enemy => enemy.id === 'gray'), quiet), 4);
    const santa = makeUnit({ proto: getCard('santa'), activeTrait: null });
    const santaSkill = santa.proto.skills.find(skill => skill.name === '징글벨');
    assert.strictEqual(Logic.resolveSkillMultiplier(santaSkill, santa, quiet), 5);
    Math.random = originalRandom;

    // Thor swaps the already-scaled current/base pairs instead of restoring constants.
    const thor = makeUnit({ atk: 140, matk: 70, def: 126, mdef: 63, baseAtk: 140, baseMatk: 70, baseDef: 126, baseMdef: 63 });
    SideEffects.apply({ source: thor, logFn: quiet }, { type: 'swap_self_stats' });
    assert.deepStrictEqual(
      [thor.atk, thor.matk, thor.def, thor.mdef, thor.baseAtk, thor.baseMatk, thor.baseDef, thor.baseMdef],
      [70, 140, 63, 126, 70, 140, 63, 126]
    );

    // Black Swan's party critical bonus is applied once to its owner.
    const blackSwan = getCard('black_swan');
    const blackSwanInit = Logic.calculateInitialStats(blackSwan, ['black_swan', 'vampire', 'vampire'], GameUtils.getAllCards(), 0);
    assert.strictEqual(blackSwanInit.stats.baseCrit, GAME_CONSTANTS.BASE_CRIT + 20);

    const allCardData = GameUtils.getAllCards();
    const buildWaveUnit = (id, deck, idx) => {
      const proto = getCard(id);
      const init = Logic.calculateInitialStats(proto, deck, allCardData, idx);
      return makeUnit({
        id,
        name: proto.name,
        ...init.stats,
        proto,
        activeTrait: init.activeTrait,
        pos: idx,
        isDead: false,
        skills: JSON.parse(JSON.stringify(proto.skills)),
        buffs: {}
      });
    };

    // Time Magician's balance adjustment is reflected in its source stats.
    assert.deepStrictEqual(
      Object.values(getCard('time_magician').stats),
      [330, 70, 90, 50, 55]
    );

    // New positional, opening-turn, party-stat, and field-stat traits use engine conventions.
    const allNormalDeck = ['discipline_captain', 'marshmallow', 'kobold'];
    const disciplineFront = buildWaveUnit('discipline_captain', allNormalDeck, 0);
    const disciplinedPeer = buildWaveUnit('marshmallow', allNormalDeck, 1);
    assert.strictEqual(disciplineFront.activeTrait, 'vanguard_all_grade_party_def_mdef');
    assert.deepStrictEqual([disciplineFront.def, disciplineFront.mdef], [120, 120]);
    assert.deepStrictEqual([disciplinedPeer.def, disciplinedPeer.mdef], [100, 100]);
    const mixedDiscipline = buildWaveUnit(
      'discipline_captain',
      ['discipline_captain', 'marshmallow', 'paladin'],
      0
    );
    assert.strictEqual(mixedDiscipline.activeTrait, null);
    assert.deepStrictEqual([mixedDiscipline.def, mixedDiscipline.mdef], [60, 60]);

    const starDeck = ['shooting_star_boy', 'marshmallow', 'kobold'];
    const shootingStar = buildWaveUnit('shooting_star_boy', starDeck, 0);
    assert.strictEqual(shootingStar.mdef, 38);
    assert.strictEqual(Logic.calculateStats(shootingStar, [], 'default', [], 1).atk, 170);
    assert.strictEqual(Logic.calculateStats(shootingStar, [], 'default', [], 2).atk, 170);
    assert.strictEqual(Logic.calculateStats(shootingStar, [], 'default', [], 3).atk, 85);
    const lateShootingStar = { ...shootingStar, enteredAtTurn: 3 };
    assert.strictEqual(Logic.calculateStats(lateShootingStar, [], 'default', [], 3).atk, 170);
    assert.strictEqual(Logic.calculateStats(lateShootingStar, [], 'default', [], 4).atk, 170);
    assert.strictEqual(Logic.calculateStats(lateShootingStar, [], 'default', [], 5).atk, 85);
    const duplicateStarDeck = ['shooting_star_boy', 'shooting_star_boy', 'shooting_star_boy'];
    assert(Logic.calculateInitialStats(getCard('shooting_star_boy'), duplicateStarDeck, GameUtils.getAllCards(), 0).stats.mdef >= 0);
    const starSkillTarget = makeUnit({ hp: 5000, maxHp: 5000 });
    const fullHpStar = { ...shootingStar, hp: shootingStar.maxHp, baseCrit: -100 };
    const hurtStar = { ...shootingStar, hp: shootingStar.maxHp - 1, baseCrit: -100 };
    const fullHpStarDamage = Logic.calculateDamage(
      fullHpStar, starSkillTarget, starfallDash, [], [], quiet, 'default', starDeck, 3, []
    ).dmg;
    const hurtStarDamage = Logic.calculateDamage(
      hurtStar, starSkillTarget, starfallDash, [], [], quiet, 'default', starDeck, 3, []
    ).dmg;
    assert.strictEqual(fullHpStarDamage, hurtStarDamage * 2);

    const madDeck = ['mad_scientist', 'luna', 'paladin'];
    const madScientist = buildWaveUnit('mad_scientist', madDeck, 0);
    const madScientistPeer = buildWaveUnit('luna', madDeck, 1);
    assert.deepStrictEqual(
      [madScientist.atk, madScientist.matk, madScientist.def, madScientist.mdef],
      [104, 104, 71, 71]
    );
    assert.deepStrictEqual(
      [madScientistPeer.atk, madScientistPeer.matk, madScientistPeer.def, madScientistPeer.mdef],
      [169, 169, 78, 84]
    );
    const duplicateMadDeck = ['mad_scientist', 'mad_scientist', 'luna'];
    const duplicateMadScientist = buildWaveUnit('mad_scientist', duplicateMadDeck, 0);
    const duplicateMadPeer = buildWaveUnit('luna', duplicateMadDeck, 2);
    assert.deepStrictEqual(
      [duplicateMadScientist.atk, duplicateMadScientist.matk, duplicateMadScientist.def, duplicateMadScientist.mdef],
      [104, 104, 71, 71]
    );
    assert.deepStrictEqual(
      [duplicateMadPeer.atk, duplicateMadPeer.matk, duplicateMadPeer.def, duplicateMadPeer.mdef],
      [169, 169, 78, 84]
    );

    assert.strictEqual(
      buildWaveUnit('paladin', ['marshmallow', 'paladin', 'kobold'], 1).atk,
      210
    );
    assert.strictEqual(
      buildWaveUnit('paladin', ['paladin', 'marshmallow', 'kobold'], 0).atk,
      105
    );

    const victoriaLeader = buildWaveUnit('victoria', ['marshmallow', 'kobold', 'victoria'], 2);
    const victoriaFront = buildWaveUnit('victoria', ['victoria', 'marshmallow', 'kobold'], 0);
    assert.strictEqual(victoriaLeader.fieldBuffStatMult, 2);
    assert.strictEqual(victoriaFront.fieldBuffStatMult, undefined);
    assert.deepStrictEqual(
      [
        Logic.calculateStats(victoriaLeader, [{ name: 'sun_bless' }], 'default', [], 1).atk,
        Logic.calculateStats(victoriaFront, [{ name: 'sun_bless' }], 'default', [], 1).atk
      ],
      [160, 130]
    );
    const forcedCrit = { name: '검증용 치명타', type: 'phy', val: 1, effects: [{ type: 'force_crit' }] };
    const critTarget = makeUnit({ def: 0, mdef: 0 });
    assert.strictEqual(
      Logic.calculateDamage(victoriaLeader, critTarget, forcedCrit, [{ name: 'sun_bless' }], [], quiet, 'default', [], 1, []).dmg,
      432
    );
    assert.strictEqual(
      Logic.calculateDamage(victoriaFront, critTarget, forcedCrit, [{ name: 'sun_bless' }], [], quiet, 'default', [], 1, []).dmg,
      273
    );
    assert.strictEqual(
      Logic.calculateDamage(victoriaLeader, critTarget, forcedCrit, [{ name: 'sun_bless' }], [], quiet, 'flood', [], 1, []).dmg,
      858
    );

    const alternatingUnit = makeUnit({ atk: 100, matk: 100, alternatingAttackStatPercent: 50 });
    assert.deepStrictEqual(
      [
        Logic.calculateStats(alternatingUnit, [], 'default', [], 1).atk,
        Logic.calculateStats(alternatingUnit, [], 'default', [], 1).matk
      ],
      [50, 150]
    );
    assert.deepStrictEqual(
      [
        Logic.calculateStats(alternatingUnit, [], 'default', [], 2).atk,
        Logic.calculateStats(alternatingUnit, [], 'default', [], 2).matk
      ],
      [150, 50]
    );

    // New death effects preserve exact damage and stack conditions.
    const deathTarget = makeUnit({ hp: 10000, maxHp: 10000, baseCrit: -100 });
    const supernovaUnit = buildWaveUnit('supernova', ['supernova'], 0);
    supernovaUnit.baseCrit = -100;
    const supernovaDeath = Logic.handleDeathTraits(
      supernovaUnit, deathTarget, [], quiet, ['supernova'], 1, []
    );
    assert.strictEqual(supernovaDeath.damageToKiller, 500);
    assert.strictEqual(supernovaDeath.killerDebuffs.burn, 3);

    const fireworksUnit = buildWaveUnit(
      'fireworks_girl',
      ['fireworks_girl', 'astrologer', 'paladin'],
      0
    );
    fireworksUnit.baseCrit = -100;
    assert.strictEqual(
      Logic.handleDeathTraits(
        fireworksUnit,
        deathTarget,
        [],
        quiet,
        ['fireworks_girl', 'astrologer', 'paladin'],
        1,
        []
      ).damageToKiller,
      800
    );
    assert.strictEqual(
      Logic.handleDeathTraits(
        fireworksUnit,
        deathTarget,
        [],
        quiet,
        ['fireworks_girl', 'supernova'],
        1,
        []
      ).damageToKiller,
      0
    );

    const makeRpg = (source, deck, fieldBuffs = []) => ({
      state: { deck, artifacts: [], mode: 'default' },
      battle: { players: [source], enemy: makeUnit({ id: 'enemy' }), fieldBuffs, activeTraits: [], delayedEffects: [], turn: 1, currentPlayerIdx: 0, phase: 'player-ready', isFinished: false },
      NORMAL_ATTACK: { name: '일반 공격', type: 'phy', tier: 1, cost: 0, val: 1, effects: [] },
      getCardData: getCard,
      hasArtifact: () => false,
      log: quiet,
      winBattle: quiet,
      loseBattle: quiet,
      renderBattleView: quiet,
      renderBattleControls: quiet
    });

    // Ash and Christmas Jasmine retaliate only while their own card is alive.
    const deadAsh = buildWaveUnit('ash', ['ash'], 0);
    const ashKiller = makeUnit({ hp: 5000, maxHp: 5000, buffs: {} });
    const ashLinkedRpg = makeRpg(deadAsh, ['ash']);
    deadAsh.isDead = true;
    ashLinkedRpg.battle.players = [deadAsh];
    BattleRuntime.handleLinkedDeathTraits(ashLinkedRpg, deadAsh, ashKiller);
    assert.strictEqual(ashKiller.hp, 5000);

    const deadChristmasJasmine = buildWaveUnit('jasmine_christmas', ['jasmine_christmas'], 0);
    const jasmineKiller = makeUnit({ hp: 5000, maxHp: 5000, buffs: {} });
    const jasmineLinkedRpg = makeRpg(deadChristmasJasmine, ['jasmine_christmas']);
    deadChristmasJasmine.isDead = true;
    jasmineLinkedRpg.battle.players = [deadChristmasJasmine];
    BattleRuntime.handleLinkedDeathTraits(jasmineLinkedRpg, deadChristmasJasmine, jasmineKiller);
    assert.strictEqual(jasmineKiller.hp, 5000);

    // Great Detective applies its deck-wide fifth-turn critical and conditional debuffs.
    const detectiveSource = buildWaveUnit('great_detective', ['great_detective'], 0);
    detectiveSource.baseCrit = -100;
    const detectiveTarget = makeUnit({ def: 0, mdef: 0, buffs: {} });
    const lucidFlash = detectiveSource.skills.find(skill => skill.name === '루시드플래시');
    assert.strictEqual(
      Logic.calculateDamage(detectiveSource, detectiveTarget, lucidFlash, [], ['deck_turn_modulo_force_crit'], quiet, 'default', [], 4, []).isCrit,
      false
    );
    assert.strictEqual(
      Logic.calculateDamage(detectiveSource, detectiveTarget, lucidFlash, [], ['deck_turn_modulo_force_crit'], quiet, 'default', [], 5, []).isCrit,
      true
    );
    const detectiveRpg = makeRpg(detectiveSource, ['great_detective']);
    detectiveRpg.battle.turn = 5;
    BattleRuntime.applySkillEffects(detectiveRpg, detectiveSource, detectiveRpg.battle.enemy, lucidFlash);
    assert.deepStrictEqual(
      [detectiveRpg.battle.enemy.buffs.silence, detectiveRpg.battle.enemy.buffs.curse, detectiveRpg.battle.enemy.buffs.divine],
      [1, 1, 1]
    );
    const finalAnswer = detectiveSource.skills.find(skill => skill.name === '파이널앤서');
    const finalAnswerTurnFour = Logic.calculateDamage(
      detectiveSource, detectiveTarget, finalAnswer, [], [], quiet, 'default', [], 4, []
    ).dmg;
    const finalAnswerTurnFive = Logic.calculateDamage(
      detectiveSource, detectiveTarget, finalAnswer, [], [], quiet, 'default', [], 5, []
    ).dmg;
    assert.strictEqual(finalAnswerTurnFive, finalAnswerTurnFour * 2);

    // The Blue Moon Priest vanguard trait remains active after its owner dies.
    assert.strictEqual(
      Logic.calculateInitialStats(getCard('blue_moon_priest'), ['blue_moon_priest'], GameUtils.getAllCards(), 0).activeTrait,
      'vanguard_moon_bless_every_3_turns'
    );
    assert.strictEqual(
      Logic.calculateInitialStats(getCard('blue_moon_priest'), ['blue_moon_priest'], GameUtils.getAllCards(), 1).activeTrait,
      null
    );
    const fallenMoonPriest = buildWaveUnit('blue_moon_priest', ['blue_moon_priest', 'marshmallow'], 0);
    const moonFallback = buildWaveUnit('marshmallow', ['blue_moon_priest', 'marshmallow'], 1);
    const moonTraitRpg = makeRpg(fallenMoonPriest, ['blue_moon_priest', 'marshmallow']);
    fallenMoonPriest.isDead = true;
    moonTraitRpg.battle.players = [fallenMoonPriest, moonFallback];
    moonTraitRpg.battle.activeTraits = ['vanguard_moon_bless_every_3_turns'];
    moonTraitRpg.battle.turn = 3;
    moonTraitRpg.battle.isNewTurn = true;
    BattleRuntime.TurnManager.startPlayerTurn(moonTraitRpg);
    assert.strictEqual(moonTraitRpg.battle.fieldBuffs.some(buff => buff.name === 'moon_bless'), true);

    const originalEndPlayerTurnForNewCards = BattleRuntime.TurnManager.endPlayerTurn;
    BattleRuntime.TurnManager.endPlayerTurn = quiet;

    // The two delayed support skills reserve a field only: no damage at either phase.
    for (const [id,name,field] of [['blessing_tail','홀리블레싱','sanctuary'],['alchemist','은빛마법진','moon_bless']]) {
      const caster = buildWaveUnit(id, [id], 0);
      const supportRpg = makeRpg(caster, [id]);
      const support = caster.skills.find(skill => skill.name === name);
      BattleRuntime.executeSkill(supportRpg, caster, supportRpg.battle.enemy, support);
      assert.strictEqual(supportRpg.battle.enemy.hp, 1000);
      assert.strictEqual(supportRpg.battle.fieldBuffs.length, 0);
      assert.deepStrictEqual(Array.from(supportRpg.battle.delayedEffects, effect => effect.turn), [2]);
      supportRpg.battle.turn = 2;
      supportRpg.battle.isNewTurn = false;
      BattleRuntime.TurnManager.startPlayerTurn(supportRpg);
      assert.strictEqual(supportRpg.battle.enemy.hp, 1000);
      assert.deepStrictEqual(Array.from(supportRpg.battle.fieldBuffs, buff => buff.name), [field]);
      assert.strictEqual(supportRpg.battle.delayedEffects.length, 0);
    }

    // Plague applies its random debuff on EACH of five real reserved triggers.
    const venomCaster = buildWaveUnit('venom', ['venom'], 0);
    venomCaster.baseCrit = -100;
    const plagueRpg = makeRpg(venomCaster, ['venom']);
    plagueRpg.battle.enemy = makeUnit({hp:5000,maxHp:5000,buffs:{}});
    BattleRuntime.executeSkill(plagueRpg, venomCaster, plagueRpg.battle.enemy, venomCaster.skills.find(skill => skill.name === '플레이그'));
    assert.strictEqual(plagueRpg.battle.enemy.hp, 5000);
    assert.deepStrictEqual(Object.keys(plagueRpg.battle.enemy.buffs), []);
    assert.deepStrictEqual(Array.from(plagueRpg.battle.delayedEffects, effect => effect.turn), [2,3,4,5,6]);
    for (let turn = 2; turn <= 6; turn++) {
      // Clear the observed status so a one-time application cannot satisfy later hits.
      plagueRpg.battle.enemy.buffs = {};
      plagueRpg.battle.turn = turn;
      plagueRpg.battle.isNewTurn = false;
      BattleRuntime.TurnManager.startPlayerTurn(plagueRpg);
      assert.strictEqual(plagueRpg.battle.enemy.hp, 5000 - (turn - 1) * 100);
      assert.strictEqual(Object.keys(plagueRpg.battle.enemy.buffs).length, 1);
      assert.strictEqual(plagueRpg.battle.delayedEffects.length, 6 - turn);
    }

    // Creation Prayer holds both its field and debuff effects until the delayed hit resolves.
    const creationCaster = buildWaveUnit('blue_moon_priest', ['blue_moon_priest'], 0);
    const creationRpg = makeRpg(creationCaster, ['blue_moon_priest']);
    creationRpg.battle.enemy = makeUnit({ id: 'creation-target', hp: 5000, maxHp: 5000, buffs: {} });
    const creationPrayer = creationCaster.skills.find(skill => skill.name === '창조의기도');
    BattleRuntime.executeSkill(creationRpg, creationCaster, creationRpg.battle.enemy, creationPrayer);
    assert.strictEqual(creationRpg.battle.fieldBuffs.some(buff => buff.name === 'sanctuary'), false);
    assert.strictEqual(creationRpg.battle.enemy.buffs.divine, undefined);
    const resolvedCreationPrayer = creationRpg.battle.delayedEffects[0].skill;
    BattleRuntime.executeSkill(creationRpg, creationCaster, creationRpg.battle.enemy, resolvedCreationPrayer, true);
    assert.strictEqual(creationRpg.battle.fieldBuffs.some(buff => buff.name === 'sanctuary'), true);
    assert.strictEqual(creationRpg.battle.enemy.buffs.divine, 1);

    // Trauma drains max-HP-based leader health when a skill actually resolves and permits death traits.
    const traumaCaster = buildWaveUnit('trauma', ['trauma', null, 'succubus'], 0);
    const traumaLeader = buildWaveUnit('succubus', ['trauma', null, 'succubus'], 2);
    const traumaRpg = makeRpg(traumaCaster, ['trauma', null, 'succubus']);
    traumaRpg.battle.players = [traumaCaster, null, traumaLeader];
    traumaRpg.battle.enemy = makeUnit({ id: 'trauma-target', hp: 5000, maxHp: 5000, buffs: {} });
    const traumaTestSkill = { name: '검증용 스킬', type: 'sup', cost: 0, effects: [] };
    const traumaLeaderHp = [];
    for (let use = 0; use < 3; use++) {
      traumaRpg.battle.phase = 'player-ready';
      assert.strictEqual(BattleRuntime.executeSkill(traumaRpg, traumaCaster, traumaRpg.battle.enemy, traumaTestSkill), true);
      traumaLeaderHp.push(traumaLeader.hp);
    }
    assert.deepStrictEqual(traumaLeaderHp, [221, 102, 0]);
    assert.strictEqual(traumaLeader.isDead, true);
    assert.strictEqual(traumaRpg.battle.enemy.buffs.silence, 1);

    const delayedTraumaCaster = buildWaveUnit('trauma', ['trauma', null, 'succubus'], 0);
    const delayedTraumaLeader = buildWaveUnit('succubus', ['trauma', null, 'succubus'], 2);
    const delayedTraumaRpg = makeRpg(delayedTraumaCaster, ['trauma', null, 'succubus']);
    delayedTraumaRpg.battle.players = [delayedTraumaCaster, null, delayedTraumaLeader];
    delayedTraumaRpg.battle.enemy = makeUnit({ id: 'delayed-trauma-target', hp: 5000, maxHp: 5000, buffs: {} });
    const mindBreaker = delayedTraumaCaster.skills.find(skill => skill.name === '마인드브레이커');
    BattleRuntime.executeSkill(delayedTraumaRpg, delayedTraumaCaster, delayedTraumaRpg.battle.enemy, mindBreaker);
    assert.strictEqual(delayedTraumaLeader.hp, 340);
    BattleRuntime.executeSkill(
      delayedTraumaRpg,
      delayedTraumaCaster,
      delayedTraumaRpg.battle.enemy,
      delayedTraumaRpg.battle.delayedEffects[0].skill,
      true
    );
    assert.strictEqual(delayedTraumaLeader.hp, 221);

    // Behemoth's stun and Death Roulette both wait for a delayed attack to trigger.
    const delayedBehemoth = buildWaveUnit('behemoth', ['behemoth'], 0);
    delayedBehemoth.baseCrit = -100;
    const delayedBehemothRpg = makeRpg(delayedBehemoth, ['behemoth']);
    delayedBehemothRpg.battle.enemy = makeUnit({ id: 'behemoth-target', hp: 1, maxHp: 1, buffs: {} });
    delayedBehemothRpg.hasArtifact = id => id === 'death_roulette';
    const earthquake = delayedBehemoth.skills.find(skill => skill.name === '어스퀘이크');
    const originalDelayedTimingRandom = Math.random;
    Math.random = () => 0;
    BattleRuntime.executeSkill(delayedBehemothRpg, delayedBehemoth, delayedBehemothRpg.battle.enemy, earthquake);
    assert.strictEqual(delayedBehemothRpg.battle.enemy.buffs.stun, undefined);
    assert.strictEqual(delayedBehemoth.isDead, false);
    BattleRuntime.executeSkill(
      delayedBehemothRpg,
      delayedBehemoth,
      delayedBehemothRpg.battle.enemy,
      delayedBehemothRpg.battle.delayedEffects[0].skill,
      true
    );
    Math.random = originalDelayedTimingRandom;
    assert.strictEqual(delayedBehemothRpg.battle.enemy.buffs.stun, 1);
    assert.strictEqual(delayedBehemothRpg.battle.enemy.hp <= 0, true);
    assert.strictEqual(delayedBehemoth.isDead, true);

    const multiDelayedBehemoth = buildWaveUnit('behemoth', ['behemoth'], 0);
    multiDelayedBehemoth.baseCrit = -100;
    const multiDelayedRpg = makeRpg(multiDelayedBehemoth, ['behemoth']);
    multiDelayedRpg.battle.enemy = makeUnit({ id: 'multi-behemoth-target', hp: 10000, maxHp: 10000, buffs: {} });
    multiDelayedRpg.hasArtifact = id => id === 'death_roulette';
    const multiDelayedSkill = {
      name: '검증용 다단 지연', type: 'mag', cost: 0, val: 1.0,
      effects: [{ type: 'multi_delayed_attack', turns: [1, 2] }]
    };
    const originalMultiDelayedTimingRandom = Math.random;
    Math.random = () => 0;
    BattleRuntime.executeSkill(multiDelayedRpg, multiDelayedBehemoth, multiDelayedRpg.battle.enemy, multiDelayedSkill);
    assert.strictEqual(multiDelayedRpg.battle.delayedEffects.length, 2);
    assert.strictEqual(multiDelayedRpg.battle.enemy.buffs.stun, undefined);
    assert.strictEqual(multiDelayedBehemoth.isDead, false);
    BattleRuntime.executeSkill(
      multiDelayedRpg,
      multiDelayedBehemoth,
      multiDelayedRpg.battle.enemy,
      multiDelayedRpg.battle.delayedEffects[0].skill,
      true
    );
    Math.random = originalMultiDelayedTimingRandom;
    assert.strictEqual(multiDelayedRpg.battle.enemy.buffs.stun, 1);
    assert.strictEqual(multiDelayedBehemoth.isDead, true);

    // Death Roulette can kill a delayed skill's caster during turn startup.
    // The next living card must receive controls, or the battle must end.
    for (const hasNextCard of [true, false]) {
      const deck = hasNextCard ? ['behemoth', 'marshmallow'] : ['behemoth'];
      const caster = buildWaveUnit('behemoth', deck, 0);
      const nextCard = hasNextCard ? buildWaveUnit('marshmallow', deck, 1) : null;
      const turnRpg = makeRpg(caster, deck);
      turnRpg.battle.players = hasNextCard ? [caster, nextCard] : [caster];
      turnRpg.battle.enemy = makeUnit({ id: 'roulette-survivor', hp: 10000, maxHp: 10000, buffs: {} });
      turnRpg.hasArtifact = id => id === 'death_roulette';
      const controls = [];
      const logs = [];
      let losses = 0;
      turnRpg.renderBattleControls = player => controls.push(player);
      turnRpg.log = message => logs.push(message);
      turnRpg.loseBattle = () => { losses++; turnRpg.battle.isFinished = true; };
      const originalRandom = Math.random;
      Math.random = () => 0;
      try {
        BattleRuntime.executeSkill(turnRpg, caster, turnRpg.battle.enemy, earthquake);
        turnRpg.battle.turn = turnRpg.battle.delayedEffects[0].turn;
        turnRpg.battle.isNewTurn = false;
        BattleRuntime.TurnManager.startPlayerTurn(turnRpg);
      } finally {
        Math.random = originalRandom;
      }
      assert(logs.some(message => message.includes('데스룰렛')));
      assert.strictEqual(caster.isDead, true);
      assert.strictEqual(turnRpg.battle.currentPlayerIdx, hasNextCard ? 1 : GAME_CONSTANTS.DECK_SIZE);
      assert.deepStrictEqual(controls, hasNextCard ? [nextCard] : []);
      assert.strictEqual(losses, hasNextCard ? 0 : 1);
    }

    // Replacing a dead caster is still the same player turn: the artificial
    // demon must see the delayed hit even if the next card only uses support.
    for (const [casterId, skillName, hitType] of [
      ['luna_swimsuit', '나이트메어비치', 'phy'],
      ['behemoth', '어스퀘이크', 'mag']
    ]) {
      const deck = [casterId, 'marshmallow'];
      const caster = buildWaveUnit(casterId, deck, 0);
      const nextCard = buildWaveUnit('marshmallow', deck, 1);
      const skill = caster.skills.find(candidate => candidate.name === skillName);
      assert.strictEqual(skill.type, hitType);
      const turnRpg = makeRpg(caster, deck);
      turnRpg.battle.players = [caster, nextCard];
      const enemy = makeUnit({ id: 'artificial_demon_god', hp: 10000, maxHp: 10000,
        def: 100, mdef: 100, baseDef: 100, baseMdef: 100, buffs: {} });
      turnRpg.battle.enemy = enemy;
      turnRpg.hasArtifact = id => id === 'death_roulette';
      const originalRandom = Math.random;
      try {
        Math.random = () => 0;
        BattleRuntime.executeSkill(turnRpg, caster, enemy, skill);
        assert.strictEqual(turnRpg.battle.delayedEffects.length, 1);
        turnRpg.battle.turn = turnRpg.battle.delayedEffects[0].turn;
        turnRpg.battle.isNewTurn = true;
        BattleRuntime.TurnManager.startPlayerTurn(turnRpg);
        assert.strictEqual(caster.isDead, true);
        assert.strictEqual(turnRpg.battle.currentPlayerIdx, 1);
        assert.strictEqual(enemy.lastHitType, hitType);

        Math.random = () => 0.99;
        BattleRuntime.executeSkill(turnRpg, nextCard, enemy,
          { name: '검증용 보조', type: 'sup', cost: 0, effects: [] });
        assert.strictEqual(enemy.lastHitType, hitType);
        enemy.buffs.stun = 1;
        BattleRuntime.TurnManager.startEnemyTurn(turnRpg);
        const protocol = hitType === 'phy' ? 'defProtocolPhy' : 'defProtocolMag';
        const otherProtocol = hitType === 'phy' ? 'defProtocolMag' : 'defProtocolPhy';
        assert.strictEqual(enemy.buffs[protocol], 1);
        assert.strictEqual(enemy.buffs[otherProtocol], undefined);
        assert.strictEqual(enemy.def, hitType === 'phy' ? 150 : 100);
        assert.strictEqual(enemy.mdef, hitType === 'mag' ? 150 : 100);
        assert.strictEqual(enemy.lastHitType, null);
      } finally {
        Math.random = originalRandom;
      }
    }

    BattleRuntime.TurnManager.endPlayerTurn = originalEndPlayerTurnForNewCards;

    // Dream Form penetration is additive with curse: 20% curse + 30% moon + 50% reaper fully removes 100 MDEF.
    const dreamAdditiveSource = makeUnit({ matk: 100, baseCrit: -100, proto: getCard('trans_lumi'), buffs: {} });
    const dreamAdditiveTarget = makeUnit({ mdef: 100, buffs: { curse: 1 }, baseCrit: -100 });
    const dreamAdditiveResult = Logic.calculateDamage(
      dreamAdditiveSource,
      dreamAdditiveTarget,
      getCard('trans_lumi').skills.find(skill => skill.name === '꿈의형태'),
      [{ name: 'moon_bless' }, { name: 'reaper_realm' }],
      [],
      quiet,
      'default',
      [],
      1,
      []
    );
    assert.strictEqual(dreamAdditiveResult.dmg, 520);

    // Transcendence Lumi restores 20 MP on normal attacks, capped at max MP.
    const dreamLumi = makeUnit({
      id: 'trans_lumi', name: '루미(꿈의형태)', mp: 90, maxMp: 100,
      proto: getCard('trans_lumi'), buffs: {}, baseCrit: -100
    });
    const dreamLumiRpg = makeRpg(dreamLumi, ['trans_lumi']);
    const originalEndPlayerTurn = BattleRuntime.TurnManager.endPlayerTurn;
    BattleRuntime.TurnManager.endPlayerTurn = quiet;
    BattleRuntime.executeSkill(
      dreamLumiRpg, dreamLumi, dreamLumiRpg.battle.enemy, dreamLumiRpg.NORMAL_ATTACK
    );
    BattleRuntime.TurnManager.endPlayerTurn = originalEndPlayerTurn;
    assert.strictEqual(dreamLumi.mp, 100);
    assert.deepStrictEqual(
      [dreamLumi.proto.trait.type, dreamLumi.proto.trait.val],
      ['normal_attack_mana_restore', 20]
    );

    // Destiny Roulette and Supernatural share the complete 14-skill pool.
    const roulettePool = [
      ['gold_dragon', '얼티밋브레스'],
      ['zeke', '라그나로크'],
      ['jasmine', '여신강림'],
      ['frozen_witch', '블리자드'],
      ['behemoth', '어스퀘이크'],
      ['gray', '차원절단'],
      ['rumi', '밀키웨이엑스터시'],
      ['phoenix', '메테오임팩트'],
      ['time_ruler', '섀도우트위스트'],
      ['cinderella', '미드나잇스펠'],
      ['luna', '다크메테오'],
      ['sakura', '봉인부'],
      ['cure_master', '레모네이드'],
      ['perfect_aurora', '퍼펙트플랜']
    ];
    const rouletteSource = makeUnit({ id: 'roulette-source', proto: getCard('trans_chaos_lord') });
    const rouletteRpg = makeRpg(rouletteSource, ['trans_chaos_lord']);
    const rouletteSkill = rouletteSource.proto.skills.find(skill => skill.name === '데스티니룰렛');
    const originalRouletteRandom = Math.random;
    const originalExecuteSkill = BattleRuntime.executeSkill;
    roulettePool.forEach(([cardId, skillName], index) => {
      const executedSkills = [];
      rouletteRpg.battle.delayedEffects = [];
      Math.random = () => (index + 0.1) / roulettePool.length;
      BattleRuntime.executeSkill = (rpg, source, target, triggeredSkill) => executedSkills.push(triggeredSkill.name);
      BattleRuntime.applySkillEffects(rouletteRpg, rouletteSource, rouletteRpg.battle.enemy, rouletteSkill);
      const expectedSkill = getCard(cardId).skills.find(skill => skill.name === skillName);
      assert(expectedSkill, 'roulette target is missing: ' + cardId + '/' + skillName);
      if (findDelayedSkillEffect(expectedSkill)) {
        assert.strictEqual(rouletteRpg.battle.delayedEffects.length, 1);
        assert.strictEqual(rouletteRpg.battle.delayedEffects[0].skill.name, skillName);
      } else {
        assert.deepStrictEqual(executedSkills, [skillName]);
      }
    });
    Math.random = originalRouletteRandom;
    BattleRuntime.executeSkill = originalExecuteSkill;

    // Battle initialization applies the scientist's cost penalty and astrologer's party cycle.
    const makeBattleInitRpg = deck => ({
      state: {
        deck,
        artifacts: [],
        chaosBuffs: [],
        mode: 'default',
        gameType: 'standard',
        enemyScale: 0,
        hardMode: false
      },
      battle: {},
      NORMAL_ATTACK: { name: '일반 공격', type: 'phy', tier: 1, cost: 0, val: 1, effects: [] },
      getCardData: getCard,
      getCurrentStageEnemyData: () => ENEMIES[0],
      hasArtifact: () => false,
      showBattleScreen: quiet,
      showAlert: message => { throw new Error(message); },
      clearBattleLog: quiet,
      log: quiet,
      renderBattleView: quiet,
      renderBattleControls: quiet,
      winBattle: quiet,
      loseBattle: quiet
    });
    const startPlayerTurnOriginal = BattleRuntime.TurnManager.startPlayerTurn;
    BattleRuntime.TurnManager.startPlayerTurn = quiet;
    const waveInitRpg = makeBattleInitRpg(['mad_scientist', 'astrologer', 'grand_merchant']);
    BattleRuntime.startBattleInit(waveInitRpg);
    BattleRuntime.TurnManager.startPlayerTurn = startPlayerTurnOriginal;
    assert.deepStrictEqual(
      Array.from(waveInitRpg.battle.players[0].skills, skill => skill.cost),
      [20, 40, 40]
    );
    assert(waveInitRpg.battle.players.every(unit => unit.alternatingAttackStatPercent === 50));
    assert(waveInitRpg.battle.players.every(unit => unit.maxMp === 100 && unit.mp === 100));

    const reserveBattleRpg = makeBattleInitRpg(['marshmallow', null, null]);
    reserveBattleRpg.state.mode = 'artifact_reserve';
    reserveBattleRpg.state.artifactReserveDraft = { active: false };
    let reserveUseCalls = 0;
    reserveBattleRpg.consumeArtifactReserveUsesForBattle = () => { reserveUseCalls++; return []; };
    BattleRuntime.TurnManager.startPlayerTurn = quiet;
    BattleRuntime.startBattleInit(reserveBattleRpg);
    BattleRuntime.TurnManager.startPlayerTurn = startPlayerTurnOriginal;
    assert.strictEqual(reserveUseCalls, 0);

    const buildScaledEnemy = (mode, gameType) => buildBattleEnemy({
      state: { mode, gameType, enemyScale: 0, hardMode: false },
      getCurrentStageEnemyData: () => ENEMIES[0]
    });
    assert.strictEqual(buildScaledEnemy('default', 'challenge').maxHp, ENEMIES[0].stats.hp);
    assert.strictEqual(buildScaledEnemy('artifact_chaos', 'challenge').maxHp, Math.floor(ENEMIES[0].stats.hp * 1.2));
    assert.strictEqual(buildScaledEnemy('artifact_reserve', 'endless').maxHp, Math.floor(ENEMIES[0].stats.hp * 1.1));
    assert.strictEqual(buildScaledEnemy('perfect_plan', 'endless').maxHp, Math.floor(ENEMIES[0].stats.hp * 1.1));
    assert.strictEqual(buildScaledEnemy('origin', 'endless').maxHp, ENEMIES[0].stats.hp);
    assert.strictEqual(GameUtils.usesLimitedCardPool('perfect_plan'), true);
    assert.strictEqual(GameUtils.usesLimitedCardPool('factory'), true);
    assert.strictEqual(GameUtils.usesLimitedCardPool('origin'), false);
    const customFactoryPool = GameUtils.buildCardPool({}, { factoryPool: ['marshmallow', 'rumi'] });
    assert.deepStrictEqual(customFactoryPool.map(c => c.id).sort(), ['marshmallow', 'rumi']);

    // The merchant hands 20 maximum and current mana to the next living ally.
    const merchantVictim = buildWaveUnit('grand_merchant', ['grand_merchant', 'marshmallow', 'kobold'], 0);
    merchantVictim.isDead = true;
    const deadMiddle = makeUnit({ name: 'dead middle', pos: 1, isDead: true });
    const merchantSuccessor = makeUnit({ name: 'successor', pos: 2, isDead: false, mp: 100, maxMp: 100 });
    const merchantRpg = makeRpg(merchantVictim, ['grand_merchant', 'marshmallow', 'kobold']);
    merchantRpg.battle.players = [merchantVictim, deadMiddle, merchantSuccessor];
    BattleRuntime.handleDeathTraits(merchantRpg, merchantVictim, merchantRpg.battle.enemy);
    assert.deepStrictEqual([merchantSuccessor.mp, merchantSuccessor.maxMp], [120, 120]);
    BattleRuntime.applySkillEffects(
      merchantRpg,
      merchantSuccessor,
      merchantRpg.battle.enemy,
      getCard('grand_merchant').skills.find(skill => skill.name === '마나콜렉트')
    );
    assert.deepStrictEqual([merchantSuccessor.mp, merchantSuccessor.maxMp], [120, 120]);

    // The comet trait recovers mana only when a reserved delayed skill actually fires.
    scheduledCallbacks.length = 0;
    const cometSource = buildWaveUnit('comet_tracker', ['comet_tracker'], 0);
    const cometRpg = makeRpg(cometSource, ['comet_tracker']);
    cometRpg.battle.activeTraits = ['vanguard_delayed_mana_restore'];
    cometRpg.battle.enemy = makeUnit({ id: 'comet-target', hp: 5000, maxHp: 5000 });
    const cometTracking = cometSource.skills.find(skill => skill.name === '코멧트래킹');
    BattleRuntime.executeSkill(cometRpg, cometSource, cometRpg.battle.enemy, cometTracking);
    assert.strictEqual(cometSource.mp, 70);
    assert.strictEqual(cometRpg.battle.delayedEffects.length, 1);
    const reservedComet = cometRpg.battle.delayedEffects[0].skill;
    assert.strictEqual(reservedComet.isActualDelayedTrigger, true);
    assert.strictEqual(cometRpg.battle.delayedEffects[0].turn, 3);
    cometRpg.battle.turn = 3;
    cometRpg.battle.isNewTurn = false;
    BattleRuntime.TurnManager.startPlayerTurn(cometRpg);
    assert.strictEqual(cometSource.mp, 80);
    assert.strictEqual(cometRpg.battle.delayedEffects.length, 0);
    cometSource.mp = 50;
    BattleRuntime.executeSkill(
      cometRpg,
      cometSource,
      cometRpg.battle.enemy,
      { name: '즉시 랜덤 보조', type: 'sup', cost: 0, effects: [] },
      true
    );
    assert.strictEqual(cometSource.mp, 50);

    const instantTracker = buildWaveUnit(
      'comet_tracker',
      ['comet_tracker', 'time_ruler', 'time_magician'],
      0
    );
    const instantDelayedCaster = buildWaveUnit(
      'time_ruler',
      ['comet_tracker', 'time_ruler', 'time_magician'],
      1
    );
    const instantTimeMagician = buildWaveUnit(
      'time_magician',
      ['comet_tracker', 'time_ruler', 'time_magician'],
      2
    );
    const instantDelayRpg = makeRpg(
      instantTracker,
      ['comet_tracker', 'time_ruler', 'time_magician']
    );
    instantDelayRpg.battle.players = [instantTracker, instantDelayedCaster, instantTimeMagician];
    instantDelayRpg.battle.currentPlayerIdx = 1;
    instantDelayRpg.battle.activeTraits = ['vanguard_delayed_mana_restore', 'instant_delayed_skills'];
    instantDelayRpg.battle.enemy = makeUnit({ id: 'instant-delay-target', hp: 5000, maxHp: 5000 });
    BattleRuntime.executeSkill(
      instantDelayRpg,
      instantDelayedCaster,
      instantDelayRpg.battle.enemy,
      instantDelayedCaster.skills.find(skill => skill.name === '종언의예고')
    );
    assert.strictEqual(instantDelayedCaster.mp, 80);
    assert.strictEqual(instantDelayRpg.battle.delayedEffects.length, 0);

    // Victoria's proof resolves after three turns and creates both fixed field buffs.
    scheduledCallbacks.length = 0;
    const proofSource = buildWaveUnit('victoria', ['victoria'], 0);
    const proofRpg = makeRpg(proofSource, ['victoria']);
    proofRpg.battle.enemy = makeUnit({ id: 'proof-target', hp: 5000, maxHp: 5000 });
    const miracleProof = proofSource.skills.find(skill => skill.name === '기적의증명');
    BattleRuntime.executeSkill(proofRpg, proofSource, proofRpg.battle.enemy, miracleProof);
    assert.strictEqual(proofRpg.battle.delayedEffects[0].turn, 4);
    proofRpg.battle.turn = 4;
    proofRpg.battle.isNewTurn = false;
    BattleRuntime.TurnManager.startPlayerTurn(proofRpg);
    assert.strictEqual(proofRpg.battle.delayedEffects.length, 0);
    assert.deepStrictEqual(
      Array.from(proofRpg.battle.fieldBuffs, buff => buff.name).sort(),
      ['goddess_descent', 'twinkle_party']
    );

    // Festival Night schedules exactly three Phantom-style hits and checks burn on every hit.
    scheduledCallbacks.length = 0;
    const fireworksSource = buildWaveUnit('fireworks_girl', ['fireworks_girl'], 0);
    fireworksSource.baseCrit = -100;
    const fireworksRpg = makeRpg(fireworksSource, ['fireworks_girl']);
    fireworksRpg.battle.enemy = makeUnit({
      id: 'festival-target',
      hp: 10000,
      maxHp: 10000,
      buffs: { burn: 1 }
    });
    const festivalNight = fireworksSource.skills.find(skill => skill.name === '페스티벌나이트');
    BattleRuntime.executeSkill(fireworksRpg, fireworksSource, fireworksRpg.battle.enemy, festivalNight);
    assert.deepStrictEqual(
      Array.from(fireworksRpg.battle.delayedEffects, effect => effect.turn),
      [2, 3, 4]
    );
    BattleRuntime.executeSkill(
      fireworksRpg,
      fireworksSource,
      fireworksRpg.battle.enemy,
      fireworksRpg.battle.delayedEffects[0].skill,
      true
    );
    delete fireworksRpg.battle.enemy.buffs.burn;
    fireworksRpg.battle.delayedEffects.slice(1).forEach(effect => {
      BattleRuntime.executeSkill(fireworksRpg, fireworksSource, fireworksRpg.battle.enemy, effect.skill, true);
    });
    assert.strictEqual(fireworksRpg.battle.enemy.hp, 9400);

    // Stellar Reading alternates moon creation and moon-to-sun conversion.
    const astrologerSource = buildWaveUnit('astrologer', ['astrologer'], 0);
    const astrologerRpg = makeRpg(astrologerSource, ['astrologer']);
    const stellarReading = astrologerSource.skills.find(skill => skill.name === '스텔라리딩');
    BattleRuntime.applySkillEffects(astrologerRpg, astrologerSource, astrologerRpg.battle.enemy, stellarReading);
    assert.deepStrictEqual(
      Array.from(astrologerRpg.battle.fieldBuffs, buff => buff.name),
      ['moon_bless']
    );
    BattleRuntime.applySkillEffects(astrologerRpg, astrologerSource, astrologerRpg.battle.enemy, stellarReading);
    assert.deepStrictEqual(
      Array.from(astrologerRpg.battle.fieldBuffs, buff => buff.name),
      ['sun_bless']
    );

    // Prophet and the Kaleidoscope artifact share one replacement pass per turn.
    const prophetTraitSource = buildWaveUnit('prophet', ['prophet'], 0);
    const prophetTraitRpg = makeRpg(prophetTraitSource, ['prophet'], [{ name: 'sun_bless' }]);
    prophetTraitRpg.battle.activeTraits = ['field_kaleidoscope_each_turn'];
    prophetTraitRpg.battle.isNewTurn = true;
    let kaleidoscopeReplacementCount = 0;
    const replaceFieldBuffsOriginal = BattleRuntime.replaceFieldBuffsLikeKaleidoscope;
    BattleRuntime.replaceFieldBuffsLikeKaleidoscope = rpg => {
      kaleidoscopeReplacementCount++;
      return replaceFieldBuffsOriginal(rpg);
    };
    BattleRuntime.TurnManager.startPlayerTurn(prophetTraitRpg);
    assert.strictEqual(kaleidoscopeReplacementCount, 1);
    assert.strictEqual(prophetTraitRpg.battle.fieldBuffs.length, 1);

    const prophetCombinedSource = buildWaveUnit('prophet', ['prophet'], 0);
    const prophetCombinedRpg = makeRpg(
      prophetCombinedSource,
      ['prophet'],
      [{ name: 'sun_bless' }]
    );
    prophetCombinedRpg.battle.activeTraits = ['field_kaleidoscope_each_turn'];
    prophetCombinedRpg.battle.isNewTurn = true;
    prophetCombinedRpg.hasArtifact = id => id === 'kaleidoscope';
    kaleidoscopeReplacementCount = 0;
    BattleRuntime.TurnManager.startPlayerTurn(prophetCombinedRpg);
    BattleRuntime.replaceFieldBuffsLikeKaleidoscope = replaceFieldBuffsOriginal;
    assert.strictEqual(kaleidoscopeReplacementCount, 1);
    assert.strictEqual(prophetCombinedRpg.battle.fieldBuffs.length, 1);

    // Sun-Moon Sword Maiden restores mana only after a manual skill-type change.
    scheduledCallbacks.length = 0;
    const swordMaiden = buildWaveUnit('sun_moon_sword_maiden', ['sun_moon_sword_maiden'], 0);
    swordMaiden.mp = 60;
    const swordRpg = makeRpg(swordMaiden, ['sun_moon_sword_maiden']);
    swordRpg.battle.enemy = makeUnit({ id: 'sword-target', hp: 10000, maxHp: 10000 });
    const useSwordSkill = (name, type) => {
      swordRpg.battle.phase = 'player-ready';
      assert.strictEqual(
        BattleRuntime.executeSkill(
          swordRpg,
          swordMaiden,
          swordRpg.battle.enemy,
          { name, type, cost: 10, val: type === 'sup' ? undefined : 1, effects: [] }
        ),
        true
      );
      return swordMaiden.mp;
    };
    assert.strictEqual(useSwordSkill('첫 물리', 'phy'), 50);
    assert.strictEqual(useSwordSkill('같은 물리', 'phy'), 40);
    assert.strictEqual(useSwordSkill('마법 전환', 'mag'), 40);
    assert.strictEqual(useSwordSkill('보조 전환', 'sup'), 40);

    // The complete effect context lets Flare Ribbon inspect special-card grades.
    const flare = makeUnit({ id: 'flare_ribbon', proto: getCard('flare_ribbon') });
    const flareRpg = makeRpg(flare, ['flare_ribbon', 'snow_rabbit_christmas', 'silver_rabbit_christmas']);
    BattleRuntime.applySkillEffects(flareRpg, flare, flareRpg.battle.enemy, flare.proto.skills.find(skill => skill.name === '리듬하이'));
    assert(flareRpg.battle.fieldBuffs.some(buff => buff.name === 'twinkle_party'));
    assert(flareRpg.battle.fieldBuffs.some(buff => buff.name === 'sun_bless'));

    // Prism Shuffle preserves count, keeps replacements unique, and never rolls destiny_oath.
    const prism = makeUnit({ id: 'prism_twin', proto: getCard('prism_twin') });
    const prismRpg = makeRpg(prism, ['prism_twin'], [
      { name: 'sun_bless' }, { name: 'moon_bless' }, { name: 'destiny_oath' }
    ]);
    BattleRuntime.applySkillEffects(prismRpg, prism, prismRpg.battle.enemy, prism.proto.skills.find(skill => skill.name === '프리즘셔플'));
    assert.strictEqual(prismRpg.battle.fieldBuffs.length, 3);
    assert.strictEqual(new Set(prismRpg.battle.fieldBuffs.map(buff => buff.name)).size, 3);
    assert.strictEqual(prismRpg.battle.fieldBuffs.some(buff => buff.name === 'destiny_oath'), false);
    const emptyPrismRpg = makeRpg(prism, ['prism_twin']);
    BattleRuntime.applySkillEffects(emptyPrismRpg, prism, emptyPrismRpg.battle.enemy, prism.proto.skills.find(skill => skill.name === '프리즘셔플'));
    assert.strictEqual(emptyPrismRpg.battle.fieldBuffs.length, 0);

    // A same-named skill cannot trigger another owner's active trait.
    const impostor = makeUnit({ proto: { trait: { type: 'unrelated' } }, activeTrait: null });
    const impostorRpg = makeRpg(impostor, []);
    impostorRpg.battle.activeTraits = ['syn_water_nature'];
    BattleRuntime.applySkillEffects(impostorRpg, impostor, impostorRpg.battle.enemy, { name: '문라이트세레나데', effects: [] });
    assert.strictEqual(impostorRpg.battle.fieldBuffs.length, 0);
    const rumi = makeUnit({ proto: getCard('rumi'), activeTrait: 'syn_water_nature' });
    const rumiRpg = makeRpg(rumi, ['rumi', 'golem']);
    rumiRpg.battle.activeTraits = ['syn_water_nature'];
    BattleRuntime.applySkillEffects(rumiRpg, rumi, rumiRpg.battle.enemy, { name: '문라이트세레나데', effects: [] });
    assert.strictEqual(rumiRpg.battle.fieldBuffs.some(buff => buff.name === 'twinkle_party'), true);

    const bruleeWitch = getCard('brulee_witch');
    const bruleeDebuffPool = ['curse', 'darkness', 'silence', 'weak', 'corrosion'];
    assert.deepStrictEqual(
      [bruleeWitch.name, bruleeWitch.grade, bruleeWitch.element, bruleeWitch.role, bruleeWitch.unlockSource, bruleeWitch.releaseDate],
      ['브륄레위치', 'epic', 'nature', 'debuffer', 'bonus', '2026-11-15']
    );
    assert.deepStrictEqual(
      [bruleeWitch.stats.hp, bruleeWitch.stats.atk, bruleeWitch.stats.matk, bruleeWitch.stats.def, bruleeWitch.stats.mdef],
      [395, 90, 90, 65, 65]
    );
    assert.deepStrictEqual(
      [bruleeWitch.trait.type, bruleeWitch.trait.desc],
      ['death_twinkle', '사망 시 필드 버프 트윙클파티 발동']
    );
    const burningSyrup = bruleeWitch.skills.find(skill => skill.name === '버닝시럽');
    const holyGlaze = bruleeWitch.skills.find(skill => skill.name === '홀리글레이즈');
    const magicGuard = bruleeWitch.skills.find(skill => skill.name === '매직가드');
    assert.strictEqual(bruleeWitch.skills.length, 3);
    assert.deepStrictEqual(
      [magicGuard.type, magicGuard.tier, magicGuard.cost, SkillDisplay.body(magicGuard)],
      ['sup', 1, 10, '자신에게 매직가드 1턴 부여 (마법 피해 무효).']
    );
    assert.strictEqual(
      JSON.stringify(magicGuard.effects),
      JSON.stringify([{ type: 'buff', id: 'magic_guard', duration: 1 }])
    );
    assert.deepStrictEqual(
      [burningSyrup.type, burningSyrup.tier, burningSyrup.cost, burningSyrup.val],
      ['phy', 3, 30, 2]
    );
    assert.deepStrictEqual(
      [holyGlaze.type, holyGlaze.tier, holyGlaze.cost, holyGlaze.val],
      ['mag', 3, 30, 2]
    );
    assert.strictEqual(
      JSON.stringify(burningSyrup.effects),
      JSON.stringify([{ type: 'consume_debuff_then_random_debuff', debuff: 'burn', count: 1, randomCount: 2, pool: bruleeDebuffPool, customLog: '작열 1스택 소모!' }])
    );
    assert.strictEqual(
      JSON.stringify(holyGlaze.effects),
      JSON.stringify([{ type: 'consume_debuff_then_random_debuff', debuff: 'divine', count: 1, randomCount: 2, pool: bruleeDebuffPool, customLog: '디바인 1스택 소모!' }])
    );
    assert.strictEqual(
      JSON.stringify(getCard('fairy_queen').skills.find(skill => skill.name === '이터널위스퍼').effects),
      JSON.stringify([{ type: 'random_debuff_consume_divine' }])
    );
    assert.strictEqual(
      JSON.stringify(getCard('desert_fox').skills.find(skill => skill.name === '황금폭풍').effects),
      JSON.stringify([{ type: 'consume_debuff_then_random_debuff', debuff: 'burn', count: 1, randomCount: 2, pool: ['weak', 'corrosion', 'curse', 'silence'], customLog: '작열 1스택 소모!' }])
    );
    assert.strictEqual(
      featureHost.getReleasedStandardBonusCards(new Date(2026, 10, 14, 12)).some(card => card.id === 'brulee_witch'),
      false
    );
    assert.strictEqual(
      featureHost.getReleasedStandardBonusCards(new Date(2026, 10, 15, 12)).some(card => card.id === 'brulee_witch'),
      true
    );

    const countPoolDebuffs = buffs => bruleeDebuffPool.filter(id => buffs[id]);
    const noBurnTarget = makeUnit({ buffs: {} });
    SideEffects.apply({ target: noBurnTarget, source: makeUnit(), logFn: quiet }, burningSyrup.effects[0]);
    assert.deepStrictEqual(noBurnTarget.buffs, {});
    const burnTarget = makeUnit({ buffs: { burn: 3 } });
    SideEffects.apply({ target: burnTarget, source: makeUnit(), logFn: quiet }, burningSyrup.effects[0]);
    assert.strictEqual(burnTarget.buffs.burn, 2);
    assert.strictEqual(countPoolDebuffs(burnTarget.buffs).length, 2);
    assert.strictEqual(new Set(countPoolDebuffs(burnTarget.buffs)).size, 2);
    const cursedBurnTarget = makeUnit({ buffs: { burn: 1, curse: 1 } });
    SideEffects.apply({ target: cursedBurnTarget, source: makeUnit(), logFn: quiet }, burningSyrup.effects[0]);
    assert.strictEqual(cursedBurnTarget.buffs.burn, undefined);
    assert.strictEqual(cursedBurnTarget.buffs.curse, 1);
    assert(countPoolDebuffs(cursedBurnTarget.buffs).length >= 2);
    assert(countPoolDebuffs(cursedBurnTarget.buffs).length <= 3);

    const noDivineTarget = makeUnit({ buffs: {} });
    SideEffects.apply({ target: noDivineTarget, source: makeUnit(), logFn: quiet }, holyGlaze.effects[0]);
    assert.deepStrictEqual(noDivineTarget.buffs, {});
    const glazeDivineTarget = makeUnit({ buffs: { divine: 2 } });
    SideEffects.apply({ target: glazeDivineTarget, source: makeUnit(), logFn: quiet }, holyGlaze.effects[0]);
    assert.strictEqual(glazeDivineTarget.buffs.divine, 1);
    assert.strictEqual(countPoolDebuffs(glazeDivineTarget.buffs).length, 2);

    const bruleeCaster = buildWaveUnit('brulee_witch', ['brulee_witch'], 0);
    bruleeCaster.baseCrit = -100;
    bruleeCaster.mp = 100;
    const syrupRpg = makeRpg(bruleeCaster, ['brulee_witch']);
    syrupRpg.battle.enemy.hp = 1000;
    syrupRpg.battle.enemy.maxHp = 1000;
    syrupRpg.battle.enemy.def = 0;
    syrupRpg.battle.enemy.buffs = {};
    assert.strictEqual(BattleRuntime.executeSkill(syrupRpg, bruleeCaster, syrupRpg.battle.enemy, burningSyrup), true);
    assert.strictEqual(bruleeCaster.mp, 70);
    assert.strictEqual(syrupRpg.battle.enemy.hp, 820);
    assert.deepStrictEqual(countPoolDebuffs(syrupRpg.battle.enemy.buffs), []);

    const glazeCaster = buildWaveUnit('brulee_witch', ['brulee_witch'], 0);
    glazeCaster.baseCrit = -100;
    glazeCaster.mp = 100;
    const glazeRpg = makeRpg(glazeCaster, ['brulee_witch']);
    glazeRpg.battle.enemy.hp = 1000;
    glazeRpg.battle.enemy.maxHp = 1000;
    glazeRpg.battle.enemy.mdef = 0;
    glazeRpg.battle.enemy.buffs = { divine: 1 };
    assert.strictEqual(BattleRuntime.executeSkill(glazeRpg, glazeCaster, glazeRpg.battle.enemy, holyGlaze), true);
    assert.strictEqual(glazeCaster.mp, 70);
    assert.strictEqual(glazeRpg.battle.enemy.hp, 820);
    assert.strictEqual(glazeRpg.battle.enemy.buffs.divine, undefined);
    assert.strictEqual(countPoolDebuffs(glazeRpg.battle.enemy.buffs).length, 2);

    const bruleeDeathLogs = [];
    const bruleeVictim = buildWaveUnit('brulee_witch', ['brulee_witch'], 0);
    const bruleeDeath = Logic.handleDeathTraits(bruleeVictim, deathTarget, [], msg => bruleeDeathLogs.push(msg), ['brulee_witch'], 1, []);
    assert.deepStrictEqual(bruleeDeath.fieldBuffsToAdd, ['twinkle_party']);
    assert(bruleeDeathLogs.some(message => message.includes('[특성] 브륄레위치 사망! 트윙클파티 발동!')));
    assert.strictEqual(bruleeDeathLogs.some(message => message.includes('헬하운드')), false);
    const hellhoundLogs = [];
    const hellhoundVictim = buildWaveUnit('hellhound', ['hellhound'], 0);
    const hellhoundDeath = Logic.handleDeathTraits(hellhoundVictim, deathTarget, [], msg => hellhoundLogs.push(msg), ['hellhound'], 1, []);
    assert.deepStrictEqual(hellhoundDeath.fieldBuffsToAdd, ['twinkle_party']);
    assert(hellhoundLogs.some(message => message.includes('[특성] 헬하운드 사망! 트윙클파티 발동!')));

    const dessertDeck = ['brulee_witch', 'cream_maid', 'harmonius'];
    const harmoniusInit = Logic.calculateInitialStats(getCard('harmonius'), dessertDeck, GameUtils.getAllCards(), 2);
    assert.strictEqual(harmoniusInit.stats.atk, 240);
    assert.strictEqual(harmoniusInit.stats.matk, 230);
    const sugarBruleeInit = Logic.calculateInitialStats(getCard('brulee_witch'), ['sugar_powder', 'brulee_witch'], GameUtils.getAllCards(), 1);
    assert.strictEqual(sugarBruleeInit.stats.baseCrit, GAME_CONSTANTS.BASE_CRIT + 20);
    assert.strictEqual(sugarBruleeInit.stats.baseEva, 20);
    const sugarMaidInit = Logic.calculateInitialStats(getCard('cream_maid'), ['sugar_powder', 'cream_maid'], GameUtils.getAllCards(), 1);
    assert.strictEqual(sugarMaidInit.stats.baseCrit, GAME_CONSTANTS.BASE_CRIT + 20);
    assert.strictEqual(sugarMaidInit.stats.baseEva, 20);

    try {
    const allIds = GameUtils.getAllCards().map(card => card.id);
    assert.strictEqual(new Set(allIds).size, allIds.length);
    ['miracle_larva', 'toffee_apple'].forEach(id => assert(getCard(id), id));
    ['mirror_cocoon', 'aurora_wing', 'abyss_wing'].forEach(id => {
      assert(GameUtils.isBattleOnlyCard(id), id);
      assert.strictEqual(allIds.includes(id), false, id + ' leaked into collectable cards');
    });
    assert.strictEqual(GameUtils.hasCardTag('joker', 'dragon'), false);
    assert.strictEqual(GameUtils.hasCardTag('joker', 'dessert_kingdom'), false);
    ['baby_dragon', 'red_dragon', 'gold_dragon', 'ancient_dragon', 'skull_dragon'].forEach(id => {
      assert.strictEqual(GameUtils.hasCardTag(id, 'dragon'), true, id);
    });
    ['candy_boy', 'marshmallow', 'cotton_candy_sheep', 'cream_maid', 'pudding_princess', 'harmonius', 'sugar_powder', 'brulee_witch', 'toffee_apple'].forEach(id => {
      assert.strictEqual(GameUtils.hasCardTag(id, 'dessert_kingdom'), true, id);
    });
    assert.strictEqual(GameUtils.hasCardTag({ id: 'baby_dragon' }, 'dragon'), true);

    const jokerDessert = Logic.calculateInitialStats(getCard('harmonius'), ['harmonius', 'joker', 'candy_boy'], GameUtils.getAllCards(), 0);
    const noJokerDessert = Logic.calculateInitialStats(getCard('harmonius'), ['harmonius', null, 'candy_boy'], GameUtils.getAllCards(), 0);
    assert.strictEqual(jokerDessert.stats.atk, noJokerDessert.stats.atk);
    const toffeeDessert = Logic.calculateInitialStats(getCard('harmonius'), ['harmonius', 'toffee_apple', 'candy_boy'], GameUtils.getAllCards(), 0);
    assert.strictEqual(toffeeDessert.stats.atk, 240);
    assert.strictEqual(toffeeDessert.stats.matk, 230);

    const underdogSame = Logic.calculateInitialStats(getCard('underdog'), ['marshmallow', 'kobold', 'underdog'], GameUtils.getAllCards(), 2);
    assert.strictEqual(underdogSame.activeTrait, 'cond_same_grade_leader_boost');
    assert.strictEqual(underdogSame.stats.atk, 160);
    const underdogMixed = Logic.calculateInitialStats(getCard('underdog'), ['marshmallow', 'cream_maid', 'underdog'], GameUtils.getAllCards(), 2);
    assert.strictEqual(underdogMixed.activeTrait, null);
    const underdogGap = Logic.calculateInitialStats(getCard('underdog'), ['marshmallow', null, 'underdog'], GameUtils.getAllCards(), 2);
    assert.strictEqual(underdogGap.activeTrait, 'cond_same_grade_leader_boost');
    const underdogSolo = Logic.calculateInitialStats(getCard('underdog'), [null, null, 'underdog'], GameUtils.getAllCards(), 2);
    assert.strictEqual(underdogSolo.activeTrait, 'cond_same_grade_leader_boost');
    assert.strictEqual(getCard('underdog').trait.gradeRequired, undefined);
    assert.strictEqual(getCard('underdog').trait.countRequired, undefined);
    const underdogFront = Logic.calculateInitialStats(getCard('underdog'), ['underdog', 'marshmallow', 'kobold'], GameUtils.getAllCards(), 0);
    assert.strictEqual(underdogFront.activeTrait, null);
    assert.strictEqual(GameUtils.hasUniformGrade([null, null, null]), false);

    const sphinxStorm = getCard('sphinx').skills.find(skill => skill.name === '샌드스톰');
    const forgetBlue = getCard('forget_me_not').skills.find(skill => skill.name === '블루메모리');
    const syrupDesc = getCard('brulee_witch').skills.find(skill => skill.name === '버닝시럽');
    const glazeDesc = getCard('brulee_witch').skills.find(skill => skill.name === '홀리글레이즈');
    assert(SkillDisplay.body(sphinxStorm).includes(GameUtils.formatRandomDebuffPhrase(['corrosion', 'curse'], 1)));
    assert(SkillDisplay.body(forgetBlue).includes('디바인 1스택'));
    assert(SkillDisplay.body(forgetBlue).includes(GameUtils.formatRandomDebuffPhrase(['weak', 'silence'], 1)));
    assert(SkillDisplay.body(syrupDesc).includes(GameUtils.formatRandomDebuffPhrase(['curse', 'darkness', 'silence', 'weak', 'corrosion'], 2)));
    assert(SkillDisplay.body(glazeDesc).includes(GameUtils.formatRandomDebuffPhrase(['curse', 'darkness', 'silence', 'weak', 'corrosion'], 2)));
    assert.strictEqual(syrupDesc.effects[0].randomCount, 2);
    const collectableAndForms = GameUtils.getAllCards().concat(GameUtils.getBattleOnlyForms());
    collectableAndForms.forEach(card => {
      (card.skills || []).forEach(skill => {
        (skill.effects || []).forEach(effect => {
          if (effect.type === 'random_debuff' && Array.isArray(effect.pool)) {
            const phrase = GameUtils.formatRandomDebuffPhrase(effect.pool, effect.count);
            assert(SkillDisplay.body(skill).includes(phrase), card.id + ' ' + skill.name + ' missing ' + phrase);
          }
          if (effect.type === 'consume_debuff_then_random_debuff' && Array.isArray(effect.pool)) {
            const phrase = GameUtils.formatRandomDebuffPhrase(effect.pool, effect.randomCount);
            assert(SkillDisplay.body(skill).includes(phrase), card.id + ' ' + skill.name + ' missing ' + phrase);
          }
        });
      });
      if (card.trait && card.trait.type === 'on_hit_random_debuff' && Array.isArray(card.trait.pool)) {
        const phrase = GameUtils.formatRandomDebuffPhrase(card.trait.pool, 1);
        assert(card.trait.desc.includes(phrase), card.id + ' trait missing ' + phrase);
      }
    });
    const whisper = getCard('fairy_queen').skills.find(skill => skill.name === '이터널위스퍼');
    const wild = getCard('joker').skills.find(skill => skill.name === '와일드카드');
    assert(SkillDisplay.body(whisper).includes(GameUtils.formatRandomDebuffPhrase(['curse', 'darkness', 'silence', 'weak', 'corrosion'], 1)));
    assert(SkillDisplay.body(wild).includes(GameUtils.formatRandomDebuffPhrase(['curse', 'darkness', 'silence', 'weak', 'corrosion', 'burn', 'divine', 'temptation'], 2)));

    const larva = getCard('miracle_larva');
    assert.deepStrictEqual([larva.grade, larva.element, larva.role, larva.unlockSource], ['epic', 'nature', 'balancer', 'hidden']);
    assert.deepStrictEqual(Object.values(larva.stats), [420, 70, 80, 70, 70]);
    const toffee = getCard('toffee_apple');
    assert.deepStrictEqual([toffee.grade, toffee.element, toffee.role, toffee.unlockSource, toffee.releaseDate], ['rare', 'dark', 'debuffer', 'bonus', '2026-11-30']);
    assert.deepStrictEqual(Object.values(toffee.stats), [340, 75, 105, 50, 50]);

    const dateKey = date => date.getFullYear() + '-' + String(date.getMonth() + 1).padStart(2, '0') + '-' + String(date.getDate()).padStart(2, '0');
    const todayGate = date => GameUtils.getBonusCards().some(card => (
      card.id === 'toffee_apple' && card.unlockSource !== 'hidden' && (!card.releaseDate || card.releaseDate <= dateKey(date))
    ));
    assert.strictEqual(todayGate(new Date(2026, 10, 29)), false);
    assert.strictEqual(todayGate(new Date(2026, 10, 30)), true);
    assert.strictEqual(todayGate(new Date(2026, 11, 1)), true);
    assert.strictEqual(todayGate(new Date(2027, 0, 1)), true);

    const larvaUnit = buildWaveUnit('miracle_larva', ['miracle_larva'], 0);
    larvaUnit.hp = 200;
    larvaUnit.mp = 100;
    larvaUnit.buffs = { silence: 1 };
    const larvaRpg = makeRpg(larvaUnit, ['miracle_larva']);
    larvaRpg.state.chaosBuffs = [{ id: 'miracle_larva', multiplier: 0.3 }];
    BattleRuntime.applyBattleForm(larvaRpg, larvaUnit, 'mirror_cocoon');
    assert.strictEqual(larvaUnit.formId, 'mirror_cocoon');
    assert.strictEqual(larvaUnit.id, 'miracle_larva');
    assert.strictEqual(larvaUnit.hp, 200);
    assert.strictEqual(larvaUnit.name, '미러코쿤');
    assert.strictEqual(larvaUnit.buffs.silence, 1);
    assert.strictEqual(BattleRuntime.applyBattleForm(larvaRpg, larvaUnit, 'miracle_larva'), false, 'reverse transform');
    assert.strictEqual(BattleRuntime.applyBattleForm(larvaRpg, larvaUnit, 'aurora_wing'), true, 'adult transform');
    assert.strictEqual(larvaUnit.formId, 'aurora_wing');
    assert.strictEqual(larvaUnit.hp, 200);
    assert.strictEqual(BattleRuntime.applyBattleForm(larvaRpg, larvaUnit, 'abyss_wing'), false);

    const blessed = buildWaveUnit('miracle_larva', ['miracle_larva'], 0);
    const blessedRpg = makeRpg(blessed, ['miracle_larva']);
    blessedRpg.state.chaosBuffs = [{ id: 'miracle_larva', multiplier: 0.3 }];
    blessedRpg.battle.players = [blessed];
    const blessedInit = (id => {
      const unit = buildWaveUnit(id, ['miracle_larva'], 0);
      unit.baseCardId = 'miracle_larva';
      unit.formId = id;
      const rpg = makeRpg(unit, ['miracle_larva']);
      rpg.state.chaosBuffs = [{ id: 'miracle_larva', multiplier: 0.3 }];
      const stats = Logic.calculateInitialStats(getCard(id), ['miracle_larva'], GameUtils.getAllCards(), 0).stats;
      unit.maxHp = stats.maxHp;
      unit.atk = stats.atk;
      unit.matk = stats.matk;
      unit.def = stats.def;
      unit.mdef = stats.mdef;
      rpg.battle.players = [unit];
      const blessing = rpg.state.chaosBuffs[0];
      let blessingMult = blessing.multiplier;
      unit.maxHp = Math.floor(unit.maxHp * (1 + blessingMult));
      unit.atk = Math.floor(unit.atk * (1 + blessingMult));
      unit.matk = Math.floor(unit.matk * (1 + blessingMult));
      unit.def = Math.floor(unit.def * (1 + blessingMult));
      unit.mdef = Math.floor(unit.mdef * (1 + blessingMult));
      unit.blessing = blessing;
      return unit;
    });
    const larvaBlessed = blessedInit('miracle_larva');
    assert.deepStrictEqual([larvaBlessed.maxHp, larvaBlessed.atk, larvaBlessed.matk, larvaBlessed.def, larvaBlessed.mdef], [546, 91, 104, 91, 91]);
    const cocoonBlessed = blessedInit('mirror_cocoon');
    assert.deepStrictEqual([cocoonBlessed.maxHp, cocoonBlessed.atk, cocoonBlessed.matk, cocoonBlessed.def, cocoonBlessed.mdef], [546, 91, 52, 117, 117]);
    const auroraBlessed = blessedInit('aurora_wing');
    assert.deepStrictEqual([auroraBlessed.maxHp, auroraBlessed.atk, auroraBlessed.matk, auroraBlessed.def, auroraBlessed.mdef], [546, 169, 130, 104, 104]);
    const abyssBlessed = blessedInit('abyss_wing');
    assert.deepStrictEqual([abyssBlessed.maxHp, abyssBlessed.atk, abyssBlessed.matk, abyssBlessed.def, abyssBlessed.mdef], [546, 156, 169, 91, 91]);
    const critStats = Logic.calculateStats(Object.assign(larvaBlessed, { proto: getCard('miracle_larva'), buffs: {} }), [], 'default', [], 1);
    assert.strictEqual(critStats.crit, GAME_CONSTANTS.BASE_CRIT + GAME_CONSTANTS.BLESSING_CRIT);
    assert.strictEqual(critStats.evasion, GAME_CONSTANTS.BASE_EVA_BONUS + GAME_CONSTANTS.BLESSING_EVA);

    const earthKing = buildWaveUnit('mushroom_king', ['mushroom_king'], 0);
    const earthLarva = buildWaveUnit('miracle_larva', ['miracle_larva'], 0);
    const earthField = [{ name: 'earth_bless' }];
    assert.strictEqual(Logic.calculateStats(earthKing, earthField, 'default', [], 1).def, 120);
    assert.strictEqual(Logic.calculateStats(earthLarva, earthField, 'default', [], 1).def, 105);
    assert.strictEqual(Logic.calculateStats(earthLarva, [], 'default', [], 1).def, 70);

    const tornado = getCard('aurora_wing').skills.find(skill => skill.name === '뷰티토네이도');
    const tornadoUnit = buildWaveUnit('aurora_wing', ['miracle_larva'], 0);
    tornadoUnit.proto = getCard('aurora_wing');
    tornadoUnit.baseCrit = -100;
    const tornadoTarget = makeUnit({ def: 0, mdef: 0, hp: 5000, maxHp: 5000, buffs: {} });
    const tornadoDmg = n => Logic.calculateDamage(tornadoUnit, tornadoTarget, tornado, Array.from({ length: n }, (_, i) => ({ name: 'buff' + i })), [], quiet, 'default', ['miracle_larva'], 1, []).dmg;
    const base0 = tornadoDmg(0);
    assert.strictEqual(tornadoDmg(1), base0 * 2);
    assert.strictEqual(tornadoDmg(2), base0 * 3);
    assert.strictEqual(tornadoDmg(3), base0 * 4);

    const toffeeUnit = buildWaveUnit('toffee_apple', ['toffee_apple'], 0);
    const silentToffee = Object.assign({}, toffeeUnit, { buffs: { silence: 1 } });
    assert.deepStrictEqual([Logic.calculateStats(toffeeUnit, [], 'default', [], 1).def, Logic.calculateStats(toffeeUnit, [], 'default', [], 1).mdef], [50, 50]);
    assert.deepStrictEqual([Logic.calculateStats(silentToffee, [], 'default', [], 1).def, Logic.calculateStats(silentToffee, [], 'default', [], 1).mdef], [75, 75]);
    assert.ok(Logic.calculateStats(silentToffee, [], 'default', [], 1).matk < Logic.calculateStats(toffeeUnit, [], 'default', [], 1).matk);

    const sugarCaster = buildWaveUnit('toffee_apple', ['toffee_apple'], 0);
    sugarCaster.baseCrit = -100;
    const sugarRpg = makeRpg(sugarCaster, ['toffee_apple']);
    sugarRpg.battle.enemy = makeUnit({ id: 'dummy', hp: 1000, maxHp: 1000, def: 0, mdef: 0, buffs: {} });
    const sugarNoise = sugarCaster.skills.find(skill => skill.name === '슈거노이즈');
    assert.strictEqual(BattleRuntime.executeSkill(sugarRpg, sugarCaster, sugarRpg.battle.enemy, sugarNoise), true, 'sugar noise');
    assert.strictEqual(sugarRpg.battle.enemy.buffs.weak, 1);
    assert.ok(sugarCaster.buffs.silence);

    const afterCaster = buildWaveUnit('toffee_apple', ['toffee_apple'], 0);
    afterCaster.baseCrit = -100;
    afterCaster.mp = 100;
    const afterRpg = makeRpg(afterCaster, ['toffee_apple']);
    afterRpg.battle.enemy = makeUnit({ id: 'dummy', hp: 1000, maxHp: 1000, def: 0, mdef: 0, buffs: {} });
    const aftertaste = afterCaster.skills.find(skill => skill.name === '애프터테이스트');
    scheduledCallbacks.length = 0;
    BattleRuntime.executeSkill(afterRpg, afterCaster, afterRpg.battle.enemy, aftertaste);
    assert.strictEqual(afterCaster.mp, 70);
    assert.strictEqual(afterRpg.battle.delayedEffects.length, 1);
    assert.strictEqual(afterRpg.battle.delayedEffects[0].turn, 3);
    assert.strictEqual(afterRpg.battle.enemy.buffs.darkness, undefined);
    afterRpg.battle.turn = 2;
    assert.strictEqual(afterRpg.battle.delayedEffects.some(effect => effect.turn === afterRpg.battle.turn), false);
    afterRpg.battle.turn = 3;
    afterRpg.battle.phase = 'player-ready';
    afterRpg.battle.isFinished = false;
    afterRpg.battle.isNewTurn = false;
    BattleRuntime.TurnManager.startPlayerTurn(afterRpg);
    assert.ok(afterRpg.battle.enemy.hp < 1000);
    assert.ok(afterRpg.battle.enemy.buffs.darkness);
    assert.ok(afterRpg.battle.enemy.buffs.curse);
    assert.strictEqual(afterCaster.mp, 70);
    } catch (error) {
      error.message = 'miracle/toffee:' + error.message;
      throw error;
    }

    // A dedicated enemy policy consumes only its own decision roll.
    let randomCalls = 0;
    Math.random = () => { randomCalls++; return 0.9; };
    const iris = ENEMIES.find(enemy => enemy.id === 'iris_love');
    assert.strictEqual(Logic.decideEnemyAction(iris, 1).name, '일반 공격');
    assert.strictEqual(randomCalls, 1);
    Math.random = originalRandom;

    // Soul Drain clears current MP (including >100) and deals no HP damage.
    const soulEndEnemyTurn = BattleRuntime.TurnManager.endEnemyTurn;
    const soulRandom = Math.random;
    try {
      BattleRuntime.TurnManager.endEnemyTurn = quiet;
      Math.random = () => 0.9;
      for (const mp of [40,120]) {
        const victim = makeUnit({mp,maxMp:120});
        const soulRpg = makeRpg(victim, []);
        soulRpg.battle.enemy = buildBattleEnemy({state:{mode:'origin',enemyScale:0},getCurrentStageEnemyData:()=>iris});
        soulRpg.battle.turn = 7;
        BattleRuntime.TurnManager.startEnemyTurn(soulRpg);
        assert.strictEqual(victim.mp, 0);
        assert.strictEqual(victim.maxMp, 120);
        assert.strictEqual(victim.hp, 1000);
      }
    } finally {
      BattleRuntime.TurnManager.endEnemyTurn = soulEndEnemyTurn;
      Math.random = soulRandom;
    }

    // Synchronous duplicate commands spend mana and schedule the enemy once.
    scheduledCallbacks.length = 0;
    const player = makeUnit({ proto: { element: null, trait: { type: 'none' } }, skills: [] });
    const actionRpg = makeRpg(player, []);
    const action = { name: 'test support', type: 'sup', cost: 10, effects: [] };
    assert.strictEqual(BattleRuntime.executeSkill(actionRpg, player, actionRpg.battle.enemy, action), true);
    assert.strictEqual(BattleRuntime.executeSkill(actionRpg, player, actionRpg.battle.enemy, action), false);
    assert.strictEqual(player.mp, 90);
    assert.strictEqual(scheduledCallbacks.length, 1);
    assert.strictEqual(actionRpg.battle.phase, 'enemy-pending');

    // Legacy ID migration: holy_night -> holy_bomb (saves, pools, lookups)
    assert.strictEqual(getCard('holy_night')?.id, 'holy_bomb');
    assert.strictEqual(getCard('holy_bomb')?.name, '홀리밤');
    const migrationRpg = { global: { unlocked_bonus_cards: ['holy_night', 'paladin'], bonusPoolPresets: [['holy_night']] }, state: {} };
    RPGFeatureModules.install(migrationRpg);
    assert.strictEqual(normalizeGlobalProgress(migrationRpg.global), true);
    assert(migrationRpg.global.unlocked_bonus_cards.includes('holy_bomb'));
    assert(!migrationRpg.global.unlocked_bonus_cards.includes('holy_night'));
    assert.deepStrictEqual(migrationRpg.global.cardPoolConfig.profiles.classic.presets[0].extraCardIds, ['holy_bomb']);
    assert.deepStrictEqual(
      migrationRpg.normalizeActiveBonusPoolIds(['holy_night', 'paladin', 'holy_bomb']),
      ['holy_bomb', 'paladin']
    );
    const migratedRun = SaveDataMigrator.normalizeRunState({
      saveSchemaVersion: 1,
      inventory: ['holy_night', 'holy_night', 'paladin'],
      deck: ['holy_night', null, 'paladin'],
      activeBonusPoolIds: ['holy_night', 'paladin'],
      runCardPool: {
        schemaVersion: 1,
        source: 'basic_set',
        setId: 'twilight_liturgy',
        baseCardIds: ['kobold', 'holy_night'],
        extraCardIds: ['holy_night', 'paladin']
      }
    }, migrationRpg.state);
    assert.deepStrictEqual(migratedRun.inventory, ['holy_bomb', 'holy_bomb', 'paladin']);
    assert.deepStrictEqual(migratedRun.deck, ['holy_bomb', null, 'paladin']);
    assert.deepStrictEqual(migratedRun.activeBonusPoolIds, ['holy_bomb', 'paladin']);
    assert.deepStrictEqual(migratedRun.runCardPool.baseCardIds, ['kobold', 'holy_bomb']);
    assert.deepStrictEqual(migratedRun.runCardPool.extraCardIds, ['holy_bomb', 'paladin']);
  `, sandbox, { filename: 'card-combat-regressions' });

  console.log('Card combat regression verification passed.');
}

try {
  run();
} catch (error) {
  console.error(error.stack || error.message);
  process.exit(1);
}
