const source = document.querySelector('#source');
const download = document.querySelector('#download');
const report = document.querySelector('#report');
let result;
let selection = 0;

source.onchange = async () => {
  const request = ++selection;
  result = null;
  download.disabled = true;
  const file = source.files[0];
  if (!file) { report.textContent = '파일을 선택하세요.'; return; }
  report.textContent = '기록을 읽고 있습니다.';
  try {
    const input = JSON.parse(await file.text());
    if (request !== selection) return;
    const converted = input?.format === 'relaymare' ? RelayMigration.convert(input) : DreamMigration.convert(input);
    const blob = new Blob([JSON.stringify(converted.backup)], { type: 'application/json' });
    if (converted.maxBytes && blob.size > converted.maxBytes) throw new Error('변환 결과가 게임의 가져오기 용량 제한을 초과합니다.');
    result = { blob, name: file.name.replace(/\.json$/i, '') + '-converted.json' };
    report.textContent = [converted.summary, ...converted.notes, converted.instructions].join('\n');
    download.disabled = false;
  } catch (error) {
    if (request === selection) report.textContent = error instanceof SyntaxError
      ? 'JSON을 읽을 수 없습니다. 원래 게임에서 내보낸 파일을 확인하세요.'
      : error.message;
  }
};
download.onclick = () => {
  if (!result) return;
  const url = URL.createObjectURL(result.blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = result.name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
};
