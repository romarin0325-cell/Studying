# 곡의 시간별 음량 곡선과 시작·끝 상태, 박자 격자 정확도. shape.py 파일:BPM …
import sys,os
sys.path.insert(0,os.path.abspath(os.path.join(os.path.dirname(__file__),'../../work/py')))
import numpy as np, soundfile as sf
def onset(m,sr,hop=256,win=1024):
    fr=np.lib.stride_tricks.sliding_window_view(m,win)[::hop]*np.hanning(win)
    s=np.log1p(np.abs(np.fft.rfft(fr,axis=1))*20); d=np.maximum(0,np.diff(s,axis=0)).sum(1)
    return np.concatenate([[0],d]),sr/hop
def grid(m,sr,bpm):
    # 박 위치의 온셋 평균이 가장 커지는 (빠르기, 시작 위치)
    d,fr=onset(m,sr); best=(0,)
    for b in np.arange(bpm-1.2,bpm+1.21,.02):
        per=60/b*fr; k=np.arange(0,int(len(d)/per)-1)
        for ph in np.linspace(0,per,24,endpoint=False):
            i=np.round(ph+k*per).astype(int); i=i[i<len(d)-1]; v=np.maximum(d[i],np.maximum(d[i-1],d[i+1])).mean()
            if v>best[0]:best=(v,b,ph/fr)
    return best[1],best[2],best[0]/d.mean()
if __name__=='__main__':
    for a in sys.argv[1:]:
        p,b=a.rsplit('@',1); x,sr=sf.read(p,always_2d=True); m=x.mean(1).astype(np.float32); b=float(b)
        n=len(m)//sr; r=[20*np.log10(np.sqrt((x[i*sr:(i+1)*sr]**2).mean())+1e-6) for i in range(n)]
        g=grid(m,sr,b)
        first=np.argmax(np.abs(m)>.01)/sr; last=(len(m)-np.argmax(np.abs(m[::-1])>.01))/sr
        print(os.path.basename(p),'길이 %.2f'%(len(m)/sr),'첫소리 %.3f 끝소리 %.2f'%(first,last),'격자 %.2f BPM 시작 %.3f 선명도 %.2f'%g)
        print('  2초 음량',' '.join('%d'%round(np.mean(r[i:i+2])) for i in range(0,n,2)))
