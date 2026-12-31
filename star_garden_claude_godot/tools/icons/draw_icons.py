"""별빛 정원 아이콘 세트. 한 파일에서 전부 그려 두께와 각도를 맞춘다.

세 종류로 나눈다.
  mono  흰색 단색. 버튼 글자와 같은 색으로 물들인다.
  duo   빨강=본체, 초록=강조, 파랑=빈틈. duo.gdshader가 화면 색으로 바꾼다.
  item  재화와 선물. 색을 가진 납작한 그림.

사용: python tools/icons/draw_icons.py game/art/ui
"""
import math, os, sys

OUT = sys.argv[1]
S = 128


def svg(body, view=100, w=S, h=S, extra=""):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {view} {view}" '
            f'fill="none" stroke-linecap="round" stroke-linejoin="round">{extra}{body}</svg>')


def save(name, body, **kw):
    with open(os.path.join(OUT, name + ".svg"), "w", encoding="utf-8", newline="\n") as f:
        f.write(svg(body, **kw))


def star4(cx, cy, r, waist=.30, turn=0.):
    """네 갈래 별. 허리를 곡선으로 조여 꽃잎처럼 보이게 한다."""
    pts = []
    for i in range(4):
        a = math.radians(turn + i * 90 - 90)
        b = math.radians(turn + i * 90 - 45)
        pts.append(((cx + math.cos(a) * r, cy + math.sin(a) * r), (cx + math.cos(b) * r * waist, cy + math.sin(b) * r * waist)))
    d = f"M{pts[0][0][0]:.2f} {pts[0][0][1]:.2f}"
    for i in range(4):
        c = pts[i][1]
        n = pts[(i + 1) % 4][0]
        d += f"Q{c[0]:.2f} {c[1]:.2f} {n[0]:.2f} {n[1]:.2f}"
    return d + "Z"


def star5(cx, cy, r, inner=.47, turn=0.):
    p = []
    for i in range(10):
        a = math.radians(turn - 90 + i * 36)
        q = r if i % 2 == 0 else r * inner
        p.append(f"{cx + math.cos(a) * q:.2f} {cy + math.sin(a) * q:.2f}")
    return "M" + "L".join(p) + "Z"


def poly(*pts):
    return "M" + "L".join(f"{x} {y}" for x, y in pts) + "Z"


# ---------------------------------------------------------------- mono
W = 9.5


def m(name, *parts):
    save(name, "".join(parts))


def st(d, w=W):
    return f'<path d="{d}" stroke="#fff" stroke-width="{w}"/>'


def fi(d):
    return f'<path d="{d}" fill="#fff" fill-rule="evenodd"/>'


