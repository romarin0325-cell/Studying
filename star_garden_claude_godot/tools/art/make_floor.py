"""전장 바닥의 재질 그림 두 장을 만든다: python tools/art/make_floor.py game/art/vfx
floor-stone.png  이음매 없이 반복되는 512칸. 빨강=대리석 결, 초록=돌 표면의 잔결, 파랑=나뭇잎 그늘
floor-inlay.png  칸에 새기는 무늬 네 벌(2x2). 빨강=모서리 잎과 테두리, 초록=가운데 꽃. 장마다 한 벌씩 쓴다
색은 셰이더(field/floor.gdshader)가 정하고, 여기서는 높낮이와 짙기만 만든다."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
OUT = sys.argv[1] if len(sys.argv) > 1 else 'game/art/vfx'
N = 512
f = np.fft.fftfreq(N)*N
KX, KY = np.meshgrid(f, f)
K = np.hypot(KX, KY); K[0, 0] = 1

def noise(beta, lo, hi, seed, stretch=1.):
    r = np.random.default_rng(seed)
    k = np.hypot(KX*stretch, KY); k[0, 0] = 1
    amp = k**(-beta)*((K >= lo) & (K <= hi))
    z = np.fft.ifft2(np.exp(2j*np.pi*r.random((N, N)))*amp).real
    return (z-z.mean())/z.std()

def blur(a, s):
    return np.fft.ifft2(np.fft.fft2(a)*np.exp(-2*(np.pi*s*K/N)**2)).real

def warp(a, dx, dy):
    y, x = np.mgrid[0:N, 0:N].astype(float)
    x = (x+dx) % N; y = (y+dy) % N
    x0 = x.astype(int); y0 = y.astype(int); fx = x-x0; fy = y-y0
    x1 = (x0+1) % N; y1 = (y0+1) % N
    return (a[y0, x0]*(1-fx)+a[y0, x1]*fx)*(1-fy)+(a[y1, x0]*(1-fx)+a[y1, x1]*fx)*fy

# 대리석: 옅은 구름 위로 가는 결이 끊어졌다 이어진다
cloud = noise(1.7, 1, 60, 11)
bend = noise(1.9, 1, 24, 12)*26
bend2 = noise(1.9, 1, 24, 13)*26
def veins(seed, width, keep):
    g = warp(noise(1.7, 1, 14, seed, 3.2), bend, bend2)
    slope = np.hypot(np.roll(g, -1, 0)-np.roll(g, 1, 0), np.roll(g, -1, 1)-np.roll(g, 1, 1))*.5+.004
    return np.exp(-(g/slope/width)**2)*np.clip(noise(1.7, 1, 9, seed+40)*.60+keep, 0, 1)
marble = .60+.070*cloud-.24*blur(veins(21, 1.3, .12), .9)-.16*blur(veins(24, 4.5, .30), 2.4)
# 돌 표면: 정으로 쪼은 듯한 잔결
chisel = .5+.10*noise(.7, 16, 120, 31)+.12*noise(1.3, 5, 48, 32)

# 나뭇잎 그늘: 가지를 따라 난 잎이 겹치고, 높은 가지일수록 흐리다
def disc(a, r):
    # 해의 둥근 모양만큼 번진 그늘. 잎 사이로 떨어진 빛이 동그랗게 맺힌다
    y, x = np.mgrid[0:N, 0:N]; y = np.minimum(y, N-y); x = np.minimum(x, N-x)
    k = np.clip(r+.5-np.hypot(x, y), 0, 1); k /= k.sum()
    return np.fft.ifft2(np.fft.fft2(a)*np.fft.fft2(k)).real

def leaves(seed, boughs, size, spread):
    r = np.random.default_rng(seed); S = 2
    im = Image.new('L', (N*S, N*S), 0); d = ImageDraw.Draw(im)
    def leaf(x, y, a, n):
        w = n*(.20+.07*r.random()); pts = []
        for i in range(13):
            t = i/12; pts.append((t*n, w*math.sin(math.pi*t**.8)))
        for i in range(13):
            t = 1-i/12; pts.append((t*n, -w*math.sin(math.pi*t**.8)))
        ca, sa = math.cos(a), math.sin(a)
        pts = [(x+px*ca-py*sa, y+px*sa+py*ca) for px, py in pts]
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                d.polygon([((px+ox)*S, (py+oy)*S) for px, py in pts], fill=255)
    for _ in range(boughs):
        x, y, a = r.random()*N, r.random()*N, r.random()*math.tau
        turn = (r.random()-.5)*.10
        for i in range(int(6+r.random()*5)):
            for side in (-1, 1):
                leaf(x, y, a+side*(.55+.35*r.random()), size*(.75+.5*r.random()))
            x += math.cos(a)*size*.80; y += math.sin(a)*size*.80; a += turn+(r.random()-.5)*.24
    m = np.asarray(im.resize((N, N), Image.BOX), float)/255
    return disc(m, spread)
near = leaves(5, 7, 50, 5.)
middle = leaves(6, 9, 46, 10.)
far = leaves(8, 13, 54, 19.)
shade = 1-(1-near*.62)*(1-middle*.55)*(1-far*.50)
lo, hi = np.percentile(shade, [2, 98]); shade = np.clip((shade-lo)/(hi-lo), 0, 1)
rgb = np.stack([marble, chisel, shade], -1)
print('marble %.2f±%.2f  chisel %.2f±%.2f  shade %.2f±%.2f' % (marble.mean(), marble.std(), chisel.mean(), chisel.std(), shade.mean(), shade.std()))
Image.fromarray((np.clip(rgb, 0, 1)*255+.5).astype('uint8'), 'RGB').save(os.path.join(OUT, 'floor-stone.png'), optimize=True)

# 새김무늬. 256칸이 한 칸(83)에 해당한다
Q = 256; S = 4
def bez(p, n=26):
    o = []
    for i in range(n+1):
        t = i/n; u = 1-t
        o.append(tuple(u*u*u*p[0][k]+3*u*u*t*p[1][k]+3*u*t*t*p[2][k]+t*t*t*p[3][k] for k in (0, 1)))
    return o
def turn(pts, a, c=(128, 128)):
    ca, sa = math.cos(a), math.sin(a)
    return [(c[0]+(x-c[0])*ca-(y-c[1])*sa, c[1]+(x-c[0])*sa+(y-c[1])*ca) for x, y in pts]
class Pen:
    def __init__(s): s.im = Image.new('L', (Q*S, Q*S), 0); s.d = ImageDraw.Draw(s.im)
    def stroke(s, pts, w, v=255, shut=False):
        p = [(x*S, y*S) for x, y in pts]
        if shut: p = p+[p[0], p[1]]
        s.d.line(p, fill=v, width=int(w*S), joint='curve')
        r = w*S/2
        if not shut:
            for x, y in (p[0], p[-1]): s.d.ellipse((x-r, y-r, x+r, y+r), fill=v)
    def solid(s, pts, v=255): s.d.polygon([(x*S, y*S) for x, y in pts], fill=v)
    def dot(s, x, y, r, v=255): s.d.ellipse(((x-r)*S, (y-r)*S, (x+r)*S, (y+r)*S), fill=v)
    def done(s): return np.asarray(s.im.resize((Q, Q), Image.LANCZOS), float)/255
def rim(pen):
    # 네 모서리가 안으로 오목한 테두리와, 그 오목한 자리에 앉은 잎 한 쌍
    i, r = 21., 40.
    pts = []
    for c, a0 in (((i, i), 0.), ((Q-i, i), 90.), ((Q-i, Q-i), 180.), ((i, Q-i), 270.)):
        for k in range(17):
            a = math.radians(a0+90-k*90/16)
            pts.append((c[0]+r*math.cos(a), c[1]+r*math.sin(a)))
    # 모서리마다 도는 방향을 맞춘다
    order = []
    for q in range(4):
        seg = pts[q*17:(q+1)*17]; order += seg if q % 2 == 0 else seg
    pen.stroke(order, 3.6, 235, True)
    for q in range(4):
        leaf = bez([(24, 24), (50, 20), (62, 36), (57, 57)])+bez([(57, 57), (36, 62), (20, 50), (24, 24)])[1:]
        pen.solid(turn(leaf, q*math.pi/2), 210)
        pen.stroke(turn([(29, 29), (51, 51)], q*math.pi/2), 3.2, 0)
def petals(pen, n, r0, r1, wide, notch=0., hollow=True, offset=0., v=235):
    for q in range(n):
        a = q*math.tau/n+offset
        half = wide*math.pi/n
        def at(r, t): return (128+r*math.sin(t), 128-r*math.cos(t))
        left = bez([at(r0, 0), at(r0+(r1-r0)*.45, -half*1.25), at(r1*(1.16 if notch else 1.02), -half*1.05), at(r1-notch, 0)])
        right = [(256-x, y) for x, y in left][::-1]
        shape = turn(left+right[1:], a)
        if hollow: pen.stroke(shape, 3.4, v, True)
        else: pen.solid(shape, v)
def ring(pen, r, w, v=235, a0=0., a1=360.):
    pen.stroke([(128+r*math.cos(math.radians(a0+(a1-a0)*i/72)), 128+r*math.sin(math.radians(a0+(a1-a0)*i/72))) for i in range(73)], w, v)
def star(pen, n, r0, r1, v=235, offset=0.):
    pen.solid([(128+(r1 if i % 2 == 0 else r0)*math.sin(i*math.pi/n+offset), 128-(r1 if i % 2 == 0 else r0)*math.cos(i*math.pi/n+offset)) for i in range(2*n)], v)
def heart(kind):
    p = Pen()
    if kind == 0:   # 별꽃: 다섯 꽃잎 한가운데 별
        petals(p, 5, 13, 62, .92, 9.); star(p, 5, 5.5, 14)
        for q in range(5):
            a = (q+.5)*math.tau/5; p.stroke([(128+30*math.sin(a), 128-30*math.cos(a)), (128+54*math.sin(a), 128-54*math.cos(a))], 3.); p.dot(128+61*math.sin(a), 128-61*math.cos(a), 3.6)
    elif kind == 1: # 달맞이꽃: 네 꽃잎과 초승달 고리
        petals(p, 4, 12, 50, .98, 7., True, math.pi/4); star(p, 4, 4, 13)
        ring(p, 66, 3.4, 235, -62, 242)
        for q in range(3): p.dot(128+66*math.cos(math.radians(255+q*15)), 128+66*math.sin(math.radians(255+q*15)), 3.6 if q == 1 else 2.6)
    elif kind == 2: # 나팔꽃: 둥근 꽃부리와 안쪽 별
        lobe = [(128+(57+5.5*math.cos(5*t))*math.sin(t), 128-(57+5.5*math.cos(5*t))*math.cos(t)) for t in [i*math.tau/150 for i in range(150)]]
        p.stroke(lobe, 3.4, 235, True); ring(p, 13, 3.)
        for q in range(5):
            a = q*math.tau/5; ray = [(128, 111), (133.5, 92), (128, 76), (122.5, 92)]
            p.solid(turn(ray, a), 235)
            p.stroke([(128+42*math.sin(a+.63), 128-42*math.cos(a+.63)), (128+49*math.sin(a+.63), 128-49*math.cos(a+.63))], 3.)
    else:           # 해바라기: 두 겹 꽃잎과 씨앗 고리
        petals(p, 12, 28, 64, .82, 0.); ring(p, 24, 3.2)
        for q in range(8): a = q*math.tau/8; p.dot(128+14*math.sin(a), 128-14*math.cos(a), 2.7)
        p.dot(128, 128, 3.6)
    return p.done()
sheet = np.zeros((2*Q, 2*Q, 3))
edge = Pen(); rim(edge); edge = edge.done()
for k in range(4):
    y, x = (k//2)*Q, (k % 2)*Q
    sheet[y:y+Q, x:x+Q, 0] = edge
    sheet[y:y+Q, x:x+Q, 1] = heart(k)
Image.fromarray((np.clip(sheet, 0, 1)*255+.5).astype('uint8'), 'RGB').save(os.path.join(OUT, 'floor-inlay.png'), optimize=True)
