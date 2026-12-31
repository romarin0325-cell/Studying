"""Read-only cross-checks for the Star Garden Windows and Android exports.
Use only for this game's local trusted files. Start under Python 3.11+.
"""
from __future__ import annotations
from pathlib import Path
import argparse, hashlib, json, os, re, shutil, subprocess, sys, tempfile
from zipfile import ZipFile
sys.dont_write_bytecode=True
import check_apk

HERE=Path(__file__).resolve().parent
BASE=HERE.parents[1]
def extended(folder):
    """Use native long paths for cleanup of the editor's shader cache."""
    raw=str(folder.resolve(strict=True))
    if os.name=="nt" and not raw.startswith("\\\\?\\"):
        return "\\\\?\\UNC\\"+raw[2:] if raw.startswith("\\\\") else "\\\\?\\"+raw
    return raw

def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream,'sha256').hexdigest()
def identify(project):
    groups={}
    plain={}
    scripts=[]
    skip={'.godot','audit','addons','tools','docs','.git','GardenSave','.cache'}
    for p in sorted(project.rglob('*')):
        local=p.relative_to(project)
        if not p.is_file() or skip.intersection(local.parts):continue
        s=local.as_posix()
        if p.suffix=='.gd':
            scripts.append(s)
            groups[s+'c']='script'
            groups[s+'.remap']='scriptLink'
        elif p.suffix=='.import':
            links=re.findall(r'(?m)^path="res://([^"]+)"',p.read_text(encoding='utf-8-sig'))
            if len(links)!=1 or not links[0].startswith('.godot/imported/'):
                raise ValueError("Check non-standard import path "+s)
            dest=links[0]
            groups[s]='assetLink'
            groups[dest]={'.sample':'audio','.oggvorbisstr':'audio','.fontdata':'font','.ctex':'texture'}[Path(dest).suffix]
        elif (s.startswith("content/") and p.suffix==".json") or s.endswith("-OFL.txt"):
            groups[s]='table' if p.suffix==".json" else 'license'
            plain[s]=digest(p)
        elif p.suffix in ('.gdshader','.gdshaderinc'):
            groups[s]='shader'
    if not scripts or 'game.gd' not in scripts or not plain:
        raise ValueError("Select the native game directory.")
    for s in groups:
        if '..' in Path(s).parts or not re.fullmatch(r'[A-Za-z0-9_./-]+',s):
            raise ValueError(s)
    return groups,plain

def mounted(godot,f,names,folder):
    # The scratch project's only local resource is an empty project.godot.
    q=folder/'mount'
    q.mkdir()
    (q/'project.godot').write_text('config_version=5\n',encoding='utf8')
    items=folder/'names.json'
    items.write_text(json.dumps(list(names)),encoding="utf8")
    flags=[str(godot),'--headless','--path',str(q),'--log-file',str(folder/'mount.log'),
           '--script',str(HERE/'inspect_pck.gd'),'--',str(f),str(items)]
    result=subprocess.run(flags,cwd=q,capture_output=True,timeout=180)
    lines=(result.stdout+result.stderr).decode("utf8",errors="replace")
    hashes={}
    for ln in lines.splitlines():
        if ln.startswith('PACKAGE '):
            name,code=ln[8:].rsplit(' ',1)
            if not re.fullmatch('[0-9a-f]{64}',code):raise RuntimeError(ln)
            hashes[name]=code
    if result.returncode or hashes.keys()!=names.keys() or f"COMPLETE {len(names)}" not in lines or "ERROR:" in lines:
        raise RuntimeError('\n'.join(ln for ln in lines.splitlines() if not ln.startswith('PACKAGE '))[:1800] or 'Could not read PCK.')
    return hashes

def verify(folder,project,godot,pc=None,apk=None):
    names,plain=identify(project)
    desktop=None
    phone=None
    summary={'counts':{k:list(names.values()).count(k) for k in sorted(set(names.values()))},
             'method':"Read each declared game resource in the PCK using Godot in a blank project, and/or in APK assets. Match raw JSON and font notices against game sources. Does not verify signing keys, code semantics, playability or renderer support.",
             'keys':list(names)}
    if pc:
        exe=pc.with_suffix('.exe')
        desktop=mounted(godot,pc,names,folder)
        summary['windows']={'pck':digest(pc),'exe':digest(exe),'entries':desktop}
    if apk:
        summary['package']=check_apk.scan(apk,project)
        with ZipFile(apk) as z:
            phone={k:hashlib.sha256(z.read('assets/'+k)).hexdigest() for k in names}
        summary['android']={'apk':digest(apk),'entries':phone}
    for tag,found in [('Windows',desktop),('Android',phone)]:
        if not found:continue
        for k,v in plain.items():
            if found[k]!=v:raise ValueError(f"{tag} differs from source: {k}")
    if desktop and phone:
        diff=[k for k in names if desktop[k]!=phone[k]]
        summary['differentByKind']={k:sum(names[n]==k for n in diff) for k in summary['counts']}
        summary['different']=diff
    return summary

def run():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--godot",required=True,help="Path to Godot 4.8 standard editor")
    ap.add_argument("--project",type=Path,default=HERE.parent/'star_garden_godot'/'game')
    ap.add_argument("--pc",type=Path,default=HERE.parent/'Windows'/'Original'/'StarGarden.pck')
    ap.add_argument("--apk",type=Path,default=HERE.parent/'Android'/'StarGarden-Original-1.1.0.apk')
    ap.add_argument("--out",type=Path,default=HERE/'runs')
    args=ap.parse_args()
    editor=Path(shutil.which(args.godot) or args.godot).resolve(strict=True)
    project=args.project.resolve(strict=True)
    out=args.out.resolve()
    if project==out or project in out.parents:ap.error("Use an output folder outside the game project.")
    out.mkdir(parents=True,exist_ok=True)
    folder=Path(tempfile.mkdtemp(prefix='check-',dir=out))
    print("Results",folder,flush=True)
    with tempfile.TemporaryDirectory(dir=extended(folder)) as sandbox:
        data=verify(folder/Path(sandbox).name,project,editor,args.pc.resolve(strict=True),args.apk.resolve(strict=True))
    (folder/'packages.json').write_text(json.dumps(data,indent=1,ensure_ascii=False)+'\n',encoding='utf8')
    print('Read in both packages',len(data['keys']),data['counts'])
    print('Different files by kind',data['differentByKind'])
    return 2 if data['different'] else 0

if __name__=='__main__':sys.exit(run())
