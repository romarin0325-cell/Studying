"""상반신 그림(game/art/bust)을 인연의 기억 원화에서 잘라 만든다.

원화(game/art/memory, 1024x1536)는 고치지 않는다. 얼굴 위치표(FACE)만 사람이 눈으로 적었고,
자르는 높이와 확대는 이 파일이 계산한다. 화면은 A.bust()로 이 그림의 필요한 부분만 다시 잘라 쓴다.

    python -X utf8 tools/art/make_bust.py                   # 그림과 content/busts.json 을 다시 쓴다
    python -X utf8 tools/art/make_bust.py --sheet out.jpg   # 얼굴 표시를 넣은 확인용 한 장

FACE 값은 원화 픽셀 기준 [얼굴 가운데 x, 두 눈의 y, 머리 높이(정수리~턱), (선택) 아래 끝 y].
전체 그림은 호감도 10 보상이라서 어깨와 가슴께 아래는 담지 않는다. 노출이 있는 옷은 어깨선에서 끊는다.
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "work" / "py"))
from PIL import Image, ImageDraw, ImageFilter  # noqa: E402

FACE = {
    "star_boy": [482, 350, 330, 750],
    "snow_rabbit": [524, 316, 330, 530],
    "silver_rabbit": [492, 515, 345, 820],
    "night_rabbit": [486, 372, 300],
    "siren": [474, 312, 275, 683],
    "mushroom_king": [520, 352, 300],
    "underdog": [606, 200, 290, 560],
    "joker": [540, 650, 560, 1080],
    "sunflower": [530, 292, 300, 660],
    "great_detective": [530, 282, 290],
    "guardian": [574, 540, 330, 884],
    "avalanche_maid": [546, 205, 255],
    "santa": [528, 440, 330],
    "red_dragon": [552, 205, 215, 412],
    "aurora": [484, 282, 240, 506],
    "toffee_apple": [650, 360, 440, 690],
    "antropy": [500, 490, 400, 830],
    "demon_king": [352, 556, 390],
    "storm_sage": [566, 340, 215],
    "flame_sage": [540, 210, 205, 478],
    "lightning_sage": [512, 238, 215],
    "time_magician": [456, 268, 260],
    "ancient_dragon": [562, 266, 220, 402],
    "phantom": [404, 700, 310],
    "cure_master": [514, 262, 280, 668],
    "ash": [504, 330, 290, 606],
    "miracle_larva": [506, 360, 375],
    "zeke": [520, 208, 205],
    "luna": [520, 232, 260, 462],
    "jasmine": [500, 240, 270, 600],
    "queen": [484, 280, 225],
    "rumi": [530, 332, 275, 556],
    "cherry_prince": [494, 210, 200],
    "venom": [590, 408, 240, 700],
    "behemoth": [540, 232, 225],
    "gold_dragon": [526, 460, 375, 704],
    "time_ruler": [526, 206, 240, 424],
    "galaxy_whale": [548, 440, 235],
    "doom": [518, 176, 185],
    "cinderella": [526, 306, 290, 642],
    "harmonious": [488, 218, 285, 540],
    "frost_witch": [512, 346, 235, 640],
}
# 보스 9종은 소유자의 일러스트 원본(이 저장소 밖, 읽기만 한다)에서 잘라 낸다.
# [파일 이름, 얼굴 가운데 x, 두 눈의 y, 머리 높이, 아래 끝 y]
ORIGINALS = ROOT.parent / "게임" / "일러스트"
BOSS = {
    "artificial_demon": ["인조 마신", 400, 420, 230, 720],
    "flora": ["꽃의 여신 플로라", 430, 385, 280, 640],
    "love_iris": ["사랑의 여신 아이리스", 400, 305, 160, 580],
    "curse_iris": ["저주의 여신 아이리스", 415, 305, 165, 580],
    "thor": ["뇌신 토르", 425, 215, 210, 560],
    "poseidon": ["해신 포세이돈", 420, 325, 180, 640],
    "ares": ["투신 아레스", 420, 210, 165, 580],
    "beelzebub": ["마신 벨제뷔트", 400, 300, 150, 640],
    "astea": ["창조신 아스테아", 435, 250, 180, 410],
}
W, H = 1024, 1536
ABOVE, BELOW = 1.45, 1.75   # 눈에서 위아래로 머리 몇 개를 남길지
CARD = (236, 224)            # 도감 카드 한 칸. 42명을 한 장에 모아 목록이 한 번에 뜬다
CARD_HEADS, CARD_AT = 1.62, (0.5, 0.52)
CARD_COLS = 8
FACE_PX = 330               # 머리가 이보다 작으면 이 크기까지 키워 저장한다
GROW = 1.6


def jobs():
    for key, row in FACE.items():
        cx, eye, head = row[:3]
        path = ROOT / "game" / "art" / "memory" / f"{key}.png"
        low = row[3] if len(row) > 3 else round(eye + head * BELOW)
        yield key, path, cx, eye, head, max(0, round(eye - head * ABOVE)), min(H, low)
    for key, (name, cx, eye, head, low) in BOSS.items():
        path = ORIGINALS / f"{name}.png"
        if path.exists():
            yield f"boss-{key}", path, cx, eye, head, max(0, round(eye - head * 2.2)), low
        else:
            print("원본이 없어 건너뜀:", path)


def card(cut, info):
    """A.bust()와 같은 셈으로 얼굴과 어깨만 담는다."""
    ratio = CARD[0] / CARD[1]
    h = min(cut.height, info["head"] * cut.height * CARD_HEADS)
    w = ratio * h
    if w > cut.width:
        h *= cut.width / w
        w = cut.width
    x = min(max(info["eye"][0] * cut.width - w * CARD_AT[0], 0), cut.width - w)
    y = min(max(info["eye"][1] * cut.height - h * CARD_AT[1], 0), cut.height - h)
    return cut.resize(CARD, Image.LANCZOS, box=(x, y, x + w, y + h))


def main():
    table = ROOT / "game" / "content" / "busts.json"
    out = json.loads(table.read_text(encoding="utf-8")) if table.exists() else {}
    folder = ROOT / "game" / "art" / "bust"
    folder.mkdir(exist_ok=True)
    sheet = "--sheet" in sys.argv
    marks = []
    cards = []
    for key, path, cx, eye, head, y0, y1 in jobs():
        src = Image.open(path).convert("RGB")
        cut = src.crop((0, y0, src.width, y1))
        k = min(GROW, max(1.0, FACE_PX / head))
        if k > 1.02:
            cut = cut.resize((round(cut.width * k), round(cut.height * k)), Image.LANCZOS)
            cut = cut.filter(ImageFilter.UnsharpMask(radius=1.6 * k, percent=46, threshold=2))
        h = y1 - y0
        out[key] = {"eye": [round(cx / src.width, 4), round((eye - y0) / h, 4)], "head": round(head / h, 4)}
        if sheet:
            marks.append((key, cut, out[key]))
        else:
            cut.save(folder / f"{key}.webp", quality=91, method=6)
            if not key.startswith("boss-"):
                cards.append((key, card(cut, out[key])))
    if sheet:
        cw = 420
        ch = 400
        cols = 9
        rows = (len(marks) + cols - 1) // cols
        page = Image.new("RGB", (cw * cols, (ch + 14) * rows), (24, 26, 34))
        pen = ImageDraw.Draw(page)
        for i, (key, cut, info) in enumerate(marks):
            px, py = i % cols * cw, i // cols * (ch + 14)
            s = min(cw / cut.width, ch / cut.height)
            w, h = round(cut.width * s), round(cut.height * s)
            page.paste(cut.resize((w, h), Image.LANCZOS), (px, py + 14))
            pen.text((px + 4, py + 1), f"{key} {cut.width}x{cut.height}", fill=(255, 255, 255))
            ex, ey = px + info["eye"][0] * w, py + 14 + info["eye"][1] * h
            pen.line((ex - 14, ey, ex + 14, ey), fill=(255, 40, 90), width=2)
            pen.line((ex, ey - 14, ex, ey + 14), fill=(255, 40, 90), width=2)
        page.save(sys.argv[sys.argv.index("--sheet") + 1], quality=86)
        return
    rows = (len(cards) + CARD_COLS - 1) // CARD_COLS
    step = (CARD[0] + 4, CARD[1] + 4)
    page = Image.new("RGB", (step[0] * CARD_COLS, step[1] * rows), (128, 140, 170))
    frames = {}
    for i, (key, tile) in enumerate(cards):
        at = (i % CARD_COLS * step[0] + 2, i // CARD_COLS * step[1] + 2)
        page.paste(tile.resize((CARD[0] + 4, CARD[1] + 4)), (at[0] - 2, at[1] - 2))
        page.paste(tile, at)
        frames[key] = [at[0], at[1], *CARD]
    page.save(folder / "cards.webp", quality=93, method=6)
    out["cards"] = {"file": "res://art/bust/cards.webp", "frames": frames}
    table.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    print(len(out) - 1, "busts,", len(cards), "cards")


main()
