"""필살기와 화면 전환 영상의 번쩍임을 잰다: flash.py <영상 묶음 '…*.mp4'> [area|spot|order]
기준은 WCAG 2.3.1(1초에 3번까지, 그보다 잦으면 시야 10도 창의 25% 미만)이다.
  spot  (기본) 같은 자리가 1초 안에 4번 이상 번쩍인 넓이. 25%를 넘으면 실패로 본다.
  area  창 안 25% 이상이 한쪽으로 바뀐 때를 전환 한 번으로 세는 더 엄한 잣대. 자리가 달라도 센다.
  order 가장 심한 창에서 언제 밝아지고 어두워졌는지 차례대로 적는다. 고칠 곳을 찾을 때 쓴다.
상대 휘도 0.1 이상의 오르내림(어두운 쪽 0.8 미만)만 센다. 창은 휴대폰과 PC 두 크기로 본다.
폭 700 미만은 전장만 자른 486폭 영상으로, 그 이상은 1280폭 화면 전체를 찍은 영상으로 보고 창 크기를 맞춘다."""
import subprocess, sys, os, glob, re, shutil
from multiprocessing import Pool
R = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')).replace('\\', '/') + '/'
FF = R+'work/ffmpeg.exe' if os.path.exists(R+'work/ffmpeg.exe') else shutil.which('ffmpeg')
LUT = [(v/255/12.92 if v/255 <= .04045 else ((v/255+.055)/1.055)**2.4) for v in range(256)]
def grid(path):
    """가로세로 9픽셀 칸 수와, 시야 10도에 해당하는 창(휴대폰, PC)의 칸 수"""
    probe = subprocess.run([FF, '-hide_banner', '-i', path], capture_output=True, text=True, encoding='utf-8', errors='ignore').stderr
    W, H = map(int, re.search(r', (\d{3,4})x(\d{3,4})', probe).groups())
    w, h = round(W/9), round(H/9)
    # 486폭 영상: 휴대폰은 화면 폭의 대부분, PC는 확대해서 보므로 더 좁다. 전체 화면 영상: 341x256 픽셀이 PC의 창이다.
    phone, pc = ((47, 35), (25, 19)) if W < 700 else ((50, 37), (38, 28))
    return w, h, tuple((min(w, a), min(h, b)) for a, b in (phone, pc))
def lum(r, g, b): return .2126*LUT[r]+.7152*LUT[g]+.0722*LUT[b]
def frames(path, w, h):
    raw = subprocess.run([FF, '-hide_banner', '-loglevel', 'error', '-i', path, '-an', '-vf', f'scale={w}:{h}:flags=area,fps=30', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], capture_output=True).stdout
    n = w*h*3
    return [raw[i:i+n] for i in range(0, len(raw)-n+1, n)]
def moves(series, step, darkest):
    """직전 극값에서 step 이상 되돌아온 순간들을 (프레임, 방향)으로"""
    out = []; lo = hi = series[0]; way = 0
    for t, v in enumerate(series):
        if way != 1:
            lo = min(lo, v)
            if v-lo >= step and lo < darkest:
                out.append((t, 1)); way = 1; hi = v; continue
        if way != -1:
            hi = max(hi, v)
            if hi-v >= step and v < darkest:
                out.append((t, -1)); way = -1; lo = v
    return out
def worst(marks, w, h, bw, bh, n, need=.25):
    """창마다 25% 이상이 같은 쪽으로 바뀐 순간을 세어 1초 안의 섬광(오름과 내림 한 쌍) 최댓값.
    이웃한 두 프레임에 나뉜 변화는 합치되, 한 번 센 변화는 다시 쓰지 않는다."""
    limit = need*bw*bh
    ups = {}; downs = {}
    for c, seq in marks:
        for t, d in seq: (ups if d > 0 else downs).setdefault(t, bytearray(w*h))[c] = 1
    spots = [(x, y) for y in range(0, h-bh+1, 4) for x in range(0, w-bw+1, 4)]
    def counts(src):
        I = [[0]*(w+1) for _ in range(h+1)]
        for y in range(h):
            row = 0; A = I[y]; B = I[y+1]; o = y*w
            for x in range(w): row += src[o+x]; B[x+1] = A[x+1]+row
        return [I[y+bh][x+bw]-I[y][x+bw]-I[y+bh][x]+I[y][x] for x, y in spots]
    seqs = [[] for _ in spots]; left = {1: [0]*len(spots), -1: [0]*len(spots)}
    for t in range(n):
        for d, src in ((1, ups.get(t)), (-1, downs.get(t))):
            now = counts(src) if src and sum(src) else [0]*len(spots); old = left[d]
            for i, v in enumerate(now):
                if v and v+old[i] >= limit:
                    if not seqs[i] or seqs[i][-1][1] != d: seqs[i].append((t, d))
                    old[i] = 0
                else: old[i] = v
    out = {}
    for fast in (1, 2, 3):
        m = 0; at = 0; span = 30*fast
        for s in seqs:
            for i in range(len(s)):
                k = i
                while k < len(s) and s[k][0]-s[i][0] < span: k += 1
                if (k-i)//2 > m: m = (k-i)//2; at = s[i][0]
        out[fast] = (m, round(at/30, 2))
    return out
