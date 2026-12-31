"""스테이지 체력을 정한다: curve.py "<기록 glob>@<그때의 journey.json>[,…]" [game/content/journey.json] [-w]
기록은 game/tools/threshold.gd가 남긴 것이다. K 줄은 봇이 그 스테이지에서 이길 수 있는 체력의 한계(그때 체력의 몇 배), C 줄은 실제로 몇 번 만에 깼는지다.
스테이지마다 두 자료로 한계를 추정하고, 그 한계의 몇 배로 둘지(비율)를 장마다 톱니 모양으로 정한다.
  비율 1은 자동 편성·자동 전투의 봇이 첫 도전에 절반쯤 이기는 체력이다. 장의 첫 스테이지는 0.7 안팎, 마지막은 1을 넘는다.
  예상 도전 횟수는 계정 차이와 그 판의 운을 한계의 흩어짐에서 가르고, 질 때마다 재도전 보너스(5%씩, 25%까지)와 약간의 성장이 붙는다고 보아 셈한다.
-w를 붙이면 STAGES[].hp를 고쳐 쓴다. 원래 값은 hp_first에 남아 있다."""
import glob, json, math, re, sys
R = [a for a in sys.argv[1:] if not a.startswith('-')]
J = R[1] if len(R) > 1 else 'game/content/journey.json'
load = lambda p: json.load(open(p, encoding='utf-8'))
# 장마다 [첫 스테이지, 마지막 스테이지]의 비율. 끝으로 갈수록 가파르게 오른다.
SPAN = [(None, 1.03), (.68, 1.06), (.73, 1.20), (.77, 1.22)]
BEND = 1.45
INTRO = {1: .30, 2: .472, 3: .70, 4: 1.05}     # 입문 구간은 한계와 상관없이 넉넉하게 둔다
FIRST = {5: .24, 6: .37, 7: .51, 8: .70}       # 1장 후반은 입문에서 자연스럽게 이어 올린다
TUNE = {26: .97, 27: 1.04}                     # 봇이 26에서 27보다 더 오래 막혀서 장의 마지막이 가장 어렵도록 손으로 다듬은 배율
def ratio(s):
    c, i = (s-1)//9, (s-1) % 9
    if s in INTRO: return None
    if s in FIRST: return FIRST[s]
    lo, hi = SPAN[c]
    return (hi if lo is None else lo+(hi-lo)*(i/8)**BEND)*TUNE.get(s, 1.)
runs = []                                      # 기록 묶음마다 {스테이지: {봇: 로그 한계}}와 {스테이지: [도전 횟수]}
for part in R[0].split(','):
    pattern, _, base = part.partition('@')
    hp = [s['hp'] for s in load(base or J)['STAGES']]
    X, T = {}, {}
    for f in glob.glob(pattern):
        for l in open(f, encoding='utf-8'):
            p = l.strip().split(',')
            if p[0] == 'K':
                lo, hi = float(p[4]), float(p[5]); s = int(p[2])
                X.setdefault(s, {})[p[1]] = math.log(hp[s-1])+math.log(hi*.9 if lo == 0 else lo*1.1 if hi > 90 else math.sqrt(lo*hi))
            if p[0] == 'C' and '-nc' not in sys.argv: T.setdefault(int(p[2]), []).append(int(p[4]))
    runs.append((X, T, hp, 'slow' in base))
phi = lambda z: .5*(1+math.erf(z/math.sqrt(2)))
NODE = [(-1.65, .1), (-1.04, .15), (-.52, .2), (0, .1), (.52, .2), (1.04, .15), (1.65, .1)]
SS = N = 0; pairs = []
for X, *_ in runs:
    mean = {s: sum(v.values())/len(v) for s, v in X.items()}
    res = {s: {b: x-mean[s] for b, x in v.items()} for s, v in X.items() if s >= 6 and len(v) > 2}
    SS += sum(r*r for v in res.values() for r in v.values()); N += sum(len(v)-1 for v in res.values())
    pairs += [res[s][b]*res[s+d][b] for s in res for d in (1, 2) if s+d in res for b in res[s] if b in res[s+d]]
var = SS/max(1, N)
acc = max(0., min(var*.9, sum(pairs)/max(1, len(pairs))))
luck = math.sqrt(max(.004, var-acc))
print('계정 차이 %.3f · 운 %.3f (로그)' % (math.sqrt(acc), luck))
def tries(y):
    out = 0
    for z, w in NODE:
        alive = 1.; n = 0.
        for k in range(25):
            n += alive
            alive *= 1-phi((z*math.sqrt(acc)+math.log(1+.05*min(k, 5))+.015*max(0, k-1)-y)/luck)
        out += w*n
    return out
def ease(t):                                   # 도전 횟수에서 거꾸로 비율(로그)을 찾는다
    lo, hi = -1., 1.
    for _ in range(40):
        m = (lo+hi)/2
        if tries(m) < t: lo = m
        else: hi = m
    return (lo+hi)/2
data = load(J); S = data['STAGES']; new = []; total = 0
for s in range(1, 37):
    d = ratio(s); now = S[s-1]['hp']; got = []; seen = []
    for X, T, hp, slow in runs:
        if s in X: got.append((sum(X[s].values())/len(X[s]), len(X[s])))
        if s in T and s >= 9 and not slow:
            t = sum(T[s])/len(T[s]); seen.append('%.1f번(%d)' % (t, len(T[s])))
            if t > 1.15: got.append((math.log(hp[s-1])-ease(t), len(T[s])*.8))   # 한 번에 깬 기록만으로는 여유가 얼마인지 알 수 없다
    if s in INTRO: v = INTRO[s]; note = '입문'
    elif got:
        cap = math.exp(sum(a*n for a, n in got)/sum(n for a, n in got)); v = cap*d; t = tries(math.log(d)); total += t
        note = '한계 %6.2f [%s]  비율 %.2f  예상 도전 %.1f번  실제 %s' % (cap, ' '.join('%.1f(%d)' % (math.exp(a), n) for a, n in got), d, t, ' '.join(seen))
    else: v = now; note = '기록 없음'
    new.append(round(v, 2) if s > 2 else v)
    print('%2d  %-17s 원래 %6.2f  지금 %6.2f  → %6.2f   %s' % (s, S[s-1]['bosses'][0], S[s-1]['hp_first'], now, new[-1], note))
print('예상 도전 합계 %.0f번' % total)
if '-w' in sys.argv:
    text = open(J, encoding='utf-8', newline='').read(); at = text.index('"STAGES"')
    parts = re.split(r'("hp": *)([0-9.]+)', text[at:])
    assert len(parts) == 1+36*3, len(parts)
    for s in range(36): parts[2+3*s] = repr(new[s])
    open(J, 'w', encoding='utf-8', newline='').write(text[:at]+''.join(parts))
    print('고쳐 썼습니다:', J)
