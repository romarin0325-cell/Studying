"""생성한 배경 원본(work/gen/out)을 게임용 webp로 옮기고 content/textures.json에 등록한다.
사용: python tools/art/import_gen.py"""
import sys, os, json, shutil
sys.stdout.reconfigure(encoding="utf-8")
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "work", "py"))
from PIL import Image
GEN = os.path.join(ROOT, "work", "gen")
LIST = {
    "bd_grove": ("place-grove", None), "bd_tide": ("place-tide", None), "bd_court": ("place-court", None),
    "bd_spire": ("place-spire", None), "bd_keep": ("place-keep", None), "bd_sanctum": ("place-sanctum", None),
    "map_1": ("map-1", None), "map_2": ("map-2", None), "map_3": ("map-3", None), "map_4": ("map-4", None),
    "title_tall": ("title-tall", None), "title_wide": ("title-wide", None),
    "ev_draft2": ("mode-draft", None), "ev_moon": ("mode-moon", None), "ev_oath": ("mode-oath", None), "ev_twin": ("mode-twin", None),
    "hall_library": ("hall-library", None), "hall_relic": ("hall-relic", None),
    "bd_garden": ("place-garden", None),
    # 가로 창 전용 배경. 세로 그림을 잘라 늘리면 흐려진다.
    "lobby_wide": ("lobby-wide", None), "library_wide": ("library-wide", None), "green_wide": ("greenhouse-wide", None),
    "green_wide_night": ("greenhouse-wide-night", None), "green_wide_dawn": ("greenhouse-wide-dawn", None),
}
# 이펙트 소품. 이름: (긴 변 픽셀, 격자). 격자가 있으면 여백을 자르지 않는다.
FX = {
    "zeke_sword": 760, "luna_moon": 620, "jasmine_wings": 900, "queen_rose": 620, "cherry_slash": 860,
    "venom_lily": 640, "behemoth_claw": 620, "gold_dragon": 760, "time_clock": 700, "whale": 860,
    "doom_coin": 420, "doom_dagger": 560, "glass_slipper": 480, "ice_palace": 880, "tornado": 640,
    "explosion": 700, "dessert_tower": 640, "lemon_shield": 360, "fire_breath": 860,
    "ancient": 560, "snowball": 520, "moonrabbit": 480, "lens": 420, "sun": 560, "cloud": 480, "galaxy": 700,
    "nightmare": 640, "phoenix": 700, "music": 640, "gift": 420, "shroom": 460, "requiem": 640,
    "glass_shards": 640, "rewind_gear": 420,
    "gold_breath": 900, "gold_pool": 620, "dream_star": 560, "thunderbolt": 900, "sleigh": 620,
}
FX_SHEETS = {"hits_a": (3, 3, 960), "thorns": (3, 2, 960), "cuts": (2, 2, 900), "arcs": (1, 3, 900), "gift_small": (2, 2, 560)}
tex = os.path.join(ROOT, "game", "content", "textures.json")
book = json.load(open(tex, encoding="utf-8"))
for name, (key, size) in LIST.items():
    src = os.path.join(GEN, "out", name, name + ".png")
    if not os.path.exists(src):
        print("없음", name); continue
    if key in book and "--all" not in sys.argv: continue
    im = Image.open(src).convert("RGB")
    if size: im = im.resize(size, Image.LANCZOS)
    out = os.path.join(ROOT, "game", "art", "world", key + ".webp")
    im.save(out, quality=91, method=6)
    book[key] = {"file": "res://art/world/%s.webp" % key, "grid": [1, 1]}
    shutil.copy(os.path.join(GEN, name + ".txt"), os.path.join(ROOT, "tools", "art", "prompts", name + ".txt"))
    print(key, im.size, os.path.getsize(out) // 1024, "KB")
import numpy as np
def shrink(im, side):
    k = side / max(im.size)
    if k >= 1: return im
    # 알파를 곱한 채로 줄여야 테두리에 배경색이 번지지 않는다.
    a = np.asarray(im).astype("f4") / 255; a[..., :3] *= a[..., 3:]
    n = (max(1, round(im.width * k)), max(1, round(im.height * k)))
    ch = [np.asarray(Image.fromarray(a[..., i], "F").resize(n, Image.LANCZOS)) for i in range(4)]
    b = np.stack(ch, -1); al = np.clip(b[..., 3:], 0, 1); b[..., :3] = np.where(al > 1e-3, b[..., :3] / np.maximum(al, 1e-3), 0); b[..., 3:] = al
    return Image.fromarray((np.clip(b, 0, 1) * 255 + .5).astype("u1"), "RGBA")
for name in list(FX) + list(FX_SHEETS):
    src = os.path.join(GEN, "out", "fx_" + name, "fx_" + name + ".png")
    key = "fx-" + name
    if not os.path.exists(src):
        print("아직 없음", name); continue
    if key in book and "--all" not in sys.argv: continue
    im = Image.open(src).convert("RGBA")
    if name in FX:
        box = Image.fromarray(((np.asarray(im)[..., 3] > 12) * 255).astype("u1")).getbbox()
        im = shrink(im.crop((max(0, box[0] - 4), max(0, box[1] - 4), min(im.width, box[2] + 4), min(im.height, box[3] + 4))), FX[name])
        grid = [1, 1]
    else:
        c, r, side = FX_SHEETS[name]; im = shrink(im, side); grid = [c, r]
    out = os.path.join(ROOT, "game", "art", "vfx", key + ".webp")
    im.save(out, quality=92, method=6, exact=False)
    book[key] = {"file": "res://art/vfx/%s.webp" % key, "grid": grid}
    shutil.copy(os.path.join(GEN, "fx_" + name + ".txt"), os.path.join(ROOT, "tools", "art", "prompts", "fx_" + name + ".txt"))
    print(key, im.size, os.path.getsize(out) // 1024, "KB")
json.dump(book, open(tex, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=2)