def area(path):
    w, h, eyes = grid(path); F = frames(path, w, h); n = len(F)
    gen = []; red = []
    for c in range(w*h):
        s = [lum(f[c*3], f[c*3+1], f[c*3+2]) for f in F]
        m = moves(s, .1, .8)
        if m: gen.append((c, m))
        q = []
        for f in F:
            r, g, b = LUT[f[c*3]], LUT[f[c*3+1]], LUT[f[c*3+2]]; t = r+g+b
            q.append(1. if t > .02 and r/t >= .8 and (r-g-b)*320 > 20 else 0.)
        m = moves(q, .5, 2.)
        if m: red.append((c, m))
    res = {'name': os.path.basename(path)[:-4], 'frames': n}
    for tag, (bw, bh) in zip(('phone', 'pc'), eyes):
        res['g_'+tag] = worst(gen, w, h, bw, bh, n); res['r_'+tag] = worst(red, w, h, bw, bh, n)
    return res
def spot(path):
    w,h,eyes=grid(path); fr=frames(path,w,h); n=len(fr); M=[]
    for c in range(w*h): M.append([t for t,_ in moves([lum(f[c*3],f[c*3+1],f[c*3+2]) for f in fr],.1,.8)])
    out=[]
    for bw,bh in eyes:
        row={}
        for need in (4,3):
            best=(0,0)
            for s in range(0,max(1,n-1),2):
                hot=bytearray(w*h); k=0
                for c,m in enumerate(M):
                    if len(m)>=need*2:
                        q=0
                        for t in m:
                            if s<=t<s+30: q+=1
                        if q//2>=need: hot[c]=1; k+=1
                if k<=best[0]*bw*bh: continue
                I=[[0]*(w+1) for _ in range(h+1)]
                for y in range(h):
                    r=0
                    for x in range(w): r+=hot[y*w+x]; I[y+1][x+1]=I[y][x+1]+r
                v=max(I[y+bh][x+bw]-I[y][x+bw]-I[y+bh][x]+I[y][x] for y in range(0,h-bh+1,3) for x in range(0,w-bw+1,3))/(bw*bh)
                if v>best[0]: best=(v,s/30)
            row[need]=best
        out.append(row)
    return os.path.basename(path)[:-4],out
def order(a):
    path,kind=a; w,h,eyes=grid(path); fr=frames(path,w,h); n=len(fr); bw,bh=eyes[0 if kind=='phone' else 1]
    marks=[]
    for c in range(w*h):
        m=moves([lum(f[c*3],f[c*3+1],f[c*3+2]) for f in fr],.1,.8)
        if m: marks.append((c,m))
    limit=.25*bw*bh; best=[]; top=0; spot=None
    for y in range(0,h-bh+1,4):
        for x in range(0,w-bw+1,4):
            up=[0]*n; dn=[0]*n
            for c,m in marks:
                if x<=c%w<x+bw and y<=c//w<y+bh:
                    for t,d in m: (up if d>0 else dn)[t]+=1
            seq=[]; ou=od=0
            for t in range(n):
                for d,v in ((1,up),(-1,dn)):
                    old=ou if d>0 else od; now=v[t]
                    if now and now+old>=limit:
                        if not seq or seq[-1][1]!=d: seq.append((t,d,round(100*(now+old)/(bw*bh))))
                        now=0
                    if d>0: ou=now
                    else: od=now
            k=0
            for i in range(len(seq)):
                j=i
                while j<len(seq) and seq[j][0]-seq[i][0]<30: j+=1
                k=max(k,(j-i)//2)
            if k>top: top=k; best=seq; spot=(x,y)
    return os.path.basename(path)[2:-4],top,spot,' '.join(f"{t/30:.2f}{'▲' if d>0 else '▽'}{p}" for t,d,p in best)

if __name__ == '__main__':
    fs = sorted(glob.glob(sys.argv[1])); how = sys.argv[2] if len(sys.argv) > 2 else 'spot'; bad = 0
    if not fs: sys.exit('영상이 없다: '+sys.argv[1])
    with Pool(6) as p:
        if how == 'order':
            for kind in ('phone', 'pc'):
                for name, top, at, line in p.imap(order, [(f, kind) for f in fs]): print(f'{kind:6s}{name:26s}{top} {at} {line[:300]}')
        elif how == 'area':
            rows = p.map(area, fs, chunksize=1)
            for r in sorted(rows, key=lambda r: -max(r[k][1][0] for k in ('g_phone','g_pc','r_phone','r_pc'))):
                top = max(r[k][1][0] for k in ('g_phone','g_pc','r_phone','r_pc')); bad += top > 3
                if top >= 3: print(f"   {r['name']:28s} 휴대폰 {r['g_phone'][1][0]}  PC {r['g_pc'][1][0]}  붉은 섬광 {max(r['r_phone'][1][0], r['r_pc'][1][0])}")
            print(f'AREA 영상 {len(rows)}개, 1초에 3번을 넘는 영상 {bad}개')
        else:
            rows = p.map(spot, fs, chunksize=1)
            for i, tag in enumerate(('휴대폰', 'PC')):
                over = [r for r in rows if r[1][i][4][0] >= .25]; bad += len(over)
                for name, o in sorted(rows, key=lambda r: -r[1][i][4][0])[:8]: print(f'   {tag} {name:28s} {o[i][4][0]*100:4.0f}% ({o[i][4][1]:.1f}초)')
                print(f'SPOT {tag}: 영상 {len(rows)}개, 25%를 넘는 영상 {len(over)}개')
    sys.exit(1 if bad else 0)
