"""Offline package consistency checks on this game’s standard exported APK.
Does not run the app or replace Android platform or on-device tests.
"""
from pathlib import Path
if not __debug__:
 raise SystemExit("Run without -O. The package checks require Python assertions.")
import sys,struct,hashlib,zipfile,json,collections

def active(data,start,fmt):
 return struct.unpack_from('<'+fmt,data,start)

def manifest(data):
 out=[]
 kind,head,size=active(data,0,'HHI')
 assert kind==3 and size==len(data)
 pos=head
 while pos<size:
  kind,hs,n=active(data,pos,'HHI')
  assert hs>=8 and n>=hs
  if kind==1:
   count,styles,flags,offset,_=active(data,pos+8,'5I')
   def name(index):
    if index==0xffffffff:return None
    a=pos+offset+active(data,pos+hs+index*4,'I')[0]
    if flags&256:
     a+=2 if data[a]&128 else 1
     c=data[a];a+=1
     if c&128:c=((c&127)<<8)|data[a];a+=1
     return data[a:a+c].decode()
    c=active(data,a,'H')[0];a+=2
    if c&32768:c=((c&32767)<<16)|active(data,a,'H')[0];a+=2
    return data[a:a+2*c].decode('utf-16le')
   names=[name(i) for i in range(count)]
  if kind==0x102:
   start=pos+hs
   tag,first,step,count=active(data,start+4,'I3H')
   attrs={}
   for i in range(count):
    at=start+first+step*i
    ns,k,val,vsize,zero,t,v=active(data,at,'3IHBBI')
    if t==3:value=names[v]
    elif t==18:value=bool(v)
    elif t==1:value='@'+hex(v)
    elif val<0xffffffff:value=names[val]
    else:value=v
    attrs[names[k]]=value
   out.append((names[tag],attrs))
  pos+=n
 return out

