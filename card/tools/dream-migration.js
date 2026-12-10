// Bundled in the same classic-script scope as the game's transfer reader.
function convert(input) {
    const values = CardProgressTransfer.validateImport(input);
    const wrapped = input.format === 'astra-progress';
    const before = wrapped ? input.values : { [Storage.keys.SAVE]: input };
    const backup = { format: 'astra-progress', version: 1, values };
    if (wrapped && input.exportedAt !== undefined) backup.exportedAt = input.exportedAt;
    const run = values[Storage.keys.SAVE];
    const oldRun = before[Storage.keys.SAVE];
    const global = values[Storage.keys.GLOBAL];
    const oldGlobal = before[Storage.keys.GLOBAL];
    const notes = [];
    if (run) notes.push('여정 저장 형식 ' + (oldRun.saveSchemaVersion ?? 0) + ' → ' + run.saveSchemaVersion
        + ' · 티켓 ' + run.tickets + '장 · 보유 카드 ' + run.inventory.length + '장');
    if (oldRun && ['inventory', 'deck', 'chaosPool', 'factoryPool', 'activeBonusPoolIds'].some(key => Array.isArray(oldRun[key]) && oldRun[key].includes('holy_night')))
        notes.push('이전 홀리밤 카드 ID를 현재 ID로 바꿨습니다. 보유 장수와 덱의 빈자리는 유지됩니다.');
    if (oldRun && !oldRun.runCardPool) notes.push('당시 활성 보너스 카드로 클래식 카드풀을 복원했습니다.');
    if (oldRun && Object.hasOwn(oldRun, 'currentToeicSession')) notes.push('진행 중이던 토익 문제 화면은 제외했습니다. 저장된 학습 기록은 가져옵니다.');
    if (global) {
        notes.push('해금 모드 ' + global.unlocked_modes.length + '개 · 해금 보너스 카드 ' + global.unlocked_bonus_cards.length + '장');
        if (Number.isFinite(oldGlobal.chaosTickets) && oldGlobal.chaosTickets !== global.chaosTickets)
            notes.push('게임의 기존 티켓 버전 규칙에 따라 구형 카오스 티켓 ' + oldGlobal.chaosTickets + '장이 ' + global.chaosTickets + '장으로 조정되었습니다.');
        if (JSON.stringify(oldGlobal.cardPoolConfig) !== JSON.stringify(global.cardPoolConfig))
            notes.push('덱 프리셋과 기본 세트 구성을 현재 사양에 맞췄습니다. 게임의 덱 편집에서 확인하세요.');
        if (oldGlobal.monthlyMission?.missions?.endless40) notes.push('이전 무한 40 미션의 진행 횟수를 무한 35 미션으로 옮겼습니다.');
    }
    const omitted = Object.keys(before).filter(key => !Object.hasOwn(values, key));
    if (omitted.length) notes.push('가져오기 대상에서 제외한 항목: ' + omitted.join(', '));
    notes.push('API 키, 화면 테마, 로컬 초상화 경로·파일은 기록 옮기기의 대상에서 제외됩니다.');
    return { backup, notes, maxBytes: CardProgressTransfer.maxBytes,
        summary: 'DREAMWEAVER / Legacy · 가져올 기록 ' + Object.keys(values).length + '개',
        instructions: '같은 게임의 「기록 옮기기」에서 변환본을 가져오세요. 파일에 있는 항목은 현재 기록을 교체합니다.' };
}