m("plus", st("M50 20V80M20 50H80", 11))
m("minus", st("M20 50H80", 11))
m("close", st("M25 25L75 75M75 25L25 75", 10.5))
m("check", st("M18 53L41 75L83 28", 12))
m("next", st("M38 20L66 50L38 80", 11.5))
m("prev", st("M62 20L34 50L62 80", 11.5))
m("arrow", st("M16 50H80M56 24L82 50L56 76", 10.5))
m("back", st("M84 50H22M45 25L19 50L45 75", 11))
m("up", st("M50 84V22M24 45L50 18L76 45", 10.5))
m("upgrade", st("M22 52L50 24L78 52M22 80L50 52L78 80", 10.5))
m("play", fi("M30 17Q25 14 25 21V79Q25 86 31 83L80 54Q86 50 80 46Z"))
m("skip", fi("M20 19Q15 16 15 22V78Q15 84 20 81L62 54Q67 50 62 46ZM70 17H84V83H70Z"))
m("fast", fi("M12 21Q12 15 17 18L47 46Q51 50 47 54L17 82Q12 85 12 79ZM50 21Q50 15 55 18L87 46Q91 50 87 54L55 82Q50 85 50 79Z"))
m("pause", fi("M25 20Q25 16 29 16H39Q43 16 43 20V80Q43 84 39 84H29Q25 84 25 80ZM57 20Q57 16 61 16H71Q75 16 75 20V80Q75 84 71 84H61Q57 84 57 80Z"))
m("more", fi("M22 41A9 9 0 1 1 22 59A9 9 0 1 1 22 41ZM50 41A9 9 0 1 1 50 59A9 9 0 1 1 50 41ZM78 41A9 9 0 1 1 78 59A9 9 0 1 1 78 41Z"))
m("lock", fi("M27 44V34C27 6 73 6 73 34V44H76Q84 44 84 52V82Q84 90 76 90H24Q16 90 16 82V52Q16 44 24 44ZM39 44H61V34C61 21 39 21 39 34ZM50 57A7.5 7.5 0 0 0 46 71V79H54V71A7.5 7.5 0 0 0 50 57Z"))
m("info", fi("M50 8A42 42 0 1 1 50 92A42 42 0 1 1 50 8ZM50 23A7 7 0 1 0 50 37A7 7 0 1 0 50 23ZM43 45V76H57V45Z"))
m("help", fi("M50 8A42 42 0 1 1 50 92A42 42 0 1 1 50 8ZM32 41H44C44 32 57 32 57 41C57 48 44 48 44 61H56C56 54 69 53 69 40C69 18 32 18 32 41ZM50 66A6.5 6.5 0 1 0 50 79A6.5 6.5 0 1 0 50 66Z"))
m("time", st("M50 13A37 37 0 1 1 50 87A37 37 0 1 1 50 13Z", 9.5), st("M50 30V52L65 62", 9.5))
m("history", st("M23 31A36 36 0 1 1 15 57", 9.5), st("M18 14V34H38", 9.5), st("M50 33V53L64 61", 9.5))
# 챕터 규칙
m("rule-shower", fi(star5(36, 66, 27, .50, -14)), st("M61 45L87 19M56 27L70 13M74 60L88 46", 8.5))
m("rule-moonlit", fi("M20 10H80Q90 10 90 20V80Q90 90 80 90H20Q10 90 10 80V20Q10 10 20 10ZM22 19Q19 19 19 22V78Q19 81 22 81H78Q81 81 81 78V22Q81 19 78 19Z"), fi("M57 27A25 25 0 1 0 74 60A21 21 0 0 1 57 27Z"))
m("rule-mist", st("M12 30C22 20 32 20 42 30S62 40 72 30S84 23 88 26M12 52C22 42 32 42 42 52S62 62 72 52S84 45 88 48M12 74C22 64 32 64 42 74S62 84 72 74S84 67 88 70", 9))
m("rule-march", st("M10 24L26 40L10 56M28 24L44 40L28 56", 9), st("M56 44L72 60L56 76M74 44L90 60L74 76", 9))
m("list", fi("M12 19H26V33H12ZM12 43H26V57H12ZM12 67H26V81H12ZM36 21H88V31H36ZM36 45H88V55H36ZM36 69H88V79H36Z"))
m("edit", fi("M66 12Q70 8 75 12L87 24Q91 29 87 33L78 42L57 21ZM51 27L72 48L36 84L13 87L16 63Z"))
m("eye", fi("M50 20C74 20 90 38 96 50C90 62 74 80 50 80C26 80 10 62 4 50C10 38 26 20 50 20ZM50 32A18 18 0 1 0 50 68A18 18 0 1 0 50 32ZM50 41A9 9 0 1 1 50 59A9 9 0 1 1 50 41Z"))
m("target", st("M50 20A30 30 0 1 1 50 80A30 30 0 1 1 50 20Z", 9), st("M50 8V28M50 72V92M8 50H28M72 50H92", 9), fi("M50 43A7 7 0 1 1 50 57A7 7 0 1 1 50 43Z"))
m("filter", fi("M12 16H88Q94 16 90 22L61 55V83L39 91V55L10 22Q6 16 12 16Z"))
m("sort", st("M31 18V80M14 62L31 82L48 62M69 82V20M52 38L69 18L86 38", 10))
m("swap", st("M14 34H82M62 14L84 34L62 54", 10), st("M86 68H18M38 48L16 68L38 88", 10))
m("reload", st("M81 40A34 34 0 1 0 84 58", 10), st("M84 16V41H59", 10))
m("reset", st("M28 82H60A22 22 0 0 0 60 34H18M36 14L16 34L36 54", 10))
m("save", st("M50 14V62M29 43L50 65L71 43M16 66V84H84V66", 10))
m("open", st("M50 66V18M29 38L50 16L71 38M16 66V84H84V66", 10))
m("down", st("M50 16V78M24 55L50 82L76 55", 10.5))
m("copy", st("M36 36H86V88H36Z", 9.5), st("M66 22V12H14V66H22", 9.5))
m("link", st("M43 60L62 40M35 48L22 61A15 15 0 0 0 43 82L55 70M65 52L78 39A15 15 0 0 0 57 18L45 30", 10))
m("image", fi("M14 14H86Q92 14 92 20V80Q92 86 86 86H14Q8 86 8 80V20Q8 14 14 14ZM19 25V66L38 44L54 62L64 52L81 69V25ZM66 31A7 7 0 1 1 66 45A7 7 0 1 1 66 31Z"))
m("leave", st("M54 15H20V85H54", 10), st("M42 50H88M68 28L90 50L68 72", 10))
m("full", st("M14 36V14H36M64 14H86V36M86 64V86H64M36 86H14V64", 10))
m("shrink", st("M36 12V36H12M88 36H64V12M64 88V64H88M12 64H36V88", 10))
m("sound", fi("M10 37H27L50 17V83L27 63H10Z"), st("M64 36A19 19 0 0 1 64 64M75 22A38 38 0 0 1 75 78", 9))
m("mute", fi("M10 37H27L50 17V83L27 63H10Z"), st("M64 38L88 62M88 38L64 62", 9.5))
m("star", fi(star5(50, 53, 45)))
m("spark", fi(star4(50, 50, 47, .27)))
# 별빛(필살기 자원). 성급의 다섯 갈래 별과 헷갈리지 않게 세로로 긴 빛줄기 모양을 쓴다.
m("ray", fi("M50 1Q55.5 30 63 38.5Q71 46 89 50Q71 54 63 61.5Q55.5 70 50 99Q44.5 70 37 61.5Q29 54 11 50Q29 46 37 38.5Q44.5 30 50 1Z"))
m("love", fi("M50 86C22 65 9 50 9 33C9 19 20 11 31 11C40 11 47 16 50 23C53 16 60 11 69 11C80 11 91 19 91 33C91 50 78 65 50 86Z"))
m("auto", st("M22 62A31 31 0 0 1 72 27", 10), st("M78 38A31 31 0 0 1 28 73", 10), fi("M62 12L88 20L74 44ZM38 88L12 80L26 56ZM42 36Q42 32 46 34L65 47Q68 50 65 53L46 66Q42 68 42 64Z"))
m("settings", fi("M42 6H58L61 19Q66 21 70 24L82 19L93 33L85 43Q86 50 85 57L93 67L82 81L70 76Q66 79 61 81L58 94H42L39 81Q34 79 30 76L18 81L7 67L15 57Q14 50 15 43L7 33L18 19L30 24Q34 21 39 19ZM50 35A15 15 0 1 0 50 65A15 15 0 1 0 50 35Z"))
m("people", fi("M36 14A17 17 0 1 1 36 48A17 17 0 1 1 36 14ZM6 86C6 64 17 54 36 54C55 54 66 64 66 86ZM60 47C67 43 70 36 69 28C68 22 65 18 61 15C74 12 84 20 84 31C84 41 77 48 68 48ZM74 86C74 72 71 62 64 55C83 53 95 64 95 86Z"))
m("gift", fi("M10 32H46V48H10ZM54 32H90V48H54ZM14 55H46V88H20Q14 88 14 82ZM54 55H86V82Q86 88 80 88H54Z"), st("M50 30C38 6 22 12 26 24C28 30 40 30 50 30C60 30 72 30 74 24C78 12 62 6 50 30Z", 8))
m("bookmark", fi("M24 10H76Q80 10 80 14V90L50 70L20 90V14Q20 10 24 10Z"))


