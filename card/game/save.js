function createCardGlobalDefaults() {
    return {
        unlocked_modes: ['origin'],
        unlocked_bonus_cards: [],
        unlocked_bonus_transcendence_cards: [],
        unlocked_divine_artifacts: [],
        achievements: { origin: false },
        chaosTickets: 0,
        chaosTicketVersion: 0,
        lastAttendanceDate: null,
        pendingTranscendenceCards: [],
        tutoringEventEnabled: true,
        hiddenStudyReady: false,
        hiddenStudyPracticeCount: 0,
        monthlyMission: null,
        weeklyMission: null,
        specialMission: null,
        unlocked_special_cards: [],
        activeSpecialCardSelections: {},
        lumiSearchEnabled: true
    };
}

// Fresh defaults for a new journey and for missing or damaged optional fields on read.
function createCardRunDefaults(options = {}) {
    const blessings = options.defaultBlessingUses ?? GAME_CONSTANTS.DEFAULT_BLESSING_USES;
    return {
        mode: 'origin', gameType: 'challenge', hardMode: false, tickets: 20, enemyScale: 0,
        inventory: [], deck: [null, null, null], endlessReachedStage: 0,
        chaosBlessingUses: blessings, greatSageBlessingUses: blessings,
        chaosBuffs: [], activeChaosBlessing: [], activeSageBlessing: [],
        activeBonusPoolIds: [], activeSpecialCardSelections: {}, activeTranscendenceCards: [], activeEventCards: [],
        tutoredItems: [], wrongWords: [], wrongCollocations: [], wrongCollocationDetails: {},
        quiz_stats: { correct: 0, total: 0 }, completedToeicSets: [],
        chaosPool: [], factoryPool: [], artifactReservePool: [], artifacts: [],
        draft: { active: false, round: 0, rerolls: options.defaultDraftRerolls ?? GAME_CONSTANTS.DRAFT.INITIAL_REROLLS, currentOptions: [] },
        factoryDraft: { active: false, round: 1, maxRounds: 10, pool: [], seenCards: [], currentBundles: [], choiceSeq: 0, busy: false, scrollTop: 0 },
        artifactReserveDraft: { active: false, round: 1, maxRounds: 4, pool: [], currentBundles: [] },
        perfectPlanDraft: { active: false, step: 0, selected: [], currentGradeSelected: [] },
        pendingEnemyId: null, pendingEnemyStage: null, puzzlePiecesClaimed: false
    };
}

class SaveDataMigrator {
    static getSchemaVersion(rawSave) {
        if (!rawSave || rawSave.saveSchemaVersion === undefined) return 0;
        const version = rawSave.saveSchemaVersion;
        return Number.isInteger(version) && version >= 0 ? version : null;
    }

    static isFutureVersion(rawSave) {
        const version = SaveDataMigrator.getSchemaVersion(rawSave);
        return version !== null && version > SaveDataMigrator.CURRENT_VERSION;
    }

    static mergeObjectDefaults(value, defaults, arrayKeys = []) {
        const isObject = value && typeof value === 'object' && !Array.isArray(value);
        const normalized = isObject ? { ...defaults, ...value } : { ...defaults };
        arrayKeys.forEach(key => {
            if (!Array.isArray(normalized[key])) normalized[key] = [];
        });
        return normalized;
    }