def scan(archive,project):
 def loc(x):return 'assets/'+x.removeprefix('res://')
 z=zipfile.ZipFile(archive)
 assert not z.testzip()
 names=set(z.namelist())
 assert len(names)==len(z.namelist())
 xml=manifest(z.read('AndroidManifest.xml'))
 find=lambda tag:[k for n,k in xml if n==tag]
 launcher=[a for a in find('activity-alias') if a.get('exported') and 'GodotAppLauncher' in a.get('name','')][0]
 assert any(a.get("name")=="android.intent.category.LAUNCHER" for a in find('category'))
 assert any(a.get("name")=="android.intent.action.MAIN" for a in find('action'))
 m=find('manifest')[0]
 app=find('application')[0]
 main=[i for i in find('activity') if 'Godot' in i.get('name','')][0]
 assert launcher["targetActivity"]==main["name"]
 assert main["screenOrientation"]==1
 perms=sorted([p.get("name") for p in find('uses-permission')])
 print('Package',m)
 print('App',app)
 print('Activity',main)
 print('SDK',find('uses-sdk'),'Permissions',perms)
 libs=[]
 folded=[]
 with archive.open('rb') as f:
  for ent in z.infolist():
   if ent.is_dir():continue
   f.seek(ent.header_offset+26)
   a,b=active(f.read(4),0,'HH')
   offset=ent.header_offset+30+a+b
   stored=ent.compress_type==0
   if stored and offset%4:folded.append(ent.filename)
   if ent.filename.endswith('.so'):
    with z.open(ent) as inp:
     h=inp.read(65536)
     assert h[:5]==b'\x7fELF\x02'
     table=active(h,32,'Q')[0]
     width,cnt=active(h,54,'HH')
     levels=[active(h,table+i*width+48,'Q')[0] for i in range(cnt) if active(h,table+i*width,'I')[0]==1]
    libs.append({'name':ent.filename,'compressed':not stored,'loadAlignment':min(levels),'archiveAligned':(offset%16384==0) if stored else None})
 print('native libraries',libs)
 print('unaligned',folded[:7])
 tables=sorted((project/'content').glob('*.json'))
 for tab in tables:assert tab.read_bytes()==z.read('assets/content/'+tab.name),tab
 notices=sorted((project/'fonts').glob('*-OFL.txt'))
 assert {p.name for p in notices}=={"Pretendard-OFL.txt","GowunBatang-OFL.txt","Cinzel-OFL.txt","Jua-OFL.txt","GardenStudy-OFL.txt"}
 for f in notices:assert f.read_bytes()==z.read('assets/fonts/'+f.name)
 assets=json.loads((project/'content'/'textures.json').read_bytes())
 for key,row in assets.items():assert loc(row['file'])+'.import' in names,key
 scripts=[x for x in project.rglob('*.gd') if not set(x.relative_to(project).parts)&{'tools','audit','docs','.godot','addons'}]
 for script in scripts:
  entry=loc(script.relative_to(project).as_posix())
  assert entry+'.remap' in names and entry+'c' in names,entry
 print('Byte-equivalent tables',len(tables),'Texture paths',len(assets),'Compiled GDScript',len(scripts))
 assert not {'android.permission.INTERNET','android.permission.MANAGE_EXTERNAL_STORAGE','android.permission.READ_EXTERNAL_STORAGE','android.permission.WRITE_EXTERNAL_STORAGE'}&set(perms)
 assert 'android.permission.VIBRATE' in perms
 import re
 cfg=(project/'export_presets.cfg').read_text(encoding='utf-8-sig')
 app_id=re.search(r'(?m)^package/unique_name="([^"]+)"',cfg)[1]
 assert m['package']==app_id
 assert m['versionName']==re.search(r'(?m)^version/name="([^"]+)"',cfg)[1]
 assert m['versionCode']==int(re.search(r'(?m)^version/code=(\d+)',cfg)[1])
 assert 'assets/project.binary' in names and 'assets/assets.sparsepck' in names
 assert not app.get('debuggable',False)
 assert not any(a.startswith(('assets/tools/','assets/testbench/','assets/addons/','assets/audit/','assets/docs/')) for a in names)
 assert sorted(a for a in names if a.startswith('assets/') and a.endswith('.gdc'))==sorted(loc(x.relative_to(project).as_posix())+'c' for x in scripts)
 for k in ('allowBackup','requestLegacyExternalStorage'):assert not app.get(k,False)
 assert set(perms)=={'android.permission.VIBRATE'}
 assert len(libs)>0
 assert not any(k.endswith(('.jks','.p12','.js','.cjs','.mjs','.html','.ts','.keystore','.sh','.py','.ps1')) for k in names)
 grains=json.loads((project/'content'/'regions.json').read_bytes()).get('single',{})
 slots=[path for sheets in grains.values() for path in sheets.values()]
 for path in slots:assert loc(path)+'.import' in names,path
 assert all(x['loadAlignment']>=16384 for x in libs)
 assert all(x['archiveAligned'] or (x['compressed'] and app.get('extractNativeLibs',True)) for x in libs)
 z.close()
 with archive.open('rb') as f:identity=hashlib.file_digest(f,'sha256').hexdigest()
 return dict(sha256=identity,singleItems=len(slots),manifest=m,launcher=launcher,activity=main,application=app,permissions=perms,sdk=find("uses-sdk"),features=find("uses-feature"),libs=libs,bytes=archive.stat().st_size,uncompressedOff4ByteBoundary=folded,entries=len(names),tablesCompared=len(tables),fontCredits=len(notices),textures=len(assets),scripts=len(scripts))

if __name__=='__main__':
 pkg=Path(sys.argv[1])
 prj=Path(sys.argv[2])
 res=scan(pkg,prj)
 if len(sys.argv)>3:Path(sys.argv[3]).write_text(json.dumps(res,ensure_ascii=False,indent=2),encoding='utf8')