# ---------------------------------------------------------------- duo
R, G, B = "#ff0000", "#00ff00", "#0000ff"


def d(name, *parts):
    save("duo-" + name, "".join(parts))


def f(c, path, rule="evenodd"):
    return f'<path d="{path}" fill="{c}" fill-rule="{rule}"/>'


def s(c, path, w=7):
    return f'<path d="{path}" stroke="{c}" stroke-width="{w}"/>'


d("home", f(R, "M50 8L93 45Q97 49 92 52H86V86Q86 91 81 91H19Q14 91 14 86V52H8Q3 49 7 45Z"), f(B, "M39 91V67Q39 56 50 56Q61 56 61 67V91Z"), f(G, star4(50, 38, 13, .32)))
d("collection", f(G, "M69 17A15 15 0 1 1 69 47A15 15 0 1 1 69 17ZM44 86C44 63 53 53 69 53C85 53 95 63 95 86Z"), f(B, "M37 10A21 21 0 1 1 37 52A21 21 0 1 1 37 10ZM2 92C2 65 14 54 37 54C60 54 71 65 71 92Z"), f(R, "M37 15A16 16 0 1 1 37 47A16 16 0 1 1 37 15ZM8 86C8 67 17 58 37 58C56 58 65 67 65 86Z"))
d("adventure", f(G, "M22 6H30V94H22Z"), f(R, "M33 12H84Q90 12 86 18L74 36L86 54Q90 60 84 60H33Z"), f(B, star4(55, 36, 16, .30)), f(R, "M12 86H40V94H12Z"))
d("summon", f(R, star4(46, 54, 44, .30)), f(B, star4(46, 54, 17, .34)), f(G, star4(80, 21, 19, .30)))
d("garden", f(G, "M48 48C46 24 28 14 9 15C8 36 22 50 48 50Z"), f(G, "M52 38C54 18 70 8 91 9C92 28 78 42 52 42Z"), s(R, "M50 66V40", 8), f(R, "M18 60H82L74 88Q72 93 67 93H33Q28 93 26 88Z"), f(B, "M23 70H77L75.500 77H24.500Z"))
d("library", f(R, "M6 20C22 12 38 14 47 22V88C38 80 22 78 6 85Z"), f(R, "M94 20C78 12 62 14 53 22V88C62 80 78 78 94 85Z"), f(B, "M15 32C24 28 32 29 39 33V40C32 36 24 35 15 39ZM15 49C24 45 32 46 39 50V57C32 53 24 52 15 56Z"), f(G, "M64 13H82V52L73 44L64 52Z"))
d("daily", f(R, "M20 12H80Q86 12 86 18V86Q86 92 80 92H20Q14 92 14 86V18Q14 12 20 12Z"), f(G, "M34 5H66Q70 5 70 9V20Q70 24 66 24H34Q30 24 30 20V9Q30 5 34 5Z"), s(B, "M27 43L33 49L44 37M27 68L33 74L44 62", 6.5), f(B, "M54 40H76V47H54ZM54 65H76V72H54Z"))
d("sprout", f(G, "M48 46C44 20 28 11 10 13C10 36 22 48 48 50Z"), f(G, "M52 54C56 32 72 22 90 24C90 46 78 56 52 58Z"), s(R, "M50 90V46", 8), f(R, "M18 84H82V93H18Z"))
d("idle", f(R, "M34 8H66V18H62V31C80 37 90 50 90 65C90 82 76 93 50 93C24 93 10 82 10 65C10 50 20 37 38 31V18H34Z"), f(B, "M20 60C30 54 40 66 52 60C62 55 72 55 80 60C82 76 72 85 50 85C28 85 18 76 20 60Z"), f(G, star4(50, 67, 18, .32)))
d("map", f(R, "M8 22L35 10V78L8 90ZM65 22L92 10V78L65 90Z"), f(G, "M38 10L62 22V90L38 78Z"), s(B, "M20 62L30 50M72 50L82 38", 6))
d("letter", f(R, "M8 22Q8 18 12 18H88Q92 18 92 22V78Q92 82 88 82H12Q8 82 8 78Z"), s(B, "M14 27L50 56L86 27", 7), f(G, "M50 52C42 46 39 42 39 37C39 32 43 30 46 30C48 30 50 31 50 33C50 31 52 30 54 30C57 30 61 32 61 37C61 42 58 46 50 52Z"))
d("ticket", f(R, "M10 24H90V42A9 9 0 0 0 90 60V78H10V60A9 9 0 0 0 10 42Z"), f(B, "M65 30H70V38H65ZM65 44H70V52H65ZM65 58H70V66H65Z"), f(G, star4(38, 51, 18, .32)))
d("relic", f(R, "M50 5L88 27V73L50 95L12 73V27Z"), f(B, "M50 17L78 33V67L50 83L22 67V33Z"), f(G, "M50 25L68 50L50 75L32 50Z"), f(R, "M50 25L58 50L50 75L42 50Z"))
d("award", f(R, "M24 10H76V44C76 62 66 70 50 70C34 70 24 62 24 44Z"), s(R, "M24 18H9C8 38 16 46 28 48M76 18H91C92 38 84 46 72 48", 7), f(R, "M45 66H55V80H72V92H28V80H45Z"), f(G, star4(50, 38, 17, .32)))
d("crown", f(R, "M8 26L29 48L50 14L71 48L92 26L84 76H16Z"), f(G, "M17 81H83V91H17Z"), f(B, "M50 48L58 59L50 70L42 59Z"))
d("sword", f(R, "M88 8L92 12L88 32L44 72L28 56L68 12Z"), f(G, "M20 50L50 80L43 87L13 57Z"), f(R, "M24 74L33 83L18 95Q12 96 8 92Q4 88 5 82Z"), s(B, "M78 22L44 56", 5))
d("boss", f(R, "M50 20C62 20 68 22 74 26L93 6C98 30 92 46 86 54C84 76 70 93 50 93C30 93 16 76 14 54C8 46 2 30 7 6L26 26C32 22 38 20 50 20Z"), f(G, "M22 48L43 58C41 68 28 68 22 48ZM78 48L57 58C59 68 72 68 78 48Z"), f(B, "M38 78H62L56 84H44Z"))
d("badge", f(R, "M50 6L62 16L78 15L82 30L95 40L89 54L92 70L77 75L68 88L50 83L32 88L23 75L8 70L11 54L5 40L18 30L22 15L38 16Z"), f(B, "M50 24A25 25 0 1 1 50 74A25 25 0 1 1 50 24Z"), f(G, star4(50, 49, 20, .32)))
d("crest", f(R, star4(50, 50, 48, .26)), f(G, star4(50, 50, 31, .42, 45)), f(B, "M50 42A8 8 0 1 1 50 58A8 8 0 1 1 50 42Z"))
d("flower", f(R, "".join("M50 50C%.1f %.1f %.1f %.1f %.1f %.1fC%.1f %.1f %.1f %.1f 50 50Z" % tuple(50 + v for a in [math.radians(k * 72 - 90)] for v in [
    math.cos(a - .62) * 34, math.sin(a - .62) * 34, math.cos(a - .42) * 50, math.sin(a - .42) * 50, math.cos(a) * 45, math.sin(a) * 45,
    math.cos(a + .42) * 50, math.sin(a + .42) * 50, math.cos(a + .62) * 34, math.sin(a + .62) * 34]) for k in range(5)), "nonzero"), f(G, "M50 38A12 12 0 1 1 50 62A12 12 0 1 1 50 38Z"))
