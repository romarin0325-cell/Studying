# 새 효과음 합성. 결과: game/audio/cues/<이름>.wav  (44.1kHz 16bit 스테레오)
import sys,os
sys.path.insert(0,os.path.abspath(os.path.join(os.path.dirname(__file__),'../../work/py')))
import numpy as np, soundfile as sf
from scipy.signal import butter,sosfilt,fftconvolve
SR=44100; rng=np.random.default_rng(7)
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../game/audio/cues')
def T(d):return np.arange(int(d*SR))/SR
def noise(d):return rng.standard_normal(int(d*SR))
def bp(x,lo,hi,o=2):
    return sosfilt(butter(o,[lo/(SR/2),min(.99,hi/(SR/2))],'band',output='sos'),x)
def hp(x,f,o=2):return sosfilt(butter(o,f/(SR/2),'high',output='sos'),x)
def lp(x,f,o=2):return sosfilt(butter(o,min(.99,f/(SR/2)),'low',output='sos'),x)
def sweep(x,f0,f1,q=1.4,curve=1.):
    # 시간에 따라 중심이 움직이는 대역 통과: 겹쳐 더하기
    n=len(x); w=1024; h=256; out=np.zeros(n+w); win=np.hanning(w); f=np.fft.rfftfreq(w,1/SR); f[0]=1
    x=np.concatenate([x,np.zeros(w)])
    for a in range(0,n,h):
        t=(a/n)**curve; c=f0*(f1/f0)**t
        g=np.exp(-.5*(np.log2(f/c)*q)**2)
        out[a:a+w]+=np.fft.irfft(np.fft.rfft(x[a:a+w]*win)*g)*win*.67
    return out[:n]
def env(d,a,k,hold=0.):
    t=T(d); e=np.where(t<a,(t/a)**1.4 if a>0 else 1.,np.exp(-np.maximum(0,t-a-hold)*k)); return e
def mix(L,*parts):
    y=np.zeros((int(L*SR),2))
    for at,sig,g,pan in parts:
        a=int(at*SR); s=np.asarray(sig); s=s[:max(0,len(y)-a)]
        if s.ndim==1:
            p=np.linspace(pan[0],pan[1],len(s)) if isinstance(pan,tuple) else np.full(len(s),pan)
            l=np.cos((p+1)*np.pi/4); r=np.sin((p+1)*np.pi/4); s=np.stack([s*l,s*r],1)*1.2
        y[a:a+len(s)]+=s*g
    return y
def room(y,d=.5,wet=.16,tone=5200,pre=.012):
    n=int(d*SR); ir=np.stack([rng.standard_normal(n) for _ in 2*[0]],1)*np.exp(-np.arange(n)/SR*6.2/d)[:,None]
    ir=np.stack([lp(hp(ir[:,c],260),tone) for c in (0,1)],1); ir/=np.sqrt((ir**2).sum(0))
    w=np.stack([fftconvolve(y[:,c],ir[:,c])[:len(y)] for c in (0,1)],1); k=int(pre*SR); w=np.concatenate([np.zeros((k,2)),w])[:len(y)]
    return y+w*wet
def soft(y,drive=1.6):return np.tanh(y*drive)/np.tanh(drive)
def save(name,y,peak=.80,tail=.03):
    k=int(tail*SR); y[-k:]*=np.linspace(1,0,k)[:,None]**2; y=y/np.abs(y).max()*peak
    sf.write(os.path.join(OUT,name+'.wav'),y,SR,subtype='PCM_16')
    r=20*np.log10(np.sqrt((y**2).mean())+1e-9); print(name,'%.2fs rms %.1f'%(len(y)/SR,r))
def bell(f,d,k,parts=((1,1),(2.0,.45),(2.76,.32),(5.4,.12),(8.93,.05)),det=0.):
    t=T(d); return sum(a*np.sin(2*np.pi*f*r*(1+det*(i-1)*.001)*t+rng.random()*6)*np.exp(-t*k*(1+.55*(r-1))) for i,(r,a) in enumerate(parts))
D=146.83
def body(f0,f1,d,k,bend=28):
    t=T(d); f=f1+(f0-f1)*np.exp(-t*bend); return np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*k)
def shing(d,k,roots):
    # 칼날이 스치는 금속음: 살짝 어긋난 배음을 아주 빠르게 위로 밀어 올린다
    t=T(d); y=0
    for i,(f,a) in enumerate(roots):
        g=f*(1+.05*np.exp(-t*34)); y=y+a*np.sin(2*np.pi*np.cumsum(g)/SR+i)*np.exp(-t*k*(1+.12*i))
    return y*np.minimum(1,t/.006)
