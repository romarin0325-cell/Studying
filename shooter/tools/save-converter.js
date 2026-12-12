import { convertSave } from '../save.js';

const input = document.querySelector('textarea');
const message = document.querySelector('output');
document.querySelector('button').onclick = () => {
  try {
    const result = convertSave(JSON.parse(input.value));
    const blob = new Blob([JSON.stringify(result, null, 2)], { type: 'application/json' });
    const link = document.createElement('a');
    link.href = URL.createObjectURL(blob);
    link.download = 'AstralBloom-v' + result.campaign.version + '.json';
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 1000);
    message.textContent = '변환한 파일을 다운로드했습니다. 원본은 그대로 보관하세요.';
  } catch {
    message.textContent = '저장 데이터 형식과 버전을 확인하세요. 지원하지 않는 데이터는 변환하지 않습니다.';
  }
};
