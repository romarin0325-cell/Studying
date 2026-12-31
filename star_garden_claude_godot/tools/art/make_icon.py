"""앱 아이콘, 안드로이드 적응형 아이콘, 시작 그림을 만든다.

루미의 상반신 그림(game/art/bust/rumi.webp)은 배경이 한 가지 남색이라 배경만 하늘색으로 바꾼다.
인물의 픽셀은 고치지 않는다. 결과는 game/art/studio 아래 같은 이름으로 덮어쓴다.

    python -X utf8 tools/art/make_icon.py            # 파일을 다시 쓴다
    python -X utf8 tools/art/make_icon.py out.jpg    # 확인용 한 장만 만든다
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "work" / "py"))
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402
from scipy import ndimage as nd  # noqa: E402

SRC = ROOT / "game" / "art" / "bust" / "rumi.webp"
LOGO = ROOT / "game" / "art" / "brand" / "logo.webp"
OUT = ROOT / "game" / "art" / "studio"
NAVY = (0x24, 0x40, 0x7F)
AQUA = (0x53, 0xDC, 0xEE)
LEMON = (0xFF, 0xE0, 0x35)
WHITE = (255, 255, 255)


def cut_out():
    """남색 배경을 걷어 낸 루미. 배경색을 알고 있으므로 가장자리의 섞인 색도 되돌린다."""
    rgb = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32)
    back = np.array([19.5, 48.7, 110.0], np.float32)
    d = np.abs(rgb - back).max(2)
    near = d < 13
    # 원화 위쪽의 별빛 번짐과 리본 옆 작은 반짝임도 배경으로 본다. 모자 꼭대기는 y=168이다.
    near[:163] = True
    near[163:260] |= d[163:260] < 24
    near[326:352, 803:842] |= d[326:352, 803:842] < 70
    label, n = nd.label(near)
    size = nd.sum(near, label, range(1, n + 1))
    sky = np.isin(label, 1 + np.flatnonzero(size > 260))
    # 배경에서 3픽셀 안쪽은 섞인 색이다. 더 안쪽의 온전한 색을 기준으로 섞인 비율을 구한다.
    solid = nd.distance_transform_edt(~sky) > 3.2
    idx = nd.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    pure = rgb[idx[0], idx[1]]
    span = pure - back
    a = ((rgb - back) * span).sum(2) / np.maximum(1.0, (span * span).sum(2))
    a = np.clip(a, 0, 1)
    a[solid] = 1
    a[sky] = 0
    # 인물에서 떨어진 점은 버린다.
    part, n = nd.label(a > 0.12)
    mass = nd.sum(a > 0.12, part, range(1, n + 1))
    a[~np.isin(part, 1 + np.flatnonzero(mass > 900)) & (a > 0)] *= 0
    color = np.where(a[..., None] > 0.03, back + (rgb - back) / np.maximum(a, 0.03)[..., None], pure)
    edge = ~solid & (a > 0)
    color[edge] = 0.35 * np.clip(color[edge], 0, 255) + 0.65 * pure[edge]
    out = np.dstack([np.clip(color, 0, 255), a * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def sky(n, stripes=True):
    """위 왼쪽이 밝은 하늘색 바탕에 같은 각도의 옅은 빗줄."""
    y, x = np.mgrid[0:n, 0:n] / (n - 1)
    t = np.clip(0.30 * x + 0.78 * y, 0, 1)[..., None]
    top, low = np.array([112, 224, 250.0]), np.array([38, 122, 226.0])
    im = Image.fromarray((top * (1 - t) + low * t).astype(np.uint8), "RGB").convert("RGBA")
    if stripes:
        veil = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        d = ImageDraw.Draw(veil)
        lean = n * 0.22
        for at, w, a in [(0.02, 0.10, 58), (0.17, 0.025, 58), (0.70, 0.17, 40), (0.915, 0.03, 40)]:
            d.polygon([(at * n + lean, 0), ((at + w) * n + lean, 0), ((at + w) * n, n), (at * n, n)], fill=(255, 255, 255, a))
        im.alpha_composite(veil)
    return im


def star(d, c, r, fill, turn=0.0, waist=0.36):
    pts = []
    for i in range(8):
        a = np.pi / 4 * i - np.pi / 2 + turn
        k = r if i % 2 == 0 else r * waist
        pts.append((c[0] + np.cos(a) * k, c[1] + np.sin(a) * k))
    d.polygon(pts, fill=fill)


def sticker_star(n, c, r):
    """로고에 있는 노란 별. 흰 테와 남색 테를 두른 스티커."""
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    m = Image.new("L", (n, n), 0)
    star(ImageDraw.Draw(m), c, r, 255, 0.18)
    core = np.asarray(m) > 127
    dist = nd.distance_transform_edt(~core)
    k = r / 100.0
    lay = np.zeros((n, n, 4), np.float32)
    for reach, col in [(27 * k, NAVY), (18 * k, WHITE)]:
        a = np.clip(reach - dist + 0.5, 0, 1)[..., None]
        lay = lay * (1 - a) + np.array([*col, 255.0]) * a
    a = np.clip(0.5 - dist + nd.distance_transform_edt(core), 0, 1)[..., None]
    lay = lay * (1 - a) + np.array([*LEMON, 255.0]) * a
    return Image.alpha_composite(im, Image.fromarray(lay.astype(np.uint8), "RGBA"))


def compose(n, who, eyes, width, center, mark=True):
    """who의 두 눈 사이(eyes)를 center에, 얼굴 너비 기준 확대 width로 놓는다."""
    big = n * 4
    im = sky(big)
    k = width * big
    fig = who.resize((round(who.width * k), round(who.height * k)), Image.LANCZOS)
    at = (round(center[0] * big - eyes[0] * k), round(center[1] * big - eyes[1] * k))
    if mark:
        im.alpha_composite(sticker_star(big, (big * 0.845, big * 0.165), big * 0.115))
    im.alpha_composite(fig, (max(0, at[0]), max(0, at[1])), (max(0, -at[0]), max(0, -at[1])))
    return im.resize((n, n), Image.LANCZOS)


def rounded(im, r):
    n = im.width
    m = Image.new("L", (n * 4, n * 4), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, n * 4 - 1, n * 4 - 1), r * n * 4, fill=255)
    im = im.copy()
    im.putalpha(m.resize((n, n), Image.LANCZOS))
    return im


def mono(n):
    """안드로이드 단색 아이콘: 로고의 별과 궤도."""
    b = n * 4
    im = Image.new("L", (b, b), 0)
    ring = Image.new("L", (b, b), 0)
    d = ImageDraw.Draw(ring)
    c = b / 2
    d.ellipse((c - b * 0.265, c - b * 0.105, c + b * 0.265, c + b * 0.105), outline=255, width=round(b * 0.026))
    ring = ring.rotate(20, center=(c, c), resample=Image.BICUBIC)
    im.paste(255, mask=ring)
    gap = Image.new("L", (b, b), 0)
    star(ImageDraw.Draw(gap), (c, c), b * 0.215, 255, 0.18, 0.44)
    im.paste(0, mask=gap)
    star(ImageDraw.Draw(im), (c, c), b * 0.165, 255, 0.18, 0.40)
    a = im.resize((n, n), Image.LANCZOS)
    out = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    out.putalpha(a)
    return out


def main():
    who = cut_out()
    eyes = (642, 391)
    # 얼굴(두 눈 바깥 끝 사이 145픽셀)이 작은 크기에서도 보이게, 32픽셀 이하는 더 크게 자른다.
    full = lambda n: compose(n, who, eyes, 1 / 455, (0.47, 0.615))
    near = lambda n: compose(n, who, eyes, 1 / 300, (0.49, 0.56), False)
    win = {n: rounded(near(n) if n <= 32 else full(n), 0.205) for n in (16, 24, 32, 48, 64, 128, 256)}
    phone = rounded(full(192), 0.21)
    # 적응형: 432 가운데 264만 항상 보인다. 얼굴을 그 안에 두고 옷자락은 밖으로 흘린다.
    back = sky(432)
    n = 432 * 4
    fore = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    k = n / 640
    fig = who.resize((round(who.width * k), round(who.height * k)), Image.LANCZOS)
    at = (round(n * 0.49 - eyes[0] * k), round(n * 0.535 - eyes[1] * k))
    fore.alpha_composite(fig, (max(0, at[0]), max(0, at[1])), (max(0, -at[0]), max(0, -at[1])))
    fore = fore.resize((432, 432), Image.LANCZOS)
    logo = Image.open(LOGO).convert("RGBA")
    logo = logo.resize((560, round(560 * logo.height / logo.width)), Image.LANCZOS)
    if len(sys.argv) > 1:
        S = Image.new("RGB", (1500, 760), (150, 150, 158))
        ImageDraw.Draw(S).rectangle((0, 380, 1500, 760), fill=(32, 32, 38))
        for row in (0, 380):
            x = 16
            for s in (256, 128, 64, 48, 32, 24, 16):
                S.paste(win[s], (x, row + 20), win[s])
                x += s + 16
            S.paste(phone, (x, row + 20), phone)
            x += 210
            whole = back.copy()
            whole.alpha_composite(fore)
            m = Image.new("L", (432, 432), 0)
            ImageDraw.Draw(m).ellipse((72, 72, 360, 360), fill=255)
            S.paste(whole.convert("RGB"), (x - 60, row - 40), m)
            x += 310
            q = mono(432).crop((72, 72, 360, 360))
            S.paste(q, (x, row + 20), q)
        S.paste(Image.new("RGB", (640, 90), NAVY), (16, 290))
        S.save(sys.argv[1], quality=92)
        return
    win[256].save(OUT / "garden.png")
    win[256].save(OUT / "garden.ico", format="ICO", sizes=[(s, s) for s in win], append_images=[win[s] for s in win if s != 256])
    phone.save(OUT / "phone.png")
    back.save(OUT / "background.png")
    fore.save(OUT / "foreground.png")
    mono(432).save(OUT / "silhouette.png")
    logo.save(OUT / "loading.png")
    print("아이콘 7개를 다시 썼다")


main()