    static normalizeRunState(rawSave, defaultState, options = {}) {
        if (!rawSave || typeof rawSave !== 'object' || Array.isArray(rawSave)) return null;
        const savedVersion = SaveDataMigrator.getSchemaVersion(rawSave);
        if (savedVersion === null || savedVersion > SaveDataMigrator.CURRENT_VERSION) return null;

        const defaults = { ...createCardRunDefaults(options), ...defaultState };
        const state = { ...defaults, ...rawSave };
        for (const [key, fallback] of Object.entries(defaults)) {
            if (Array.isArray(fallback) && !Array.isArray(state[key])) state[key] = fallback;
        }
        if (!state.mode) state.mode = defaults.mode;
        if (!state.gameType) state.gameType = defaults.gameType;
        if (typeof state.hardMode !== 'boolean') state.hardMode = false;
        for (const key of ['draft', 'factoryDraft', 'artifactReserveDraft', 'perfectPlanDraft']) {
            const fallback = defaults[key];
            const arrays = Object.keys(fallback).filter(field => Array.isArray(fallback[field]));
            state[key] = SaveDataMigrator.mergeObjectDefaults(state[key], fallback, arrays);
        }
        if (savedVersion < SaveDataMigrator.CURRENT_VERSION) {
            SaveDataMigrator.upgradeLegacyRun(state, options);
        }
        const savedQuizStats = state.quiz_stats;
        const validQuizStats = savedQuizStats
            && typeof savedQuizStats === 'object'
            && !Array.isArray(savedQuizStats);
        const normalizeQuizCount = value => {
            const count = Number(value);
            return Number.isFinite(count) && count >= 0 ? Math.floor(count) : 0;
        };
        state.quiz_stats = validQuizStats
            ? {
                ...savedQuizStats,
                correct: normalizeQuizCount(savedQuizStats.correct),
                total: normalizeQuizCount(savedQuizStats.total)
            }
            : { correct: 0, total: 0 };
        if (!state.wrongCollocationDetails || typeof state.wrongCollocationDetails !== 'object'
            || Array.isArray(state.wrongCollocationDetails)) {
            state.wrongCollocationDetails = {};
        }
        if (typeof options.normalizeSpecialSelections === 'function') {
            state.activeSpecialCardSelections = options.normalizeSpecialSelections(
                rawSave.activeSpecialCardSelections || options.defaultSpecialSelections || {}
            );
        } else if (!state.activeSpecialCardSelections || typeof state.activeSpecialCardSelections !== 'object') {
            state.activeSpecialCardSelections = {};
        }

        if (state.mode === 'dream_corridor' && state.dreamCorridorLives === undefined) {
            state.dreamCorridorLives = GAME_CONSTANTS.DREAM_CORRIDOR_MAX_LIVES;
        }

        state.saveSchemaVersion = SaveDataMigrator.CURRENT_VERSION;
        return state;
    }

    static upgradeLegacyRun(state, options) {
        state.inventory = normalizeLegacyCardIdList(state.inventory, { allowDuplicates: true });
        state.chaosPool = normalizeLegacyCardIdList(state.chaosPool, { allowDuplicates: true });
        state.factoryPool = normalizeLegacyCardIdList(state.factoryPool, { allowDuplicates: true });
        state.activeBonusPoolIds = normalizeLegacyCardIdList(state.activeBonusPoolIds);
        if (!Array.isArray(state.deck)) state.deck = [null, null, null];
        else state.deck = normalizeLegacyCardIdList(state.deck, { preserveNulls: true, allowDuplicates: true });
        if (state.runCardPool && typeof state.runCardPool === 'object' && !Array.isArray(state.runCardPool)) {
            state.runCardPool = {
                ...state.runCardPool,
                ...(Array.isArray(state.runCardPool.baseCardIds) ? { baseCardIds: normalizeLegacyCardIdList(state.runCardPool.baseCardIds) } : {}),
                ...(Array.isArray(state.runCardPool.extraCardIds) ? { extraCardIds: normalizeLegacyCardIdList(state.runCardPool.extraCardIds) } : {})
            };
        }
        if (!state.runCardPool && typeof options.normalizeBonusPoolIds === 'function') {
            state.activeBonusPoolIds = options.normalizeBonusPoolIds(state.activeBonusPoolIds);
        }
        if (!state.runCardPool && Array.isArray(state.activeBonusPoolIds) && typeof CardPoolRules !== 'undefined') {
            state.runCardPool = {
                schemaVersion: 1,
                source: 'basic_set',
                setId: 'classic',
                setRevision: 1,
                presetIndex: 0,
                baseCardIds: CardPoolRules.getClassicBaseCardIds(typeof GameUtils !== 'undefined' ? GameUtils.getAllCards() : []),
                extraCardIds: state.activeBonusPoolIds.slice(),
                migratedFromLegacy: true
            };
        }
    }

    static serializeRunState(state) {
        const saveState = { ...(state || {}) };
        delete saveState.currentToeicSession;
        const stateVersion = SaveDataMigrator.getSchemaVersion(saveState);
        saveState.saveSchemaVersion = stateVersion === null
            ? SaveDataMigrator.CURRENT_VERSION
            : Math.max(stateVersion, SaveDataMigrator.CURRENT_VERSION);
        return saveState;
    }
}

SaveDataMigrator.CURRENT_VERSION = 2;

function unsupportedGlobalVersion(data) {
    return data?.progressSchemaVersion > 1 || data?.cardPoolConfig?.version > 1 || data?.chaosTicketVersion > GAME_CONSTANTS.CHAOS_TICKET_VERSION;
}

