import { convertBackup } from '../../card_pixel/game/src/engine/save.js';
import { create as createRoster } from '../../card_pixel/game/src/engine/roster.js';

export function convert(input) {
    const core = migrationCore;
    const checked = convertBackup(input, { core, roster: createRoster(core, { sp: migrationSprites }) });
    if (!checked.ok) {
        const part = { invalid_format: '파일 형식 또는 버전', invalid_session: '프로필 또는 세션 버전',
            invalid_run: '진행 중인 원정', invalid_daily: '일일 균열', invalid_settings: '설정' };
        throw new Error('RELAYMARE ' + part[checked.reason] + ' 기록을 복원할 수 없습니다.');
    }
    const { backup, summary } = checked;
    const notes = ['영입 ' + summary.recruits + '명 · 일일 공식 도전 ' + summary.dailyOfficialStarts + '회'];
    if (summary.dungeonId) notes.push('원정 ' + summary.dungeonId + ' ' + summary.floor + '층 · 체크포인트 형식 ' + backup.session.run.version);
    if (summary.dailyActive) notes.push('일일 균열 ' + summary.dailyActive.dayKey + ' ' + summary.dailyActive.floor + '층');
    const ignored = Object.keys(input.settings).filter(key => !Object.hasOwn(backup.settings, key));
    if (ignored.length) notes.push('게임에서 사용하지 않는 설정 제외: ' + ignored.join(', '));
    if (backup.damagedDaily !== undefined) notes.push('기존에 격리된 손상 균열 원문을 보존했습니다. 이 원문은 플레이에 복원되지 않습니다.');
    if (JSON.stringify(input) !== JSON.stringify(backup)) notes.push('프로필·체크포인트·설정을 게임의 복원 규칙으로 정규화했습니다.');
    return { backup, notes, summary: 'RELAYMARE · 백업 확인 완료',
        instructions: 'RELAYMARE 설정에서 변환본을 가져오세요. 현재 프로필·원정·일일 균열·설정이 함께 교체됩니다.' };
}
