"""생성한 불꽃 여덟 프레임(work/gen/out/fx_flames_b)을 밑선과 가운데를 맞춰 한 장으로 묶는다.
사용: python tools/art/import_flames.py  →  game/art/vfx/fx-flames.webp (4 x 2, 한 칸 200 x 136)"""
import sys, os, json, shutil
sys.stdout.reconfigure(encoding="utf-8")
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "work", "py"))
import numpy as np
from PIL import Image
W, H, PAD = 200, 136, 6
src = np.asarray(Image.open(os.path.join(ROOT, "work", "gen", "out", "fx_flames_b", "fx_flames_b.png")).convert("RGBA")).astype("f4") / 255
src[..., :3] *= src[..., 3:]
h, w = src.shape[0] // 2, src.shape[1] // 4
cells = []
for i in range(8):
    part = src[(i // 4) * h:(i // 4 + 1) * h, (i % 4) * w:(i % 4 + 1) * w]
    on = part[..., 3] > .05
    ys = np.where(on.any(1))[0]; xs = np.where(on.any(0))[0]
    cells.append(part[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1])
k = min((W - PAD * 2) / max(c.shape[1] for c in cells), (H - PAD * 2) / max(c.shape[0] for c in cells))
frames = []
for c in cells:
    n = (round(c.shape[1] * k), round(c.shape[0] * k))
    small = np.stack([np.asarray(Image.fromarray(c[..., j].copy(), "F").resize(n, Image.LANCZOS)) for j in range(4)], -1)
    f = np.zeros((H, W, 4), "f4"); x = (W - n[0]) // 2; y = H - PAD - n[1]
    f[y:y + n[1], x:x + n[0]] = np.clip(small, 0, 1)
    frames.append(f)
# 이웃한 프레임끼리 가장 닮도록 순서와 좌우 뒤집기를 고른다. 넘어갈 때 덜 튄다.
both = [[f, f[:, ::-1]] for f in frames]
small_ = [[g[::4, ::4].ravel() for g in pair] for pair in both]
gap = np.zeros((8, 2, 8, 2))
for i in range(8):
    for u in range(2):
        for j in range(8):
            for v in range(2): gap[i, u, j, v] = np.abs(small_[i][u] - small_[j][v]).mean()
best = {(1, 0, 0): (0., [(0, 0)])}
for _ in range(7):
    step = {}
    for (mask, i, u), (cost, path) in best.items():
        for j in range(8):
            if mask >> j & 1: continue
            for v in range(2):
                key = (mask | 1 << j, j, v); new = cost + gap[i, u, j, v]
                if key not in step or new < step[key][0]: step[key] = (new, path + [(j, v)])
    best = step
cost, path = min(((c + gap[i, u, 0, 0], q) for (m, i, u), (c, q) in best.items()), key=lambda r: r[0])
print("순서", path, "차이", round(cost / 8, 4), "처음 순서", round(sum(gap[i, 0, (i + 1) % 8, 0] for i in range(8)) / 8, 4))
sheet = np.zeros((H * 2, W * 4, 4), "f4")
for i, (j, v) in enumerate(path):
    sheet[(i // 4) * H:(i // 4 + 1) * H, (i % 4) * W:(i % 4 + 1) * W] = both[j][v]
a = sheet[..., 3:]
sheet[..., :3] = np.where(a > 1e-3, sheet[..., :3] / np.maximum(a, 1e-3), 0)
out = os.path.join(ROOT, "game", "art", "vfx", "fx-flames.webp")
Image.fromarray((np.clip(sheet, 0, 1) * 255 + .5).astype("u1"), "RGBA").save(out, quality=94, method=6, exact=False)
tex = os.path.join(ROOT, "game", "content", "textures.json")
book = json.load(open(tex, encoding="utf-8"))
book["fx-flames"] = {"file": "res://art/vfx/fx-flames.webp", "grid": [4, 2]}
json.dump(book, open(tex, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=2)
shutil.copy(os.path.join(ROOT, "work", "gen", "fx_flames_b.txt"), os.path.join(ROOT, "tools", "art", "prompts", "fx_flames.txt"))
print(out, os.path.getsize(out) // 1024, "KB")
