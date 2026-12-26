"""Cinderella hair-tip repair, 2026-12-25. Rebuilds cinderella-hair-tip-20261225.png from the preserved cinderella.png.

The generated sheet held the front and back views so close together that their hair ends touched, and the packer cut both
at one vertical line. The front's missing curl is still inside the back's cell, so it is moved back. The part of the
back's own curl that the front had covered never existed; it is completed from the mirrored right curl of the same view.

Usage: python3 defense/docs/art/cinderella-hair-tip-20261225.py OUT.png   (needs numpy, Pillow, opencv-python-headless)
"""
import sys
from pathlib import Path
import numpy as np, cv2
from PIL import Image
ROOT=Path(__file__).resolve().parents[3]
SRC=ROOT/'defense/assets/cast-v2/cinderella.png'
im=np.array(Image.open(SRC).convert('RGBA')).astype(np.float64); F,B=im[:512,:512].copy(),im[:512,512:].copy()
OFF=358.356      # front column x shows back column x-OFF (from the crop rectangles in the manifest)
def pm(a): b=a.copy(); b[...,:3]*=b[...,3:]/255; return b
def unpm(p): a=np.clip(p[...,3:],0,255); return np.concatenate([np.clip(np.where(a>.5,p[...,:3]*255/np.maximum(a,.5),0),0,255),a],2)
def poly(pts,ss=16,x0=400,y0=240,w=80,h=130):
    m=np.zeros((h*ss,w*ss),np.uint8); cv2.fillPoly(m,[np.round((np.array(pts,float)-[x0,y0])*ss*16).astype(np.int32)],255,cv2.LINE_8,4); return cv2.resize(m,(w,h),interpolation=cv2.INTER_AREA).astype(np.float64)/255
def smooth(p,n=16):
    p=np.array(p,float); q=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]); t=np.linspace(0,1,n,endpoint=False)[:,None]; o=[]
    for i in range(1,len(q)-2):
        a,b,c,d=q[i-1:i+3]; o.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t**2+(-a+3*b-3*c+d)*t**3))
    return np.vstack(o+[p[-1:]])
P=pm(B); X,Y=np.meshgrid(np.arange(400,480,dtype=np.float32),np.arange(240,370,dtype=np.float32))
Q=np.stack([cv2.remap(P[...,c].astype(np.float32),X-OFF,Y,cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE) for c in range(4)],-1).astype(np.float64)      # back half in front coordinates
INK=np.array([2,2,48.])
EDGE=smooth([(431.3,276),(432.3,278),(433.35,280),(434.4,282),(435.45,284.1),(436.55,286.5),(437.6,289.1),(438.6,292),(439.4,295.1),(440.05,298.4),(440.45,302),(440.45,306),(440.0,310),(439.15,314),(437.9,317.6),(436.4,320.6),(434.95,322.9),(433.4,324.9),(431.8,326.6),(430,328.2),(428,329.7),(426.4,330.9)])
def inward(p,d):
    t=np.gradient(p,axis=0); t/=np.linalg.norm(t,axis=1)[:,None]+1e-9; n=np.stack([-t[:,1],t[:,0]],1); return p+n*d      # walking down the right side, inside is on the left
def build_front():
    top=[(420,272),(430.2,274)]; cl=[(424,331.8),(420,331.8)]
    full=poly(np.vstack([top,EDGE,cl])); core=poly(np.vstack([top,inward(EDGE,2.05),[(424,329.6),(420,329.6)]])); band=np.clip(full-core,0,1)
    yy=np.arange(240,370)[:,None]; band=band*(yy>280)
    J=np.zeros((130,80,4)); J[:,:29]=pm(F)[240:370,400:429]; J[:,30:]=Q[:,30:]
    # the seam column: follow the lines across it instead of using the 35% covered column
    yi=np.arange(130.); s=np.interp(yi,[0,30,40,58,64,72,78,86,90,95,130],[1.2,1.2,1.2,1.2,1.2,-1,-1,-.6,-.6,1,1])
    def along(xa,xb,x):      # value at column x, read along the line direction from the clean columns xa and xb
        t=(x-xa)/(xb-xa); return np.stack([(1-t)*np.interp(yi-s*(x-xa),yi,J[:,xa,c])+t*np.interp(yi+s*(xb-x),yi,J[:,xb,c]) for c in range(4)],1)
    lum=lambda c:c[:,:3].mean(1)
    soft=np.stack([along(27,30,28),along(27,30,29)],1); sharp=np.stack([J[:,28],along(28,30,29)],1)
    low=np.minimum.reduce([np.interp(yi+d,yi,lum(J[:,x])) for x in (27,30) for d in (-1.5,0,1.5)]+[np.interp(yi+d,yi,lum(J[:,28])) for d in (-1,0,1)]); w=np.clip((low-120)/50,0,1)[:,None,None]
    J[:,28:30]=soft*w+sharp*(1-w)
    c=unpm(J); rgb=c[...,:3]; a=c[...,3]
    k=np.clip(band/np.maximum(full,1e-3),0,1)[...,None]; lum=rgb.mean(2)[...,None]; k=k*np.clip((lum-20)/30,0,1)      # only pixels of the band that carry the other view's light colour
    rgb=rgb*(1-k)+INK*k; a=np.where(yy>280,np.maximum(a,255*(band>0)*(full>0)),a)*full
    out=F.copy(); w=out[240:370,400:480]; new=np.dstack([rgb,a]); xx=np.arange(400,480)[None]; ch=((xx>=428)&(yy>=274))|((xx>=426)&(yy>=330)&(full<.999)); w[ch]=new[ch]*(a[ch]>.5)[:,None]; out[240:370,400:480]=w
    return np.clip(np.round(out),0,255).astype(np.uint8),J

