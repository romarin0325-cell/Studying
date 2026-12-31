"""자동 편성의 근거표(game/content/fit.json)를 만든다.
  1) godot --headless --path game --script res://tools/affinity.gd -- from=0 count=240  > 기록.txt   (여러 개로 나눠 돌려도 된다)
  2) python -X utf8 tools/balance/fit.py "기록*.txt" game/content/fit.json
모형: E[동료 i가 보스에게 준 피해] = exp(기본_i + 보스별_i + 함께 있는 동료들의 도움 + 유물 몫). 값이 적은 쪽은 0으로 끌어당긴다(ridge).
보스를 쓰러뜨려도 전투가 끝나지 않게 하고 잰 기록이라, 강한 편성과 약한 편성을 같은 잣대로 비교할 수 있다.
leak(놓침의 비중 1.2)는 실제 규칙으로 싸운 무작위 편성 921판(tools/duel.gd ways=rand1,rand2)의 승패를 보스 피해, 놓침, 성장으로 설명해 얻었다.
로그 코어 피해와 승패 두 가지로 구한 값이 모두 1.25였다. 그 식의 점수가 낮은 쪽부터 다섯 묶음으로 나누면 실제 승률이 0, 2, 12, 71, 100%였다."""
import sys,glob,json,math,os
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.dirname(os.path.dirname(HERE)).replace('\\','/')+'/'
if os.path.isdir(ROOT+'work/py'): sys.path.insert(0,ROOT+'work/py')
import numpy as np
T=[]
for f in sorted(glob.glob(sys.argv[1])):
    for l in open(f,encoding='utf-8'):
        if not l.startswith('A,'): continue
        try: T.append(json.loads(l[2:]))
        except ValueError: pass
comp=json.load(open(ROOT+'game/content/companions.json',encoding='utf-8')); C={h['id']:h for h in comp}; heroes=[h['id'] for h in comp]
relics=[r['id'] for r in json.load(open(ROOT+'game/content/relics.json',encoding='utf-8'))]
bosses=json.load(open(ROOT+'game/content/journey.json',encoding='utf-8'))['BOSS_ORDER']; n=len(T)
gives=lambda what:[h for h in heroes if what in C[h]['gives']]
NUKE=[h for h in heroes if C[h]['skill']['type'] in ('starfall','flurry','combust','thunder','execute','royal','inferno','crush','ultimate_breath','dragon','armageddon','applebomb','solarflare','avalanche','venomplague','singularity','ice_court','glassfall','deathhand','plague','vortex')]
BUFF=[h for h in heroes if C[h]['skill']['type'] in ('haste','march','goddess','harmony','awaken','echo','mirror','expose','trauma','lemonade','bigshow','fortune')]
traits={'burn':gives('burn'),'poison':gives('poison'),'slow':gives('slow'),'aura':gives('aura'),'zone':[h for h in heroes if C[h]['shape']=='zone'],
 'chain':['night_rabbit','lightning_sage','storm_sage'],'rumi':['rumi'],'nuke':NUKE,'buff':BUFF}
# own: 그 특성을 지닌 동료 자신의 피해가 늘어난다 · deck: 편성에 그 특성이 있으면 모두가 덕을 본다
LINKS=[('ember','own','burn'),('seed','own','poison'),('roots','own','zone'),('prism','own','chain'),('frost','deck','slow'),('guild','deck','aura'),('dream_crystal','deck','rumi'),('twin','own','nuke'),('spotlight','deck','buff'),('broken_clock','deck','buff')]
RISK=['royal_crown']
nh,nb,nr=len(heroes),len(bosses),len(relics); hi={h:i for i,h in enumerate(heroes)}; bi={b:i for i,b in enumerate(bosses)}; ri={r:i for i,r in enumerate(relics)}
off=[0]
for w in (nb,nh,nh*nb,nh,nr,len(LINKS),nh): off.append(off[-1]+w)
K=off[-1]; X=np.zeros((n*5,K)); Y=np.zeros(n*5); M=np.zeros(n*5); who=np.repeat(np.arange(n),5); row=0
for d in T:
    b=bi[d['boss']]
    for h in d['deck']:
        x=X[row]; i=hi[h]; x[b]=1; x[off[1]+i]=1; x[off[2]+i*nb+b]=1
        for j in d['deck']:
            if j!=h: x[off[3]+hi[j]]=1
        for r in d['wear']: x[off[4]+ri[r]]=1
        for q,(r,kind,tr) in enumerate(LINKS):
            if r in d['wear'] and (h in traits[tr] if kind=='own' else any(z in traits[tr] for z in d['deck'])): x[off[5]+q]=1
        t=d['tally'].get(h,{}); Y[row]=sum(v for a,v in t.items() if a[0]=='b'); M[row]=sum(v for a,v in t.items() if a[0]=='m'); row+=1