d("moon", f(R, "M62 8A43 43 0 1 0 92 66C64 76 40 50 62 8Z"), f(G, star4(76, 28, 16, .32)))
d("sun", f(R, "M50 27A23 23 0 1 1 50 73A23 23 0 1 1 50 27Z"), s(G, "M50 6V15M50 85V94M6 50H15M85 50H94M19 19L25 25M75 75L81 81M81 19L75 25M25 75L19 81", 8))
d("quill", f(R, "M92 6C58 6 28 26 24 66L36 78C74 74 94 44 92 6Z"), s(B, "M76 24L30 72", 5), s(G, "M30 72L10 92", 8))
d("gift", f(R, "M10 34H90V50H10ZM16 54H84V84Q84 90 78 90H22Q16 90 16 84Z"), f(G, "M42 34H58V90H42Z"), s(G, "M50 31C38 8 20 12 25 24C28 31 40 31 50 31C60 31 72 31 75 24C80 12 62 8 50 31Z", 7))
d("heart", f(R, "M50 90C20 67 6 51 6 33C6 17 18 9 30 9C40 9 47 14 50 22C53 14 60 9 70 9C82 9 94 17 94 33C94 51 80 67 50 90Z"), f(G, "M27 21C19 22 16 29 17 36L25 37C24 32 26 29 30 28Z"))
d("aura", f(R, star4(50, 50, 46, .30)), f(G, star4(50, 50, 20, .36)))
d("vault", f(R, "M12 40H88V84Q88 90 82 90H18Q12 90 12 84ZM14 34C14 18 26 10 40 10H60C74 10 86 18 86 34Z"), f(G, "M40 34H60V56H40Z"), f(B, "M46 42H54V50H46Z"))
d("bell", f(R, "M50 8C70 8 80 24 80 42C80 60 84 66 92 74H8C16 66 20 60 20 42C20 24 30 8 50 8Z"), f(G, "M38 80H62C62 88 57 93 50 93C43 93 38 88 38 80Z"))
d("event", f(R, "M12 20H88Q92 20 92 24V88Q92 92 88 92H12Q8 92 8 88V24Q8 20 12 20Z"), f(G, "M24 8H34V28H24ZM66 8H76V28H66Z"), f(B, star4(50, 60, 23, .30)))
d("shield", f(R, "M50 6C64 16 78 19 90 19C91 54 80 80 50 95C20 80 9 54 10 19C22 19 36 16 50 6Z"), f(G, star4(50, 49, 24, .32)))
d("stage", f(R, "M50 4L96 50L50 96L4 50Z"), f(G, star4(50, 50, 24, .32)))
d("wave", f(R, "M8 22H60L82 50L60 78H8L30 50Z"), f(G, "M70 22H78L98 50L78 78H70L90 50Z"))
d("dispatch", f(R, "M50 6C70 6 84 20 84 39C84 62 60 82 50 94C40 82 16 62 16 39C16 20 30 6 50 6Z"), f(B, "M50 22A17 17 0 1 1 50 56A17 17 0 1 1 50 22Z"), f(G, star4(50, 39, 13, .34)))
d("water", f(R, "M50 6C66 32 80 46 80 64C80 82 67 94 50 94C33 94 20 82 20 64C20 46 34 32 50 6Z"), f(G, "M34 60C32 76 42 84 52 84L52 76C46 76 42 70 43 60Z"))