EB=EDGE-[OFF,0]; H,WW=512,512
R=pm(B)[:,::-1]; RX=511          # mirrored: x -> 511-x
def tps(src,dst,reg=0.):          # returns f(dst points)->src points
    s,d=np.array(src,float),np.array(dst,float); n=len(d); U=lambda r2:np.where(r2>0,r2*np.log(np.maximum(r2,1e-9)),0.)
    K=U(((d[:,None]-d[None])**2).sum(2))+reg*np.eye(n); Pm=np.hstack([np.ones((n,1)),d]); A=np.block([[K,Pm],[Pm.T,np.zeros((3,3))]]); w=np.linalg.solve(A,np.vstack([s,np.zeros((3,2))]))
    return lambda q:U(((q[:,None]-d[None])**2).sum(2))@w[:n]+np.hstack([np.ones((len(q),1)),q])@w[n:]
#            mirrored right curl      ->  left curl
PAIRS=[((79.3,280.6),(86.9,274.4)),((89.5,290.6),(90.6,290.6)),((80.1,331.2),(80.8,330.2)),((84.5,343.0),(83.9,341.2)),((74.2,336.2),(74.4,335.4)),((78.2,301.2),(82.4,298.8)),((82.2,312.0),(82.0,312.0)),((82.6,326.0),(81.9,325.0)),((98,282),(99.5,279.5)),((71.6,288.4),(78.0,283.4))]
def warp(pairs=PAIRS,x0=50,y0=262,w=60,h=96):
    f=tps([p[0] for p in pairs],[p[1] for p in pairs]); X,Y=np.meshgrid(np.arange(x0,x0+w),np.arange(y0,y0+h)); s=f(np.stack([X.ravel(),Y.ravel()],1).astype(float)).reshape(h,w,2).astype(np.float32)
    return np.stack([cv2.remap(R[...,c].astype(np.float32),s[...,0],s[...,1],cv2.INTER_CUBIC) for c in range(4)],-1).astype(np.float64)

X0,Y0,W0,H0=50,262,60,96
def pl(pts): return poly(np.array(pts,float)+.5,ss=16,x0=X0,y0=Y0,w=W0,h=H0)
CUT_TOP=[(79.2,276),(78.7,280),(78.6,282.5),(80.2,285),(82.4,288.5),(83.6,292),(83.9,295),(83.6,297.3)]
LOCK=smooth([(83.9,299.2),(83.35,302),(82.5,305),(81.75,308),(81.15,311),(80.65,314),(80.15,317),(79.9,320),(79.85,323),(80.3,325.6)])
LOW=[(78.6,324.4),(77.0,323.2),(76.3,325.2),(74.6,327.0),(73.6,328.0),(73.2,329.5),(73.2,345)]
MID=[(84.0,299),(83.4,301),(82.4,303),(81.3,305),(80.3,307),(79.4,310),(78.6,314),(78.2,318),(78.0,322),(78.6,324.4)]
def build_back():
    Wp=warp(x0=X0,y0=Y0,w=W0,h=H0); L=pm(B)[Y0:Y0+H0,X0:X0+W0]
    right=np.vstack([CUT_TOP,LOCK,LOW,[(73.2,400),(140,400),(140,200),(79.2,200)]]); keep=pl(right)
    strand=pl([(76.5,284),(90,284),(90,293),(84.6,297),(80,298)]); s=np.clip(cv2.GaussianBlur(strand,(0,0),.8)+cv2.GaussianBlur(pl([(71,330),(76,330),(76,340),(71,340)]),(0,0),.8),0,1)
    soft=cv2.GaussianBlur(keep,(0,0),1.1); keep=keep*(1-s)+soft*s
    hole=pl(np.vstack([MID,[(80.6,326.2),(82.5,326)],LOCK[::-1]+[1.5,0]])); Wp=Wp*(1-np.clip(hole*1.0,0,1))[...,None]
    P2=L*keep[...,None]+Wp*(1-keep)[...,None]
    yy=np.arange(Y0,Y0+H0)[:,None]
    n=np.clip(np.round(unpm(P2)),0,255); n[n[...,3]<8]=0
    o=B.copy(); w=o[Y0:Y0+H0,X0:X0+W0]; ch=(keep<.996)&(np.arange(X0,X0+W0)[None]<90)&(yy<342)&((yy>=277)|(np.arange(X0,X0+W0)[None]<79)&(yy>=270)); w[ch]=n[ch]; o[Y0:Y0+H0,X0:X0+W0]=w
    return np.clip(o,0,255).astype(np.uint8)

if __name__=='__main__':
    out=np.array(Image.open(SRC).convert('RGBA')); out[:512,:512]=build_front()[0]; out[:512,512:]=build_back(); Image.fromarray(out).save(sys.argv[1],optimize=True)
