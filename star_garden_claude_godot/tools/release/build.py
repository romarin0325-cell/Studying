"""Windows 실행본과 안드로이드 APK를 깨끗한 사본에서 만들고, 내용물을 프로젝트와 대조한다.

    python -X utf8 tools/release/build.py [windows|android|both] [--out 폴더]

- 작업 중인 프로젝트의 임포트 캐시를 쓰지 않고 새로 임포트한 사본에서 내보낸다.
- 내보낸 PCK와 APK를 빈 프로젝트에서 다시 열어, 스크립트·그림·소리·글꼴·자료표가 빠짐없이 들어갔는지 확인한다.
- APK에는 ARM64와 x86-64가 함께 들어간다. x86-64는 가상 기기에서 같은 파일을 시험하려고 넣는다.
- 서명은 이 PC에만 있는 시험용 키(work/android/test.p12)로 한다. 스토어에 올리려면 본인의 키로 다시 서명해야 한다.
- 서명에는 JDK 17과 apksig.jar(work/android)가 필요하다. 이 PC의 자바는 한글이 든 경로에서 켜지지 않아,
  JDK는 영문 경로의 것을 --jdk로 고르고 파일은 임시 폴더로 옮겨 서명한다. 게임을 만드는 데는 자바가 필요 없다.
- 검사 코드(check_apk.py, verify_package.py, inspect_pck.gd, run_export.gd)는 아스트라 1.1.0의 빌드 도구를 가져와 새 음악 형식만 더했다.
"""
import argparse, json, os, re, secrets, shutil, subprocess, sys, tempfile, time
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
from verify_package import digest, extended, verify

GODOT = ROOT / 'tools/godot/Godot_v4.8-stable_win64_console.exe'
KEYS = ROOT / 'work/android'
JDK = Path(os.environ.get('JAVA_HOME') or KEYS / 'jdk-17')
QUIET = {'creationflags': subprocess.CREATE_NO_WINDOW} if os.name == 'nt' else {}


def godot(app, out, env, label, options):
    log = out / (label + '.log')
    t = time.time()
    code = subprocess.run([str(GODOT), '--path', str(app), '--log-file', str(log), '--audio-driver', 'Dummy', *options],
                          cwd=app, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=1500, **QUIET).returncode
    report = log.read_text(encoding='utf-8', errors='replace') if log.is_file() else ''
    bad = re.findall(r'(?m)^\s*(?:SCRIPT ERROR|ERROR|FATAL):.*$', report)
    print(f'{label}: {time.time() - t:.0f}초, 종료 {code}, 오류 {len(bad)}', flush=True)
    if code or not report or bad:
        raise SystemExit(f'{label} 실패. {log}\n' + '\n'.join(bad[:8]))
    return report


def android_plugin(app):
    plug = app / 'addons/pack_local'
    plug.mkdir(parents=True)
    (plug / 'plugin.cfg').write_text('[plugin]\nname="Local Android Build"\ndescription="Offline export from a disposable copy"\n'
                                     'author="Garden Tools"\nversion="1.0"\nscript="main.gd"\n', encoding='utf-8')
    (plug / '.gdignore').write_bytes(b'')
    shutil.copyfile(HERE / 'run_export.gd', plug / 'main.gd')
    p = app / 'project.godot'
    p.write_text(p.read_text(encoding='utf-8-sig') + '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/pack_local/plugin.cfg")\n', encoding='utf-8')
    p = app / 'export_presets.cfg'
    p.write_text(p.read_text(encoding='utf-8-sig').replace('architectures/x86_64=false', 'architectures/x86_64=true'), encoding='utf-8')


