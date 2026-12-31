"""이펙트 셰이더가 쓰는 반복 무늬 한 장을 만든다.
R: 구름 무늬(지우기, 연기), G: 갈라진 얼음·세포 경계, B: 세로로 긴 결(빛기둥, 불길), A: 둥근 덩어리 무늬
python tools/art/make_grain.py  ->  game/art/vfx/grain.png
"""
import sys,os
sys.path.insert(0,os.path.join(os.path.dirname(__file__),'..','..','work','py'))
import numpy as np
from PIL import Image
N=256
rng=np.random.default_rng(4120)
def lattice(px,py,seed):
    g=np.random.default_rng(seed)
    a=g.random((py,px))*2*np.pi
    gx,gy=np.cos(a),np.sin(a)
    y,x=np.mgrid[0:N,0:N]
    u=x/N*px; v=y/N*py
    i=np.floor(u).astype(int); j=np.floor(v).astype(int)
    fu=u-i; fv=v-j
    def grad(ii,jj,du,dv): return gx[jj%py,ii%px]*du+gy[jj%py,ii%px]*dv
    s=fu*fu*fu*(fu*(fu*6-15)+10); t=fv*fv*fv*(fv*(fv*6-15)+10)
    a00=grad(i,j,fu,fv); a10=grad(i+1,j,fu-1,fv); a01=grad(i,j+1,fu,fv-1); a11=grad(i+1,j+1,fu-1,fv-1)
    return (a00*(1-s)+a10*s)*(1-t)+(a01*(1-s)+a11*s)*t
def fbm(px,py,seed,oct=5,gain=.55):
    z=np.zeros((N,N)); amp=1
    for o in range(oct):
        z+=amp*lattice(px<<o,py<<o,seed+o*17); amp*=gain
    return z
def norm(z):
    lo,hi=np.percentile(z,[1,99]); z=np.clip((z-lo)/(hi-lo),0,1)
    # 고르게 퍼진 값으로 바꾼다. 문턱값을 움직일 때 지워지는 넓이가 일정하다.
    r=z.ravel().argsort().argsort().reshape(z.shape)/(z.size-1)
    return r
R=norm(fbm(4,4,11))
B=norm(fbm(9,2,71,4))
def cells(n,seed):
    g=np.random.default_rng(seed); p=g.random((n,2))*N
    y,x=np.mgrid[0:N,0:N]; best=np.full((2,N,N),1e9)
    for ox in(-N,0,N):
        for oy in(-N,0,N):
            for a,b in p:
                d=np.hypot(x-a-ox,y-b-oy)
                m=d<best[0]; best[1]=np.where(m,best[0],np.minimum(best[1],d)); best[0]=np.where(m,d,best[0])
    return best
c=cells(34,5); G=1-np.clip((c[1]-c[0])/15,0,1)
b=cells(30,9); b2=cells(110,23); A=.70*(1-np.clip(b[0]/40,0,1)**1.6)+.30*(1-np.clip(b2[0]/21,0,1)**1.6)
out=(np.stack([R,G,B,np.maximum(A,.004)],-1)*255+.5).astype('uint8')
p=os.path.join(os.path.dirname(__file__),'..','..','game','art','vfx','grain.png')
Image.fromarray(out,'RGBA').save(p)
print('saved',os.path.abspath(p))
