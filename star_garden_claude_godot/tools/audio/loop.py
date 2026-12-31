# 반복 구간 찾기와 마스터링. loop.py <이름> <원본> <BPM> [eq=...] [min=0.55]
# 1) 전체에 EQ·음량 맞춤 2) 마디 격자 찾기 3) 앞뒤 두 마디가 가장 닮은 (시작, 끝) 마디 고르기 4) 이음새 교차 후 ogg로 저장
import sys,os,subprocess,json,io
sys.path.insert(0,os.path.abspath(os.path.join(os.path.dirname(__file__),'../../work/py'))); sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, soundfile as sf
from shape import onset
H=os.path.dirname(os.path.abspath(__file__)); FF=H+'/../ffmpeg.exe'; DST=H+'/../../game/audio/music'
TARGET=-18.6
def lufs(p):
    e=subprocess.run([FF,'-hide_banner','-i',p,'-af','ebur128=peak=true','-f','null','-'],capture_output=True,text=True,encoding='utf-8',errors='replace').stderr
    i=float(e.split('I:')[-1].split('LUFS')[0]); pk=float(e.split('Peak:')[-1].split('dBFS')[0]); return i,pk
def fine(m,sr,bpm):
    d,fr=onset(m,sr,128,1024); best=(0,)
    for b in np.arange(bpm-1.5,bpm+1.51,.01):
        per=60/b*fr; n=int(len(d)/per)-1; k=np.arange(n)
        for ph in np.linspace(0,per,40,endpoint=False):
            i=np.round(ph+k*per).astype(int); i=i[(i<len(d)-2)&(i>1)]
            v=(d[i]+.6*d[i-1]+.6*d[i+1]).mean()
            if v>best[0]:best=(v,b,ph/fr)
    return best[1],best[2]
def mel(m,sr,bars):
    # 16분음표마다 32대역 로그 세기
    n=2048; out=[]
    f=np.fft.rfftfreq(n,1/sr); ed=np.geomspace(50,14000,33); w=np.hanning(n)
    idx=[(np.searchsorted(f,ed[i]),max(np.searchsorted(f,ed[i])+1,np.searchsorted(f,ed[i+1]))) for i in range(32)]
    for t in bars:
        a=int(t*sr); s=m[max(0,a):a+n]; s=np.pad(s,(0,n-len(s))) if len(s)<n else s
        p=np.abs(np.fft.rfft(s*w)); out.append([np.log1p(60*p[i:j].mean()) for i,j in idx])
    return np.array(out)
def main():
    name,src,bpm=sys.argv[1],sys.argv[2],float(sys.argv[3]); opt=dict(a.split('=',1) for a in sys.argv[4:])
    tmp=H+'/tmp_%s.wav'%name
    chain=opt.get('eq','equalizer=f=280:t=q:w=1.0:g=-1.5,equalizer=f=3400:t=q:w=.9:g=-2,highshelf=f=9000:g=-1')
    subprocess.run([FF,'-y','-loglevel','error','-i',src,'-af',chain,'-ar','48000','-c:a','pcm_f32le',tmp],check=True)
    i0,_=lufs(tmp); x,sr=sf.read(tmp,always_2d=True); x=x*10**((TARGET-i0)/20); m=x.mean(1).astype(np.float32)
    b,ph=fine(m,sr,bpm); beat=60/b; bar=beat*4
    total=len(m)/sr
    # 첫 박 찾기: 앞 한 마디 안에서 가장 강한 박을 마디 첫 박 후보로 두고, 실제로는 곡이 첫 박에서 시작하므로 시작점에 가장 가까운 박을 쓴다
    first=ph if ph<beat*.6 else ph-beat
    nb=int((total-first)/bar)
    q=mel(m,sr,[first+(k/16.)*bar for k in range((nb+1)*16)])
    q=(q-q.mean(0))/(q.std(0)+1e-6)
    low=float(opt.get('min',.55)); best=[]
    W=32
    for j in range(int(nb*low),nb):
        for i in range(0,j-int(nb*low)+1):
            aw=slice(max(0,i*16-W),i*16+W); need=i*16-aw.start
            bw=slice(j*16-need,j*16+W)
            A=q[aw];B=q[bw]
            n=min(len(A),len(B))
            if n<W+8:continue
            A=A[:n];B=B[:n]
            c=(A*B).sum()/np.sqrt((A*A).sum()*(B*B).sum())
            sc=c+.0016*(j-i)-(.02 if need<W else 0)
            best.append((sc,c,i,j))
    best.sort(reverse=True)
    sc,c,i,j=best[0]
    if 'at' in opt:i,j=[int(v) for v in opt['at'].split(',')];c=[z[1] for z in best if z[2]==i and z[3]==j][0]
    s=int(round((first+i*bar)*sr)); e=int(round((first+j*bar)*sr)); s=max(0,s)
    X=min(int(.09*sr),s) if s>0 else 0
    y=x[:e].copy()
    if X>64:
        t=np.linspace(0,np.pi/2,X)[:,None]; y[e-X:e]=x[e-X:e]*np.cos(t)+x[s-X:s]*np.sin(t)
    else:
        # 시작이 곡의 맨 앞이면 끝 40ms만 부드럽게 접는다
        k=int(.02*sr); y[e-k:e]*=np.linspace(1,.0,k)[:,None]**.5
    y=np.tanh(y*1.02)/1.02 if np.abs(y).max()>.98 else y
    os.makedirs(DST,exist_ok=True); w=H+'/cut_%s.wav'%name; sf.write(w,y,sr,subtype='FLOAT'); os.remove(tmp)
    out=DST+'/%s.ogg'%name
    subprocess.run([FF,'-y','-loglevel','error','-i',w,'-c:a','libvorbis','-q:a',opt.get('q','5'),'-map_metadata','-1',out],check=True)
    # 이음새 검사: 파형 차이와 곡 전체의 표본 간 차이 비교
    d=np.abs(np.diff(m)); jump=abs(float(y[e-1].mean()-x[s].mean()))
    print('%s %.2f BPM 첫박 %.3f 마디 %d | 반복 %d→%d 마디 (%.2f~%.2fs, %.1fs) 닮음 %.3f | 이음새 차 %.4f (상위1%% %.4f) | %.1f→%.1f LUFS %.1fMB'%(name,b,first,nb,i,j,s/sr,e/sr,(e-s)/sr,c,jump,np.percentile(d,99),i0,TARGET,os.path.getsize(out)/1e6))
    print('   다른 후보',' '.join('%d→%d %.3f'%(z[2],z[3],z[1]) for z in best[1:6]))
    t=H+'/loops.json'; T=json.load(open(t)) if os.path.exists(t) else {}
    T[name]={'loop':round(s/sr,5),'end':round(e/sr,5),'bpm':round(b,2)}; json.dump(T,open(t,'w'),indent=1)
if __name__=='__main__':main()
