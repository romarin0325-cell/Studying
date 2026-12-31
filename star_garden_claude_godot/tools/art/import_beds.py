"""온실 화분 그림(work/gen/out/bed_*)을 잘라 4x3 시트 두 장으로 묶는다.

원작 시트(greenhouse-beds*.webp)는 한 칸이 192픽셀이고 어두운 배경과 테두리가 함께 그려져 있어
낮 화면에서 화분 둘레가 검게 남았다. 같은 디자인을 투명 배경으로 다시 그린 것이 이 시트다.
한 장에 화분 셋(가로 줄), 성장 단계 넷(세로 칸). 화분 바닥은 모든 칸에서 같은 높이에 놓는다.

    python -X utf8 tools/art/import_beds.py
"""
import json
import pathlib
import shutil
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "work" / "py"))
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402
from scipy import ndimage as nd  # noqa: E402

GEN = ROOT / "work" / "gen"
CELL = 480
BASE = 0.962      # 화분 바닥의 높이(칸 높이 기준)
# 줄 순서는 content/garden.json 의 BED_UI.row 와 같다. 값은 [화분 너비, 4단계의 최대 높이](칸 기준).
SHEETS = {
    "garden-beds": [("bed_rose", 0.50, 0.945), ("bed_spring", 0.86, 0.945), ("bed_seed", 0.54, 0.945)],
    "garden-beds-dawn": [("bed_crit", 0.56, 0.945), ("bed_flame", 0.70, 0.945), ("bed_bell", 0.78, 0.945)],
}


def cells(name):
    """네 칸으로 나누고, 칸마다 가장 큰 덩어리와 그에 붙은 조각만 남긴다."""
    im = np.asarray(Image.open(GEN / "out" / name / (name + ".png")).convert("RGBA")).astype(np.float32)
    h, w = im.shape[:2]
    a = im[..., 3]
    a[a < 14] = 0
    lab, n = nd.label(a > 0)
    mass = nd.sum(a > 0, lab, range(1, n + 1))
    mid = nd.center_of_mass(a > 0, lab, range(1, n + 1))
    out = []
    for i in range(4):
        keep = [k + 1 for k in range(n) if mass[k] > 60 and int(mid[k][1] > w / 2) == i % 2 and int(mid[k][0] > h / 2) == i // 2]
        m = np.isin(lab, keep)
        c = im.copy()
        c[~m] = 0
        ys, xs = np.nonzero(m)
        out.append(c[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    return out


def pot_width(c):
    """아래쪽 4분의 1에서 가장 넓은 곳을 화분의 너비로 본다."""
    h = c.shape[0]
    low = c[int(h * 0.55):, :, 3] > 60
    span = [(np.flatnonzero(r)[0], np.flatnonzero(r)[-1]) for r in low if r.any()]
    a, b = max(span, key=lambda s: s[1] - s[0])
    return b - a + 1, (a + b) / 2


def scaled(c, k):
    a = c / 255.0
    a[..., :3] *= a[..., 3:]
    n = (max(1, round(c.shape[1] * k)), max(1, round(c.shape[0] * k)))
    b = np.stack([np.asarray(Image.fromarray(a[..., i], "F").resize(n, Image.LANCZOS)) for i in range(4)], -1)
    al = np.clip(b[..., 3:], 0, 1)
    b[..., :3] = np.where(al > 1e-3, b[..., :3] / np.maximum(al, 1e-3), 0)
    b[..., 3:] = al
    return Image.fromarray((np.clip(b, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


book_path = ROOT / "game" / "content" / "textures.json"
book = json.loads(book_path.read_text(encoding="utf-8"))
for sheet, rows in SHEETS.items():
    page = Image.new("RGBA", (CELL * 4, CELL * 3), (0, 0, 0, 0))
    for r, (name, wide, tall) in enumerate(rows):
        parts = cells(name)
        first = min(pot_width(c)[0] for c in parts[:2])
        k = min(wide * CELL / first, tall * CELL / max(c.shape[0] for c in parts))
        for i, c in enumerate(parts):
            pw, cx = pot_width(c)
            im = scaled(c.copy(), k)
            x = round(CELL * (i + 0.5) - cx * k)
            y = round(CELL * (r + BASE)) - im.height
            x = min(max(x, CELL * i + 6), CELL * (i + 1) - 6 - im.width)
            page.alpha_composite(im, (x, max(CELL * r + 4, y)))
        print(sheet, name, "배율 %.2f" % k, [c.shape[1::-1] for c in parts])
        shutil.copy(GEN / (name + ".txt"), ROOT / "tools" / "art" / "prompts" / (name + ".txt"))
    out = ROOT / "game" / "art" / "world" / (sheet + ".webp")
    page.save(out, quality=93, method=6, exact=False)
    book[sheet] = {"file": "res://art/world/%s.webp" % sheet, "grid": [4, 3]}
    print(out.name, page.size, out.stat().st_size // 1024, "KB")
book_path.write_text(json.dumps(book, ensure_ascii=False, indent=2), encoding="utf-8", newline="\n")