def cutin(big):
    # 휙 하는 바람 → 금속이 스치며 꽂히는 순간 → 짧은 울림. 휴대폰 스피커에서도 들리도록 저음에 배음을 섞는다
    L=1.05 if big else .70
    d=.19 if big else .16; hit=d-.035
    air=sweep(noise(d),650,7400,1.15,.75)*np.linspace(0,1,int(d*SR))**1.5
    air2=hp(sweep(noise(d),2400,9800,1.0,.7),2600)*np.linspace(0,1,int(d*SR))**2.2
    boom=lambda f0,f1,l,k,b:np.tanh(body(f0,f1,l,k,b)*2.4)
    parts=[(0,air,1.05 if big else .9,(-.85,.35)),(.006,air2,.55 if big else .5,(.8,-.3)),
        (hit-.008,hp(noise(.010),3500)*np.linspace(1,0,int(.010*SR)),.6,0.),
        (hit,bp(noise(.16),240,2100)*np.exp(-T(.16)*34),1.0 if big else .55,0.),
        (hit,boom(330,D,.34,13 if big else 19,30),.62 if big else .42,0.),
        (hit,sweep(noise(.55),7800,1700,.95)*np.exp(-T(.55)*8.5),.62 if big else .42,(.7,-.75)),
        (hit+.004,sweep(noise(.50),6400,2100,1.05)*np.exp(-T(.50)*9.5),.42 if big else .24,(-.75,.6)),
        (hit+.010,shing(.80,7.5 if big else 12,[(D*8,.42),(D*12,.40),(D*16.05,.36),(D*20.2,.22),(D*24.1,.2),(D*31.9,.13),(D*40.3,.07)]),.34 if big else .27,(-.35,.7))]
    if big:
        parts+=[(hit,body(120,D*.375,.60,7,20),.95,0.),(hit+.045,shing(.80,5.2,[(D*6,.35),(D*8.02,.34),(D*9.0,.26),(D*12.03,.22)]),.24,(.55,-.45))]
    y=mix(L,*parts); F=np.fft.rfftfreq(len(y),1/SR); g=1-.42*np.exp(-.5*(np.log2(np.maximum(F,1)/4300)/.55)**2)-.25*(F>9000)
    y=np.fft.irfft(np.fft.rfft(y,axis=0)*g[:,None],len(y),axis=0)
    y=room(y,.7 if big else .42,.30 if big else .18,6000)
    return soft(y,1.7 if big else 1.4)
def starfall():
    # 별똥별 마중: 사선으로 떨어지는 유리종과 바람
    L=1.15; notes=[16,15,12,10,8,6]; seq=[D*8,D*8*2**(-1/12*1),D*8*2**(-3/12),D*6,D*8*2**(-8/12),D*4]
    parts=[(0,sweep(noise(.62),6800,1100,1.2)*np.sin(np.pi*np.linspace(0,1,int(.62*SR)))**1.3,.5,(-.65,.45))]
    for i,f in enumerate([D*8,D*8*2**(-3/12),D*6,D*5.04,D*4]):
        parts.append((.05+.082*i+[0,.009,-.007,.012,0][i],bell(f*2,.8,7+.4*i),.34-.02*i,[-.7,.35,-.2,.65,-.05][i]))
    parts.append((.46,bell(D*8,.66,5.5),.42,.2)); parts.append((.46,bell(D*12,.66,6.5),.26,.42))
    return room(mix(L,*parts),1.0,.42,8200)
def moonrise():
    # 달빛 자리: 물결 위에 뜬 달. 낮은 울림 위에 종 두 번
    L=1.35; t=T(1.2); pad=sum(np.sin(2*np.pi*f*t+i)*(.5 if i else .8) for i,f in enumerate([D*2,D*3,D*4.0]))*np.sin(np.pi*np.minimum(1,t/1.2))**1.6
    return room(mix(L,(0,pad,.16,0.),(.06,bell(D*6,1.1,4.6),.5,-.3),(.24,bell(D*8,1.0,4.2),.55,.25),(.245,bell(D*10.08,.9,6.),.2,.45),(0,hp(noise(.5),5000)*np.sin(np.pi*np.linspace(0,1,int(.5*SR)))**2,.03,(-.4,.4))),1.0,.34,6200)