function validGlobalSave(data) {
    return data && typeof data === 'object' && !Array.isArray(data) && !unsupportedGlobalVersion(data)
        && (data.progressSchemaVersion === undefined || data.progressSchemaVersion === 1)
        && Array.isArray(data.unlocked_bonus_cards) && Array.isArray(data.unlocked_modes)
        && !!data.achievements && typeof data.achievements === 'object' && !Array.isArray(data.achievements);
}

function restoreCardPoolConfig(global) {
    const rules = typeof CardPoolRules !== 'undefined' ? CardPoolRules : null;
    if (!rules) return false;
    const existing = global.cardPoolConfig;
    if (existing && existing.version === 1 && existing.profiles && typeof existing.profiles === 'object') {
        const cloned = rules.cloneConfig(existing);
        if (rules.getSets().some(set => cloned.setRevisions[set.id] < set.revision)) {
            rules.migrateSetRevisions(cloned, GameUtils.getAllCards());
        }
        if (JSON.stringify(cloned) === JSON.stringify(existing)) return false;
        global.cardPoolConfig = cloned;
        return true;
    }
    const unlocked = GameUtils.getUnlockedBonusCards(global).map(card => card.id);
    global.cardPoolConfig = rules.migrateLegacyBonusPresets(
        global.bonusPoolPresets,
        global.activeBonusPoolPresetIndex,
        unlocked
    );
    return true;
}

// Apply historical rules at storage/import boundaries. Calendar refresh and rewards belong to gameplay.
function normalizeGlobalProgress(global) {
    const before = JSON.stringify(global);
    const legacy = global.progressSchemaVersion === undefined;
    const owned = legacy ? GameUtils.normalizeCardIdList(global.unlocked_bonus_cards) : global.unlocked_bonus_cards;
    global.unlocked_bonus_cards = [...new Set([...owned, ...GameUtils.getDefaultUnlockedBonusCardIds()])];
    global.unlocked_divine_artifacts = GameUtils.getUnlockedDivineArtifactIds(global);
    if (!Array.isArray(global.unlocked_bonus_transcendence_cards)) global.unlocked_bonus_transcendence_cards = [];
    if (!Number.isFinite(global.chaosTickets) || global.chaosTicketVersion !== GAME_CONSTANTS.CHAOS_TICKET_VERSION) {
        global.chaosTickets = 0;
        global.chaosTicketVersion = GAME_CONSTANTS.CHAOS_TICKET_VERSION;
    }
    restoreCardPoolConfig(global);
    if (legacy) {
        delete global.bonusPoolPresets;
        delete global.activeBonusPoolPresetIndex;
        const missions = global.monthlyMission?.missions;
        if (missions?.endless40) {
            missions.endless35 = { label: '무한 모드 35 스테이지 돌파', progress: missions.endless40.progress || 0, target: 1 };
            delete missions.endless40;
        }
        global.progressSchemaVersion = 1;
    }
    return before !== JSON.stringify(global);
}

function readCardRun(raw, global) {
    if (!raw || typeof raw !== 'object' || Array.isArray(raw) || Object.hasOwn(raw, 'format')
        || (!SaveDataMigrator.isFutureVersion(raw) && !Object.keys(createCardRunDefaults()).some(key => Object.hasOwn(raw, key)))) {
        throw new Error('DREAMWEAVER 여정 기록 형식이 올바르지 않습니다.');
    }
    const state = SaveDataMigrator.normalizeRunState(raw, null, {
        normalizeBonusPoolIds: global ? ids => GameUtils.normalizeActiveBonusPoolIds(global, ids)
            : ids => ids.filter(id => GameUtils.getCardById(id)),
        normalizeSpecialSelections: global ? items => GameUtils.normalizeSpecialCardSelections(global, items) : undefined,
        defaultSpecialSelections: global?.activeSpecialCardSelections
    });
    if (!state) throw new Error(SaveDataMigrator.isFutureVersion(raw)
        ? '이 저장 데이터는 더 최신 버전에서 생성되어 현재 버전으로 불러올 수 없습니다.'
        : '저장 데이터 형식이 올바르지 않아 불러오기를 중단했습니다.');
    if (!Number.isFinite(state.tickets) || !Number.isFinite(state.enemyScale)
        || !state.inventory.every(id => typeof id === 'string')
        || !state.deck.every(id => id === null || typeof id === 'string')) throw new Error('여정의 재화 또는 카드 목록이 손상되었습니다.');
    const check = CardPoolRules.validateSavedRunSnapshot(state.runCardPool, GameUtils.getAllCards());
    if (!check.ok) throw new Error('진행 중 런의 카드풀 스냅샷이 올바르지 않아 불러오기를 중단했습니다.');
    state.runCardPool = check.snapshot;
    return state;
}