X=X[:,:off[6]]; K=off[6]
lam=np.zeros(K); lam[:off[1]]=.01; lam[off[1]:off[2]]=.02; lam[off[2]:off[3]]=6.; lam[off[3]:off[4]]=2.; lam[off[4]:off[5]]=3.; lam[off[5]:]=4.
def solve(X,Y,phi):
    b=np.zeros(K); b[off[1]:off[2]]=math.log(max(.05,Y.mean()))
    for _ in range(40):
        mu=np.exp(np.clip(X@b,-9,5)); W=mu/phi; A=(X.T*W)@X+np.diag(lam); new=np.linalg.solve(A,X.T@(W*np.log(mu)+(Y-mu)/phi))
        done=np.abs(new-b).max()<1e-5; b=new
        if done: break
    return b,A
phi=1.
for _ in range(3):
    b,A=solve(X,Y,phi); mu=np.exp(np.clip(X@b,-9,5)); phi=((Y-mu)**2/mu).sum()/(len(Y)-off[2])
se=np.sqrt(np.diag(np.linalg.inv(A)))
def total(v): t=np.zeros(n); np.add.at(t,who,v); return np.log(np.maximum(.03,t))
real=total(Y); cv=np.zeros(len(Y)); fold=who%5
for f in range(5):
    m=fold!=f; bb,_=solve(X[m],Y[m],phi); cv[~m]=np.exp(np.clip(X[~m]@bb,-9,5))
r2=np.corrcoef(real,total(cv))[0,1]**2
base,per,aid,rel,link=b[off[1]:off[2]],b[off[2]:off[3]].reshape(nh,nb),b[off[3]:off[4]],b[off[4]:off[5]],b[off[5]:off[6]]
aid=aid-aid.mean(); level=math.exp(b[:off[1]].mean())
# 일반 적을 놓치는 몫: 로그(1+놓친 수)를 동료와 유물별로 나눈다. 작을수록 길을 잘 막는다.
L=np.log1p(np.array([d['leaks'] for d in T],float)); Z=np.zeros((n,1+nb+nh+nr))
for k,d in enumerate(T):
    Z[k,0]=1; Z[k,1+bi[d['boss']]]=1
    for h in d['deck']: Z[k,1+nb+hi[h]]=1
    for r in d['wear']: Z[k,1+nb+nh+ri[r]]=1
g=np.linalg.solve(Z.T@Z+np.diag([.01]*(1+nb)+[3.]*nh+[12.]*nr),Z.T@L)[1+nb:]; gr=g[nh:]-g[nh:].mean(); g=g[:nh]-g[:nh].mean()
out={'about':'자동 편성의 근거표. tools/affinity.gd의 전투 %d판을 tools/balance/fit.py로 정리했다. 손으로 고치지 않는다.'%n,'battles':n,'unseen_r2':round(float(r2),3),
 'leak':1.2,
 'traits':{k:v for k,v in traits.items() if any(t==k for _,_,t in LINKS)},'heroes':{},'relics':{}}
for h in heroes:
    i=hi[h]; vs={bosses[k]:round(float(np.clip(per[i,k],-.7,.7)),2) for k in range(nb) if abs(per[i,k])>=.08}
    out['heroes'][h]={'hit':round(level*math.exp(base[i]),3),'aid':round(float(aid[i]),3),'slip':round(float(g[i]),2),'vs':vs}
low=np.sort(rel)[:3].mean()
for r in relics:
    e={'base':round(float(rel[ri[r]]-low),3),'slip':round(float(gr[ri[r]]),2)}
    for q,(x,kind,tr) in enumerate(LINKS):
        if x==r: e[kind]={'trait':tr,'gain':round(float(max(0.,link[q])),3)}
    if r in RISK: e['risk']=True
    out['relics'][r]=e
json.dump(out,open(sys.argv[2],'w',encoding='utf-8',newline='\n'),ensure_ascii=False,indent=1)
name={h['id']:h['name'] for h in comp}
print('전투 %d · 안 본 자료의 결정계수 %.2f · 흩어짐 %.2f'%(n,r2,phi))
if '-v' in sys.argv:
    print('보스 순서:',' '.join(bosses))
    for h in sorted(heroes,key=lambda h:-out['heroes'][h]['hit']):
        e=out['heroes'][h]; print('  %-8s %-2s 직접 %.2f 도움 %+.2f 누수 %+.2f | %s'%(name[h],C[h]['rarity'],e['hit'],e['aid'],e['slip'],' '.join('%s%+.2f'%(k[:6],v) for k,v in e['vs'].items())))
    print('유물:',' · '.join('%s %.2f%s'%(r,e['base'],''.join('(%s %.2f)'%(e[k]['trait'],e[k]['gain']) for k in ('own','deck') if k in e)) for r,e in sorted(out['relics'].items(),key=lambda t:-t[1]['base'])),'| 오차 ±%.2f, 연결 ±%.2f'%(se[off[4]:off[5]].mean(),se[off[5]:off[6]].mean()))