# ---------------------------------------------------------------- item
def grad(id_, a, b, x2=0, y2=1):
    return f'<linearGradient id="{id_}" x1="0" y1="0" x2="{x2}" y2="{y2}"><stop stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'


def p(fill, path, extra=""):
    return f'<path d="{path}" fill="{fill}" {extra}/>'


def item(name, body, defs=""):
    save(name, body, extra=f"<defs>{defs}</defs>" if defs else "")


# 드림: 비스듬히 놓인 결정. 면 네 장으로만 빛을 나눈다.
item("dream",
     p("#1766B4", "M50 4L88 33L50 97L12 33Z", 'stroke="#1766B4" stroke-width="7"') +
     p("#8DF0FB", "M50 4L30 33H12Z") + p("#D9FDFF", "M50 4L70 33H30Z") + p("#5BD9F2", "M50 4L88 33H70Z") +
     p("#39BCE6", "M12 33H30L50 97Z") + p("#6FE6F6", "M30 33H70L50 97Z") + p("#2193D3", "M70 33H88L50 97Z") +
     p("#fff", "M34 33L48 9L50 9L42 33Z", 'opacity=".9"'))
# 별가루
item("dust",
     p("#E07C12", star4(45, 55, 43, .32), 'stroke="#E07C12" stroke-width="6"') +
     p("url(#a)", star4(45, 55, 42, .32)) + p("#FFF6C9", star4(45, 55, 20, .36)) +
     p("#E07C12", star4(81, 21, 18, .32), 'stroke="#E07C12" stroke-width="5"') + p("#FFD648", star4(81, 21, 17, .34)),
     grad("a", "#FFE86B", "#FFB324"))
