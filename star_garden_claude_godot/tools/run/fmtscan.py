# "서식 %s"%[값] 문장의 자리 수와 값 수가 맞는지 훑는다
import re,io,glob,os
os.chdir(os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),'game'))
bad=0
lit=re.compile(r'"((?:[^"\\]|\\.)*)"(\s*%\s*(?=[\[\w(\-"]))?')
for p in glob.glob('**/*.gd',recursive=True):
    for n,l in enumerate(io.open(p,encoding='utf-8'),1):
        for m in lit.finditer(l):
            if not m.group(2): continue
            s=m.group(1).replace('%%','')
            specs=re.findall(r'%([+\-0 ]*\d*(?:\.\d+)?)(.)?',s)
            for f,c in specs:
                if c not in 'sdfcxXov' or ' ' in f:
                    print(p,n,repr(m.group(1))[:120]); bad+=1; break
            else:
                # 인자 개수 비교(배열 리터럴일 때만)
                rest=l[m.end():]
                if rest.startswith('['):
                    d=0;c=1;st=None
                    for ch in rest:
                        if st:
                            if ch==st: st=None
                            continue
                        if ch in '"\'': st=ch
                        elif ch in '[({': d+=1
                        elif ch in '])}':
                            d-=1
                            if d==0: break
                        elif ch==',' and d==1: c+=1
                    else: continue
                    if c!=len(specs): print('인자 수',p,n,len(specs),c,m.group(1)[:80]); bad+=1
                elif len(specs)>1 and not rest.lstrip().startswith(('args','[')) : print('확인',p,n,len(specs),m.group(1)[:60],'→',rest[:40].strip())
                elif len(specs)==0: print('지정자 없음',p,n,m.group(1)[:60]); bad+=1
print('bad',bad)