def sign(apk, out, jdk):
    """시험용 키로 서명한다. 키와 암호는 work/android에만 두고 화면에 적지 않는다."""
    note, store = KEYS / 'key.pass', KEYS / 'test.p12'
    if not note.exists():
        note.write_text(secrets.token_urlsafe(24), encoding='ascii')
    env = dict(os.environ, KEY_PASS=note.read_text(encoding='ascii'))
    with tempfile.TemporaryDirectory(prefix='garden-sign-') as stage:
        def java(tool, *args):
            r = subprocess.run([str(jdk / 'bin' / tool), *args], cwd=stage, env=env, capture_output=True, text=True, encoding='utf-8', errors='replace', **QUIET)
            print('서명', tool, r.returncode, r.stdout.strip()[:300], r.stderr.strip()[:500], flush=True)
            if r.returncode:
                raise SystemExit('서명 실패')
        stage_files = {KEYS / 'apksig.jar': 'apksig.jar', HERE / 'Sign.java': 'Sign.java', apk: 'in.apk'}
        if store.exists():
            stage_files[store] = 'test.p12'
        for src, name in stage_files.items():
            shutil.copyfile(src, Path(stage) / name)
        if not store.exists():
            java('keytool.exe', '-genkeypair', '-alias', 'garden', '-keyalg', 'RSA', '-keysize', '3072', '-validity', '10000', '-storetype', 'PKCS12',
                 '-keystore', 'test.p12', '-storepass:env', 'KEY_PASS', '-dname', 'CN=Star Garden local test')
            shutil.copyfile(Path(stage) / 'test.p12', store)
        java('java.exe', '-cp', 'apksig.jar', 'Sign.java', 'test.p12', 'in.apk', 'out.apk')
        shutil.copyfile(Path(stage) / 'out.apk', out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('target', nargs='?', default='both', choices=['windows', 'android', 'both'])
    ap.add_argument('--out', type=Path, default=ROOT / 'work/release')
    ap.add_argument('--jdk', type=Path, default=JDK, help='JDK 17 폴더 (영문 경로)')
    o = ap.parse_args()
    o.out.mkdir(parents=True, exist_ok=True)
    out = Path(tempfile.mkdtemp(prefix=time.strftime('%m%d-%H%M-'), dir=o.out))
    print('결과', out, flush=True)
    pc = apk = None
    with tempfile.TemporaryDirectory(dir=extended(o.out), prefix='s') as scratch:
        folder = o.out.resolve() / Path(scratch).name
        app = folder / 'StarGarden'
        shutil.copytree(ROOT / 'game', app, ignore=shutil.ignore_patterns('.godot', '.git', 'GardenSave', 'docs', 'audit', 'tools', 'override.cfg', '*.keystore', '*.p12', '*.jks', '*.pem'))
        env = dict(os.environ, TMPDIR=str(folder), TEMP=str(folder), TMP=str(folder))
        flags = ['--single-window', '--position', '-5600,-4400', '--rendering-driver', 'vulkan']
        godot(app, out, env, 'import', ['--headless', '--import'])
        if o.target != 'android':
            (out / 'Windows').mkdir()
            pc = out / 'Windows/StarGarden.pck'
            godot(app, out, env, 'windows', [*flags, '--export-release', 'Windows', str(pc.with_suffix('.exe'))])
            if not pc.exists():
                raise SystemExit('Windows 내보내기 템플릿을 확인하세요.')
        if o.target != 'windows':
            android_plugin(app)
            (out / 'Android').mkdir()
            apk = out / 'Android/unsigned.apk'
            env['GARDEN_ANDROID_JOB'] = str(apk)
            log = godot(app, out, env, 'android', [*flags, '--editor', '--quit-after', '2000', '--max-fps', '50'])
            if not apk.exists() or 'android export OK' not in log:
                raise SystemExit('안드로이드 내보내기 템플릿을 확인하세요.')
        res = verify(folder, app, GODOT, pc, apk)
        (out / 'packages.json').write_text(json.dumps(res, indent=1, ensure_ascii=False) + '\n', encoding='utf-8')
        if pc:
            shutil.copyfile(HERE / 'notices.gd', app / 'notices.gd')
            godot(app, out, env, 'notices', ['--headless', '--script', 'res://notices.gd', '--', str(out / 'Windows/오픈소스 라이선스.txt')])
    print('들어간 자료', len(res['keys']), res['counts'], '· 두 판본에서 다른 종류', res.get('differentByKind'), flush=True)
    done = []
    if apk:
        ver = re.search(r'(?m)^version/name="([^"]+)"', (ROOT / 'game/export_presets.cfg').read_text(encoding='utf-8'))[1]
        final = out / f'Android/StarGarden-{ver}.apk'
        sign(apk, final, o.jdk)
        apk.unlink()
        done.append(final)
    if pc:
        done += [pc.with_suffix('.exe'), pc]
        shutil.copyfile(HERE / '읽어 주세요.txt', out / 'Windows/읽어 주세요.txt')
    (out / 'SHA256.txt').write_text(''.join(f'{digest(p)}  {p.relative_to(out).as_posix()}\n' for p in done), encoding='utf-8', newline='\n')
    for p in done:
        print(f'{p.stat().st_size / 1e6:8.1f} MB  {p}', flush=True)


if __name__ == '__main__':
    main()