def horn():
    # 두 번째 무리: 멀리서 부는 뿔나팔 두 음과 북. 소리가 열리듯 밝아지고 음이 살짝 미끄러져 오른다
    def brass(f,d,g=1.,det=0.):
        t=T(d); vib=1+.0045*np.sin(2*np.pi*5.4*t)*np.clip((t-.16)/.2,0,1); ph=2*np.pi*np.cumsum(f*(1+det)*vib*(1-.055*np.exp(-t*26)))/SR
        e=np.minimum(1,t/.045)**1.3*np.minimum(1,(d-t)/.12); cut=700+2700*(1-np.exp(-t*17))*(.55+.45*np.exp(-t*1.6)); y=0
        for n in range(1,22):
            y=y+np.sin(n*ph+n*.37)/n**.92*1./np.sqrt(1+(n*f/cut)**4)
        breath=bp(noise(d),900,3600)*.05*np.exp(-t*5)
        return (y+breath)*e*g
    dr=lambda:mix(.34,(0,np.tanh(body(190,82,.34,11)*1.8),.8,0.),(0,bp(noise(.07),180,1500)*np.exp(-T(.07)*60),.8,0.))
    L=1.35; y=np.zeros((int(L*SR),2))
    for det,pan in [(-.0035,-.45),(.0032,.4),(0.,0.)]:
        y+=mix(L,(0.,brass(D*1.5,.21,1.,det),.17,pan),(.205,brass(D*2,.72,1.,det),.20,pan),(.205,brass(D*3,.72,.6,det),.14,-pan))
    for at,g in [(0,.75),(.205,1.),(.42,.4),(.50,.5),(.58,.72)]:y+=mix(L,(at,dr(),g*.6,0.))
    return soft(room(y,1.0,.36,4600,.02),1.25)
def pop():
    d=.22; t=T(d); f=360+1040*(1-np.exp(-t*52)); a=np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*26)*np.minimum(1,t/.002)
    return room(mix(.42,(0,a,.9,0.),(0,bp(noise(.012),2400,5200)*np.linspace(1,0,int(.012*SR)),.34,0.),(.052,bell(D*12,.3,18),.2,.2),(.052,bell(D*16,.3,20),.14,-.2)),.3,.12,6000)
def pluck(f,d,bright=.5,decay=.996):
    # 카플러스-스트롱 현: 하프처럼 뜯는 소리
    n=int(SR/f); buf=rng.standard_normal(n); buf=lp(np.tile(buf,3),1400+6500*bright)[n:2*n]; N=int(d*SR); y=np.zeros(N); b=buf.copy(); i=0
    k=int(np.ceil(N/n)); out=[]
    for _ in range(k):
        out.append(b.copy()); b=decay*(.5*b+.5*np.roll(b,1))
    y=np.concatenate(out)[:N]; return y/np.abs(y).max()*np.minimum(1,(d-T(d)[:N])/.05)
def pad(freqs,d,up,k):
    t=T(d); y=0
    for f in freqs:
        for det in (-.004,.0035):
            ph=2*np.pi*f*(1+det)*t; y=y+sum(np.sin(n*ph+n)/n**1.7 for n in range(1,7))
    return lp(y/len(freqs),3800)*np.minimum(1,t/up)**1.4*np.exp(-np.maximum(0,t-up)*k)
def team():
    # 아군 강화: 하프가 치달아 오르고 밝은 화음이 피어난다
    L=1.45; run=[2,2*9/8,2*5/4,3,2*5/3,4,4*9/8,5,6,4*5/3,8]; parts=[]
    for i,r in enumerate(run):parts.append((.029*i,pluck(D*r,.9,.35+.05*i),.34+.012*i,-.6+.12*i))
    at=.33
    parts+=[(at-.10,pad([D*4,D*5.04,D*6,D*8],1.0,.13,3.6),.30,0.)]
    for i,(r,g) in enumerate([(8,.42),(10.08,.30),(12,.30),(16,.20)]):parts.append((at+.006*i,bell(D*r,1.0,4.4),g,[-.4,.4,-.15,.25][i]))
    parts.append((.0,sweep(noise(.42),900,7600,1.2,.9)*np.linspace(0,1,int(.42*SR))**1.6,.30,(-.5,.5))); parts.append((at-.14,pad([D,D*1.5,D*2.,D*2.52],1.1,.20,2.9),.40,0.))
    return room(mix(L,*parts),1.1,.32,7400)