# 전투 골드
item("coin",
     p("#B9650B", "M50 5A45 45 0 1 1 50 95A45 45 0 1 1 50 5Z") + p("url(#a)", "M50 10A39 39 0 1 1 50 88A39 39 0 1 1 50 10Z") +
     p("#E8941C", "M50 19A30 30 0 1 1 50 79A30 30 0 1 1 50 19Z") + p("#FFE27A", "M50 22A29 29 0 1 1 50 80A29 29 0 1 1 50 22Z") + p("#D97F12", star4(50, 50, 24, .33)),
     grad("a", "#FFE98A", "#FFB52B"))
item("heart",
     p("#C4224F", "M50 92C19 68 5 52 5 33C5 16 18 7 30 7C40 7 47 12 50 20C53 12 60 7 70 7C82 7 95 16 95 33C95 52 81 68 50 92Z") +
     p("url(#a)", "M50 84C24 64 11 49 11 33C11 20 21 13 31 13C41 13 47 19 50 29C53 19 59 13 69 13C79 13 89 20 89 33C89 49 76 64 50 84Z") +
     p("#FFD5DF", "M26 22C18 24 16 32 18 39L25 40C24 34 26 30 31 28Z"), grad("a", "#FF7E9B", "#FB4570"))
item("gem", p("#5A2FB8", "M50 4L86 50L50 96L14 50Z", 'stroke="#5A2FB8" stroke-width="6"') + p("#D9C2FF", "M50 4L50 50L14 50Z") + p("#A77BFF", "M50 4L86 50H50Z") + p("#8A56F2", "M14 50H50V96Z") + p("#6F3BDB", "M86 50H50V96Z"))
item("star-on", p("#D9780F", star5(50, 53, 46), 'stroke="#D9780F" stroke-width="7"') + p("url(#a)", star5(50, 53, 43)) + p("#FFF3B8", "M50 17L58 39L50 53L42 39Z"), grad("a", "#FFE765", "#FFB629"))
item("star-off", p("#9FB2CC", star5(50, 53, 46), 'stroke="#9FB2CC" stroke-width="5" opacity=".55"') + p("#DCE6F1", star5(50, 53, 41)))
item("perfect-mark", p("#D9780F", "M50 3L63 16L81 14L84 32L98 44L88 60L90 78L72 82L62 97L46 90L28 95L20 79L3 72L8 54L1 38L17 28L22 11L40 14Z") + p("url(#a)", "M50 11L60 22L76 20L78 35L90 45L81 59L83 73L68 76L59 88L46 82L31 86L25 73L11 67L15 53L9 40L23 32L27 18L42 21Z") + p("#fff", star4(50, 50, 25, .32)), grad("a", "#FFE45C", "#FFAE22"))
item("seed", p("#7A4A17", "M22 86C6 60 24 18 74 8C90 44 72 86 40 92Q28 94 22 86Z") + p("#F2B33F", "M27 82C14 60 30 25 70 15C82 44 68 78 40 85Q31 87 27 82Z") + p("#FFE08A", "M33 72C27 56 38 34 60 26C54 42 48 58 33 72Z"))

# 예전 이름으로 부르는 자리를 위해 같은 그림을 색으로도 남긴다.
DUO = ["home", "collection", "adventure", "summon", "garden", "library", "daily", "sprout", "idle", "map", "letter", "ticket", "relic", "award", "crown", "sword", "boss", "badge", "crest", "flower", "moon", "sun", "quill", "aura"]
for name in DUO:
    with open(os.path.join(OUT, "duo-" + name + ".svg"), encoding="utf-8") as fp:
        t = fp.read()
    t = t.replace(R, "#24407F").replace(G, "#27C3DE").replace(B, "#FFFFFF")
    with open(os.path.join(OUT, name + ".svg"), "w", encoding="utf-8", newline="\n") as fp:
        fp.write(t)
print(len(os.listdir(OUT)))