def crack(d,k,lo,hi):return bp(noise(d),lo,hi)*np.exp(-T(d)*k)
def allhit():
    # 모든 적: 가운데에서 터져 양옆으로 길게 굴러 나가는 파도
    L=2.1; N=1.75; t=T(N); swell=np.minimum(1,t/.05)*np.exp(-np.maximum(0,t-.10)*2.5)*(1+.35*np.sin(2*np.pi*3.1*t+.6)*np.exp(-t*2))
    side=lambda:lp(sweep(noise(N),3400,430,.62,.7),7200)*swell
    parts=[(0,crack(.05,60,2200,12000),1.0,0.),(0,np.tanh(body(260,48,1.1,3.9,13)*2.2),1.25,0.),(0,crack(.40,11,150,1300),1.05,0.),
        (.01,side(),1.15,(-.15,-1.)),(.01,side(),1.15,(.15,1.)),(.02,crack(1.1,5.2,5200,13000),.09,(-.9,-.3)),(.035,crack(1.1,5.2,5200,13000),.09,(.9,.3))]
    return soft(room(mix(L,*parts),1.9,.55,6400,.018),1.6)
def zonehit():
    # 범위: 한 점에서 단단하게 터지고 파편이 튄다
    L=1.3; parts=[(0,crack(.045,70,2600,13000),1.25,0.),(0,np.tanh(body(330,58,.6,8,22)*2.6),.85,0.),(0,crack(.42,12,320,3800),1.1,0.),
        (.02,crack(.75,6.5,1400,8200),.62,(-.35,.35)),(.05,sweep(noise(.7),6400,1500,.9)*np.exp(-T(.7)*6),.42,(.5,-.5))]
    for i in range(26):
        at=.10+.85*rng.random()**1.6; g=.42*np.exp(-(at-.1)*3.2)*(.5+rng.random()*.7); f=1500+4200*rng.random(); parts.append((at,crack(.03+.03*rng.random(),95,f*.7,f*1.5),g,rng.uniform(-.8,.8)))
    return soft(room(mix(L,*parts),.9,.28,6800),1.7)
def onehit():
    # 단일: 얇고 날카로운 한 번
    L=.62; parts=[(0,hp(noise(.008),4000)*np.linspace(1,0,int(.008*SR)),.6,0.),(0,sweep(noise(.20),8600,2400,1.)*np.exp(-T(.20)*18),.95,(.5,-.5)),(0,np.tanh(body(520,D,.22,19,38)*2.2),.72,0.),(0,crack(.07,48,900,4200),.75,0.),
        (.006,shing(.5,13,[(D*12,.4),(D*16.05,.42),(D*24.1,.3),(D*32.2,.18)]),.34,.15)]
    return soft(room(mix(L,*parts),.5,.2,7600),1.4)
def crown(dark=False):
    # UR 전용: 관현악 합주 한 번. Lyria 3 Clip으로 만든 음원에서 한 음을 잘라 라장조(어두운 쪽은 라단조)로 옮기고 저음을 더했다
    from scipy.signal import resample
    x,sr=sf.read(os.path.join(os.path.dirname(os.path.abspath(__file__)),'raw/hits_a.wav'),always_2d=True)
    t0,t1,semi=(18.0,19.03,-1) if dark else (27.98,29.95,4)
    m=np.abs(x[int(t0*sr):int((t0+.4)*sr)]).max(1); on=int(t0*sr)+int(np.argmax(m>.12))-int(.003*sr); y=x[on:int(t1*sr)]
    y=resample(y,int(len(y)/2**(semi/12))); k=int(.002*SR); y[:k]*=np.linspace(0,1,k)[:,None]; q=int(.5*SR); y[-q:]*=(np.cos(np.linspace(0,np.pi/2,q))**1.2)[:,None]
    y=y/np.abs(y).max()*.85; L=len(y)/SR+(.6 if dark else .25); z=mix(L,(0,np.tanh(body(150,D/2,.9,5,14)*1.8),.55 if dark else .42,0.),(0,bp(noise(.12),200,1800)*np.exp(-T(.12)*34),.25,0.)); z[:len(y)]+=y
    return soft(room(z,1.6 if dark else 1.2,.34 if dark else .22,5200 if dark else 6000),1.25)
if __name__=='__main__':
    want=sys.argv[1:]
    for n,f,p in [('cutin',lambda:cutin(True),.82),('cutin_sr',lambda:cutin(False),.80),('starfall',starfall,.78),('moonrise',moonrise,.76),('packhorn',horn,.80),('pop',pop,.74),('reach_team',team,.78),('reach_all',allhit,.82),('reach_zone',zonehit,.82),('reach_one',onehit,.78),('crown',crown,.84),('crown_dark',lambda:crown(True),.84)]:
        if not want or n in want:save(n,f(),p)
